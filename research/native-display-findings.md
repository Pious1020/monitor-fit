# Native whole-display sizing investigation

Checked on the attached Mac and D3218HN on 2026-10-18. Initial probes were read-only. A subsequent native 90% preview was applied and automatically restored, with user authorization.

## Confirmed locally

- CoreDisplay's display information reports `DisplaySupportsUnderscan = 1` for the D3218HN, and `0` for the built-in display.
- MonitorPanel's `MPDisplay` independently reports `supportsUnderscan = 1` for the external display.
- The original underscan value was `10000`, with a minimum of `7500` and maximum of `10000` (75–100%). A write of `9000` returned `9000` on a fresh read. The user confirmed that the entire picture shrank and the mouse felt normal. The timed preview restored `10000` successfully.
- macOS Displays settings currently shows resolution, refresh rate, profile and rotation controls for this monitor, but no underscan slider. The underlying capability report is more permissive than that UI.
- BetterDisplay is already installed. Its native underscan control is distinct from its stream underscan control.

## Meaning for this project

Native underscan is now verified for shrinking the entire output on this monitor without this app capturing the desktop or rerouting pointer events. This does not prove support on other displays.

Arbitrary X/Y placement and independent width/height remain unverified. The discovered MonitorPanel interface exposes one underscan value, not a destination rectangle. Neither root access nor a custom display mode alone establishes that a programmable output rectangle exists.

The widget requirement is separate: borders produced after desktop composition are not automatically additional desktop space in which AppKit can put independent windows. Native underscan alone does not implement widgets in those borders.

The production app now uses native underscan. The old editor, pointer router and widget views are excluded from the production target; the virtual-display bridge is not a dependency. No window-manager replacement is retained in the app source.

## Further compositor tests (2026-10-18)

`research/probe-spaces.m` reads the current desktop Space transform and per-display native Zoom. `research/CompositorTest.m` provides timed, reversible tests with a separate restoration process. The production app does not link these experiments.

- A requested external desktop Space transform of scale 0.9, top-aligned in the external display bounds, was ignored. A fresh `SLSSpaceGetTransform` read stayed at identity `[1 0 0 1 0 0]` with options 4.
- A positive control created an empty, unshown Space owned by the test app. Its transform successfully read back `[0.9 0 0 0.9 0 0]`, then the test destroyed that Space. This distinguishes caller ownership from a bad transform ABI or an absent feature.
- The installed SkyLight server's `_CGXSpaceSetTransform` calls `PKGSpaceManagedByConnection` before applying the transform. For a managed desktop Space, that check requires special connection flags. Merely obtaining the Space ID does not confer management rights.
- `SLSSetZoomParametersForDisplay` accepted the call but a requested 0.9 factor read back as 1.0 at the original display center. Disassembly of `set_zoom_parameters_on_display` explicitly clamps factors below 1.0 to 1.0.
- `SLSDisplaySetUnderscan` sends only a display ID and one float factor to the server. Its interface has no X/Y destination argument.
- System Integrity Protection is enabled. No security settings, system binaries, process privileges, or monitor firmware were changed.
- Dell's official D3218HN manual, page 13, specifies that H/V picture position is only available for VGA. It does not provide a hardware positioning solution for the current HDMI path.

These tests establish that the checked native paths do not supply arbitrary picture placement or border widgets to an ordinary app on this configuration. They do not prove that every possible protected compositor modification or future API is impossible. No unverified root helper is presented as a solution.

## App-owned native layer follow-up

