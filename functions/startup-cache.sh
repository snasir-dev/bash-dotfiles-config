#!/bin/bash

# @check: declare -F startup_cache lazy_complete _lazy_complete_load > /dev/null
# @check: [[ -n $BASH_REPO_CACHE && -d $BASH_REPO_CACHE/init ]]
# @check: BASH_REPO_CACHE=$PWD/c; startup_cache t/u -- uname -s && a=$REPLY && [[ -s $a ]] && startup_cache t/u -- uname -s && [[ $REPLY == "$a" ]] && IFS= read -r k < "$a" && [[ $k == "# key: "*" | uname -s | bash $BASH_VERSION" ]]   # miss writes the file + key line, hit returns the same file
# @check: BASH_REPO_CACHE=$PWD/c; startup_cache t/u -- uname -s && startup_cache t/u -- uname -m && IFS= read -r k < "$REPLY" && [[ $k == *"| uname -m |"* ]]   # calling the tool differently regenerates it
# @check: BASH_REPO_CACHE=$PWD/c; ! startup_cache t/x -- no-such-tool-xyz && [[ -z $REPLY && ! -e $PWD/c/t/x ]]   # a missing tool: no file, no error, returns 1

# ======= STARTUP CACHE =======
# WHY: several tools hand bash their setup code by PRINTING it -- `eval "$(zoxide init bash)"`,
# `source <(kubectl completion bash)`. The text is identical every time, but getting it means
# STARTING that program, and on Windows that costs 17-340 ms (a program that does nothing: 17 ms;
# thefuck, which boots Python: 340 ms). Shell startup did that ~20 times -- most of its ~3 s.
# startup_cache runs each such command ONCE, saves what it printed, and from then on hands back the
# saved file (~0.1 ms to read). Running the text is unchanged, so the shell ends up identical.
# Only TOOL OUTPUT is cached. This repo's own .sh files are always sourced fresh from disk.
#
# A saved file is regenerated when ANY ONE of these is true:
#   1. it is missing or empty                   (first shell ever, or after `reload --rebuild`)
#   2. the tool's program file is newer than it  (the tool was upgraded)
#   3. its first line -- the key: "program path | command | bash version" -- no longer matches
#      (this repo now calls the tool differently, the tool moved, or Git Bash was upgraded)
#   4. a watched input file passed to startup_cache is newer than it (the oh-my-posh theme, say)
# CAVEAT: scoop/choco "shims" can keep their old timestamp when the tool behind them is upgraded, so
# rule 2 may not fire for those. `reload --rebuild` deletes the whole cache and settles any doubt.
# Deleting $BASH_REPO_CACHE is always safe: whatever is missing is simply rebuilt.

# main.sh sets this before anything else (its file list lives here too); this default only matters
# if this file is ever sourced on its own.
: "${BASH_REPO_CACHE:=${XDG_CACHE_HOME:-$HOME/.cache}/bash-repo}"

# _startup_cache_bin <command>
# Sets REPLY to the program file <command> runs; returns 1 if it isn't installed.
# `hash` is a builtin (no subshell) and remembers the path in BASH_CMDS. It skips names that are
# ALSO shell functions, though -- doctl and claude have wrapper functions -- so only those fall back
# to `type -P`, which needs a subshell.
_startup_cache_bin() {
    REPLY=""
    if hash "$1" 2> /dev/null && [[ -n ${BASH_CMDS[$1]:-} ]]; then
        REPLY="${BASH_CMDS[$1]}"
    elif declare -F "$1" > /dev/null; then
        REPLY=$(type -P "$1")
    fi
    [[ -n $REPLY ]]
}

