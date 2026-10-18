#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
app="$PWD/dist/Native Display Test.app"
if pgrep -f "$app/Contents/MacOS/NativeDisplayTest" >/dev/null; then
    print -u2 'Quit Native Display Test before rebuilding it.'
    exit 1
fi
mkdir -p "$app/Contents/MacOS"
clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -framework AppKit -framework CoreGraphics research/NativeDisplayTest.m -o "$app/Contents/MacOS/NativeDisplayTest"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Native Display Test</string>
<key>CFBundleIdentifier</key><string>dev.piousvir.monitorfit.native-test</string>
<key>CFBundleExecutable</key><string>NativeDisplayTest</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
identity="${MONITORFIT_CODESIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:|"Developer ID Application:/ { print $2; exit }')}"
if [[ -z "$identity" ]]; then
    print -u2 'No development signing identity found. Set MONITORFIT_CODESIGN_IDENTITY to a valid identity.'
    exit 1
fi
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
print -r -- "$app"
