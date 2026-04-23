#!/bin/bash
set -e

echo "========================================="
echo "  🚀 开始构建 RightClick 应用程序"
echo "========================================="

# 1. 生成 Xcode 工程 (依赖 xcodegen)
echo "[1/3] 生成 Xcode 工程..."
xcodegen generate

# 2. 编译 Release 版本
echo "[2/3] 编译 Release 版本..."
xcodebuild -project RightClick.xcodeproj -scheme RightClick -configuration Release SYMROOT="$(PWD)/build"

# 3. 刷新系统图标缓存 (可选)
echo "[3/3] 刷新系统缓存..."
touch "$(pwd)/build/Release/RightClick.app"
killall Finder || true

echo "✅ 应用程序构建完成！"
echo "   📍 路径: $(pwd)/build/Release/RightClick.app"
echo "========================================="
