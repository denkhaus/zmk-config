#!/usr/bin/env nu
# Keyboard maintenance domain: Studio-RPC transfer over USB serial plus CI
# firmware deploy.
#
# The RPC client is tools/zmk-cli, built and installed by `just bootstrap`.
# v1 speaks USB serial only — WSL2 has no BLE; a Windows interop BLE client
# is planned (see the seeds backlog).
#
# Layer arguments are layer INDICES in keymap order; `layers` lists them.
# Behavior specs: kp:<usage>, none, trans, mo:<idx>, to:<idx>, tg:<idx>,
# raw:<id>:<p1>:<p2>.

const KEYBOARD_VIDS = ['1d50', '239a']  # ZMK runtime CDC-ACM / Adafruit nRF52 UF2 bootloader

def find-port [] {
    let ports = (glob /dev/ttyACM*)
    if ($ports | is-empty) {
        print -e "keyboard: no serial port found — plug the keyboard in and run `just keyboard attach`"
        exit 1
    }
    $ports | first
}

def usbipd [...cmdline: string] {
    do { ^usbipd.exe ...$cmdline } | complete
}

def find-keyboard-busid [] {
    let res = (usbipd list)
    if ($res.exit_code != 0) {
        print -e "keyboard: usbipd list failed — is usbipd-win installed on the Windows host?"
        exit 1
    }
    let hits = ($res.stdout | lines | where {|l| ($KEYBOARD_VIDS | any {|v| ($l | str lowercase | str contains $v) }) })
    if ($hits | is-empty) {
        print -e "keyboard: no nRF52 keyboard visible on the Windows host — plug it in via USB. usbipd sees:"
        print -e $res.stdout
        exit 1
    }
    $hits | first | split row -r '\s+' | first
}

# Attach the keyboard to WSL over usbipd; auto-detects the bus id unless given.
#
# Attach the keyboard via usbipd (auto-detects the bus id).
def "main attach" [busid?: string] {
    let id = if ($busid | is-empty) { find-keyboard-busid } else { $busid }
    print $"keyboard: attaching busid ($id) to WSL…"
    let res = (usbipd attach '--wsl' '--busid' $id)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        print -e "keyboard: if it says 'not USBIP capable', the WSL usbip drivers are not loaded. Permanent fix on this machine: /etc/modules-load.d/usbip.conf + sudo systemctl unmask systemd-modules-load. Quick one-shot: sudo modprobe usbip-core && sudo modprobe usbip-host && sudo modprobe vhci_hcd (one module per call)"
        print -e $"keyboard: if it says 'not shared', run `usbipd bind --busid ($id)` once in an ADMIN Windows shell"
        exit 1
    }
    sleep 2sec
    let p = (glob /dev/ttyACM*)
    if ($p | is-empty) {
        print -e "keyboard: attached but no /dev/ttyACM* appeared yet — retry `just keyboard status` in a moment"
        exit 1
    }
    print $"keyboard: attached → ($p | first)"
}

# Detach the keyboard from WSL; auto-detects the bus id unless given.
#
# Detach the keyboard from WSL (auto-detects the bus id).
def "main detach" [busid?: string] {
    let id = if ($busid | is-empty) { find-keyboard-busid } else { $busid }
    let res = (usbipd detach '--busid' $id)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit 1
    }
    print $"keyboard: detached ($id)"
}

# Read device info, lock state, unsaved-changes flag and the layer list.
#
# Show device info, lock state and layers (needs `just keyboard attach` first).
def "main status" [--port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p status } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    let state = ($res.stdout | from json)
    print $"keyboard: ($state.device?) | lock: ($state.lock?) | unsaved: ($state.unsaved?)"
    $state.layers? | default [] | print
}

# List all layers as index/id/name/binding-count.
#
# List all layers (index, id, name, binding count).
def "main layers" [--port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p layers } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    $res.stdout | from json
}

# Read the behavior bound at layer position.
#
# Read the behavior at <layer> <pos>.
def "main get" [layer: int, pos: int, --port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p get $layer $pos } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    $res.stdout | from json
}

# Apply a behavior spec at layer position (unsaved until `just keyboard save`).
#
# Set a behavior spec at <layer> <pos>; run `save` afterwards to persist.
def "main set" [layer: int, pos: int, spec: string, --port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p set $layer $pos $spec } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    $res.stdout | from json
    print "keyboard: applied — NOT persisted yet, run `just keyboard save`"
}

# Persist all pending transfers to the keyboard's settings storage.
#
# Persist pending changes on the keyboard (NVS settings storage).
def "main save" [--port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p save } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    print "keyboard: changes persisted"
}

# Discard all pending transfers (rollback to the last saved state).
#
# Discard pending changes on the keyboard.
def "main discard" [--port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p discard } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    $res.stdout | from json | print
}

