#!/bin/bash
set -e

mkdir -p RightClick RightClickExtension Shared

# 1. project.yml
cat << 'YML' > project.yml
name: RightClick
options:
  bundleIdPrefix: com.rightclick
targets:
  RightClick:
    type: application
    platform: macOS
    deploymentTarget: "13.0"
    sources: 
      - path: RightClick
      - path: Shared
    settings:
      CODE_SIGN_IDENTITY: "-"
      CODE_SIGN_ENTITLEMENTS: RightClick/RightClick.entitlements
      ENABLE_HARDENED_RUNTIME: YES
      GENERATE_INFOPLIST_FILE: YES
      INFOPLIST_KEY_NSPrincipalClass: NSApplication
    dependencies:
      - target: RightClickExtension

  RightClickExtension:
    type: app-extension
    platform: macOS
    deploymentTarget: "13.0"
    sources: 
      - path: RightClickExtension
      - path: Shared
    settings:
      CODE_SIGN_IDENTITY: "-"
      CODE_SIGN_ENTITLEMENTS: RightClickExtension/RightClickExtension.entitlements
      PRODUCT_BUNDLE_IDENTIFIER: com.rightclick.RightClick.Extension
      GENERATE_INFOPLIST_FILE: YES
      INFOPLIST_KEY_NSExtensionPointIdentifier: com.apple.FinderSync
      INFOPLIST_KEY_NSExtensionPrincipalClass: "$(PRODUCT_MODULE_NAME).FinderSync"
YML

# 2. Main App
cat << 'SWIFT' > RightClick/RightClickApp.swift
import SwiftUI

@main
struct RightClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure shared config directory exists
        ConfigManager.shared.ensureConfigDirectory()
    }
}
SWIFT

cat << 'SWIFT' > RightClick/ContentView.swift
import SwiftUI
import FinderSync

struct ContentView: View {
    @State private var preferredTerminal: String = "Terminal.app"
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("右键助手 设置")
                .font(.largeTitle)
                .padding(.bottom, 10)
            
            GroupBox("基本设置") {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("默认终端", selection: $preferredTerminal) {
                        Text("Terminal.app").tag("Terminal.app")
                        Text("iTerm2").tag("iTerm2")
                    }
                    .pickerStyle(RadioGroupPickerStyle())
                    .onChange(of: preferredTerminal) { newValue in
                        var config = ConfigManager.shared.loadConfig()
                        config.preferredTerminal = newValue
                        ConfigManager.shared.saveConfig(config)
                    }
                }
                .padding()
            }
            
            GroupBox("使用说明") {
                Text("1. 在系统设置 -> 隐私与安全性 -> 扩展 -> 访达扩展 中启用「RightClickExtension」。")
                Text("2. 在访达 (Finder) 中右键点击文件或空白处即可看到右键助手菜单。")
            }
            .padding(.top, 10)
            
            Spacer()
            
            Button("应用并重启扩展") {
                FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
            }
        }
        .padding()
        .frame(width: 500, height: 400)
        .onAppear {
            let config = ConfigManager.shared.loadConfig()
            preferredTerminal = config.preferredTerminal
        }
    }
}
SWIFT

cat << 'ENT' > RightClick/RightClick.entitlements
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
</dict>
</plist>
ENT

# 3. Extension
cat << 'ENT' > RightClickExtension/RightClickExtension.entitlements
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.temporary-exception.files.absolute-path.read-write</key>
    <array>
        <string>/</string>
    </array>
    <key>com.apple.security.temporary-exception.apple-events</key>
    <array>
        <string>com.apple.Terminal</string>
        <string>com.googlecode.iterm2</string>
        <string>com.apple.finder</string>
    </array>
</dict>
</plist>
ENT

cat << 'SWIFT' > RightClickExtension/FinderSync.swift
import Cocoa
import FinderSync

class FinderSync: FIFinderSync {

    override init() {
        super.init()
        // 监控根目录
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "RightClick")
        
