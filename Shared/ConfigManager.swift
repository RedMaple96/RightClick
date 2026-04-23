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
        MenuItem(id: "FR-CN", enabled: true, groupId: "grp-file", order: 15),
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
        // 使用 NSUserName() 拼接绝对路径，避免沙盒环境下 FileManager.default.homeDirectoryForCurrentUser 指向沙盒内部的 Container
        let userName = NSUserName()
        let configDir = URL(fileURLWithPath: "/Users/\(userName)/.config/RightClick")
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
        guard var config = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        
        // 补充可能缺失的新菜单项（向前兼容）
        let defaultConfig = AppConfig()
        var existingIds = Set(config.menuItems.map { $0.id })
        for item in defaultConfig.menuItems {
            if !existingIds.contains(item.id) {
                config.menuItems.append(item)
                existingIds.insert(item.id)
            }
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
