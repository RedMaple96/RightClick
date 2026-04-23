# 右键助手 (RightClick) 

## 1. 项目整体架构

项目是一个基于 macOS 原生框架开发的 Finder 右键菜单增强工具。主要由两部分组成：

- **主应用 (RightClick)**: 基于 SwiftUI 构建的图形化配置界面，负责管理菜单项的启用、排序以及终端等偏好设置。同时充当 URL Scheme 的守护进程，接收来自扩展的指令（如唤起终端、VSCode）以绕过沙盒限制。
- **Finder 扩展 (RightClickExtension)**: 基于 `FinderSync` 框架的扩展插件，嵌入在主应用中。负责在 Finder 中注入右键菜单项，捕捉用户操作并执行文件级操作（如新建文件、复制路径）或将特定请求派发给主应用。
- **共享模块 (Shared)**: 包含核心的数据模型和配置管理器（`ConfigManager`），通过共享的本地文件（`~/.config/RightClick/config.json`）实现主应用和扩展之间的数据同步。

## 2. 主要模块职责

### 主应用 (RightClick)
- **UI 配置界面**: 提供“菜单管理”、“通用设置”和“使用说明”等界面，让用户直观地配置右键菜单的内容和排序。
- **配置持久化**: 将用户的设置序列化为 JSON 格式，并统一写入 `~/.config/RightClick/config.json` 目录。
- **URL Scheme 路由**: 监听 `rightclick://` URL Scheme，响应 `open-terminal` 和 `open-vscode` 等请求，唤起对应的应用程序。这解决了扩展插件由于沙盒限制无法直接拉起其他 App 的问题。

### Finder 扩展 (RightClickExtension)
- **菜单注入**: 动态读取 JSON 配置文件，构建 `NSMenu` 附加到 Finder 的原生右键菜单中。
- **文件操作执行**: 直接处理如“复制路径”、“新建文件”、“移动到...”等与文件系统交互的请求。
- **请求转发**: 将唤起其他应用（如终端、VSCode）的请求，通过构造自定义 URL (`rightclick://`) 传递给主应用代为执行。

## 3. 关键类与函数说明

### 主应用层
- [RightClickApp](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/RightClick/RightClickApp.swift)
  - **职责**: 应用的主入口。
  - **关键机制**: 通过 `@NSApplicationDelegateAdaptor` 注入 `AppDelegate`，并在初始化时通过 `NSAppleEventManager` 注册事件处理，静默接收 URL Scheme 请求。
- **`AppDelegate`** ([RightClickApp.swift](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/RightClick/RightClickApp.swift))
  - **`handleIncomingURL(_:)`**: 解析传入的 `rightclick://` 链接，提取需要操作的目标目录 (`dir` 参数)。
  - **`openTerminal(at:)` / `openVSCode(at:)`**: 利用 `NSWorkspace` 在指定目录下唤起系统终端（或 iTerm2）以及 VSCode。
- [ContentView](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/RightClick/ContentView.swift)
  - **职责**: 使用 `NavigationSplitView` 构建应用主设置页面。
  - **核心视图**: 包含 `MenuManagementView`（支持拖拽排序的菜单配置）和 `GeneralSettingsView`（终端和文件冲突策略设置）。

### 扩展层
- [FinderSync](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/RightClickExtension/FinderSync.swift)
  - **职责**: 继承自 `FIFinderSync`，处理与 Finder 的底层交互。
  - **`menu(for:)`**: 核心重载函数，每次用户在 Finder 中右键时被调用。它读取配置并动态生成对应的 `NSMenuItem`。
  - **`copyPath(_:)`**: 将选中的文件或文件夹的绝对路径复制到系统剪贴板。
  - **`newFile(_:)`**: 临时提升扩展进程的 Activation Policy 层级为 `.regular`，通过弹出 `NSAlert` 获取文件名并创建空文件。
  - **`moveTo(_:)`**: 调起 `NSOpenPanel` 供用户选择目标文件夹，在后台线程执行文件移动，并支持自动重命名、覆盖或跳过等冲突策略。
  - **`openSettingsAndPerform(action:directory:)`**: 构造 URL Scheme 并使用 `NSWorkspace.shared.open()` 唤起主应用执行具体操作。

### 共享层
- [ConfigManager](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/Shared/ConfigManager.swift)
  - **职责**: 提供单例 `shared`，管理 `AppConfig` 的读写。
  - **`loadConfig()` / `saveConfig(_:)`**: 处理 `~/.config/RightClick/config.json` 文件的解析与序列化。
- **`AppConfig`** ([ConfigManager.swift](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/Shared/ConfigManager.swift))
  - **职责**: 包含菜单项列表 (`menuItems`)、冲突策略 (`conflictStrategy`) 和首选终端 (`preferredTerminal`) 等结构体和枚举模型定义。

## 4. 依赖关系

- **框架依赖**:
  - `SwiftUI`: 用于构建主应用的声明式用户界面。
  - `FinderSync`: 苹果官方框架，用于构建 macOS Finder 扩展。
  - `Cocoa` / `AppKit`: 用于主应用的 AppDelegate、窗口管理，以及扩展中弹窗组件 (`NSAlert`, `NSOpenPanel`) 的使用。
- **项目生成与构建**:
  - `XcodeGen`: 项目不直接在 Git 中维护庞大且易冲突的 `.xcodeproj` 文件，而是通过 [project.yml](file:///Users/liangwenze/Downloads/TestTools/GitHub/RightClick/project.yml) 描述项目结构与依赖，使用 XcodeGen 动态生成工程文件。

## 5. 项目运行与打包方式

### 本地编译与运行
1. **生成工程**: 确保本机已安装 `xccodegen`（可通过 `brew install xcodegen` 安装）。在项目根目录执行以下脚本生成 Xcode 工程：
   ```bash
   ./generate_project.sh
   ```
2. **Xcode 编译**: 打开生成的 `RightClick.xcodeproj` (或 `project.xcworkspace`)。
3. **运行主程序**: 选择 `RightClick` target 进行构建和运行。主程序运行后，会自动在配置目录下生成默认配置。

### 打包与安装
项目提供了一系列 Shell 脚本用于自动化构建和打包：
- **`build_app.sh`**: 编译 Release 版本的应用。
- **`package_dmg.sh`**: 将构建好的 `RightClick.app` 打包为 `.dmg` 镜像（例如 `右键助手.dmg`），方便供最终用户分发。
  
**安装步骤**:
1. 双击 `.dmg` 文件，将应用图标拖入 `Applications` 文件夹。
2. 首次运行需绕过苹果的安全隔离机制：在“应用程序”目录中，右键点击应用图标选择“打开”。
3. 在系统的“系统设置 -> 通用 -> 登录项与扩展 -> 访达（Finder）扩展”中，开启 `RightClickExtension`。
4. （可选）如遇菜单未生效，可按住 `Option (⌥)` 键右击 Dock 上的 Finder 图标选择“重新开启”。