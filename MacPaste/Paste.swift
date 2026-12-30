import AppKit
import ApplicationServices
import Carbon.HIToolbox

private struct PasteFailure: LocalizedError {
    let code: String
    let message: String
    var errorDescription: String? { message }

    init(_ code: String, _ message: String) {
        self.code = code
        self.message = message
    }
}

private let terminalTarget = PasteFailure("terminal_target", "Mac 当前是终端，请切回要输入文字的应用。")
private let focusChanged = PasteFailure("focus_changed", "Mac 的输入焦点变了，请点回目标文本框后重新发送。")
private let secureField = PasteFailure("protected_input", "Mac 正在使用受保护的输入框，请切回普通文本框。")
private let maxTextBytes = 64 * 1024

#if !PUBLIC_BUILD
private struct PasteRequest: Decodable {
    let text: String
}

private func readText() throws -> String {
    var data = Data()
    // One input byte can expand to six bytes when escaped in JSON.
    let maxRequestBytes = maxTextBytes * 6 + 4096
    while let chunk = try FileHandle.standardInput.read(upToCount: 8192), !chunk.isEmpty {
        guard data.count + chunk.count <= maxRequestBytes else {
            throw PasteFailure("too_long", "这段文字太长，请分段发送。")
        }
        data.append(chunk)
    }
    guard let input = try? JSONDecoder().decode(PasteRequest.self, from: data) else {
        throw PasteFailure("invalid_text", "请先输入文字。")
    }
    return input.text
}
#endif

private func validatePasteText(_ text: String) throws {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw PasteFailure("invalid_text", "请先输入文字。")
    }
    guard text.utf8.count <= maxTextBytes else {
        throw PasteFailure("too_long", "这段文字太长，请分段发送。")
    }
    guard !text.unicodeScalars.contains(where: { scalar in
        let v = scalar.value
        return (v < 32 && v != 9 && v != 10 && v != 13) || (127...159).contains(v)
    }) else {
        throw PasteFailure("invalid_text", "文字含有无法粘贴的控制字符。")
    }
}

private func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else {
        return nil
    }
    return value
}

private func elementAttribute(_ element: AXUIElement, _ key: String) -> AXUIElement? {
    guard let value = attribute(element, key), CFGetTypeID(value) == AXUIElementGetTypeID() else {
        return nil
    }
    return (value as! AXUIElement)
}

private func checkConsole() throws {
    guard let session = CGSessionCopyCurrentDictionary() as? [String: Any],
          session[kCGSessionOnConsoleKey as String] as? Bool == true,
          session["CGSSessionScreenIsLocked"] as? Bool != true else {
        throw PasteFailure("mac_locked", "请先解锁 Mac 并切回要输入的窗口。")
    }
    guard !IsSecureEventInputEnabled() else { throw secureField }
}

private let terminalBundles: Set<String> = [
    "com.apple.terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty",
    "dev.warp.warp-stable", "dev.warp.warp-preview", "net.kovidgoyal.kitty",
    "org.alacritty", "io.alacritty", "com.github.wez.wezterm", "co.zeit.hyper",
    "org.tabby", "com.termius-dmg.mac", "com.termius.mac",
]

