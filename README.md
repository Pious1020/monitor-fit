# Monitor Fit

macOS utility that shrinks an external monitor's whole picture with native display underscan, with a timed preview that restores the original size unless kept.

Shrink the **entire external-monitor picture** using native macOS underscan. App windows, the menu bar, Dock and full-screen content share the same system display path. The app does not capture video, create a virtual display, move other apps’ windows or remap the mouse.

## How it works

- `Sources/MonitorFit/` - SwiftUI app (`MonitorFitApp.swift`, `AppModel.swift`, `NativeEditorView.swift`, `Layout.swift`, `DesktopSession.swift`): display picker, corner-drag and slider control, preview countdown and restore-on-quit.
- `Sources/NativeDisplayBridge/` - Objective-C bridge (`MFNativeDisplayControl`) that loads the private `MonitorPanel.framework` at runtime, reads the display's advertised underscan range, and writes or restores the scale.
- `Sources/VirtualDisplayBridge/` and the excluded Swift views - earlier streaming/virtual-display prototype, kept as reference and not built.
- `research/` - probes and notes for the approaches that were tried and rejected (Space transforms, display Zoom, compositor tests, and a Dock-process compositor probe that was prepared but not executed).
- `scripts/` - app bundle build and signing, checks, and research build scripts.

Stack: Swift 6 toolchain (Swift 5 language mode), SwiftUI/AppKit, Objective-C, CoreGraphics, Swift Package Manager. macOS 14+.

## Run

Requires macOS 14+, Apple’s Command Line Tools, and a development signing identity in Keychain.

```sh
zsh scripts/build-app.sh
open "dist/Monitor Fit.app"
```

1. Choose the external monitor. Drag any white corner of the picture control, or use the slider. The attached D3218HN supports 75–100%.
2. Edits preview on the actual monitor immediately, and reset a 20-second restoration countdown. **Preview size** also previews the current selection.
3. Select **Keep this size** to keep it while Monitor Fit runs.
4. Select **Restore original size**, or quit the app, to restore the setting from before the preview. Quitting is cancelled if restoration fails, so it can be retried.

No Screen Recording, Accessibility or administrator access is required. Existing grants from the earlier streaming prototype can be removed manually if desired. The app never changes privacy permissions.

The build script uses the available Apple Development or Developer ID identity, or `MONITORFIT_CODESIGN_IDENTITY`. It signs a staged bundle and refuses to overwrite a running app.

## Status, verification and limitations

Personal prototype, tested on one Mac with one external monitor (Dell D3218HN).

A native 90% preview was tested on the D3218HN. The system accepted it, the user confirmed that the whole picture shrank with normal mouse behavior, and the timed preview restored the original 100% setting. The production app’s Preview and Keep controls were then exercised; quitting restored 100%, confirmed by a fresh native API read. The release binary has no ScreenCaptureKit, virtual-display or event-tap symbols.

Native underscan sizes the complete picture proportionally and keeps it centered. Arbitrary upward placement, independent width/height and widgets in the resulting borders are **not implemented**. Borders created by native underscan are outside the composed desktop; normal app windows cannot simply be put there. The original laptop-overlap layout remains saved in preferences for future investigation.

Further native experiments on this machine confirmed that a desktop Space transform is ignored for a caller that does not manage that Space, and native display Zoom clamps factors below 1.0 to 1.0. Dell documents the D3218HN's hardware H/V position controls as VGA-only. These results are recorded with the probes and timed test app in `research/`; none of those failed paths are included in production.

The bridge uses runtime-checked private MonitorPanel APIs. Other displays or macOS releases may not support them. It targets external displays only and validates the advertised scale range before writing.

The earlier calibration editor and pointer/widget views remain as reference source but are excluded from the production build. The old virtual-display bridge is not linked. See [native display findings](research/native-display-findings.md) for the read-only probes and API references.

## Checks

```sh
zsh scripts/check.sh
```

Checks cover invalid displays, exclusion of the built-in screen, rejection of invalid scale values without writing settings, and compilation. The earlier geometry/widget checks remain available for the original layout research.

For the standalone timed native experiment:

```sh
zsh scripts/build-native-test.sh
open "dist/Native Display Test.app"
```
