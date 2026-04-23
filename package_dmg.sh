#!/bin/bash
set -e

# 设置变量
APP_NAME="RightClick"
APP_PATH="$(pwd)/build/Release/${APP_NAME}.app"
DMG_NAME="右键助手.dmg"
STAGING_DIR="$(pwd)/build/dmg-staging"
DMG_PATH="$(pwd)/build/Release/${DMG_NAME}"
INSTRUCTIONS_PATH="$(pwd)/安装与使用说明.txt"

echo "========================================="
echo "  📦 开始打包 RightClick DMG 安装包"
echo "========================================="

# 1. 检查前提
if [ ! -d "${APP_PATH}" ]; then
  echo "❌ 错误: 未找到编译好的 App，请先运行 ./build_app.sh"
  exit 1
fi

echo "[1/4] 清理旧数据..."
rm -rf "${STAGING_DIR}"
rm -f "${DMG_PATH}"

# 2. 准备临时打包目录
echo "[2/4] 创建临时目录..."
mkdir -p "${STAGING_DIR}"

# 3. 复制必要文件
echo "[3/4] 复制 App 与说明文档..."
cp -R "${APP_PATH}" "${STAGING_DIR}/"

if [ -f "${INSTRUCTIONS_PATH}" ]; then
  cp "${INSTRUCTIONS_PATH}" "${STAGING_DIR}/"
else
  echo "⚠️ 警告: 未找到 ${INSTRUCTIONS_PATH}，将跳过说明文档打包"
fi

echo "      创建 Applications 快捷方式..."
ln -s /Applications "${STAGING_DIR}/Applications"

# 4. 生成 DMG
echo "[4/4] 打包生成 DMG..."
hdiutil create -volname "右键助手" \
  -srcfolder "${STAGING_DIR}" \
  -ov -format UDZO \
  "${DMG_PATH}"

# 5. 清理
echo "      清理临时目录..."
rm -rf "${STAGING_DIR}"

echo "✅ DMG 打包完成！"
echo "   📍 产物路径: ${DMG_PATH}"
echo "========================================="
