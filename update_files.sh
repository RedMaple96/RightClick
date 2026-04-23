#!/bin/bash
set -e

# Update Shared/ConfigManager.swift
cat << 'SWIFT' > Shared/ConfigManager.swift
import Foundation

enum ConflictStrategy: String, Codable {
    case overwrite
    case skip
    case autoRename
}

struct PresetDirectory: Codable, Identifiable {
    var id: String
    var name: String
    var path: String
    var order: Int
}

struct MenuItem: Codable, Identifiable {
    var id: String
    var enabled: Bool
    var groupId: String?
    var order: Int
}

struct MenuGroup: Codable, Identifiable {
    var id: String
    var name: String
    var order: Int
    var enabled: Bool
}

struct AppConfig: Codable {
    var preferredTerminal: String = "Terminal.app"
    var conflictStrategy: ConflictStrategy = .autoRename
    var presetDirs: [PresetDirectory] = []
    
    var menuItems: [MenuItem] = [
        MenuItem(id: "FR-CP", enabled: true, groupId: "grp-file", order: 10),
        MenuItem(id: "FR-NF", enabled: true, groupId: "grp-file", order: 20),
        MenuItem(id: "FR-MV", enabled: true, groupId: "grp-file", order: 30),
        MenuItem(id: "FR-OT", enabled: true, groupId: "grp-dev", order: 40),
        MenuItem(id: "FR-AP", enabled: true, groupId: "grp-dev", order: 50)
    ]
    
    var menuGroups: [MenuGroup] = [
        MenuGroup(id: "grp-file", name: "文件操作", order: 10, enabled: true),
        MenuGroup(id: "grp-dev", name: "开发入口", order: 20, enabled: true)
    ]
}

/// 配置管理器，负责加载和保存配置
class ConfigManager {
    static let shared = ConfigManager()
    private let configURL: URL
    
    private init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let configDir = home.appendingPathComponent(".config").appendingPathComponent("RightClick")
        configURL = configDir.appendingPathComponent("config.json")
    }
    
    /// 确保配置目录存在
    func ensureConfigDirectory() {
        let dir = configURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
    
    /// 加载配置，若不存在则返回默认配置
    func loadConfig() -> AppConfig {
        guard let data = try? Data(contentsOf: configURL) else {
            return AppConfig()
        }
        guard let config = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        return config
    }
    
    /// 保存配置到磁盘
    func saveConfig(_ config: AppConfig) {
        ensureConfigDirectory()
        guard let data = try? JSONEncoder().encode(config) else { return }
        try? data.write(to: configURL)
    }
}
SWIFT

# Update RightClickExtension/FinderSync.swift
cat << 'SWIFT' > RightClickExtension/FinderSync.swift
import Cocoa
import FinderSync

/// Finder右键菜单扩展主类
class FinderSync: FIFinderSync {

    private var config: AppConfig!
    
    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    /// 构建右键菜单
    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        // 每次展示菜单时重新加载配置，确保实时生效
        config = ConfigManager.shared.loadConfig()
        
        let menu = NSMenu(title: "RightClick")
        let assistantItem = NSMenuItem(title: "右键助手", action: nil, keyEquivalent: "")
        let subMenu = NSMenu(title: "SubMenu")
        
        // 构建分组字典
        var groupMenus = [String: NSMenu]()
        let sortedGroups = config.menuGroups.filter { $0.enabled }.sorted { $0.order < $1.order }
        
        for group in sortedGroups {
            let groupItem = NSMenuItem(title: group.name, action: nil, keyEquivalent: "")
            let groupSubMenu = NSMenu(title: group.name)
            groupItem.submenu = groupSubMenu
            subMenu.addItem(groupItem)
            groupMenus[group.id] = groupSubMenu
        }
        
        let sortedItems = config.menuItems.filter { $0.enabled }.sorted { $0.order < $1.order }
        
        for item in sortedItems {
            let menuItem = createMenuItem(for: item.id)
            guard let validMenuItem = menuItem else { continue }
            
            if let groupId = item.groupId, let groupMenu = groupMenus[groupId] {
                groupMenu.addItem(validMenuItem)
            } else {
                subMenu.addItem(validMenuItem)
            }
        }
        
