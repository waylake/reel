#!/bin/bash
# yt-dlp + ffmpeg 바이너리를 Reel.app/Contents/Resources/에 번들
#
# 사용법:
#   ./scripts/bundle-binaries.sh                  (DerivedData 자동 탐색)
#   BUILT_PRODUCTS_DIR=... ./scripts/bundle-binaries.sh
#
# 이 스크립트는 배포 빌드 후 실행합니다.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

APP_DIR="${BUILT_PRODUCTS_DIR:-}"
if [[ -z "$APP_DIR" ]]; then
    # DerivedData에서 탐색 (프로젝트 상대 경로 우선)
    if [[ -d "$PROJECT_DIR/DerivedData" ]]; then
        APP_DIR=$(find "$PROJECT_DIR/DerivedData" -name "Reel.app" \( -path "*/Products/Release/*" -o -path "*/Products/Debug/*" \) 2>/dev/null | head -1)
    fi
    # 없으면 전역 DerivedData 탐색
    if [[ -z "$APP_DIR" ]]; then
        APP_DIR=$(find ~/Library/Developer/Xcode/DerivedData -name "Reel.app" \( -path "*/Products/Release/*" -o -path "*/Products/Debug/*" \) 2>/dev/null | head -1)
    fi
    if [[ -z "$APP_DIR" ]]; then
        echo "❌ Reel.app을 찾을 수 없습니다. 먼저 빌드하세요."
        exit 1
    fi
fi

RESOURCES_DIR="$APP_DIR/Contents/Resources"
mkdir -p "$RESOURCES_DIR"

echo "📦 바이너리 번들 → $RESOURCES_DIR"

# 배포본에는 두 아키텍처를 모두 포함하고, 고정한 릴리스의 SHA-256을 대조한다.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
fetch_verified() {
    local url=$1 name=$2 digest=$3
    curl --retry 3 -fsSL "$url" -o "$stage/$name"
    (cd "$stage" && printf '%s  %s\n' "$digest" "$name" | shasum -a 256 -c -)
}

fetch_verified https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp_macos yt-dlp \
    1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619
base=https://github.com/eugeneware/ffmpeg-static/releases/download/b6.1.1
fetch_verified "$base/ffmpeg-darwin-arm64" ffmpeg-arm64 \
    a90e3db6a3fd35f6074b013f948b1aa45b31c6375489d39e572bea3f18336584
fetch_verified "$base/ffmpeg-darwin-x64" ffmpeg-x64 \
    ebdddc936f61e14049a2d4b549a412b8a40deeff6540e58a9f2a2da9e6b18894
lipo -create "$stage/ffmpeg-arm64" "$stage/ffmpeg-x64" -output "$stage/ffmpeg"
for tool in yt-dlp ffmpeg; do
    archs=" $(lipo -archs "$stage/$tool") "
    for arch in arm64 x86_64; do
        [[ "$archs" == *" $arch "* ]] || { echo "$tool: $arch 누락" >&2; exit 1; }
    done
    install -m 755 "$stage/$tool" "$RESOURCES_DIR/$tool"
done
"$RESOURCES_DIR/yt-dlp" --ignore-config --version
"$RESOURCES_DIR/ffmpeg" -version
