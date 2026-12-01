#!/bin/bash

# @requires: lazygit
# @check: alias lg LG Lg lG > /dev/null

# lazygit - a terminal user interface (TUI) for git.
# Github: https://github.com/jesseduffield/lazygit
# Install: choco install lazygit
# Config: ~/.config/lazygit (lazygit is XDG compliant; XDG_CONFIG_HOME is set in env/env.sh)
#
# Related script: scripts/x-lazygit-fix-corrupted-state.sh (on PATH, so just type its name).

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---
# shellcheck disable=SC2139
# Brace expansion {lg,LG,Lg,lG} generates four separate aliases in a single command. Bash processes this during startup with no runtime performance difference
alias {lg,LG,Lg,lG}="lazygit"

# --- COMPLETIONS ---
# None. `lazygit completion bash` exists, but on Windows the script it prints is unusable: it names
# its completion function after the .exe's Windows path (`_C:\ProgramData\...\lazygit.exe_complete`),
# which isn't a valid bash function name. Re-check if lazygit changes that.
