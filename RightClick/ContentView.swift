import SwiftUI
import FinderSync

enum SidebarItem: String, CaseIterable, Identifiable {
    case menuManagement = "菜单管理"
    case generalSettings = "通用设置"
    case instructions = "使用说明"
    
    var id: String { self.rawValue }
    
    var iconName: String {
        switch self {
        case .menuManagement: return "list.bullet.rectangle"
        case .generalSettings: return "gearshape"
        case .instructions: return "questionmark.circle"
        }
    }
}

struct ContentView: View {
    @State private var config = AppConfig()
    @State private var selectedItem: SidebarItem? = .menuManagement
    @State private var showSaveAlert = false
    
    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selectedItem) { item in
                NavigationLink(value: item) {
                    Label(item.rawValue, systemImage: item.iconName)
                        .padding(.vertical, 6)
                        .font(.system(size: 14))
                }
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 200, max: 250)
            // 侧边栏头部（App 图标和名称）
            .safeAreaInset(edge: .top) {
                VStack(spacing: 12) {
                    ZPathIcon()
                        .frame(width: 64, height: 64)
                        .padding(.top, 30)
                    
                    Text("右键助手")
                        .font(.system(size: 16, weight: .bold))
                    
                    Text("版本: 1.0.0")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Divider().padding(.top, 10)
                }
            }
        } detail: {
            VStack(spacing: 0) {
                // 顶部标题区域
                HStack {
                    Text(selectedItem?.rawValue ?? "设置")
                        .font(.title2)
                        .fontWeight(.bold)
                    Spacer()
                }
                .padding()
                .background(Color(NSColor.controlBackgroundColor))
                
                Divider()
                
                // 内容区域
                ScrollView {
                    if let selectedItem = selectedItem {
                        switch selectedItem {
                        case .menuManagement:
                            MenuManagementView(config: $config)
                        case .generalSettings:
                            GeneralSettingsView(config: $config)
                        case .instructions:
                            InstructionsView()
                        }
                    } else {
                        Text("请选择左侧菜单")
                            .foregroundColor(.secondary)
                            .padding(.top, 50)
                    }
                }
                .background(Color(NSColor.textBackgroundColor))
                
                Divider()
                
                // 底部操作区域
                HStack {
                    Spacer()
                    Button("保存并应用") {
                        ConfigManager.shared.saveConfig(config)
                        showSaveAlert = true
                        // 触发扩展重载根目录
                        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .alert(isPresented: $showSaveAlert) {
                        Alert(title: Text("保存成功"), message: Text("配置已保存。如果未立即生效，请在任意空白处右键一次刷新。"), dismissButton: .default(Text("确定")))
                    }
                }
                .padding()
                .background(Color(NSColor.controlBackgroundColor))
            }
        }
        .onAppear {
            config = ConfigManager.shared.loadConfig()
        }
        .frame(minWidth: 800, minHeight: 550)
    }
}

// 模拟 App 图标
struct ZPathIcon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white) // 给背景一点容错颜色
                .shadow(radius: 4)
            
            // 尝试读取应用绑定的主图标
            if let appIcon = NSImage(named: NSImage.applicationIconName) {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                // 如果读取失败，展示一个占位图案
                RoundedRectangle(cornerRadius: 16)
                    .fill(LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.8), Color.purple.opacity(0.8)]), startPoint: .topLeading, endPoint: .bottomTrailing))
                Text("R")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
        }
    }
}

// MARK: - 子视图实现

struct MenuManagementView: View {
    @Binding var config: AppConfig
    @State private var draggedItem: MenuItem?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("勾选需要显示在 Finder 右键菜单中的功能项。拖拽行可调整排序。")
                .foregroundColor(.secondary)
                .font(.subheadline)
            
            VStack(spacing: 0) {
                // 表头
                HStack {
                    Text("排序")
                        .frame(width: 40, alignment: .center)
                    Divider()
                    Text("启用")
                        .frame(width: 60, alignment: .center)
                    Divider()
                    Text("功能名称")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 8)
                    Divider()
                    Text("功能标识 (ID)")
                        .frame(width: 120, alignment: .leading)
                        .padding(.leading, 8)
                }
                .font(.system(size: 13, weight: .semibold))
                .padding(.vertical, 8)
                .background(Color(NSColor.windowBackgroundColor))
                
                Divider()
                
                // 列表
                ForEach($config.menuItems) { $item in
                    let isDragging = draggedItem?.id == item.id
                    
                    HStack {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 18, weight: .bold)) // 进一步放大图标
                            .foregroundColor(isDragging ? .blue : .gray)
                            .frame(width: 40, height: 40, alignment: .center) // 放大热区高度
                            .contentShape(Rectangle()) // 保证热区充满 Frame
                            .onDrag {
                                self.draggedItem = item
                                return NSItemProvider(object: item.id as NSString)
                            }
                        
                        Divider()
                        
                        Toggle("", isOn: $item.enabled)
                            .labelsHidden()
                            .frame(width: 60, alignment: .center)
                        
                        Divider()
                        
                        HStack {
                            Image(systemName: iconName(for: item.id))
                                .foregroundColor(.blue)
                                .frame(width: 20)
                            Text(name(for: item.id))
                                .font(.system(size: 14))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 8)
                        
                        Divider()
                        
