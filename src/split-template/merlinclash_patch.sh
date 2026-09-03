#!/bin/sh
# MerlinClash patch for RT-BE86U (ASUSWRT-Merlin)
# 路径：/jffs/.merlinclash/* 需 SSH 执行
# 功能：注入 🤖 Anthropic 代理组与规则，fake-ip 保持 198.18.0.1/16

set -e

CLASH_DIR="/jffs/.merlinclash"
CONFIG="$CLASH_DIR/yaml/use/config.yaml"
TEMPLATE="/jffs/vpn-anthropic-coexist/clash-anthropic.yaml"

if [ ! -f "$CONFIG" ]; then
  echo "未找到 $CONFIG，请确认 MerlinClash 已启用"
  exit 1
fi

# 备份
cp "$CONFIG" "$CONFIG.bak.$(date +%Y%m%d%H%M%S)"
echo "已备份 $CONFIG"

# 追加代理组（如不存在）
if ! grep -q "🤖 Anthropic" "$CONFIG"; then
  cat >> "$CONFIG" <<'EOF'

# --- vpn-anthropic-coexist BEGIN ---
proxy-groups:
  - name: "🤖 Anthropic"
    type: select
    proxies: [移动-纽约住宅01, 电信-纽约住宅02r, 移动-AI专用01, DIRECT]
rules:
  - DOMAIN-SUFFIX,anthropic.com,🤖 Anthropic
  - DOMAIN-SUFFIX,claude.ai,🤖 Anthropic
  - DOMAIN-SUFFIX,ipwho.is,DIRECT
  - DOMAIN-SUFFIX,ipinfo.io,DIRECT
# --- vpn-anthropic-coexist END ---
EOF
  echo "已注入规则"
else
  echo "规则已存在，跳过"
fi

# 重启 MerlinClash
# /jffs/scripts/merlinclash restart  或通过 WebUI 应用
echo "请在 WebUI MerlinClash → 应用设置 重启，或执行： cru a merlinclash_restart"
