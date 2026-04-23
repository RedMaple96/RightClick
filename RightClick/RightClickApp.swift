import SwiftUI

@main
struct RightClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .handlesExternalEvents(matching: []) // 防止 SwiftUI 自动因为 URL 弹窗

    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure shared config directory exists
        ConfigManager.shared.ensureConfigDirectory()
        
        // 注册 URL Scheme 处理，这样即使没有窗口也能在后台静默处理
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleGetURLEvent(event:withReplyEvent:)), forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }
    
    @objc func handleGetURLEvent(event: NSAppleEventDescriptor, withReplyEvent replyEvent: NSAppleEventDescriptor) {
        if let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
           let url = URL(string: urlString) {
            handleIncomingURL(url)
        }
    }
    
    func handleIncomingURL(_ url: URL) {
        guard url.scheme == "rightclick" else { return }
        guard let host = url.host else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        guard let dir = components.queryItems?.first(where: { $0.name == "dir" })?.value else { return }
        guard !dir.isEmpty else { return }
        
        switch host {
        case "open-terminal":
            openTerminal(at: dir)
        case "open-vscode":
            openVSCode(at: dir)
        default:
            return
        }
    }
    
    private func openTerminal(at directoryPath: String) {
        let config = ConfigManager.shared.loadConfig()
        let bundleId = config.preferredTerminal == "iTerm2" ? "com.googlecode.iterm2" : "com.apple.Terminal"
        open(directoryPath: directoryPath, withApplicationBundleId: bundleId)
    }
    
    private func openVSCode(at directoryPath: String) {
        open(directoryPath: directoryPath, withApplicationBundleId: "com.microsoft.VSCode")
    }
    
    private func open(directoryPath: String, withApplicationBundleId bundleId: String) {
        let targetURL = URL(fileURLWithPath: directoryPath)
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return }
        
        let openConfig = NSWorkspace.OpenConfiguration()
        openConfig.promptsUserIfNeeded = true
        NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: openConfig) { _, error in
            if let error = error as? NSError {
                NSLog("RightClick - Failed to open \(bundleId): \(error)")
                if error.domain == NSCocoaErrorDomain && error.code == 256 {
                    self.showAutomationPermissionAlert(for: bundleId)
                }
            }
        }
    }
    
    private func showAutomationPermissionAlert(for bundleId: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "需要权限"
            alert.informativeText = "无法打开目标应用。\n请在终端执行：\n\ntccutil reset AppleEvents com.rightclick.RightClick\n\n然后重新尝试。"
            alert.addButton(withTitle: "好的")
            alert.addButton(withTitle: "复制命令")
            let response = alert.runModal()
            if response == .alertSecondButtonReturn {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString("tccutil reset AppleEvents com.rightclick.RightClick", forType: .string)
            }
        }
    }
}
