import AppKit

private let receiverID = "org.vibecodingmic.receiver"

private func canonical(_ url: URL) -> URL {
    url.standardizedFileURL.resolvingSymlinksInPath()
}

private final class Launcher: NSObject, NSApplicationDelegate {
    private let target = canonical(Bundle.main.bundleURL).deletingLastPathComponent()
        .appendingPathComponent("成品/手机输入到 Mac.app", isDirectory: true)

    private func isTarget(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier == receiverID && app.bundleURL.map { canonical($0).path } == canonical(target).path
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        switch Bundle.main.bundleIdentifier {
        case receiverID + ".Start": start()
        case receiverID + ".Stop": stop()
        default: finish("启动工具的应用标识异常，请重新构建。")
        }
    }

    private func start() {
        guard Bundle(url: target)?.bundleIdentifier == receiverID else {
            finish("请将启动工具与「成品」文件夹放在同一目录，并确认文件夹中有「手机输入到 Mac.app」。")
            return
        }
        guard let token = Bundle.main.url(forResource: "start-receiving", withExtension: nil),
              let info = try? token.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              info.isRegularFile == true, info.fileSize == 0 else {
            finish("启动工具缺少启动文件，请重新构建。")
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.arguments = ["--start-receiving"]
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: receiverID)
        // LaunchServices can reuse another copy with the same bundle identifier.
        configuration.createsNewApplicationInstance = !running.isEmpty && !running.contains(where: isTarget)
        NSWorkspace.shared.open([token], withApplicationAt: target, configuration: configuration) { app, error in
            DispatchQueue.main.async {
                if let error {
                    self.finish("无法启动接收器。\n\(error.localizedDescription)")
                } else if let app, self.isTarget(app) {
                    self.finish()
                } else {
                    self.finish("macOS 未能打开此项目中的接收器。")
                }
            }
        }
    }

    private func stop() {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: receiverID)
            .filter { isTarget($0) && !$0.isTerminated }
        guard !running.isEmpty else { finish(); return }
        for app in running {
            guard app.terminate() || app.isTerminated else {
                finish("接收器未接受退出请求。可从接收器菜单选择「退出」。")
                return
            }
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 10
        Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { timer in
            if running.allSatisfy(\.isTerminated) {
                timer.invalidate()
                self.finish()
            } else if ProcessInfo.processInfo.systemUptime >= deadline {
                timer.invalidate()
                self.finish("接收器在 10 秒内仍未退出。请查看接收器窗口或菜单。")
            }
        }
    }

    private func finish(_ error: String? = nil) {
        if let error {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "接收器"
            alert.informativeText = error
            alert.addButton(withTitle: "好")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
private let launcher = Launcher()
app.delegate = launcher
app.run()
