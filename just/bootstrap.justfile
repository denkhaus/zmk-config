# Bootstrap module — the enforcement gate for a fresh checkout: verifies the
# git repo and .mise.toml, provisions the pinned tools, resolves every binary,
# installs the git hooks. Idempotent — safe to rerun anytime.
#
# Module recipes run with cwd = this module's directory (just/), not the repo
# root; each recipe `cd`s to justfile_directory() first. See the root justfile
# header for the recipe-doc convention.

ROOT := justfile_directory()

# Exits red on the first unmet requirement — no git repo, undeclared tool,
# unresolvable binary — green only on a fully live toolchain, hooks included.
#
# Enforce the toolchain from .mise.toml (git repo, tools installed, hooks live).
default:
    @cd {{ ROOT }} && nu scripts/bootstrap.nu