                        Text(item.id)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 120, alignment: .leading)
                            .padding(.leading, 8)
                    }
                    .padding(.vertical, 10)
                    .background(isDragging ? Color.blue.opacity(0.1) : Color(NSColor.controlBackgroundColor))
                    .cornerRadius(4)
                    .scaleEffect(isDragging ? 1.02 : 1.0)
                    .shadow(color: isDragging ? Color.black.opacity(0.1) : Color.clear, radius: 4, x: 0, y: 2)
                    .animation(.easeInOut(duration: 0.2), value: isDragging)
                    .onDrop(of: [.text], delegate: DropViewDelegate(item: item, items: $config.menuItems, draggedItem: $draggedItem))
                    
                    Divider()
                }
            }
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
            )
        }
        .padding(24)
        .onAppear {
            // 初始化时根据 order 排序以保证显示一致性
            config.menuItems.sort { $0.order < $1.order }
        }
    }
    
    func name(for id: String) -> String {
        switch id {
        case "FR-CP": return "复制路径"
        case "FR-CN": return "复制名称"
        case "FR-NF": return "新建文件..."
        case "FR-MV": return "移动到..."
        case "FR-OT": return "在此处打开终端"
        case "FR-AP": return "进入 VSCode"
        default: return id
        }
    }
    
    func iconName(for id: String) -> String {
        switch id {
        case "FR-CP": return "doc.on.doc"
        case "FR-CN": return "character.cursor.ibeam"
        case "FR-NF": return "doc.badge.plus"
        case "FR-MV": return "folder.badge.gearshape"
        case "FR-OT": return "terminal"
        case "FR-AP": return "chevron.left.forward.slash"
        default: return "circle"
        }
    }
}

// 拖拽代理，处理列表重排和 order 更新
struct DropViewDelegate: DropDelegate {
    let item: MenuItem
    @Binding var items: [MenuItem]
    @Binding var draggedItem: MenuItem?

    func dropEntered(info: DropInfo) {
        guard let draggedItem = draggedItem else { return }
        if draggedItem.id != item.id {
            let from = items.firstIndex(where: { $0.id == draggedItem.id })!
            let to = items.firstIndex(where: { $0.id == item.id })!
            withAnimation(.default) {
                items.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                // 解决 SwiftUI Binding 在循环修改中失效的问题
                for i in 0..<items.count {
                    items[i].order = i * 10
                }
            }
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        draggedItem = nil
        return true
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }
}

struct GeneralSettingsView: View {
    @Binding var config: AppConfig
    
    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            GroupBox(label: Label("终端设置", systemImage: "terminal").font(.headline)) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("选择「在此处打开终端」时唤起的应用程序：")
                        .foregroundColor(.secondary)
                        .font(.subheadline)
                    
                    Picker("", selection: $config.preferredTerminal) {
                        Text("系统自带 Terminal.app").tag("Terminal.app")
                        Text("iTerm2 (需已安装)").tag("iTerm2")
                    }
                    .pickerStyle(RadioGroupPickerStyle())
                    .labelsHidden()
                }
                .padding(.top, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            GroupBox(label: Label("文件冲突策略", systemImage: "doc.badge.gearshape").font(.headline)) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("当移动或新建文件遇到同名文件时的默认处理方式：")
                        .foregroundColor(.secondary)
                        .font(.subheadline)
                    
                    Picker("", selection: $config.conflictStrategy) {
                        Text("自动重命名 (例如加序号：文件 1.txt)").tag(ConflictStrategy.autoRename)
                        Text("直接覆盖原文件 (危险)").tag(ConflictStrategy.overwrite)
                        Text("跳过该文件").tag(ConflictStrategy.skip)
                    }
                    .pickerStyle(RadioGroupPickerStyle())
                    .labelsHidden()
                }
                .padding(.top, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            Spacer()
        }
        .padding(24)
    }
}

struct InstructionsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 15) {
                Image(systemName: "lightbulb.fill")
                    .resizable()
                    .frame(width: 30, height: 40)
                    .foregroundColor(.yellow)
                Text("如何启用并使用右键助手？")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            .padding(.bottom, 10)
            
            VStack(alignment: .leading, spacing: 15) {
                InstructionStepView(step: "1", text: "打开 macOS 的「系统设置」。")
                InstructionStepView(step: "2", text: "进入「通用」 -> 找到「登录项与扩展」 -> 滚动到底部点击「访达（Finder）扩展」。")
                InstructionStepView(step: "3", text: "在列表中开启「RightClickExtension」。")
                InstructionStepView(step: "4", text: "在任意访达窗口或桌面的文件、空白处点击右键，即可看到「右键助手」菜单。")
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            
            VStack(alignment: .leading, spacing: 10) {
                Text("常见问题排查：")
                    .font(.headline)
                    .padding(.top, 10)
                
                Text("• 如果右键菜单没有出现：请在系统设置中关闭扩展开关，然后再重新开启。")
                Text("• 如果依然无效：按住键盘上的 Option (⌥) 键，右键点击屏幕底部 Dock 栏的「访达」图标，选择「重新开启」。")
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .padding(.horizontal)
            
            Spacer()
        }
        .padding(24)
    }
}

struct InstructionStepView: View {
    let step: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(step)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.blue))
            
            Text(text)
                .font(.system(size: 15))
                .padding(.top, 2)
        }
    }
}
