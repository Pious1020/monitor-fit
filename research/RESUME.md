# Paused at the user's request

The persistent goal is paused. Do not resume experiments until the user asks.

## Shutdown checkpoint

- Monitor Fit and the project experiment apps are closed. No Dock loader or
  native display probe is running.
- External monitor underscan verified at `10000` (100%, original full size).
- SIP remains enabled; `boot-args` is absent. No security changes or Dock
  injection have been performed.
- Source, signed builds, and experimental findings are saved in this workspace.

## Unfinished goal

Native centered underscan works and has draggable size controls. Arbitrary
whole-desktop position, MacBook overlap editing, independent leftover-area
widgets, and the complete native-pointer workflow are still unimplemented or
unverified. The rejected captured-video overlay must not be reintroduced as the
solution.

## Prepared next experiment

See `native-dock-probe/README.md`. A restricted Dock probe and a pinned-source
loader compile and pass signature/hash checks. They have never been run. The
first probe only creates, transforms, checks, restores, and destroys an empty
hidden managed Space; it does not preview the real desktop.

The user explicitly approved the documented temporary filesystem/debug/NVRAM
SIP relaxation, arm64e test boot argument, and one-time probe. The user then
requested wrapping up and continuing later, before any manual Recovery or reboot
steps were performed. Do not interpret the earlier approval as a request to act
while paused. On resume, inspect actual system state before relying on this
checkpoint and guide the user through the necessary manual steps.

Detailed evidence: `native-display-findings.md`. Native event delivery to the own
test window's button succeeded, but physical pointer mapping remains unproven.
