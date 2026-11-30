#!/bin/bash

# @check: declare -F path_prepend > /dev/null
# @check: PATH="/a:/x:/b:/x:/x"; path_prepend /x; [[ $PATH == "/x:/a:/b" ]]   # an already-duplicated PATH ends up with exactly one copy, at the front
# @check: [[ ":$PATH:" == *":$BASH_DIR/BASH_SCRIPTS:"* && ":$PATH:" == *":$QUICKLOOK_UNIX_PATH:"* ]]
# @check: [[ -z $(tr ':' '\n' <<< "$PATH" | grep -Fx -e "$BASH_DIR/BASH_SCRIPTS" -e "$QUICKLOOK_UNIX_PATH" | sort | uniq -d) ]]   # reload must not duplicate them
# @check: [[ $QUICKLOOK_UNIX_PATH == "$(cygpath -u "$LOCALAPPDATA/Programs/QuickLook")" ]]   # the pure-bash conversion matches cygpath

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

# ========= MY EXAMPLE =============
# My Example:
# Add the oh-my-posh executable to our $PATH in bash so it properly recognizes the 'oh-my-posh' command. To verify oh-my-posh command is working run command 'oh-my-posh version'
# export PATH="$PATH:/c/Users/Syed/AppData/Local/Programs/oh-my-posh/bin"
# ===================================

# ------ QuickLook - Windows File Preview Tool --------
# $FILE_PATH_TO_EXE

# Append directory to path
# $LOCALAPPDATA = C:\Users\Syed\AppData\Local
# Quicklook is installed in C:\Users\Syed\AppData\Local\Programs\QuickLook
# Windows path -> Unix path in pure bash: `cygpath -u` gives the same result, but starting it costs
# ~20 ms on every shell start. "C:\Users\..." -> "C:/Users/..." -> "/c/Users/...".
_ql_path="${LOCALAPPDATA//\\//}"
if [[ $_ql_path =~ ^([A-Za-z]):(.*)$ ]]; then
    _ql_path="/${BASH_REMATCH[1],,}${BASH_REMATCH[2]}"
fi
QUICKLOOK_UNIX_PATH="$_ql_path/Programs/QuickLook"
unset _ql_path
path_prepend "$QUICKLOOK_UNIX_PATH"

# # Can also easily do $LOCALAPPDATA/Programs/QuickLook:$PATH
# # The shell is smart enough to correctly interpret the "mixed-style" path that results. It understands that $LOCALAPPDATA contains a Windows path (C:\Users\Syed\AppData\Local) and can correctly combine it with the Unix-style forward slash (/) you use for the rest of the path
# # It would just put the windows path when you would do echo $PATH. Would look like "C:\Users\Syed\AppData\Local/Programs/QuickLook"
# export PATH="$LOCALAPPDATA/Programs/QuickLook:$PATH"
