#!/bin/bash

# @requires: fastfetch
# @check: alias ff > /dev/null
# @check: fastfetch --version > /dev/null
# @check: declare -F _fastfetch_on_first_prompt > /dev/null
# @check: prompt_hook_installed_once _fastfetch_on_first_prompt
# @check: fastfetch_shows_once
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# Used to display System Information quickly. Faster and better maintained than Neofetch
# Github: https://github.com/fastfetch-cli/fastfetch

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# Shows fastfetch once in a NEW shell, right before its first prompt -- after main.sh has printed all
# of its "Sourcing ..." lines, so the logo doesn't land in the middle of them (this file is sourced
# halfway through the tools/ sweep).
#
# It runs once because of the _FASTFETCH_SHOWN flag, NOT because it removes itself from PROMPT_COMMAND:
# Warp copies PROMPT_COMMAND into its own USER_PROMPT_COMMAND after .bashrc and calls that copy before
# every prompt, so the removal never reaches it (that made fastfetch print after every command).
# The flag isn't exported, so a child shell still shows fastfetch once. The removal stays as tidy-up.
_fastfetch_on_first_prompt() {
    prompt_command_remove _fastfetch_on_first_prompt
    [[ -z ${_FASTFETCH_SHOWN:-} ]] || return 0
    _FASTFETCH_SHOWN=1
    command -v fastfetch > /dev/null 2>&1 || return 0
    fastfetch
    echo ""
}

# Install it only in a new shell, not on a reload (src / r / reload) of one that already showed it.
# main.sh sets _BASH_REPO_LOADED at its very end and does NOT export it, so every new shell (including
# one started from this one) still shows fastfetch. prompt_command_remove first: the repo's rule for
# any PROMPT_COMMAND hook, so the hook is never in there twice.
if [[ -z ${_BASH_REPO_LOADED:-} ]]; then
    prompt_command_remove _fastfetch_on_first_prompt
    PROMPT_COMMAND+=(_fastfetch_on_first_prompt)
fi

# --- ALIASES ---
# shellcheck disable=SC2046
alias ff="fastfetch"               # Default
alias flf="flashfetch"             # Little less options show then default 'fastfetch'
alias ffa="fastfetch -c all.jsonc" # (COMMAND NOT STABLE when running in VS Code Bash - CAUSES FREQUENT CRASHES OF TERMINAL | Seems to work fine in Warp -> Powershell) Shows list of all options to get an idea of what values you might want to display.

# --- COMPLETIONS ---
