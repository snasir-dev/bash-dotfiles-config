#!/bin/bash

# @requires: gh
# @check: completion_is_lazy gh
# @check: completion_loads_on_first_tab gh
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# gh - the GitHub CLI: pull requests, issues, releases and the GitHub API from the terminal.
# Github: https://github.com/cli/cli
# Docs:   https://cli.github.com/manual/gh_completion
# Install: winget install --id GitHub.cli

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# Loaded lazily on the first TAB from the startup cache (lazy_complete, functions/startup-cache.sh).
# It used to be loaded from git.sh as well, which ran `gh completion` twice on every shell start.
lazy_complete gh -- gh completion -s bash
