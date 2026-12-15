#!/usr/bin/env bash
# 云端 Mac（GitHub Actions macos-15）构建未签名 iOS IPA。
# 用法: bash ci/build-ipa.sh [Release|Debug]
set -euo pipefail

PROJECT="CheryControl.xcodeproj"
SCHEME="CheryControl"
CONFIG="${1:-Release}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DD="$ROOT/build/DerivedData"
OUT="$ROOT/build"
mkdir -p "$OUT"

echo "== 工具链版本 =="
xcodebuild -version

echo "== 工程 scheme 列表 =="
xcodebuild -list -project "$PROJECT"

echo "== 解析本地 Swift 包 =="
xcodebuild -resolvePackageDependencies \
  -project "$PROJECT" \
  -scheme "$SCHEME"

echo "== 构建 $CONFIG（不签名，generic iOS device） =="
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DD" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGN_REQUIRED=NO \
  DEVELOPMENT_TEAM= \
  PROVISIONING_PROFILE_SPECIFIER= \
  build

APP_PATH="$DD/Build/Products/${CONFIG}-iphoneos/$SCHEME.app"
if [ ! -d "$APP_PATH" ]; then
  echo "::error::找不到产物 $APP_PATH"
  exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PATH/Info.plist" 2>/dev/null || echo 0.0.0)"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PATH/Info.plist" 2>/dev/null || echo 0)"

echo "== 组装 IPA =="
STAGE="$(mktemp -d)"
mkdir -p "$STAGE/Payload"
cp -R "$APP_PATH" "$STAGE/Payload/"

IPA="$OUT/CheryControl-unsigned-${VERSION}-${BUILD}.ipa"
( cd "$STAGE" && zip -r -q "$IPA" Payload )

echo "== 包内嵌入组件 =="
find "$APP_PATH" -maxdepth 3 \( -name "*.app" -o -name "*.appex" \) | sort

echo "== 产物 =="
ls -lh "$IPA"
echo "IPA_PATH=$IPA"
