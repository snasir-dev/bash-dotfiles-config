#!/bin/bash

# @requires: QuickLook
# @check: on_path_once "$QUICKLOOK_UNIX_PATH"
# @check: [[ $QUICKLOOK_UNIX_PATH == "$(cygpath -u "$LOCALAPPDATA/Programs/QuickLook")" ]]   # the pure-bash conversion matches cygpath
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# QuickLook - Windows file preview: select a file in File Explorer and press SPACE to preview it.
# Github: https://github.com/QL-Win/QuickLook
# Installed in: C:\Users\Syed\AppData\Local\Programs\QuickLook   ($LOCALAPPDATA/Programs/QuickLook)

# --- ENVIRONMENT VARIABLES ---

# Put QuickLook's folder on PATH so `QuickLook` runs by name. PATH takes the DIRECTORY that holds the
# .exe, not the .exe itself. path_prepend (env/path.sh) keeps exactly one copy, however often this
# file is re-sourced.
# Windows path -> Unix path in pure bash: `cygpath -u` gives the same result, but starting it costs
# ~20 ms on every shell start. "C:\Users\..." -> "C:/Users/..." -> "/c/Users/...".
_ql_path="${LOCALAPPDATA//\\//}"
if [[ $_ql_path =~ ^([A-Za-z]):(.*)$ ]]; then
    _ql_path="/${BASH_REMATCH[1],,}${BASH_REMATCH[2]}"
fi
QUICKLOOK_UNIX_PATH="$_ql_path/Programs/QuickLook"
unset _ql_path
path_prepend "$QUICKLOOK_UNIX_PATH"

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
