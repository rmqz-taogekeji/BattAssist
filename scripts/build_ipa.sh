#!/usr/bin/env bash
# 在 macOS + Xcode 环境下生成未签名 IPA。
# 用法：bash scripts/build_ipa.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 xcodegen，请先执行：brew install xcodegen"
  exit 1
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "未找到 xcodebuild，请在安装了 Xcode 的 macOS 上运行。"
  exit 1
fi

xcodegen generate

xcodebuild -project BattAssist.xcodeproj -scheme BattAssist \
  -configuration Release -sdk iphoneos ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -derivedDataPath build

APP=$(find build -name 'BattAssist.app' -path '*Release-iphoneos*' | head -1)
if [ -z "$APP" ]; then
  echo "未找到构建产物 BattAssist.app"
  exit 1
fi

VERSION=$(grep -m1 'MARKETING_VERSION:' project.yml | awk '{print $2}' | tr -d '"')
VERSION="${VERSION:-1.0.0}"
IPA="BattAssist_${VERSION}_unsigned.ipa"

rm -rf payload
mkdir -p payload/Payload
cp -R "$APP" payload/Payload/
(cd payload && zip -qry "../$IPA" Payload)
rm -rf payload

echo "已生成：$(pwd)/$IPA"
echo "接下来用 Sideloadly / AltStore 等工具自签后安装到设备。"