# Rename a layer on the keyboard (unsaved until `just keyboard save`).
#
# Rename <layer> to <name>; run `save` afterwards to persist.
def "main rename" [layer: int, name: string, --port: string = ''] {
    let p = if ($port | is-empty) { find-port } else { $port }
    let res = (do { ^zmk-cli --port $p rename $layer $name } | complete)
    if ($res.exit_code != 0) {
        print -e $res.stderr
        exit $res.exit_code
    }
    $res.stdout | from json
}

# Push to origin, watch the CI build, download the firmware UF2s to dist/.
#
# Deploy: push, watch the GitHub Actions build, download UF2 firmware to dist/.
def "main deploy" [] {
    let dirty = (git status --porcelain | complete)
    if ($dirty.exit_code != 0) {
        print -e "keyboard: git status failed — are we in the repo?"
        exit 1
    }
    if not ($dirty.stdout | is-empty) {
        print -e "keyboard: working tree dirty — commit first (mirror rule), then deploy"
        exit 1
    }
    let sha = (git rev-parse HEAD | complete).stdout | str trim
    print $"keyboard: pushing ($sha)…"
    let push = (git push origin HEAD | complete)
    if ($push.exit_code != 0) {
        print -e $push.stderr
        exit 1
    }
    print "keyboard: waiting for the CI run to start…"
    mut run_id = ''
    for _ in 0..<12 {
        let res = (gh run list --commit $sha --limit 1 --json databaseId --jq '.[0].databaseId' | complete)
        if ($res.exit_code == 0) and (not ($res.stdout | is-empty)) {
            $run_id = $res.stdout | str trim
            break
        }
        sleep 5sec
    }
    if ($run_id | is-empty) {
        print -e $"keyboard: no workflow run appeared for ($sha) within 60s"
        exit 1
    }
    print $"keyboard: watching run ($run_id)…"
    let watch = (^gh run watch $run_id --exit-status | complete)
    if ($watch.exit_code != 0) {
        print -e "keyboard: CI build FAILED — check the run on GitHub"
        exit 1
    }
    mkdir dist
    let dl = (gh run download $run_id -n firmware -D dist/firmware | complete)
    if ($dl.exit_code != 0) {
        print -e $dl.stderr
        exit 1
    }
    print "keyboard: firmware downloaded → dist/firmware — flash the UF2 files:"
    print "  1. enter the bootloader on the target half (double-tap RESET or the bootloader key)"
    print "  2. copy the matching UF2 from dist/firmware onto the mounted bootloader drive"
    print $"     left/central half first — it carries the Studio transport; see dist/firmware:"
    ls dist/firmware | select name size | print
}

# Guided UF2 flash: locates the bootloader drive on the Windows host and
# copies the given UF2 onto it; the MCU reboots itself after the write.
#
# Flash a UF2 file from dist/firmware onto the bootloader drive.
def "main flash" [uf2: string] {
    print "keyboard flash 1/4: checking the file…"
    let f = ($uf2 | path expand)
    if not ($f | path exists) {
        print -e $"keyboard flash: file not found ($f)"
        exit 1
    }
    let name = ($f | path basename)
    let winpath = (^wslpath -w $f | complete).stdout | str trim
    print $"keyboard flash 1/4: ready → ($name)"

    print "keyboard flash 2/4: locating the bootloader drive on the Windows host…"
    let ps = 'ConvertTo-Json -Compress -InputObject @(Get-Volume | Where-Object { ($_.DriveType -eq "Removable") -and ($_.Size -lt 100MB) } | Select-Object DriveLetter,FileSystemLabel)'
    let probe = (^powershell.exe -NoProfile -Command $ps | complete)
    if ($probe.exit_code != 0) {
        print -e $probe.stderr
        exit 1
    }
    let vols = ($probe.stdout | from json)
    if ($vols | is-empty) {
        print -e "keyboard flash: no bootloader drive found — put the target half in bootloader mode (double-tap RESET) and retry"
        exit 1
    }
    let vol = ($vols | first)
    print $"keyboard flash 2/4: drive ($vol.FileSystemLabel?) on ($vol.DriveLetter):"

    print $"keyboard flash 3/4: writing ($name)…"
    let cps = 'Copy-Item -LiteralPath "' + $winpath + '" -Destination "' + ($vol.DriveLetter + ':\') + '"'
    let copy = (^powershell.exe -NoProfile -Command $cps | complete)
    if ($copy.exit_code != 0) {
        print -e $copy.stderr
        exit 1
    }

    sleep 3sec
    let check = (^powershell.exe -NoProfile -Command $ps | complete)
    let still = ($check.stdout | from json | where {|v| ($v.DriveLetter == $vol.DriveLetter) })
    if ($still | is-empty) {
        print "keyboard flash 4/4: bootloader drive disappeared — MCU rebooted, firmware flashed"
    } else {
        print "keyboard flash 4/4: drive still mounted — verify the file landed, then eject or reset manually"
    }
}

def main [] {
    just --list
}
