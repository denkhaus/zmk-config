# Keyboard module — Studio-RPC transfer over USB serial plus CI deploy.
#
# The RPC client is tools/zmk-cli (built by `just bootstrap`); the logic lives
# in scripts/keyboard.nu. Transfers need the keyboard UNLOCKED: hold the
# CONFIG-layer combo, press the unlock key, then run the recipe.
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# Attach the keyboard to WSL over usbipd; auto-detects the bus id unless given.
#
# Attach the keyboard via usbipd (auto-detects the bus id).
attach busid='':
    @cd {{ ROOT }} && nu scripts/keyboard.nu attach {{ quote(busid) }}

# Detach the keyboard from WSL; auto-detects the bus id unless given.
#
# Detach the keyboard from WSL (auto-detects the bus id).
detach busid='':
    @cd {{ ROOT }} && nu scripts/keyboard.nu detach {{ quote(busid) }}

# Read device info, lock state, unsaved-changes flag and the layer list.
#
# Show device info, lock state and layers (needs `attach` first).
status:
    @cd {{ ROOT }} && nu scripts/keyboard.nu status

# List all layers as index/id/name/binding-count.
#
# List all layers (index, id, name, binding count).
layers:
    @cd {{ ROOT }} && nu scripts/keyboard.nu layers

# Read the behavior bound at layer position.
#
# Read the behavior at <layer> <pos>.
get layer pos:
    @cd {{ ROOT }} && nu scripts/keyboard.nu get {{ layer }} {{ pos }}

# Apply a behavior spec at layer position (unsaved until `save` runs).
#
# Set a behavior spec at <layer> <pos>; run `save` afterwards to persist.
set layer pos spec:
    @cd {{ ROOT }} && nu scripts/keyboard.nu set {{ layer }} {{ pos }} {{ quote(spec) }}

# Persist all pending transfers to the keyboard's settings storage.
#
# Persist pending changes on the keyboard (NVS settings storage).
save:
    @cd {{ ROOT }} && nu scripts/keyboard.nu save

# Discard all pending transfers (rollback to the last saved state).
#
# Discard pending changes on the keyboard.
discard:
    @cd {{ ROOT }} && nu scripts/keyboard.nu discard

# Rename a layer on the keyboard (unsaved until `save` runs).
#
# Rename <layer> to <name>; run `save` afterwards to persist.
rename layer name:
    @cd {{ ROOT }} && nu scripts/keyboard.nu rename {{ layer }} {{ quote(name) }}

# Push to origin, watch the CI build, download the firmware UF2s to dist/.
#
# Deploy: push, watch the GitHub Actions build, download UF2 firmware to dist/.
deploy:
    @cd {{ ROOT }} && nu scripts/keyboard.nu deploy

# Guided UF2 flash: locates the bootloader drive on Windows and copies the
# given UF2 onto it; the MCU reboots itself after the write.
#
# Flash a UF2 file (e.g. from dist/firmware) onto the bootloader drive.
flash uf2:
    @cd {{ ROOT }} && nu scripts/keyboard.nu flash {{ uf2 }}
