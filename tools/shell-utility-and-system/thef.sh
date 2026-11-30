#!/bin/bash

# @requires: thefuck
# @check: type fix oops why > /dev/null

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---
# shellcheck disable=SC2046
eval $(thefuck --alias fix)
eval $(thefuck --alias oops)
eval $(thefuck --alias why)

# --- COMPLETIONS ---
