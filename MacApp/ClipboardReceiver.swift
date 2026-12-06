import AppKit
import CryptoKit

// All payloads and replay records live in memory. Ordinary copied text is discarded
// immediately after the prefix check.
final class ClipboardReceiver {
    private let pairKey: String
    private let board: NSPasteboard
    private let onStatus: (String) -> Void
    private static let queue = DispatchQueue(label: "org.vibecodingmic.receiver.clipboard")
    private static let deliveries = DispatchGroup()
    private let lock = NSLock()
    private var timer: DispatchSourceTimer?
    private var generation: UUID?
    private static var seen: [String: Date] = [:] // Accessed on queue only, across stop/start.

    #if PUBLIC_BUILD
    // UserDefaults is thread-safe. Each authenticated delivery reads the choice once.
    private static let returnPreference = "pressReturnAfterPaste"
    static var pressReturnAfterPaste: Bool {
        get { UserDefaults.standard.bool(forKey: returnPreference) }
        set { UserDefaults.standard.set(newValue, forKey: returnPreference) }
    }
    #else
    private static let pressReturnAfterPaste = true
    #endif

    private static let doubaoRemoteType = "com.bytedance.doubaoime.cross-device-clipboard.remote"
    private static let transientType = "org.nspasteboard.TransientType"
    private static let ignoredTypes: Set<String> = [
        "org.vibecodingmic.receiver.owner", "org.nspasteboard.ConcealedType",
        "de.petermaurer.TransientPasteboardType",
        "com.agilebits.onepassword", "com.agilebits.onepassword-item",
        "public.file-url", "NSFilenamesPboardType"
    ]

