---
name: keyboard-maintenance
description: Maintain the Piantor keyboard in this repo. Use when the user asks for keymap changes (keys, layer names, layers), firmware or tapping-term tweaks, flashing, ZMK Studio transfers, or reports that a change never reached the keyboard.
---

Keyboard maintenance runs on two rails. Pick the rail by what changes:

- **Runtime transfer** — `just keyboard …` — for what the Studio RPC exposes: key bindings, layer rename/add/remove/move. Instant, no flash.
- **Deploy + flash** — for everything compiled: combos, macros, hold-tap parameters like tapping-term, conditional layers, Kconfig or board changes.

## Path A — runtime transfer

1. **Attach.** `just keyboard attach`. After a WSL restart load the three usbip drivers first (see Environment).
   Done when the recipe prints `attached → /dev/ttyACM*`.
2. **Unlock gate.** Ask the user to hold the CONFIG combo (positions 36+37) and press the unlock key. The RPC cannot unlock remotely.
   Done when `just keyboard status` reports `Unlocked`.
3. **Mirror.** Edit `config/piantor_pro_bt.keymap` to the target state BEFORE transferring. The repo is the source of truth; the device is the live copy.
   Done when the .keymap holds every change you are about to send.
4. **Transfer.** `just keyboard set <layer-index> <pos> <spec>` and `just keyboard rename <layer> <name>`. Specs: `kp:<usage>`, `none`, `trans`, `mo/to/tg:<idx>`, `raw:<id>:<p1>:<p2>`. Layer args are INDICES — read them from `just keyboard layers`.
   Done when a `just keyboard get` per changed position returns the new behavior.
5. **Save.** `just keyboard save`. Nothing persists before this call — `set`/`rename` live in RAM only.
   Done when `status` reports `unsaved: false`.
6. **Commit** the mirrored .keymap and push.
   Done when the working tree is clean and pushed.

Rollback: `just keyboard discard` reverts unsaved bindings, but layer renames survive a discard in RAM (v0.3 firmware) — revert a rename by renaming back and running `save`.

## Path B — deploy + flash

1. Edit `config/piantor_pro_bt.keymap` and/or board files, commit, then `just keyboard deploy`.
   Done when deploy exits 0 and `dist/firmware/` holds fresh UF2s.
2. **Left-only rule.** The left half is the central: keymap, Studio RPC, host bonds live there. Keymap-only changes flash the LEFT UF2. Kconfig, board or ZMK-version changes flash both halves. Settings trouble means settings_reset on both halves plus re-pairing.
3. `just keyboard detach`, put the target half in bootloader mode (double-tap RESET), then `just keyboard flash dist/firmware/<uf2>`.
   Done when flash prints `bootloader drive disappeared — MCU rebooted`.
4. Repeat step 3 for the second half when both are due.

## Environment

- One-time, Windows admin shell: `usbipd bind --busid <id>` — persists across replugs.
- usbip drivers load at every WSL boot from `/etc/modules-load.d/usbip.conf` (`systemd-modules-load`, unmasked once). On a fresh machine without it: write the conf and unmask the service, or one-shot `sudo modprobe usbip-core`, `usbip-host`, `vhci_hcd` — ONE module per modprobe call; extra names are parsed as module parameters and silently dropped.
- Device identity: ZMK runtime VID `1d50:615e` (composite serial + HID); UF2 bootloader mode shows Adafruit `239a`.
- Windows-side volume operations run through PowerShell interop: WSL does not auto-mount hot-plugged drives and the bootloader drive letter drifts — detection matches "removable + below 100 MB", never a fixed letter.