private func checkForProtectedInput(_ element: AXUIElement) throws {
    guard attribute(element, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole,
          attribute(element, "AXProtectedContent") as? Bool != true else { throw secureField }
    let classes = attribute(element, kAXDOMClassListAttribute) as? [String] ?? []
    if classes.contains("xterm-helper-textarea") { throw terminalTarget }
}

private struct Focus {
    let window: AXUIElement?
    let field: AXUIElement?

    init(in app: AXUIElement) {
        window = elementAttribute(app, kAXFocusedWindowAttribute)
        field = elementAttribute(app, kAXFocusedUIElementAttribute)
        if let field { AXUIElementSetMessagingTimeout(field, 0.3) }
    }

    func checkProtection() throws {
        guard let field else { return }
        try checkForProtectedInput(field)
        if let editor = elementAttribute(field, kAXEditableAncestorAttribute), !CFEqual(editor, field) {
            try checkForProtectedInput(editor)
        }
    }

    func matches(_ other: Focus) -> Bool {
        func same(_ lhs: AXUIElement?, _ rhs: AXUIElement?) -> Bool {
            switch (lhs, rhs) {
            case (nil, nil): return true
            case let (left?, right?): return CFEqual(left, right)
            default: return false
            }
        }
        return same(window, other.window) && same(field, other.field)
    }
}

private func selectedRange(in field: AXUIElement) -> CFRange? {
    guard let raw = attribute(field, kAXSelectedTextRangeAttribute),
          CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
    let value = raw as! AXValue
    var range = CFRange()
    guard AXValueGetType(value) == .cfRange, AXValueGetValue(value, .cfRange, &range),
          range.location >= 0, range.length >= 0 else { return nil }
    return range
}

private func confirmsInsertion(of text: String, into field: AXUIElement, at before: CFRange) -> Bool {
    let length = text.utf16.count
    guard let after = selectedRange(in: field), after.length == 0,
          after.location >= length, after.location - length == before.location else { return false }
    // Ask only for the inserted range. Never read or return the rest of the document.
    var range = CFRange(location: before.location, length: length)
    guard let parameter = AXValueCreate(.cfRange, &range) else { return false }
    var actual: CFTypeRef?
    guard AXUIElementCopyParameterizedAttributeValue(field, kAXStringForRangeParameterizedAttribute as CFString,
                                                     parameter, &actual) == .success else { return false }
    return actual as? String == text
}

// Staging is the only retryable part of a paste. No key event is sent here.
private struct TemporaryPaste {
    private let board: NSPasteboard
    private let ownerType = NSPasteboard.PasteboardType("org.vibecodingmic.receiver.owner")
    private let owner = UUID().uuidString
    private var version: Int?

    init(on board: NSPasteboard) { self.board = board }

    var isCurrent: Bool {
        guard let version, board.changeCount == version else { return false }
        return board.string(forType: ownerType) == owner && board.changeCount == version
    }

    func clearIfOwned() {
        if isCurrent { board.prepareForNewContents(with: .currentHostOnly) }
    }

    mutating func prepare(_ text: String, sourceIsCurrent: (() -> Bool)?,
                          shouldContinue: () -> Bool, checkTarget: () throws -> Void) throws {
        // Handoff and an IME can deliver the same envelope in quick succession.
        // Only an exact match for the authenticated source permits one restage.
        let attempts = sourceIsCurrent == nil ? 1 : 2
        for _ in 0..<attempts {
            try checkTarget()
            let item = NSPasteboardItem()
            guard item.setString(owner, forType: ownerType),
                  item.setData(Data(), forType: .init("org.nspasteboard.TransientType")),
                  item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")),
                  item.setString(text, forType: .string) else {
                throw PasteFailure("clipboard_unavailable", "Mac 未能准备临时粘贴。")
            }
            guard shouldContinue() else { throw PasteFailure("stopped", "接收已停止。") }
            if let sourceIsCurrent, !sourceIsCurrent() { break }
            guard shouldContinue() else { throw PasteFailure("stopped", "接收已停止。") }
            board.prepareForNewContents(with: .currentHostOnly)
            let written = board.writeObjects([item])
            version = board.changeCount
            guard written else { throw PasteFailure("clipboard_unavailable", "Mac 未能写入剪贴板。") }
            try checkTarget()
            if isCurrent { return }
        }
        throw PasteFailure("clipboard_changed", "剪贴板已有新内容，本次粘贴已取消。")
    }
}

func pasteText(_ text: String, pressReturnAfterPaste: Bool = false, sourceIsCurrent: (() -> Bool)? = nil,
               shouldContinue: () -> Bool = { true }) throws -> [String: Any] {
    try validatePasteText(text)
    guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
        throw PasteFailure("accessibility", "请在 Mac 的“系统设置 → 隐私与安全性 → 辅助功能”允许接收器控制电脑。")
    }
    try checkConsole()
    guard let running = NSWorkspace.shared.frontmostApplication,
          let bundleID = running.bundleIdentifier?.lowercased(),
          bundleID != "com.apple.loginwindow" else {
        throw PasteFailure("no_target", "Mac 当前没有可接收粘贴的前台应用。")
    }
    // The receiver's own status panel never accepts a paste. Do not send a
    // keystroke to it or infer a destination from a previously active app.
    if running.processIdentifier == ProcessInfo.processInfo.processIdentifier {
        throw PasteFailure("receiver_focused", "文字已到 Mac，当前是接收器窗口。请点回目标输入框后重新发送。")
    }
    if terminalBundles.contains(bundleID) { throw terminalTarget }
    let pid = running.processIdentifier
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.3)
    let original = Focus(in: app)
    try original.checkProtection()
    let before = original.field.flatMap(selectedRange(in:))

    // Custom editors may process a normal paste without exposing a text control to AX.
    func checkTarget() throws {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { throw focusChanged }
        let current = Focus(in: app)
        try current.checkProtection()
        guard original.matches(current),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { throw focusChanged }
        try checkConsole()
    }
    guard let source = CGEventSource(stateID: .privateState),
          let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
    else { throw PasteFailure("event_unavailable", "Mac 暂时无法执行粘贴。") }
    down.flags = .maskCommand
    up.flags = .maskCommand

    var temporary = TemporaryPaste(on: .general)
    defer { temporary.clearIfOwned() }
    try temporary.prepare(text, sourceIsCurrent: sourceIsCurrent, shouldContinue: shouldContinue, checkTarget: checkTarget)
    guard shouldContinue() else { throw PasteFailure("stopped", "接收已停止。") }
    guard temporary.isCurrent else {
        throw PasteFailure("clipboard_changed", "Mac 剪贴板刚被其他操作修改，请再发送一次。")
    }
    down.postToPid(pid)
    up.postToPid(pid)
    let name = running.localizedName ?? "前台应用"
    // Some editors read the pasteboard asynchronously after receiving the key event.
    let deadline = ProcessInfo.processInfo.systemUptime + 2.0
    var checkDelay = 0.025
    repeat {
        Thread.sleep(forTimeInterval: checkDelay)
        checkDelay = 0.08
        if let field = original.field, let before, (try? checkTarget()) != nil,
           confirmsInsertion(of: text, into: field, at: before) {
            if !pressReturnAfterPaste {
                return ["ok": true, "message": "已粘贴到 Mac 的“\(name)”。", "verified": true]
            }

            // Return can submit a form. Send it only to the verified, still-focused editor.
            guard let returnDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Return), keyDown: true),
                  let returnUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Return), keyDown: false),
                  (try? checkTarget()) != nil, shouldContinue() else {
                return ["ok": true, "message": "已粘贴到 Mac 的“\(name)”，请手动按回车。", "verified": true]
            }
            returnDown.flags = []
            returnUp.flags = []
            returnDown.postToPid(pid)
            returnUp.postToPid(pid)
            return ["ok": true, "message": "已粘贴到 Mac 的“\(name)”并按下回车。", "verified": true]
        }
    } while ProcessInfo.processInfo.systemUptime < deadline && temporary.isCurrent && shouldContinue()
    let message = pressReturnAfterPaste
        ? "已向“\(name)”发出粘贴，请确认文字后手动按回车。"
        : "已向“\(name)”发出粘贴，未能确认写入。"
    return ["ok": true, "message": message, "verified": false]
}

func runPasteCLI(_ arguments: [String]) {
    let result: [String: Any]
    do {
        switch arguments {
        case ["status"]:
            result = ["ok": true, "accessibility": AXIsProcessTrusted(),
                      "eventPosting": CGPreflightPostEventAccess(), "message": "已读取 Mac 权限状态。"]
        #if !PUBLIC_BUILD
        case ["paste"]:
            result = try pasteText(readText())
        #endif
        default:
            throw PasteFailure("unknown_command", "无法识别接收器命令。")
        }
    } catch let error as PasteFailure {
        result = ["ok": false, "error": error.code, "message": error.message]
    } catch {
        result = ["ok": false, "error": "input_error", "message": "无法读取这次输入。"]
    }
    if var data = try? JSONSerialization.data(withJSONObject: result) {
        data.append(0x0a)
        FileHandle.standardOutput.write(data)
    }
}
