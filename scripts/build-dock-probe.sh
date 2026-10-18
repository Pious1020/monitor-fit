#!/bin/zsh
# Build only. Never changes SIP, NVRAM, installed files, or running processes.
set -euo pipefail
cd "${0:A:h:h}"
output="$PWD/dist/native-dock-probe"
mkdir -p "$output"
clang -arch arm64e -fobjc-arc -Wall -Wextra -Wno-unused-parameter \
    -dynamiclib -framework AppKit -framework CoreGraphics \
    research/native-dock-probe/DockProbe.m -o "$output/MonitorFitDockProbe.dylib"
clang -arch arm64e -fobjc-arc -Wall -Wextra -Wno-unused-parameter \
    -framework Cocoa research/native-dock-probe/Loader.m -o "$output/MonitorFitDockLoader"
identity="${MONITORFIT_CODESIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:|"Developer ID Application:/ { print $2; exit }')}"
if [[ -z "$identity" ]]; then
    print -u2 'A development signing identity is required.'
    exit 1
fi
for artifact in "$output/MonitorFitDockProbe.dylib" "$output/MonitorFitDockLoader"; do
    codesign --force --sign "$identity" "$artifact"
    codesign --verify --strict "$artifact"
done
shasum -a 256 "$output/MonitorFitDockProbe.dylib" "$output/MonitorFitDockLoader" > "$output/SHA256SUMS"
print -r -- "Built only; nothing executed or installed: $output"
