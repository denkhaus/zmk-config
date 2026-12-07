//! zmk-cli — thin CLI over the ZMK Studio RPC API (serial transport only in
//! v1; WSL2 has no BLE). Subcommands print machine-readable JSON so the
//! nushell keyboard recipes can parse them with `from json`.
//!
//! Layer arguments are LAYER INDICES (position in the keymap order), not the
//! firmware's internal layer IDs; the CLI resolves indices via `resolve_keymap`.
//!
//! Behavior specs for `set`:
//!   kp:<usage>            key press, HID usage as decimal or 0x-hex
//!   none                  no behavior bound
//!   trans                 transparent
//!   mo:<index>            momentary layer
//!   to:<index>            to layer
//!   tg:<index>            toggle layer
//!   raw:<id>:<p1>:<p2>    raw behavior id + params

use std::env;
use std::io::Write as _;
use std::process::exit;

use zmk_studio_api::transport::serial::SerialTransport;
use zmk_studio_api::{Behavior, ClientError, HidUsage, StudioClient};

fn die(msg: &str) -> ! {
    eprintln!("zmk-cli: {msg}");
    exit(1)
}

fn die_locked() -> ! {
    eprintln!(
        "zmk-cli: device is LOCKED — hold the CONFIG-layer combo and press the unlock key, then retry"
    );
    exit(2)
}

struct Args {
    port: Option<String>,
    positional: Vec<String>,
}

fn parse_args() -> Args {
    let mut args = Args { port: None, positional: Vec::new() };
    let mut it = env::args().skip(1);
    while let Some(a) = it.next() {
        if a == "--port" {
            args.port = Some(it.next().unwrap_or_else(|| die("--port needs a value")));
        } else {
            args.positional.push(a);
        }
    }
    args
}

fn find_port() -> Option<String> {
    let mut ports: Vec<_> = std::fs::read_dir("/dev")
        .ok()?
        .filter_map(|e| e.ok())
        .map(|e| e.file_name().to_string_lossy().to_string())
        .filter(|n| n.starts_with("ttyACM"))
        .collect();
    ports.sort();
    ports.first().map(|n| format!("/dev/{n}"))
}

fn open(port: Option<&str>) -> StudioClient<SerialTransport> {
    let path = match port {
        Some(p) => p.to_string(),
        None => find_port().unwrap_or_else(|| {
            die("no serial port found — plug the keyboard in and run `just keyboard attach`")
        }),
    };
    match StudioClient::open_serial(&path) {
        Ok(c) => c,
        Err(e) => die(&format!("cannot open serial port {path}: {e:?}")),
    }
}

fn resolve_layer_id(client: &mut StudioClient<SerialTransport>, index: u32) -> u32 {
    match client.resolve_keymap() {
        Ok(layers) => match layers.get(index as usize) {
            Some(l) => l.id,
            None => die(&format!(
                "layer index {index} out of range (device has {} layers)",
                layers.len()
            )),
        },
        Err(ClientError::Meta(_)) => die_locked(),
        Err(e) => die(&format!("resolve_keymap failed: {e:?}")),
    }
}

fn parse_spec(spec: &str) -> Behavior {
    let (kind, arg) = match spec.split_once(':') {
        Some((k, a)) => (k, Some(a)),
        None => (spec, None),
    };
    let num = |s: &str| -> u32 {
        let s = s.trim();
        let parsed = if let Some(hex) = s.strip_prefix("0x") {
            u32::from_str_radix(hex, 16)
        } else {
            s.parse::<u32>()
        };
        parsed.unwrap_or_else(|_| die(&format!("invalid number '{s}' in spec '{spec}'")))
    };
    match (kind, arg) {
        ("kp", Some(a)) => Behavior::KeyPress(HidUsage::from_encoded(num(a))),
        ("none", None) => Behavior::None,
        ("trans", None) => Behavior::Transparent,
        ("mo", Some(a)) => Behavior::MomentaryLayer { layer_id: num(a) },
        ("to", Some(a)) => Behavior::ToLayer { layer_id: num(a) },
        ("tg", Some(a)) => Behavior::ToggleLayer { layer_id: num(a) },
        ("raw", Some(a)) => {
            let p: Vec<&str> = a.split(':').collect();
            if p.len() != 3 {
                die("raw spec needs raw:<id>:<p1>:<p2>")
            }
            Behavior::Unknown {
                behavior_id: p[0].parse().unwrap_or_else(|_| die("bad raw behavior id")),
                param1: num(p[1]),
                param2: num(p[2]),
            }
        }
        _ => die(&format!("unknown behavior spec '{spec}' (kp, none, trans, mo, to, tg, raw)")),
    }
}

