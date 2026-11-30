#!/bin/bash

# @check: declare -F prompt_command_remove > /dev/null
# @check: PROMPT_COMMAND=("a;x" x "x;b" "history -a" "c;history -a;d" "xx;x;x"); prompt_command_remove x; prompt_command_remove "history -a"; [[ $(declare -p PROMPT_COMMAND) == 'declare -a PROMPT_COMMAND=([0]="a" [1]="b" [2]="c;d" [3]="xx")' ]]

# ======= PROMPT_COMMAND HELPERS =======

# prompt_command_remove <hook>
# Removes every copy of <hook> from PROMPT_COMMAND, so the file that installs <hook> can call this
# first and then install it again -- making a reload (src / r / reload) leave exactly ONE copy.
#
# Why it's needed: reload re-sources every file, and an installer that only appends (or whose
# "already installed?" check gets fooled) adds one more copy per reload. Each copy runs on EVERY
# prompt -- e.g. oh-my-posh re-rendered the prompt N+1 times after N reloads.
#
# What counts as a copy: a whole PROMPT_COMMAND element equal to <hook>, OR a `;`-separated piece
# of an element. zoxide, for instance, merges itself into element [0] as "__zoxide_hook;_omp_hook".
# Elements left empty are dropped; everything else (VS Code's, Warp's or anyone else's hooks) is
# kept exactly as it was. Builtins only -- no subshells, so it costs nothing at startup.
prompt_command_remove() {
    local hook="$1" entry e
    local -a kept=()
    [[ -n $hook && ${#PROMPT_COMMAND[@]} -gt 0 ]] || return 0

    for entry in "${PROMPT_COMMAND[@]}"; do
        # Pad with `;` on both sides so a piece at the start/end looks like one in the middle,
        # then cut ";<hook>;" until none is left. The quoted pattern means <hook> is matched literally.
        e=";$entry;"
        while [[ $e == *";$hook;"* ]]; do
            e="${e/";$hook;"/;}"
        done
        e="${e#;}"
        e="${e%;}"
        [[ -n $e ]] && kept+=("$e")
    done

    PROMPT_COMMAND=("${kept[@]}")
}
