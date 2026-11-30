#!/bin/bash

# @requires: thefuck
# @check: type fix oops why > /dev/null
# @check: [[ -s $BASH_REPO_CACHE/init/thefuck-fix.bash && -s $BASH_REPO_CACHE/init/thefuck-why.bash ]]   # served from the startup cache

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---
# fix / oops / why: `thefuck --alias <name>` PRINTS the shell function for that name. Running it starts
# Python -- ~340 ms per alias, ~1 s for all three on every shell start. So the printed text is saved
# once in the startup cache (functions/startup-cache.sh) and read back from then on: the same three
# functions, without starting Python. (Re-generated automatically when thefuck is upgraded.)
for _tf_name in fix oops why; do
    startup_cache "init/thefuck-$_tf_name.bash" -- thefuck --alias "$_tf_name" && source "$REPLY"
done
unset _tf_name

# --- COMPLETIONS ---
