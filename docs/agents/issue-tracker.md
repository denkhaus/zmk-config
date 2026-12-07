# Issue tracker: seeds

Issues and specs for this repo live in the git-native seeds tracker (`.seeds/`). Use the `seeds` CLI — mise-resolved; `mise exec -- seeds` where shims are absent — for all operations.

## Conventions

- **Create an issue**: `seeds create --title "..." --description "..." [--type task|bug|feature|epic] [--priority 0-4] [--assignee <name>] [--labels <comma-separated>]`. Prints the issue id.
- **Read an issue**: `seeds show <id>`
- **List issues**: `seeds list [--status open|in_progress|closed] [--assignee <name>] [--label <labels>] [--label-any <labels>]` — open/in_progress only unless `--all`.
- **Workable now**: `seeds ready` — open issues with no unresolved blockers. Start here.
- **Search**: `seeds search "<query>"` — full text over title + description.
- **Update**: `seeds update <id> [--status open|in_progress|closed] [--assignee <name>] [--add-label ...] [--remove-label ...] [--append-description ...] [--set-description ...]`
- **Labels**: `seeds label add <id> <labels...>` / `seeds label remove <id> <labels...>`. The triage vocabulary lives in `triage-labels.md`.
- **Blocking**: `seeds block <id>` / `seeds dep add <issue> <depends-on>`; inspect with `seeds dep list <id>` and `seeds blocked`. An issue is workable exactly when `seeds ready` lists it.
- **Close**: `seeds close <id> [ids...]`
- **Commit tracker state**: `seeds sync` — stages and commits `.seeds/` with the tracker's commit convention.
- **Health**: `seeds doctor` (data integrity), `seeds stats` (project statistics).

## Pull requests as a triage surface

**PRs as a request surface: no.**

## When a skill says "publish to the issue tracker"

Create an issue with `seeds create`.

## When a skill says "fetch the relevant ticket"

Run `seeds show <id>`.

## Wayfinding operations

Used by `/wayfinder`. seeds has no parent/child hierarchy, so an effort's tickets share a slug label (`<effort-slug>`). The **map** is the issue labelled `wayfinder:map` + `<effort-slug>`; **child** tickets carry `<effort-slug>`.

- **Map**: `seeds create --title "<effort> map" --labels "wayfinder:map,<effort-slug>"` — Notes / Decisions-so-far / Fog live in its description, maintained with `--append-description`.
- **Child ticket**: `seeds create --title "<question>" --labels "<effort-slug>,wayfinder:<type>"` with the question in the description; `<type>` is `research`/`prototype`/`grilling`/`task`.
- **Blocking**: `seeds dep add <child> <blocker>` per blocker. A ticket is unblocked when `seeds ready` lists it.
- **Frontier**: `seeds ready --label <effort-slug> --sort id` — open, unblocked, lowest id first; first wins.
- **Claim**: `seeds update <id> --status in_progress --assignee <dev>` — the session's first write.
- **Resolve**: `seeds update <id> --append-description "<answer>"`, then `seeds close <id>`, then append a context pointer (gist + link) to the map's Decisions-so-far.
