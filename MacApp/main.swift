import AppKit
import ApplicationServices
import CryptoKit
import Darwin

private func pairingKey() throws -> String {
    #if PUBLIC_BUILD
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
    let directory = support.appendingPathComponent(Bundle.main.bundleIdentifier ?? "org.vibecodingmic.receiver",
                                                    isDirectory: true)
    #else
    let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/RemoteDoubaoInput")
    #endif
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let url = directory.appendingPathComponent("pairing")
    let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
    if fd >= 0 {
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        let value = SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
        try file.write(contentsOf: Data(value.utf8))
        try file.close()
    } else if errno != EEXIST { throw CocoaError(.fileWriteNoPermission) }
    let attrs = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard attrs.isRegularFile == true, attrs.isSymbolicLink != true, attrs.fileSize == 64 else { throw CocoaError(.fileReadCorruptFile) }
    let key = try String(contentsOf: url, encoding: .utf8)
    guard key.range(of: #"\A[0-9a-f]{64}\z"#, options: .regularExpression) != nil else { throw CocoaError(.fileReadCorruptFile) }
    return key
}

private final class ReceiverApp: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private var window: NSWindow!
    private let status = NSTextField(wrappingLabelWithString: "接收已关闭")
    private let lastEvent = NSTextField(wrappingLabelWithString: "")
    private let toggle = NSButton()
    private var receiver: ClipboardReceiver?
    private var permissionWait: Timer?
    private var clearEvent: Timer?
    private var startOnLaunch: Bool

    init(startOnLaunch: Bool) {
        self.startOnLaunch = startOnLaunch
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "iphone.and.arrow.forward", accessibilityDescription: "手机输入到 Mac")
        if item.button?.image == nil { item.button?.title = "手机输入" }
        let menu = NSMenu()
        menu.addItem(actionItem("手机输入到 Mac…", #selector(showWindow)))
        menu.addItem(.separator())
        menu.addItem(actionItem("退出接收器", #selector(quit)))
        item.menu = menu
        buildWindow()
        if startOnLaunch { startReceiving() } else { showWindow() }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let token = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("启动接收器.app/Contents/Resources/start-receiving")
            .resolvingSymlinksInPath().standardizedFileURL
        guard urls.contains(where: { $0.isFileURL && $0.resolvingSymlinksInPath().standardizedFileURL == token }) else { return }
        if window == nil {
            startOnLaunch = true
        } else {
            startReceiving()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        receiver?.stop()
        permissionWait?.invalidate()
        clearEvent?.invalidate()
        ClipboardReceiver.whenIdle { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    private func actionItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let result = NSMenuItem(title: title, action: action, keyEquivalent: "")
        result.target = self
        return result
    }

    private func buildWindow() {
        #if PUBLIC_BUILD
        let height = 350
        let instructions = "先点一下 Mac 上要输入的位置。长按 iPhone 操作按钮，在系统小窗里用豆包输入法说话并点「完成」，文字会粘贴到 Mac 当前输入框。"
        #else
        let height = 308
        let instructions = "先点一下 Mac 上要输入的位置。长按 iPhone 操作按钮，在系统小窗里用豆包输入法说话并点「完成」。Mac 确认文字已粘贴到当前输入框后，会按一次回车。"
        #endif
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 474, height: height),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "手机输入到 Mac"
        window.isReleasedWhenClosed = false
        window.center()
        let heading = NSTextField(labelWithString: "用 iPhone 给当前输入框写字")
        heading.font = .systemFont(ofSize: 19, weight: .semibold)
        let tip = NSTextField(wrappingLabelWithString: instructions)
        tip.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize: 13, weight: .medium)
        lastEvent.textColor = .secondaryLabelColor
        lastEvent.maximumNumberOfLines = 3
        toggle.title = "开始接收"
        toggle.target = self
        toggle.action = #selector(toggleReceiver)
        toggle.bezelStyle = .rounded
        let actions = NSStackView(views: [toggle, NSButton(title: "允许辅助功能…", target: self, action: #selector(openPermission))])
        actions.spacing = 8
        let setup = NSButton(title: "添加 iPhone 快捷指令…", target: self, action: #selector(addShortcut))
        let stack = NSStackView(views: [heading, tip, setup, actions, status, lastEvent])
        #if PUBLIC_BUILD
        let returnOption = NSButton(checkboxWithTitle: "确认已粘贴后自动按回车（可能发送消息）",
                                    target: self, action: #selector(changeReturnPreference(_:)))
        returnOption.state = ClipboardReceiver.pressReturnAfterPaste ? .on : .off
        stack.insertArrangedSubview(returnOption, at: 4)
        #endif
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        guard let content = window.contentView else { return }
        content.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            tip.widthAnchor.constraint(equalTo: stack.widthAnchor),
            status.widthAnchor.constraint(equalTo: stack.widthAnchor),
            lastEvent.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
    }

    @objc func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }

    #if PUBLIC_BUILD
    @objc private func changeReturnPreference(_ sender: NSButton) {
        ClipboardReceiver.pressReturnAfterPaste = sender.state == .on
    }
    #endif

    @objc private func addShortcut() {
        guard let file = Bundle.main.url(forResource: "输入到 Mac", withExtension: "shortcut"),
              let key = try? pairingKey() else { report("无法读取快捷指令或本机配对设置。"); return }
        let prompt = NSAlert()
        prompt.messageText = "在快捷指令里配对这台 Mac"
        prompt.informativeText = "点「复制配对码并继续」后，在接下来的快捷指令设置页粘贴配对码。"
        prompt.addButton(withTitle: "复制配对码并继续")
        prompt.addButton(withTitle: "取消")
        guard prompt.runModal() == .alertFirstButtonReturn else { return }
        let board = NSPasteboard.general
        let entry = NSPasteboardItem()
        entry.setString(key, forType: .string)
        entry.setData(Data(), forType: .init("org.nspasteboard.ConcealedType"))
        entry.setData(Data(), forType: .init("org.nspasteboard.TransientType"))
        board.prepareForNewContents(with: .currentHostOnly)
        guard board.writeObjects([entry]) else { report("配对码复制失败。"); return }
        let count = board.changeCount
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) {
            if board.changeCount == count { board.clearContents() }
        }
        if !NSWorkspace.shared.open(file) { report("请打开项目 Phone 目录下的已签名快捷指令。") }
    }

    @objc private func openPermission() {
        if AXIsProcessTrusted() {
            status.stringValue = receiver == nil ? "辅助功能已允许，可以开始接收。" : "正在接收"
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(pane)
        }
        status.stringValue = "请在系统设置中允许「手机输入到 Mac」使用辅助功能。"
    }

    @objc private func toggleReceiver() {
        if let receiver {
            receiver.stop()
            self.receiver = nil
            toggle.title = "开始接收"
            status.stringValue = "接收已关闭"
            lastEvent.stringValue = ""
            item.button?.toolTip = "手机输入到 Mac · 接收已关闭"
            return
        }
        startReceiving()
    }

    private func startReceiving() {
        guard receiver == nil else { return }
        guard AXIsProcessTrusted() else {
            guard permissionWait?.isValid != true else { return }
            showWindow()
            openPermission()
            let deadline = Date().addingTimeInterval(180)
            permissionWait = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
                guard let self, self.receiver == nil, Date() < deadline else { timer.invalidate(); return }
                if AXIsProcessTrusted() { timer.invalidate(); self.startReceiving() }
            }
            return
        }
        permissionWait?.invalidate()
        guard let key = try? pairingKey() else {
            showWindow()
            report("无法读取本机配对码。")
            return
        }
        let listener = ClipboardReceiver(pairKey: key) { [weak self] message in self?.report(message) }
        receiver = listener
        listener.start()
        toggle.title = "停止接收"
        status.stringValue = "正在接收 · 请切回要输入的窗口，点一下文本框。"
        item.button?.toolTip = "手机输入到 Mac · 正在接收"
    }

    private func report(_ message: String) {
        lastEvent.stringValue = message
        item.button?.toolTip = message
        clearEvent?.invalidate()
        clearEvent = Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { [weak self] _ in
            self?.lastEvent.stringValue = ""
            if self?.receiver != nil { self?.item.button?.toolTip = "手机输入到 Mac · 正在接收" }
        }
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
let startOnLaunch = arguments == ["--start-receiving"]
if !arguments.isEmpty && !startOnLaunch { runPasteCLI(arguments) }
else {
    let app = NSApplication.shared
    let delegate = ReceiverApp(startOnLaunch: startOnLaunch)
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
