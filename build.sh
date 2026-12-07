#!/bin/zsh
# 사용법: ./build.sh          빌드만 (build/MacktopMemo.app)
#         ./build.sh install  빌드 후 /Applications에 설치하고 실행
set -euo pipefail
cd "$(dirname "$0")"

APP="build/MacktopMemo.app"
IDENTITY="Desktop Memo Self-Signed"

if [[ ! -f Resources/AppIcon.icns ]]; then
    mkdir -p build/AppIcon.iconset
    swift scripts/make_icon.swift build/icon_1024.png
    for s in 16 32 128 256 512; do
        sips -z $s $s build/icon_1024.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
        sips -z $((s*2)) $((s*2)) build/icon_1024.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
    done
    iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
    rm -rf build/AppIcon.iconset build/icon_1024.png
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -target arm64-apple-macos15.0 Sources/*.swift -o "$APP/Contents/MacOS/MacktopMemo"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign "$IDENTITY" "$APP"
echo "빌드 완료: $APP"

if [[ "${1:-}" == "install" ]]; then
    osascript -e 'tell application id "com.nunnoo.MacktopMemo" to quit' 2>/dev/null || true
    sleep 1
    rm -rf "/Applications/MacktopMemo.app"
    ditto "$APP" "/Applications/MacktopMemo.app"
    # 빌드 폴더 사본이 실행·로그인 항목 대상으로 잡히지 않게 등록을 지운다
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$PWD/$APP" 2>/dev/null || true
    open "/Applications/MacktopMemo.app"
    echo "설치 완료: /Applications/MacktopMemo.app"
fi