fn jstr<T: std::fmt::Debug>(v: &T) -> serde_json::Value {
    serde_json::Value::String(format!("{v:?}"))
}

fn main() {
    let args = parse_args();
    let Some(cmd) = args.positional.first() else {
        die("usage: zmk-cli [--port PATH] <status|layers|get|set|save|discard|rename> ...");
    };
    let rest: Vec<&str> = args.positional[1..].iter().map(|s| s.as_str()).collect();
    let mut client = open(args.port.as_deref());

    let out = match (cmd.as_str(), rest.as_slice()) {
        ("status", []) => {
            let info = match client.get_device_info() {
                Ok(i) => i,
                Err(e) => die(&format!("get_device_info failed: {e:?}")),
            };
            let lock = match client.get_lock_state() {
                Ok(l) => l,
                Err(e) => die(&format!("get_lock_state failed: {e:?}")),
            };
            let unsaved = client.check_unsaved_changes().unwrap_or(false);
            let layers = client.resolve_keymap().map(|ls| {
                serde_json::Value::Array(
                    ls.iter()
                        .enumerate()
                        .map(|(i, l)| {
                            serde_json::json!({
                                "index": i, "id": l.id, "name": l.name,
                                "bindings": l.bindings.len(),
                            })
                        })
                        .collect(),
                )
            });
            serde_json::json!({
                "device": info.name,
                "lock": jstr(&lock),
                "unsaved": unsaved,
                "layers": layers.unwrap_or_else(|_| serde_json::Value::Null),
            })
        }
        ("layers", []) => {
            let layers = match client.resolve_keymap() {
                Ok(l) => l,
                Err(ClientError::Meta(_)) => die_locked(),
                Err(e) => die(&format!("resolve_keymap failed: {e:?}")),
            };
            serde_json::Value::Array(
                layers
                    .iter()
                    .enumerate()
                    .map(|(i, l)| {
                        serde_json::json!({
                            "index": i, "id": l.id, "name": l.name,
                            "bindings": l.bindings.len(),
                        })
                    })
                    .collect(),
            )
        }
        ("get", [layer, pos]) => {
            let layer: u32 = layer.parse().unwrap_or_else(|_| die("layer must be an index"));
            let pos: i32 = pos.parse().unwrap_or_else(|_| die("pos must be a number"));
            let id = resolve_layer_id(&mut client, layer);
            match client.get_key_at(id, pos) {
                Ok(b) => serde_json::json!({ "layer": layer, "pos": pos, "behavior": jstr(&b) }),
                Err(ClientError::Meta(_)) => die_locked(),
                Err(e) => die(&format!("get_key_at failed: {e:?}")),
            }
        }
        ("set", [layer, pos, spec]) => {
            let layer: u32 = layer.parse().unwrap_or_else(|_| die("layer must be an index"));
            let pos: i32 = pos.parse().unwrap_or_else(|_| die("pos must be a number"));
            let behavior = parse_spec(spec);
            let id = resolve_layer_id(&mut client, layer);
            if let Err(ClientError::Meta(_)) = client.set_key_at(id, pos, behavior.clone()) {
                die_locked();
            }
            serde_json::json!({
                "layer": layer, "pos": pos, "set": spec,
                "behavior": jstr(&behavior), "unsaved": true,
            })
        }
        ("save", []) => match client.save_changes() {
            Ok(()) => serde_json::json!({ "saved": true }),
            Err(e) => die(&format!("save_changes failed: {e:?}")),
        },
        ("discard", []) => match client.discard_changes() {
            Ok(true) => serde_json::json!({ "discarded": true }),
            Ok(false) => serde_json::json!({ "discarded": false }),
            Err(e) => die(&format!("discard_changes failed: {e:?}")),
        },
        ("rename", [layer, name]) => {
            let layer: u32 = layer.parse().unwrap_or_else(|_| die("layer must be an index"));
            let id = resolve_layer_id(&mut client, layer);
            match client.set_layer_props(id, name.to_string()) {
                Ok(()) => serde_json::json!({ "layer": layer, "renamed": name }),
                Err(ClientError::Meta(_)) => die_locked(),
                Err(e) => die(&format!("set_layer_props failed: {e:?}")),
            }
        }
        _ => die("unknown command or wrong arguments — see the module header for usage"),
    };

    println!("{out}");
    let _ = std::io::stdout().flush();
}
