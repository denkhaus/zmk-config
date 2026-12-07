# Dev-cycle entry point. Logic lives in scripts/*.nu (nushell is the
# project's scripting language — no bash); recipes stay thin wrappers.
# Recipes live in domain-scoped modules under just/ — invoked as
# `just <module> <recipe>`; run `just` to list them. Grow this file as the
# dev cycle forms: every new domain gets a `mod` line, every routine task
# a recipe.
#
# Recipe docs: the summary `just --list` shows for every recipe is its LAST
# comment line — keep it a single line, separated by a blank `#` line from
# the recipe's detail comments — directly above the target.

# Runs on a bare `just` call; hidden from the listing via [private].
#
# List every recipe (root + all modules, grouped).
[private]
default:
    @just --list --list-submodules

# Domain-scoped recipe modules: invoked as `just <module> <recipe>`.
mod bootstrap 'just/bootstrap.justfile'
mod keyboard 'just/keyboard.justfile'
mod lint 'just/lint.justfile'
