#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
mkdir -p .build/checks
xcrun swiftc Sources/MonitorFit/Layout.swift Tests/LayoutChecks.swift -o .build/checks/layout-checks
.build/checks/layout-checks
clang -fobjc-arc -Wall -Wextra -framework AppKit -framework CoreGraphics -ISources/NativeDisplayBridge/include Sources/NativeDisplayBridge/NativeDisplayBridge.m Tests/NativeDisplayChecks.m -o .build/checks/native-display-checks
.build/checks/native-display-checks
swift build