        assistantItem.submenu = subMenu
        menu.addItem(assistantItem)
        return menu
    }
    
    /// 根据功能ID创建对应的菜单项
    private func createMenuItem(for id: String) -> NSMenuItem? {
        switch id {
        case "FR-CP":
            let item = NSMenuItem(title: "复制路径", action: #selector(copyPath(_:)), keyEquivalent: "")
            item.target = self
            return item
        case "FR-NF":
            let item = NSMenuItem(title: "新建文件...", action: #selector(newFile(_:)), keyEquivalent: "")
            item.target = self
            return item
        case "FR-OT":
            let item = NSMenuItem(title: "在此处打开终端", action: #selector(openTerminal(_:)), keyEquivalent: "")
            item.target = self
            return item
        case "FR-MV":
            let item = NSMenuItem(title: "移动到...", action: #selector(moveTo(_:)), keyEquivalent: "")
            item.target = self
            return item
        case "FR-AP":
            let item = NSMenuItem(title: "进入 VSCode", action: #selector(openVSCode(_:)), keyEquivalent: "")
            item.target = self
            return item
        default:
            return nil
        }
    }

    // MARK: - Actions
    
    /// 复制选中项目的路径
    @objc func copyPath(_ sender: AnyObject?) {
        guard let paths = getTargetURLs(), !paths.isEmpty else { return }
        
        let pathStrings = paths.map { $0.path }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(pathStrings.joined(separator: "\n"), forType: .string)
    }
    
    /// 在当前目录新建文件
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
            guard response == .alertFirstButtonReturn else { return }
            
            let fileName = inputTextField.stringValue
            guard !fileName.isEmpty else { return }
            
            let fileURL = targetURL.appendingPathComponent(fileName)
            
            // 简单处理同名冲突（自动加序号）
            var finalURL = fileURL
            var counter = 1
            while FileManager.default.fileExists(atPath: finalURL.path) {
                let nameWithoutExt = fileURL.deletingPathExtension().lastPathComponent
                let ext = fileURL.pathExtension
                let newName = ext.isEmpty ? "\(nameWithoutExt) \(counter)" : "\(nameWithoutExt) \(counter).\(ext)"
                finalURL = targetURL.appendingPathComponent(newName)
                counter += 1
            }
            
            FileManager.default.createFile(atPath: finalURL.path, contents: nil, attributes: nil)
        }
    }
    
    /// 在当前目录打开终端
    @objc func openTerminal(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        
        let bundleId = config.preferredTerminal == "iTerm2" ? "com.googlecode.iterm2" : "com.apple.Terminal"
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
            // 如果找不到指定终端，给出提示
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "无法打开终端"
                alert.informativeText = "未找到指定的终端应用 (\(self.config.preferredTerminal))"
                alert.runModal()
            }
            return
        }
        
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: configuration, completionHandler: nil)
    }
    
    /// 移动文件到预设目录
    @objc func moveTo(_ sender: AnyObject?) {
        guard let items = FIFinderSyncController.default().selectedItemURLs(), !items.isEmpty else { return }
        guard !config.presetDirs.isEmpty else {
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "未配置预设目录"
                alert.informativeText = "请先在主App中配置移动目标目录。"
                alert.runModal()
            }
            return
        }
        
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "移动文件到..."
            alert.informativeText = "请选择目标目录:"
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            
            let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 200, height: 24), pullsDown: false)
            for dir in self.config.presetDirs {
                popup.addItem(withTitle: dir.name)
            }
            alert.accessoryView = popup
            
            let response = alert.runModal()
            guard response == .alertFirstButtonReturn else { return }
            
            let selectedIndex = popup.indexOfSelectedItem
            guard selectedIndex >= 0 && selectedIndex < self.config.presetDirs.count else { return }
            
            let targetDir = self.config.presetDirs[selectedIndex]
            self.executeMove(items: items, to: URL(fileURLWithPath: targetDir.path))
        }
    }
    
    /// 异步执行文件移动操作
    private func executeMove(items: [URL], to destDir: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            var successCount = 0
            var failCount = 0
            
            for itemURL in items {
                let fileName = itemURL.lastPathComponent
                var destURL = destDir.appendingPathComponent(fileName)
                
                // 处理冲突
                if fm.fileExists(atPath: destURL.path) {
                    switch self.config.conflictStrategy {
                    case .skip:
                        continue
                    case .overwrite:
                        try? fm.removeItem(at: destURL)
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
                } catch {
                    failCount += 1
                }
            }
            
            DispatchQueue.main.async {
                // 仅显示完成提示
                let alert = NSAlert()
                alert.messageText = "移动完成"
                alert.informativeText = "成功: \(successCount), 失败: \(failCount)"
                alert.runModal()
            }
        }
    }
    
    /// 使用 VSCode 打开当前目录
    @objc func openVSCode(_ sender: AnyObject?) {
        guard let targetURL = getTargetDirectory() else { return }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") else { return }
        
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: configuration, completionHandler: nil)
    }
    
    // MARK: - Helpers
    
    /// 获取当前操作的目标目录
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
    
    /// 获取所有选中的URL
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
SWIFT

