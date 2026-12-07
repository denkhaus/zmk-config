# Project conventions

- **All tools via mise**: `.mise.toml` is the single source of truth. Invoke tools through the mise shims or `mise exec -- <tool>`; rely on no globally installed binary.
- **nushell is the scripting language**: every script is a `.nu` file under `scripts/`, behind a justfile recipe; the recipe is a thin wrapper and holds no logic itself. No bash anywhere (user directive).
- **Every `.nu` script passes `scripts/lint-nu.nu`** (`just lint`; also a pre-commit gate): parse errors, regex groups and prose parens inside interpolated strings, NUL bytes, deprecated commands. Literal parens in an interpolated string are escaped `\(...\)`; regex groups never appear inside `$'...'` — build them by concatenation. Every finding names its fix.
- **The justfile is the dev-cycle entry point, in module mode**: the root `justfile` holds only `default` (`just --list --list-submodules`) plus one `mod <domain> 'just/<domain>.justfile'` per operational domain; invoke as `just <module> <recipe>`. Module recipes run with cwd = the module's directory, so every module defines `ROOT := justfile_directory()` and its recipes `cd {{ ROOT }} &&` before touching repo-relative paths. Recipes stay thin wrappers around `scripts/*.nu`. Run `just bootstrap` to enforce the toolchain on a fresh checkout.
- **Every recipe's `just --list` summary is one comment line**: it must be the LAST comment line directly above the recipe target, separated by a blank `#` line from the recipe's detail comments — `just --list` shows exactly that line, so keep it a single imperative sentence and never merge it into the prose block above.
- **Languages**: every written artifact — files, docs, issues, specs, commit messages — is English. Conversation in chat is German.
- **Grilling**: stress-test decisions with `grill-with-docs`; every question goes through the question tool, never free-form chat prose.

<!-- seeds:start -->
## Issue Tracking (Seeds)
<!-- seeds-onboard:v0.14.0 -->
<!-- seeds-onboard-schema:7 -->

This project uses [Seeds](https://github.com/denkhaus/seeds) v0.14.0 for git-native issue tracking.

**At the start of every session**, run:
```
seeds prime
```

This injects session context: rules, command reference, and workflows. Pass `--format json|compact|markdown|plain|ids` on any command for agent-friendly output.

**Quick reference:**
- `seeds ready` — Find unblocked work
- `seeds search <query>` — Full-text search across titles + descriptions
- `seeds create --title "..." --type task --priority 2` — Create issue
- `seeds update <id> --status in_progress` — Claim work
- `seeds update <id> --append-description <text>` — Extend a seed's narrative (appends, never replaces)
- `seeds close <id>` — Complete work
- `seeds dep add <id> <depends-on>` — Add dependency between issues
- `seeds sync` — Sync with git (run before pushing)

### Planning
Use `seeds plan` when work is large or ambiguous enough that an LLM benefits from structured decomposition. Submit spawns one child seed per step; `step.blocks` uses forward semantics (step i with `blocks: [j]` means step i blocks step j, and step j gets step i's id in its `blockedBy`).

- `seeds plan templates` — List built-ins (`feature`, `bug`, `refactor`) plus custom templates
- `seeds plan prompt <seed-id>` — Emit a structured prompt the LLM fills
- `seeds plan submit <seed-id> --plan <file>` — Validate + spawn child seeds
- `seeds plan show <pl-id>` — View sections, children, sub-plans
- `seeds plan edit <id> [--name | --section <name> <text> | --step <i> --title/--priority/--type]` — In-place field edits; bumps revision
- `seeds plan outcome <pl-id> --result success|partial|failure` — Record outcome (storage-only)
- `seeds plan review <pl-id> --by <name>` — Record reviewer (informational)

### Before You Finish
1. Close completed issues: `seeds close <id>`
2. File issues for remaining work: `seeds create --title "..."`
3. Sync and push: `seeds sync && git push`
<!-- seeds:end -->

<!-- mulch:start -->
## Project Expertise (Mulch)
<!-- mulch-onboard:v0.1.0 -->

This project uses [Mulch](https://github.com/jayminwest/mulch) v0.1.0 for structured expertise management.

**At the start of every session**, run:
```bash
mulch prime
```

Injects project-specific conventions, patterns, decisions, failures, references, and guides into
your context. Run `mulch prime --files src/foo.ts` before editing a file to load only records
relevant to that path (per-file framing, classification age, and confirmation scores included).

For monolith projects where dumping every record wastes context, set
`prime.default_mode: manifest` in `.mulch/mulch.config.yaml` (or pass `--manifest`) to emit a
quick reference + domain index. Agents then scope-load with `mulch prime <domain>` or
`mulch prime --files <path>`.

**Before completing your task**, record insights worth preserving — conventions discovered,
patterns applied, failures encountered, or decisions made:
```bash
mulch record <domain> --type <convention|pattern|failure|decision|reference|guide> --description "..."
```

Evidence auto-populates from git (current commit + changed files). Link explicitly with
`--evidence-seeds <id>` / `--evidence-gh <id>` / `--evidence-linear <id>` / `--evidence-bead <id>`,
`--evidence-commit <sha>`, or `--relates-to <mx-id>`. Upserts of named records merge outcomes
instead of replacing them; validation failures print a copy-paste retry hint with missing fields
pre-filled.

Run `mulch status` for domain health, `mulch doctor` to check record integrity (add `--fix` to strip
broken file anchors), `mulch --help` for the full command list. Write commands use file locking and
atomic writes, so multiple agents can record concurrently. Expertise survives `git worktree`
cleanup — `.mulch/` resolves to the main repo.

`mulch prune` soft-archives stale records to `.mulch/archive/` instead of deleting them; pass
`--hard` for true deletion. Restore an archived record with `mulch restore <id>`. Do not read
`.mulch/archive/` directly — those records are stale by definition. If you need historical
context, run `mulch search --archived <query>`.

### Before You Finish

If you discovered conventions, patterns, decisions, or failures worth preserving during
this session, record them before closing:

```bash
mulch learn                                                                    # see what files changed
mulch record <domain> --type <convention|pattern|failure|decision|reference|guide> --description "..."
mulch sync                                                                     # validate, stage, commit
```

Skip if no insight surfaced. Unrecorded learnings are lost; ritual filler records are also noise.
<!-- mulch:end -->