    init(pairKey: String, pasteboard: NSPasteboard = .general, onStatus: @escaping (String) -> Void) {
        self.pairKey = pairKey.lowercased()
        self.board = pasteboard
        self.onStatus = onStatus
    }

    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard timer == nil else { return }
        guard Self.isHexKey(pairKey) else {
            DispatchQueue.main.async { [onStatus] in onStatus("配对数据无效，请重新配置接收器。") }
            return
        }
        let id = UUID()
        let events = DispatchSource.makeTimerSource(queue: Self.queue)
        var lastVersion = board.changeCount
        var readDeadline: TimeInterval = 0
        var nextRead: TimeInterval = 0
        var retryDelay: TimeInterval = 0.15
        generation = id
        timer = events
        events.schedule(deadline: .now(), repeating: .milliseconds(150), leeway: .milliseconds(25))
        events.setEventHandler { [weak self] in
            guard let self, self.isActive(id) else { return }
            autoreleasepool {
                let version = self.board.changeCount
                let now = ProcessInfo.processInfo.systemUptime
                if version != lastVersion {
                    lastVersion = version
                    // A remote pasteboard provider can advertise a type before returning its data.
                    readDeadline = now + 50
                    nextRead = now
                    retryDelay = 0.15
                }
                guard now >= nextRead, now < readDeadline else { return }
                nextRead = now + retryDelay
                retryDelay = min(retryDelay * 2, 0.9)
                let types = self.board.types ?? []
                // Only discard a version based on types read from that same version.
                guard self.board.changeCount == version else { return }
                // Doubao marks all its remote copies as transient, including regular
                // text. Only a correctly paired envelope may be consumed from them.
                let isDoubaoRemote = types.contains { $0.rawValue == Self.doubaoRemoteType }
                if types.contains(where: { Self.ignoredTypes.contains($0.rawValue) })
                    || (!isDoubaoRemote && types.contains { $0.rawValue == Self.transientType })
                    || (!types.isEmpty && types.allSatisfy { $0 == .png || $0 == .tiff || $0 == .pdf }) {
                    readDeadline = 0
                    return
                }
                guard types.contains(.string), let wire = self.board.string(forType: .string),
                      self.board.changeCount == version else { return }
                if isDoubaoRemote && wire.isEmpty { return }
                readDeadline = 0
                self.receive(wire, version: version, session: id)
            }
        }
        events.resume()
        if #available(macOS 15.4, *), board.accessBehavior == .alwaysDeny {
            report("系统已禁止接收器读取剪贴板。请在系统设置中允许本应用读取剪贴板。", session: id)
        }
    }

    func stop() {
        lock.lock()
        generation = nil
        timer?.cancel()
        timer = nil
        lock.unlock()
    }

    // Call after stop() when quitting. An idle read waiting on a pasteboard privacy
    // prompt does not prevent exit; an owned clipboard item gets its cleanup first.
    static func whenIdle(_ completion: @escaping () -> Void) {
        deliveries.notify(queue: .main, execute: completion)
    }

    deinit { stop() }

    private func isActive(_ id: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generation == id
    }

    private func report(_ message: String, session: UUID) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isActive(session) else { return }
            self.onStatus(message)
        }
    }

    private struct Message {
        let created: Date
        let id: String
        let text: String
    }

    private static func hexDigest(_ string: String) -> String {
        SHA256.hash(data: Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func isHexKey(_ text: String) -> Bool {
        text.utf8.count == 64 && text.utf8.allSatisfy {
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }
    }

    private func authenticated(_ wire: String) -> Message? {
        guard wire.hasPrefix("MRIN/1\n"), wire.utf8.count <= 64 * 1024 + 320 else { return nil }
        let fields = wire.split(separator: "\n", maxSplits: 4, omittingEmptySubsequences: false)
        guard fields.count == 5 else { return nil }
        let stamp = String(fields[1]), nonce = String(fields[2])
        let supplied = String(fields[3]), text = String(fields[4])
        guard !nonce.isEmpty, nonce.utf8.count <= 128, !nonce.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              Self.isHexKey(supplied), text.utf8.count <= 64 * 1024,
              stamp.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,9})?(Z|[+-][0-9]{2}:?[0-9]{2})\z"#,
                          options: .regularExpression) != nil else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = stamp.contains(".") ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        guard let date = formatter.date(from: stamp) else { return nil }
        let inner = Self.hexDigest(stamp + "\n" + nonce + "\n" + text)
        let expected = Self.hexDigest(inner + "|" + pairKey)
        var difference: UInt8 = 0
        for (left, right) in zip(expected.utf8, supplied.lowercased().utf8) { difference |= left ^ right }
        guard difference == 0 else { return nil }
        return Message(created: date, id: nonce, text: text)
    }

    private func receive(_ wire: String, version: Int, session: UUID) {
        let receivedAt = Date()
        let processingStart = ProcessInfo.processInfo.systemUptime
        guard let message = authenticated(wire), board.changeCount == version else { return }
        lock.lock()
        guard generation == session else { lock.unlock(); return }
        Self.deliveries.enter()
        lock.unlock()
        defer { Self.deliveries.leave() }
        // After pasteText replaces the wire with its own transient item its cleanup takes
        // over. This branch handles an expired, duplicate or otherwise undeliverable wire.
        func sourceIsCurrent() -> Bool {
            guard board.changeCount == version, let current = board.string(forType: .string) else { return false }
            return current.utf8.elementsEqual(wire.utf8) && board.changeCount == version
        }
        defer {
            if sourceIsCurrent() { board.prepareForNewContents(with: .currentHostOnly) }
        }
        let now = Date()
        let age = now.timeIntervalSince(message.created)
        guard age >= -5 && age <= 60 else {
            report("收到的输入已过期或两端时间不一致，本次未粘贴。", session: session)
            return
        }
        let id = message.id
        if let deadline = Self.seen[id], deadline >= now { return }
        let deadline = message.created.addingTimeInterval(60)
        Self.seen[id] = deadline
        Self.queue.asyncAfter(deadline: .now() + 66) {
            if Self.seen[id] == deadline { Self.seen[id] = nil }
        }
        let status: String
        do {
            let pressReturn = Self.pressReturnAfterPaste
            let result = try pasteText(message.text, pressReturnAfterPaste: pressReturn, sourceIsCurrent: sourceIsCurrent) {
                self.isActive(session) && Date().timeIntervalSince(message.created) <= 60
            }
            status = result["message"] as? String ?? "Mac 已发出粘贴。"
        } catch {
            status = error.localizedDescription
        }
        // The sending phone may supply only whole seconds and use a different clock.
        let ageAtReceipt = receivedAt.timeIntervalSince(message.created)
        let transfer: String
        if ageAtReceipt < 0 {
            transfer = "手机时间较快，送达耗时未知"
        } else if ageAtReceipt < 1 {
            transfer = "传到 Mac 约 1 秒内"
        } else {
            transfer = "传到 Mac 约 \(Int(ageAtReceipt.rounded())) 秒"
        }
        let milliseconds = Int(((ProcessInfo.processInfo.systemUptime - processingStart) * 1000).rounded())
        report("\(status)\n\(transfer) · Mac 处理 \(milliseconds) ms", session: session)
    }
}
