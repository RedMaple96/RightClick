#!/bin/bash
# 这是一个辅助脚本，用于重置系统 TCC 数据库中关于 AppleEvents 的授权记录
# 以解决由于误点击“拒绝”导致再也不会弹出权限请求的问题。

echo "正在重置 RightClick 的 AppleEvents 授权..."
APP_BUNDLE_ID="com.rightclick.RightClick"
APP_PATH="/Applications/RightClick.app"

if [ -d "${APP_PATH}" ]; then
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R -trusted "${APP_PATH}" || true
fi

tccutil reset AppleEvents "${APP_BUNDLE_ID}" || true
tccutil reset All "${APP_BUNDLE_ID}" || true
echo "重置完成！请重新启动 Finder 以生效。"