# Update RightClick/ContentView.swift
cat << 'SWIFT' > RightClick/ContentView.swift
import SwiftUI
import FinderSync

struct ContentView: View {
    @State private var config = AppConfig()
    @State private var newPresetPath = ""
    @State private var newPresetName = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("右键助手 设置")
                .font(.largeTitle)
            
            HStack(alignment: .top, spacing: 20) {
                // 左侧：基础设置
                VStack(alignment: .leading, spacing: 15) {
                    GroupBox("基本设置") {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("默认终端", selection: $config.preferredTerminal) {
                                Text("Terminal.app").tag("Terminal.app")
                                Text("iTerm2").tag("iTerm2")
                            }
                            .pickerStyle(RadioGroupPickerStyle())
                            
                            Picker("同名冲突策略", selection: $config.conflictStrategy) {
                                Text("自动重命名").tag(ConflictStrategy.autoRename)
                                Text("覆盖").tag(ConflictStrategy.overwrite)
                                Text("跳过").tag(ConflictStrategy.skip)
                            }
                        }
                        .padding()
                    }
                    
                    GroupBox("移动到... 预设目录") {
                        VStack(alignment: .leading, spacing: 10) {
                            List {
                                ForEach(config.presetDirs) { dir in
                                    HStack {
                                        Text(dir.name).bold()
                                        Text(dir.path).foregroundColor(.gray)
                                        Spacer()
                                        Button("删除") {
                                            config.presetDirs.removeAll { $0.id == dir.id }
                                        }
                                    }
                                }
                            }
                            .frame(height: 100)
                            
                            HStack {
                                TextField("名称 (如: 归档)", text: $newPresetName)
                                TextField("路径 (如: /Users/Shared)", text: $newPresetPath)
                                Button("添加") {
                                    guard !newPresetName.isEmpty, !newPresetPath.isEmpty else { return }
                                    let newDir = PresetDirectory(id: UUID().uuidString, name: newPresetName, path: newPresetPath, order: config.presetDirs.count)
                                    config.presetDirs.append(newDir)
                                    newPresetName = ""
                                    newPresetPath = ""
                                }
                            }
                        }
                        .padding()
                    }
                }
                
                // 右侧：菜单管理与说明
                VStack(alignment: .leading, spacing: 15) {
                    GroupBox("菜单管理 (简化版)") {
                        List {
                            ForEach($config.menuItems) { $item in
                                Toggle(item.id, isOn: $item.enabled)
                            }
                        }
                        .frame(height: 150)
                        .padding()
                    }
                    
                    GroupBox("使用说明") {
                        Text("1. 请在 系统设置 -> 隐私与安全性 -> 扩展 -> 访达扩展 中启用本应用。")
                        Text("2. 在访达中右键点击文件或空白处即可看到菜单。")
                        Text("3. 修改设置后请点击「保存并应用」生效。")
                    }
                    .padding(.top, 10)
                }
            }
            
            Spacer()
            
            HStack {
                Spacer()
                Button("保存并应用") {
                    ConfigManager.shared.saveConfig(config)
                    // 触发扩展重载根目录
                    FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
                }
                .buttonStyle(BorderedProminentButtonStyle())
            }
        }
        .padding()
        .frame(width: 700, height: 500)
        .onAppear {
            config = ConfigManager.shared.loadConfig()
        }
    }
}
SWIFT

