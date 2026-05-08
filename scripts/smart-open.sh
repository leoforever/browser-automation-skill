#!/bin/bash
# smart-open.sh - 智能浏览器打开脚本（进程检测版）
# 用法：./smart-open.sh <url>
#
# 逻辑（全程不依赖 CDP 命令检测状态，避免卡死）：
#   1. 用 ps 检测 Chromium 是否运行
#   2. 未运行 → 启动浏览器 → 打开 URL
#   3. 已运行 → 直接用 navigate 打开 URL（不会重复启动）

URL="$1"
BROWSER_CMD="openclaw browser"
LOCK_FILE="/tmp/openclaw_browser_started.lock"

if [ -z "$URL" ]; then
  echo "用法: smart-open.sh <url>"
  exit 1
fi

# 检测 Chromium 是否在运行
is_browser_running() {
  pgrep -f "chromium.*chrome" > /dev/null 2>&1
}

# 启动浏览器
start_browser() {
  echo "🚀 启动浏览器..."
  $BROWSER_CMD start 2>&1
  sleep 3
  touch "$LOCK_FILE"
}

# 打开/跳转到 URL
open_url() {
  echo "🌐 打开: $URL"
  $BROWSER_CMD open "$URL" 2>&1
}

TARGET_DOMAIN=$(echo "$URL" | sed -E 's#https?://([^/]+).*#\1#' | tr '[:upper:]' '[:lower:]')
echo "📌 目标: $URL (域名: $TARGET_DOMAIN)"

if is_browser_running; then
  echo "✅ 浏览器已在运行，跳过启动"
  # 浏览器运行时直接 navigate，--timeout 60 防止卡死
  timeout 60 $BROWSER_CMD open "$URL" 2>&1
  echo "✅ 已打开: $URL"
else
  echo "❌ 浏览器未运行"
  start_browser
  timeout 60 $BROWSER_CMD open "$URL" 2>&1
  echo "✅ 已启动并打开: $URL"
fi
