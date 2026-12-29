#!/bin/bash
# 로컬 확인용. 기존 Reel과 다른 번들 ID를 사용하고 공개 릴리스 파일은 건드리지 않는다.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
xcodebuild build -project Reel.xcodeproj -scheme Reel -configuration Release \
    -destination 'platform=macOS' -derivedDataPath DerivedData \
    PRODUCT_BUNDLE_IDENTIFIER=com.waylake.reel.preview CODE_SIGN_IDENTITY="-"

mkdir -p build
stage=$(mktemp -d "$PWD/build/preview.XXXXXX")
app="$stage/Reel 2.app"
ditto DerivedData/Build/Products/Release/Reel.app "$app"
resources="$app/Contents/Resources"
if [[ -x "$HOME/Library/Application Support/Reel/bin/yt-dlp" && -x /Applications/Reel.app/Contents/Resources/ffmpeg ]]; then
    cp "$HOME/Library/Application Support/Reel/bin/yt-dlp" "$resources/yt-dlp"
    cp /Applications/Reel.app/Contents/Resources/ffmpeg "$resources/ffmpeg"
else
    BUILT_PRODUCTS_DIR="$app" ./scripts/bundle-binaries.sh
fi
/usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName Reel 2' "$app/Contents/Info.plist"
codesign --force --deep --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
"$resources/yt-dlp" --ignore-config --version
"$resources/ffmpeg" -version >/dev/null
if [[ -e "build/Reel 2.app" ]]; then
    mv "build/Reel 2.app" "$stage/previous.app"
fi
mv "$app" "build/Reel 2.app"
rmdir "$stage" 2>/dev/null || true
echo "$PWD/build/Reel 2.app"
