#!/bin/bash

# @requires: bat
# @check: bat --version > /dev/null
# @check: completion_loads_on_first_tab bat
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# Official Github: https://github.com/sharkdp/bat

# BAT is a better version of 'cat' command with syntax highlighting, line numbers, git integration, and themes customization.

# --- ENVIRONMENT VARIABLES ---


# --- FUNCTIONS ---

# bat on Windows does not natively support Cygwin's unix-style paths (/cygdrive/*).
# When passed an absolute cygwin path as an argument, 
# bat will encounter the following error: 
# The system cannot find the path specified. (os error 3)
# Source (function taken directly from official bat repo):
# https://github.com/sharkdp/bat?tab=readme-ov-file#cygwin

# This can be solved by creating a wrapper or adding the following function to your .bash_profile file:

# bat() {
#     local index
#     local args=("$@")
#     for index in $(seq 0 ${#args[@]}) ; do
#         case "${args[index]}" in
#         -*) continue;;
#         *)  [ -e "${args[index]}" ] && args[index]="$(cygpath --windows "${args[index]}")";;
#         esac
#     done
#     command bat "${args[@]}"
# }



# --- ALIASES ---


# --- COMPLETIONS ---

#=================================================
# bat Auto-Completion SCRIPTS                    #
#=================================================
# Official bat Documentation: https://github.com/sharkdp/bat?tab=readme-ov-file#from-cratesio
# `bat --completion bash` prints the script (tab completion for bat flags, languages, and themes).
# Loaded lazily on the first `bat <TAB>` from the startup cache (lazy_complete,
# functions/startup-cache.sh) -- nothing runs at shell start.
# Can install on Windows with command: choco install bat -y
lazy_complete bat -- bat --completion bash
