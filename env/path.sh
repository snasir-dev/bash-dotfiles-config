#!/bin/bash

# @check: declare -F path_prepend > /dev/null
# @check: path_prepend_keeps_one_copy_at_front
# @check: on_path_once "$BASH_DIR/scripts" "$BASH_DIR/scripts/tests"
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# ======================================================================
# path_prepend <dir> - THE way every file in this repo adds to PATH
# ======================================================================
# Removes EVERY existing copy of <dir> from PATH, then puts one copy at the FRONT -- so afterwards
# PATH holds <dir> exactly once, no matter how many copies it started with.
# Why: every file here is re-sourced on each reload (src / r / reload), so a plain
# `export PATH="<dir>:$PATH"` added one MORE copy of <dir> per reload, and PATH kept growing.
# Why "remove, then add" and not just "skip if present": a shell also INHERITS PATH from whatever
# started it -- a terminal reloaded before this fix, or VS Code/Warp launched from one -- and those
# old copies would otherwise stay forever. Removing them makes the first reload clean it all up.
# How the match works: ":$PATH:" wraps PATH in colons, so ":<dir>:" only matches a WHOLE entry (it
# can't mistake /x/tools-extra for /x/tools), including the first and last entries. The quoted
# pattern means <dir> is matched literally. Builtins only -- no subshells, so no startup cost.
# Defined here because env/ is sourced before functions/, aliases/, tools/ and main.sh's own PATH line.
path_prepend() {
    local dir="$1" rest=":$PATH:"
    [[ -n $dir ]] || return 0
    while [[ $rest == *":$dir:"* ]]; do
        rest="${rest/":$dir:"/:}" # cut one copy (the colon on each side collapses into one)
    done
    rest="${rest#:}"
    rest="${rest%:}"
    export PATH="$dir${rest:+:$rest}"
}

# ======================================================================
# WINDOWS .EXE PROGRAMS TO ADD TO PATH - ADD PROGRAMS TO PATH
# ======================================================================

# The PATH variable is a special variable that tells your shell where to find executable programs
# IMPORTANT - You specify the DIRECTORY where the .exe is, do not need to specify the actual .exe file inside.
# Adding a directory to PATH makes the programs inside that directory runnable by name
# !!! VERY IMPORTANT - WE USE $PATH TO APPEND DIRECTORIES TO IT. MANY PROGRAMS ARE ADDED. ALTERING ENTIRE VALUE WILL BE CATASTROPHIC !!!

# EXAMPLE OF ADDING COMMANDS TO PATH
# export PATH="$PATH:/path/to/your/command"
# Example: export PATH="$PATH:/c/Program Files/Git/bin"

# A TOOL's PATH entry lives in that tool's own file under tools/, added with path_prepend -- see
# tools/development/dotnet.sh and tools/file-management/quicklook.sh. This file keeps path_prepend
# itself; main.sh adds the scripts/ folders.
