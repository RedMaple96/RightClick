import Cocoa
import FinderSync

class FinderSync: FIFinderSync {
    private var config: AppConfig!
    
    override init() {
        super.init()
        let home = URL(fileURLWithPath: "/Users/\(NSUserName())")
        FIFinderSyncController.default().directoryURLs = [
            URL(fileURLWithPath: "/"),
            home,
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Documents")
        ]
        NSLog("RightClickExtension initialized")
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        config = ConfigManager.shared.loadConfig()
        
        let menu = NSMenu(title: "")
        
        let sortedItems = config.menuItems.filter { $0.enabled }.sorted { $0.order < $1.order }
        
        for item in sortedItems {
            if let validMenuItem = createMenuItem(for: item.id) {
                menu.addItem(validMenuItem)
            }
        }
        
        // 增加一个分割线
        if !sortedItems.isEmpty {
            menu.addItem(NSMenuItem.separator())
        }
        
        // 增加右键助手（打开设置）菜单项
        let assistantItem = NSMenuItem(title: "右键助手", action: #selector(openSettings(_:)), keyEquivalent: "")
        assistantItem.target = self
        menu.addItem(assistantItem)
        
        return menu
    }
    
    @objc func openSettings(_ sender: AnyObject?) {
        // 利用 NSWorkspace 唤起主 App
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.rightclick.RightClick") {
            NSWorkspace.shared.open([appURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        } else {
            // 如果无法通过 Bundle ID 找到，尝试拼接相对路径
            let bundleURL = Bundle.main.bundleURL
            // 当前扩展在 RightClick.app/Contents/PlugIns/RightClickExtension.appex
            // 所以主 app 在前三级目录
            let appURL = bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            NSWorkspace.shared.open([appURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        }
    }
    
    private func createMenuItem(for id: String) -> NSMenuItem? {
        switch id {
        case "FR-CP": return NSMenuItem(title: "复制路径", action: #selector(copyPath(_:)), keyEquivalent: "")
        case "FR-CN": return NSMenuItem(title: "复制名称", action: #selector(copyName(_:)), keyEquivalent: "")
        case "FR-NF": return NSMenuItem(title: "新建文件...", action: #selector(newFile(_:)), keyEquivalent: "")
        case "FR-OT": return NSMenuItem(title: "在此处打开终端", action: #selector(openTerminal(_:)), keyEquivalent: "")
        case "FR-MV": return NSMenuItem(title: "移动到...", action: #selector(moveTo(_:)), keyEquivalent: "")
        case "FR-AP": return NSMenuItem(title: "进入 VSCode", action: #selector(openVSCode(_:)), keyEquivalent: "")
        default: return nil
        }
    }

    /// 复制选中文件的名称到剪贴板
    @objc func copyName(_ sender: AnyObject?) {
        guard let paths = getTargetURLs(), !paths.isEmpty else { return }
        let nameStrings = paths.map { $0.lastPathComponent }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(nameStrings.joined(separator: "\n"), forType: .string)
    }

    @objc func copyPath(_ sender: AnyObject?) {
        guard let paths = getTargetURLs(), !paths.isEmpty else { return }
        let pathStrings = paths.map { $0.path }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(pathStrings.joined(separator: "\n"), forType: .string)
    }
    
    @objc func newFile(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        DispatchQueue.main.async {
            // macOS 13+ 针对 App Extension 弹窗无法获取焦点的终极解法
            // 将扩展进程转型为普通应用进程，这样它就能正常接收键盘事件
            let process = ProcessInfo.processInfo
            let transformState = NSRunningApplication.current.activationPolicy
            if transformState != .regular {
                // 转型为前台应用（带有 Dock 图标，但由于是临时执行，不影响大局）
                let app = NSApplication.shared
                app.setActivationPolicy(.regular)
            }
            
            NSApp.activate(ignoringOtherApps: true)
            
            let alert = NSAlert()
            alert.messageText = "新建文件"
            alert.informativeText = "请输入文件名:"
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            
            let inputTextField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
            // 确保文本框可以响应编辑
            inputTextField.isEditable = true
            inputTextField.isSelectable = true
            inputTextField.refusesFirstResponder = false
            
            alert.accessoryView = inputTextField
            alert.window.initialFirstResponder = inputTextField
            
            alert.window.level = .floating
            alert.window.makeKeyAndOrderFront(nil)
            
            if alert.runModal() == .alertFirstButtonReturn {
                let fileName = inputTextField.stringValue
                if !fileName.isEmpty {
                    let fileURL = targetURL.appendingPathComponent(fileName)
                    FileManager.default.createFile(atPath: fileURL.path, contents: nil, attributes: nil)
                }
            }
            
            // 弹窗结束后，退回后台应用状态，避免扩展在 Dock 栏残留
            NSApplication.shared.setActivationPolicy(.accessory)
        }
    }
    
    @objc func openTerminal(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        
        openSettingsAndPerform(action: "open-terminal", directory: targetURL.path)
    }
    
    @objc func openVSCode(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        openSettingsAndPerform(action: "open-vscode", directory: targetURL.path)
    }
    
    private func openSettingsAndPerform(action: String, directory: String) {
        var components = URLComponents()
        components.scheme = "rightclick"
        components.host = action
        components.queryItems = [
            URLQueryItem(name: "dir", value: directory)
        ]
        guard let url = components.url else { return }
        
        NSWorkspace.shared.open(url)
    }
    
    @objc func moveTo(_ sender: AnyObject?) {
        guard let items = FIFinderSyncController.default().selectedItemURLs(), !items.isEmpty else { return }
        
        DispatchQueue.main.async {
            let transformState = NSRunningApplication.current.activationPolicy
            if transformState != .regular {
                NSApplication.shared.setActivationPolicy(.regular)
            }
            
            NSApp.activate(ignoringOtherApps: true)
            
            // 确保面板创建在主线程，并且在 App 激活后稍微延迟一下，保证 UI 引擎就绪
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                let panel = NSOpenPanel()
                panel.message = "选择要移动到的目标目录"
                panel.prompt = "移动"
                panel.canChooseFiles = false
                panel.canChooseDirectories = true
                panel.allowsMultipleSelection = false
                panel.canCreateDirectories = true
                
                panel.level = .floating
                
                // 使用 begin 替代 runModal() 防止某些沙盒环境下 runModal() 被阻塞
                panel.begin { response in
                    if response == .OK, let targetDir = panel.url {
                        self.executeMove(items: items, to: targetDir)
                    }
                    // 面板关闭后恢复后台策略
                    NSApplication.shared.setActivationPolicy(.accessory)
                }
                
                // 强制将面板置前
                panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
    
    private func executeMove(items: [URL], to destDir: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            var successCount = 0
            for itemURL in items {
                let fileName = itemURL.lastPathComponent
                var destURL = destDir.appendingPathComponent(fileName)
                if fm.fileExists(atPath: destURL.path) {
                    switch self.config.conflictStrategy {
                    case .skip: continue
                    case .overwrite: try? fm.removeItem(at: destURL)
                    case .autoRename:
                        var counter = 1
                        while fm.fileExists(atPath: destURL.path) {
                            let nameWithoutExt = itemURL.deletingPathExtension().lastPathComponent
                            let ext = itemURL.pathExtension
                            let newName = ext.isEmpty ? "\(nameWithoutExt) \(counter)" : "\(nameWithoutExt) \(counter).\(ext)"
                            destURL = destDir.appendingPathComponent(newName)
                            counter += 1
                        }
                    }
                }
                do {
                    try fm.moveItem(at: itemURL, to: destURL)
                    successCount += 1
                } catch { }
            }
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                let alert = NSAlert()
                alert.messageText = "移动完成"
                alert.informativeText = "成功移动 \(successCount) 个文件"
                alert.window.level = .floating
                alert.window.makeKeyAndOrderFront(nil)
                alert.runModal()
            }
        }
    }
    
    // ...
    
    private func getTargetDirectory() -> URL? {
        let items = FIFinderSyncController.default().selectedItemURLs()
        if let items = items, items.count == 1, let first = items.first {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDirectory), isDirectory.boolValue {
                return first
            } else {
                return first.deletingLastPathComponent()
            }
        }
        return FIFinderSyncController.default().targetedURL()
    }
    
    private func getTargetURLs() -> [URL]? {
        if let items = FIFinderSyncController.default().selectedItemURLs(), !items.isEmpty {
            return items
        }
        if let target = FIFinderSyncController.default().targetedURL() {
            return [target]
        }
        return nil
    }
}
