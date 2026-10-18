#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
app="$PWD/dist/Monitor Fit.app"
if pgrep -f "$app/Contents/MacOS/MonitorFit" >/dev/null; then
    print -u2 'Quit Monitor Fit before replacing its executable.'
    exit 1
fi
identity="${MONITORFIT_CODESIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:|"Developer ID Application:/ { print $2; exit }')}"
if [[ -z "$identity" ]]; then
    print -u2 'No development signing identity found. Set MONITORFIT_CODESIGN_IDENTITY to a valid identity.'
    exit 1
fi
swift build -c release
mkdir -p "$PWD/dist"
stage=$(mktemp -d "$PWD/dist/.monitorfit-build.XXXXXX")
trap 'rm -rf "$stage"' EXIT
bundle="$stage/Monitor Fit.app"
mkdir -p "$bundle/Contents/MacOS"
cp .build/release/MonitorFit "$bundle/Contents/MacOS/MonitorFit"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
codesign --force --sign "$identity" "$bundle"
codesign --verify --strict "$bundle"
if pgrep -f "$app/Contents/MacOS/MonitorFit" >/dev/null; then
    print -u2 'Monitor Fit started during the build. Quit it, then rebuild.'
    exit 1
fi
if [[ -e "$app" ]]; then mv "$app" "$stage/previous.app"; fi
mv "$bundle" "$app"
printf '%s\n' "$app"