        let assistantItem = NSMenuItem(title: "右键助手", action: nil, keyEquivalent: "")
        let subMenu = NSMenu(title: "SubMenu")
        
        let copyPathItem = NSMenuItem(title: "复制路径", action: #selector(copyPath(_:)), keyEquivalent: "")
        copyPathItem.target = self
        subMenu.addItem(copyPathItem)
        
        let newFileItem = NSMenuItem(title: "新建文件...", action: #selector(newFile(_:)), keyEquivalent: "")
        newFileItem.target = self
        subMenu.addItem(newFileItem)
        
        let openTerminalItem = NSMenuItem(title: "在此处打开终端", action: #selector(openTerminal(_:)), keyEquivalent: "")
        openTerminalItem.target = self
        subMenu.addItem(openTerminalItem)
        
        subMenu.addItem(NSMenuItem.separator())
        
        let vscodeItem = NSMenuItem(title: "进入 VSCode", action: #selector(openVSCode(_:)), keyEquivalent: "")
        vscodeItem.target = self
        subMenu.addItem(vscodeItem)
        
        assistantItem.submenu = subMenu
        menu.addItem(assistantItem)
        
        return menu
    }

    // MARK: - Actions
    
    @objc func copyPath(_ sender: AnyObject?) {
        let items = FIFinderSyncController.default().selectedItemURLs()
        let targetURL: URL?
        if let items = items, !items.isEmpty {
            targetURL = items.first
        } else {
            targetURL = FIFinderSyncController.default().targetedURL()
        }
        
        guard let paths = targetURL else { return }
        
        var pathStrings = [String]()
        if let items = items, !items.isEmpty {
            pathStrings = items.map { $0.path }
        } else if let target = FIFinderSyncController.default().targetedURL() {
            pathStrings = [target.path]
        }
        
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(pathStrings.joined(separator: "\n"), forType: .string)
    }
    
    @objc func newFile(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "新建文件"
            alert.informativeText = "请输入文件名（含扩展名）:"
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            
            let inputTextField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
            alert.accessoryView = inputTextField
            alert.window.initialFirstResponder = inputTextField
            
            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                let fileName = inputTextField.stringValue
                if !fileName.isEmpty {
                    let fileURL = targetURL.appendingPathComponent(fileName)
                    FileManager.default.createFile(atPath: fileURL.path, contents: nil, attributes: nil)
                }
            }
        }
    }
    
    @objc func openTerminal(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        let config = ConfigManager.shared.loadConfig()
        let appName = config.preferredTerminal == "iTerm2" ? "iTerm" : "Terminal"
        
        NSWorkspace.shared.open([targetURL], withAppBundleIdentifier: nil, options: [], additionalEventParamDescriptor: nil, launchIdentifiers: nil)
        
        // Use NSWorkspace to open directory with specific app
        let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: config.preferredTerminal == "iTerm2" ? "com.googlecode.iterm2" : "com.apple.Terminal")
        if let appURL = appURL {
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: configuration, completionHandler: nil)
        }
    }
    
    @objc func openVSCode(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") {
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: configuration, completionHandler: nil)
        }
    }
    
    // Helper to get directory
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
}
SWIFT

# 4. Shared
cat << 'SWIFT' > Shared/ConfigManager.swift
import Foundation

struct AppConfig: Codable {
    var preferredTerminal: String = "Terminal.app"
}

class ConfigManager {
    static let shared = ConfigManager()
    
    private let configURL: URL
    
    private init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let configDir = home.appendingPathComponent(".config").appendingPathComponent("RightClick")
        configURL = configDir.appendingPathComponent("config.json")
    }
    
    func ensureConfigDirectory() {
        let dir = configURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
    
    func loadConfig() -> AppConfig {
        guard let data = try? Data(contentsOf: configURL),
              let config = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        return config
    }
    
    func saveConfig(_ config: AppConfig) {
        ensureConfigDirectory()
        if let data = try? JSONEncoder().encode(config) {
            try? data.write(to: configURL)
        }
    }
}
SWIFT