- The experimental app can move its own test window into an unmanaged Space, show that Space at level 1, and transform it while a second ordinary widget window remains outside that Space. The test only touches its own windows and destroys the temporary Space on timeout or quit.
- Space transforms use the inverse of the desired visible mapping. A 0.7 transform enlarged the captured test window; its inverse produced a smaller 840-pixel-wide screenshot for a 600-point-wide window on the 2x built-in display, consistent with 70% visible size. A fresh transform read confirmed the requested inverse matrix. This is an own-window rendering check, not proof that the entire desktop can be adopted.
- Pointer verification remains partial. The instrumented test app received a mouse-down at local `(210,210)` for the first miss, outside the button's Y range of 120–180. Using the source window's coordinate system produced a mouse-down at `(300,150)` and incremented the real button. The app did not intercept or rewrite events. However, the automation's reported global cursor position did not correspond to the expected visible target position, so this verifies local event delivery, not physical-pointer hit testing or normal mouse feel. The production app does not use this experiment.
- A potential cross-process workaround, `SLSProcessAssignToSpace`, is described by [MoveItHere's source and measurements](https://github.com/davidgeller/moveithere). Its current ABI is `(connection, pid, spaceID)`. The installed server handler `__XProcessAssignToSpace` first reads the Space's managed-space object at offset 0x18 and skips a nonzero Space ID if that object is null. An app-owned unmanaged Space has no such object. This route therefore cannot adopt foreign processes into the transformed unmanaged layer on this system.
- Foreign-window adoption via `SLSAddWindowsToSpaces` independently filters window IDs through `connection_holds_rights_on_window`. `SLSSpaceSetOwners` checks `PKGSpaceManagedByConnection` first, so it does not confer management rights on an existing user desktop.
- The installed `__XSetUniversalOwner` handler checks an entitlement before setting its connection privilege. Running the same unentitled code as root does not establish that entitlement. No privilege changes, protected-process injection, or security changes were performed.

The user explicitly approved the specific documented SIP-changing experiment, then requested pausing before any system changes. A pinned-source Dock loader and a restricted, hidden-empty-Space capability probe now compile and pass signing and hash checks; see `research/native-dock-probe/README.md`. They have not been executed. The probe deliberately does not preview or modify the real desktop. SIP remains enabled and no boot-args variable was present. User-performed Recovery changes remain outstanding. See `research/RESUME.md` for the shutdown checkpoint.

Next verification: first prove Dock's connection accepts managed-Space transforms with the prepared empty-object probe. If it does, prepare a real-desktop preview with independent restoration, verify menu bar/Dock composition and physical-pointer behavior, then implement calibrated positioning and independent widgets. The persistent goal remains incomplete.

## Native editor follow-through

The production editor now has four draggable corner handles and a live slider. A top-right drag changed selection from 89% to 79%; a fresh MonitorPanel read confirmed `7900`. Editing an active session retains the original restoration baseline, coalesces setting writes, and restarts the 20-second preview. Automatic restoration returned `10000`. In the final release build, Preview 90% → Keep → edit to 89% produced native `8900`, and quitting returned `10000`, preserving the original baseline across the kept-size edit. The editor was reopened inactive with its saved 90% selection. Native size geometry covers all four corners in the standalone checks. Normal desktop rendering and pointer movement do not pass through the app.

## Reproduce the read-only checks

```sh
swift research/probe-display.swift
clang -fobjc-arc -framework Foundation -framework CoreGraphics research/probe-underscan.m -o /tmp/monitorfit-probe-underscan
/tmp/monitorfit-probe-underscan
```

The probes use private framework interfaces and may stop working on another macOS release.

## Sources

- [Apple: overscan and underscan](https://support.apple.com/en-us/102202)
- [BetterDisplay: native versus stream underscan](https://betterdisplay.pro/guide/technical-reference/underscan/)
- [BetterDisplay: display mirroring versus captured streams](https://betterdisplay.pro/guide/technical-reference/display-mirroring/)
- [MonitorPanel interface used by displayplacer](https://github.com/jakehilborn/displayplacer/blob/master/src/Headers/MonitorPanel.framework/Headers/MPDisplay.h)
- [BetterDisplay: compositor filtering and stream transformations](https://betterdisplay.pro/guide/interface-reference/app-menu/device-menu/video-filters/)
- [Dell D3218HN manual: VGA-only H/V positioning, page 13](https://dl.dell.com/manuals/all-products/esuprt_display_projector/esuprt_display/dell-d3218hn-monitor_user%27s-guide_en-us.pdf)

The streaming alignment controls described by BetterDisplay do not establish native display-position control. Keep those paths distinct when evaluating future options.