# startup_cache <name> [watched-file...] -- <command> [args...]
# Sets REPLY to $BASH_REPO_CACHE/<name>, the saved output of <command>, running <command> first only
# when one of the rules above says the saved copy is out of date. Use it like this:
#     startup_cache init/zoxide.bash -- zoxide init bash && source "$REPLY"
# Returns 1 with REPLY empty when <command> isn't installed or prints nothing / fails, so the
# `&& source` simply skips that tool -- the same as the `command -v` guards this replaced.
# It hands back a path instead of sourcing it itself so the saved code runs in the caller's scope,
# exactly where the old `eval "$(...)"` ran.
startup_cache() {
    local name="$1" file key line bin out tmp dep
    local -a watched=()
    shift
    while (($#)) && [[ $1 != -- ]]; do
        watched+=("$1")
        shift
    done
    shift # the --
    REPLY=""
    (($#)) || return 1
    _startup_cache_bin "$1" || return 1
    bin="$REPLY"
    REPLY=""
    file="$BASH_REPO_CACHE/$name"
    key="# key: $bin | $* | bash $BASH_VERSION"

    # HIT -- the path almost every shell start takes. Builtins only: two file timestamps, one line read.
    if [[ -s $file && ! $bin -nt $file ]] && IFS= read -r line < "$file" && [[ $line == "$key" ]]; then
        for dep in "${watched[@]}"; do
            [[ $dep -nt $file ]] && line=""
        done
        if [[ -n $line ]]; then
            REPLY="$file"
            return 0
        fi
    fi

    # MISS -- run the tool once and save what it printed, key line first. Written to a temp file and
    # renamed into place, so a failed or interrupted run never leaves a half-written file behind.
    out=$(command "$@" 2> /dev/null) && [[ -n $out ]] || return 1
    mkdir -p "${file%/*}" || return 1
    tmp="$file.$$.tmp"
    if ! printf '%s\n%s\n' "$key" "$out" > "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    if mv -f "$tmp" "$file" 2> /dev/null; then
        REPLY="$file"
    else
        # Windows can refuse to replace a file another shell has open right now. Use our own copy
        # this once; the next shell start will save it properly.
        REPLY="$tmp"
    fi
}

# ======= LAZY TAB-COMPLETION =======
# A completion script is only needed once you press TAB, so none are loaded at startup. Each command
# gets a placeholder instead: no program is run and no PATH search happens, so it costs ~0 ms.
# The FIRST TAB on that command in a shell loads its saved completion script (startup_cache, so the
# tool itself only runs when the saved copy is out of date) and returns 124 -- bash's signal to retry
# that same TAB with the completion that was just installed. You never notice the swap.
# Not installed? The placeholder steps aside and bash's normal completion takes over.
#
# lazy_complete <command> [--alias <name>]... -- <generator command...>
#   e.g.  lazy_complete kubectl --alias k -- kubectl completion bash
#   --alias: another name (usually an alias of <command>) that should complete exactly like it.
# Re-sourcing (reload) resets everything to placeholders; the next TAB re-reads the saved file.
declare -gA _LAZY_COMPLETE_GEN=() _LAZY_COMPLETE_OWNER=()

lazy_complete() {
    local cmd="$1" a
    local -a aliases=()
    shift
    while (($#)) && [[ $1 != -- ]]; do
        if [[ $1 == --alias && -n ${2:-} ]]; then
            aliases+=("$2")
            shift
        fi
        shift
    done
    shift # the --
    (($#)) || return 1
    printf -v "_LAZY_COMPLETE_GEN[$cmd]" '%q ' "$@"
    _LAZY_COMPLETE_OWNER[$cmd]=$cmd
    for a in "${aliases[@]}"; do
        _LAZY_COMPLETE_OWNER[$a]=$cmd
    done
    complete -F _lazy_complete_load "$cmd" "${aliases[@]}"
}

# The placeholder itself. bash calls it with $1 = the command being completed.
_lazy_complete_load() {
    local owner="${_LAZY_COMPLETE_OWNER[$1]:-$1}" spec a qa
    local -a gen=()

    # Remove the placeholders for this command and its aliases first: whatever happens below, the
    # next TAB must never land here again.
    for a in "${!_LAZY_COMPLETE_OWNER[@]}"; do
        [[ ${_LAZY_COMPLETE_OWNER[$a]} == "$owner" ]] && complete -r "$a" 2> /dev/null
    done
    [[ -n ${_LAZY_COMPLETE_GEN[$owner]:-} ]] || return 124
    eval "gen=(${_LAZY_COMPLETE_GEN[$owner]})"

    # Not installed, or the generator failed: retry with bash's default completion, no error shown.
    startup_cache "completions/$owner.bash" -- "${gen[@]}" || return 124
    # shellcheck disable=SC1090
    source "$REPLY"

    # Aliases complete exactly like their command: copy the spec the script just installed and swap
    # its last word (the command name) for the alias.
    spec=$(complete -p "$owner" 2> /dev/null) || return 124
    for a in "${!_LAZY_COMPLETE_OWNER[@]}"; do
        if [[ $a != "$owner" && ${_LAZY_COMPLETE_OWNER[$a]} == "$owner" ]]; then
            printf -v qa '%q' "$a"
            eval "${spec% *} $qa"
        fi
    done
    return 124
}
