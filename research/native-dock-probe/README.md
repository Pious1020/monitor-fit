# Protected native compositor experiment — prepared, not executed

The full goal remains arbitrary whole-desktop sizing/placement, a MacBook overlap
region, independent widgets, normal pointer behavior, and reliable restoration.
This experiment checks one prerequisite. It does not implement that workflow.

## Exact first experiment

`MonitorFitDockLoader --dock-probe` loads the adjacent, locally built
`MonitorFitDockProbe.dylib` into the already-running system Dock. The loader is
based on a pinned, MIT-licensed yabai source revision; see `vendor/`.

The payload uses Dock's existing WindowServer connection to create one empty
managed Space, without showing it, assigning windows, or attaching it to a
display. It writes a test transform to that empty object, checks all six affine
components, restores the object's original transform, and immediately destroys
the object. It logs acceptance/refusal and destruction through `NSLog`.

It does not transform the user's desktop, install a background agent, persist a
helper, kill/restart Dock, patch Dock's data structures, request universal
ownership, or grant other processes WindowServer rights. Its constructor refuses
execution outside `/System/Library/CoreServices/Dock.app`.

Loading code into Dock can still crash or destabilize Dock. Compiling and signing
the probe verifies neither injection compatibility nor the full native workflow.
If this prerequisite succeeds, the next stage needs a separately prepared timed
desktop preview with an independent restoration path before actual display use.

## Current verified machine state

- Apple Silicon M3 Pro; macOS 26.5.1.
- SIP enabled. No `boot-args` NVRAM variable was present when checked.
- Both experimental artifacts compiled for arm64e and passed signature checks.
- The 91-byte payload path fits the pinned loader's 103-byte path limit.
- Neither experimental artifact has been executed or loaded into Dock.
- No SIP, NVRAM, AMFI, Gatekeeper, Recovery, or boot-security setting was changed.

## Build-only reproduction

```sh
cd /Users/piousvir/Developer/monitor_resizing
zsh scripts/build-dock-probe.sh
```

Artifacts are in `dist/native-dock-probe/`. Building never attaches to a process.
The loader refuses an invocation without `--dock-probe`, a non-root invocation,
an unexpected Dock path, a missing/unsafe payload, and an oversized payload path.

## Manual system changes, only if explicitly chosen

The user explicitly approved the specific temporary filesystem/debugging/NVRAM
SIP relaxation, the arm64e test boot argument, and the one-time Dock probe in this
chat. Recovery and reboots remain user-performed steps. This authorization does
not extend to AMFI, Gatekeeper, FileVault, authenticated-root, additional boot
arguments, persistent installation, or arbitrary protected-process injection.

The established yabai loader procedure for Apple Silicon on macOS 13 and later
uses Recovery to disable SIP's filesystem, debugging, and NVRAM protections:

```sh
csrutil enable --without fs --without debug --without nvram
```

This weakens protections against changes to protected files, debugging protected
processes, and changes to protected NVRAM settings. Other software benefits from
those relaxed protections too; the change is not limited to Monitor Fit.

After rebooting, the established arm64e loader procedure adds this boot argument
and requires another reboot:

```sh
sudo nvram boot-args=-arm64e_preview_abi
```

The original `boot-args` variable was absent. Recheck it before any change; if it
now exists, preserve its complete contents rather than overwriting it. Never
disable AMFI, Gatekeeper, FileVault, or authenticated-root for this experiment.
If any additional relaxation is requested by a tool, stop and reassess.

On Apple Silicon, Recovery starts by shutting down, holding the power button
until startup options appear, then choosing Options → Continue. The user must
perform and authorize Recovery changes. Do not trigger a shutdown automatically.

## Approved one-time probe command, after the manual Recovery steps

After the user has chosen the specific security changes and rebooted, revalidate
SIP, boot arguments, signatures, and hashes before the one-time invocation:

```sh
cd /Users/piousvir/Developer/monitor_resizing
shasum -a 256 -c dist/native-dock-probe/SHA256SUMS
sudo dist/native-dock-probe/MonitorFitDockLoader --dock-probe
```

The loader's exit status only reports the remote load attempt. It does not prove
the capability check succeeded. Inspect only this experiment's log messages:

```sh
log show --last 5m --style compact --predicate 'eventMessage CONTAINS "[MonitorFitDockProbe]"'
```

Required evidence: the transform result and the temporary-Space destruction
message. Do not repeatedly inject if the result is missing. The dynamic loader
may cache the image, so a repeated invocation need not repeat its constructor.

## Restore system security after testing

Because `boot-args` was originally absent, remove the test argument after testing
(preserving any newly introduced, unrelated arguments). If it is still the only
argument, the corresponding restoration command is:

```sh
sudo nvram -d boot-args
```

Return to Recovery, run `csrutil enable`, and reboot. Confirm SIP is enabled and
the test boot argument is absent. An experimental native desktop feature that
depends on Dock injection may stop working when SIP is restored; no permanent
SIP-enabled solution is promised by this experiment.

## Primary references

- [Pinned loader source](https://github.com/asmvik/yabai/blob/dd845723416f5fe92af49fad5ebab00369e07edd/src/osax/loader.m)
- [yabai's partial-SIP and arm64e procedure](https://github.com/asmvik/yabai/wiki/Disabling-System-Integrity-Protection)
- [Apple: SIP changes and restoration](https://sosumi.ai/documentation/security/disabling-and-enabling-system-integrity-protection)
- [yabai discussion of universal-owner entitlements and Dock-owned state](https://github.com/asmvik/yabai/issues/2593)
