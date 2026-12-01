#!/bin/bash

# IMPORTANT NOTE:  $BASH_DIR is set inside config/setup/.bashrc

# Main BASH configuration file that will be sourced by the .bashrc file.
# This file acts as the central point for sourcing all custom configurations from $BASH_DIR directory.
# The .bashrc file will be very simple, it will only source this file.
# Example of sourcing main configuration from .bash directory. Only the following lines below will be added to .bashrc file located in the home directory.
# if [ -f "$BASH_DIR/main.sh" ]; then
# 	source "$BASH_DIR/main.sh"
# fi

# Enable debug logs (set to false to silence sourcing output)
# If DEBUG is unset or null, default to 'true'. Otherwise, keep its existing value.
# Value of $DEBUG is set with "reload_shell()" when we
: "${DEBUG:=true}"
if [[ $DEBUG == true ]]; then
    # echo "🐞🐞🐞 Debug mode enabled. Sourcing ~/.bashrc... 🐞🐞🐞"
    echo "🐞🐞🐞 Debug mode enabled. Sourcing main bash file: $BASH_DIR/main.sh 🐞🐞🐞"
fi

# Check if shell is running interactively
# $- is a string containing current shell options (i = interactive shell)
# != means "not equal to"
# *i* checks if 'i' appears anywhere in the string
# && means "and" - only execute the next command if the previous one is true
# return exits the script if shell is non-interactive
[[ $- != *i* ]] && return

# Where saved tool output and the file list below live (see functions/startup-cache.sh).
# Safe to delete at any time -- or run `reload --rebuild` -- and everything is simply rebuilt.
: "${BASH_REPO_CACHE:=${XDG_CACHE_HOME:-$HOME/.cache}/bash-repo}"

# =====================================================================================
# File list: which .sh files to source -- without starting `find` six times per shell
# =====================================================================================
# Starting `find` costs ~40 ms on Windows, and it used to run once per folder below (~250 ms).
# The list only changes when a .sh file is ADDED, REMOVED or RENAMED, and each of those updates the
# timestamp of the folder it's in. So `find` runs once, the list is saved together with every folder
# in it, and it's reused until one of those folders is newer than the saved list (or a folder is gone).
# Editing a file's CONTENTS never needs a rebuild: every file is still sourced from disk each time.
# One list per repo location ($BASH_DIR), so a worktree or x-run-all-tests-bash-repo.sh never shares yours.
# Sets the globals _BR_FILES (in find's order, same as before) and _BR_DIRS.
_bash_repo_file_list() {
    local list="$BASH_REPO_CACHE/files-${BASH_DIR//[^A-Za-z0-9]/_}.sh" d stale=""
    local -a roots=("$BASH_DIR"/{config,env,functions,aliases,completions,tools})
    _BR_FILES=()
    _BR_DIRS=()

    # Saved list: plain assignments (not `declare`), so sourcing it here sets the globals.
    if [[ -s $list ]] && source "$list" && ((${#_BR_DIRS[@]})); then
        for d in "${_BR_DIRS[@]}"; do
            if [[ ! -d $d || $d -nt $list ]]; then
                stale=1
                break
            fi
        done
    else
        stale=1
    fi
    [[ -z $stale ]] && return 0

    # Rebuild: -print0 + mapfile -d '' keeps paths with spaces or odd characters intact.
    mapfile -d '' _BR_FILES < <(find "${roots[@]}" -type f -name "*.sh" -print0 2> /dev/null)
    mapfile -d '' _BR_DIRS < <(find "${roots[@]}" -type d -print0 2> /dev/null)
    mkdir -p "$BASH_REPO_CACHE" 2> /dev/null || return 0
    {
        printf '_BR_FILES=('
        printf '%q ' "${_BR_FILES[@]}"
        printf ')\n_BR_DIRS=('
        printf '%q ' "${_BR_DIRS[@]}"
        printf ')\n'
    } > "$list.$$.tmp" 2> /dev/null && mv -f "$list.$$.tmp" "$list" 2> /dev/null
    return 0
}
_bash_repo_file_list

# =====================================================================================
# Helper: safely source all '.sh' files under a directory and its sub-directories
# Arguments:
#   $1 = label (used for debug messages: env/functions/aliases/completions/tools)
#   $2 = base directory to search within
# =====================================================================================
source_sh_files() {
    local label="$1" # Label used to indicate source type (e.g., "env")
    local dir="$2"   # Directory path to search for .sh files

    # Define exclusion lists (filenames and directory names to skip)
    # filenames to exclude. This will exclude irrespective of the directory, unlike EXCLUDE_FILES_BY_DIR
    # setup_oh_my_posh.sh: sourced explicitly further down (after completions, where the prompt hook
    # has to be installed) -- letting the config/ sweep pick it up too ran `oh-my-posh init` twice.
    local EXCLUDE_FILES=("setup_oh_my_posh.sh")
    # local EXCLUDE_FILES=("aws.sh" "docker.sh")              # filenames to exclude

    local EXCLUDE_DIRS=("text-processing" "system") # DIRECTORY/FOLDER names to exclude (anywhere in path)

    # === ASSOCIATIVE ARRAY: key = folder name, value = filenames to exclude within that folder only ===
    # This only excludes files (values) in specific directories (keys)
    # e.g., EXCLUDE_FILES_BY_DIR["dev"]="local.sh secrets.sh"
    declare -A EXCLUDE_FILES_BY_DIR
    # EXCLUDE_FILES_BY_DIR["containers"]="docker.sh kubernetes.sh"
    # EXCLUDE_FILES_BY_DIR["file-management"]="ripgrep.sh"

    # Walk the saved file list (_bash_repo_file_list, above) and keep the files under $dir.
    # The list is in the same order `find "$dir"` used to produce, so files load in the same order.
    # `[[ -f $file ]]` skips a file deleted since the list was saved (normally the list notices first).
    for file in "${_BR_FILES[@]}"; do
        [[ $file == "$dir"/* && -f $file ]] || continue

        # Pure Bash way to get the filename
        # ${file##*/} → Remove everything up to and including the last `/`
        # Example:
        #   file="/home/user/.bash/functions/aws.sh"
        #   filename="${file##*/}" → "aws.sh"
        # Equivalent to: basename "$file" — but faster!
        local filename="${file##*/}"

        # Extract just the immediate parent directory
        # ${file%/*} → Remove the shortest match of '/*' from the end (the filename part)
        # Example:
        #   file="/home/user/.bash/functions/aws.sh"
        #   parent_dir="${file%/*}" → "/home/user/.bash/functions"
        local parent_dir="${file%/*}" # Strip filename → gives directory path
        # ${parent_dir##*/} → Remove everything up to and including the last `/`
        # Example:
        #   parent_dir="/home/user/.bash/functions"
        #   folder="${parent_dir##*/}" → "functions"
        # This gives you just the last folder in the path
        # Equivalent to: basename "$(dirname "$file")" — but much faster!
        local folder="${parent_dir##*/}" # Strip everything up to last slash → parent dir

        # Check if the file should be excluded by filename
        for excluded_file in "${EXCLUDE_FILES[@]}"; do
            [[ "$filename" == "$excluded_file" ]] && continue 2
        done

        # Check if any part of the file path matches excluded directories
        for exclude_dir in "${EXCLUDE_DIRS[@]}"; do
            [[ "$file" == *"/$exclude_dir/"* ]] && continue 2
        done

        # === Skip specific files from certain directories ===
        # This allows you to specify, for example:
        #   EXCLUDE_FILES_BY_DIR["development"]="local.sh secrets.sh"
        # So that only those files are excluded in the 'development' folder, but NOT in other folders.

        # Check if the current folder has any file-specific exclusions
        # - `-n` tests whether the value is non-empty (i.e., there are exclusions defined for this folder)
        # - `${EXCLUDE_FILES_BY_DIR[$folder]}` retrieves the space-separated list of filenames to exclude for that folder
        if [[ -n "${EXCLUDE_FILES_BY_DIR[$folder]}" ]]; then

            # Loop over each filename specified for exclusion in that specific folder
            # - `excluded_file` takes each file name in the list (e.g., "local.sh", "secrets.sh")
            # - `${EXCLUDE_FILES_BY_DIR[$folder]}` is split into individual filenames automatically
            for excluded_file in ${EXCLUDE_FILES_BY_DIR[$folder]}; do

                # If the current file’s name matches any excluded_file filename, skip the outer loop iteration
                # - `continue 2` tells Bash to skip this file and jump back to the next iteration of the *outer* loop (not just this inner loop)
                [[ "$filename" == "$excluded_file" ]] && continue 2

            done
        fi

        # If debugging is enabled, print the file being sourced
        # [[ $DEBUG == true ]] && echo "Sourcing [${label} (${folder}/${filename})]: $file"
        [[ $DEBUG == true ]] && printf "Sourcing [%s (%s/%s)]: %s\n" "$label" "$folder" "$filename" "$file"

        # Source the file into the current shell (not a subshell)
        source "$file"
    done
}

# ======================================================================
# Source all scripts in config (custom keybinds, etc.)
# ======================================================================
source_sh_files "Config (Custom Keybinds)" "$BASH_DIR/config"
echo ""

# ===================================================================
# Source scripts in order (except excluded files or directories):
# Order: env → functions → aliases → completions → plugins
# ===================================================================
source_sh_files "env" "$BASH_DIR/env"
echo ""

# !! IMPORTANT: FUNCTIONS MUST BE BE SOURCED BEFORE ALIASES (SOME ALIASES WILL DEPEND ON THEM) !!
source_sh_files "functions" "$BASH_DIR/functions"
echo ""

source_sh_files "aliases" "$BASH_DIR/aliases"
echo ""

source_sh_files "completions" "$BASH_DIR/completions"
echo ""

# Add the scripts folders to PATH, so the scripts directly inside them run by filename
# (e.g. x-run-all-tests-bash-repo.sh in tests/). Other subfolders are reached through the `x` picker.
# path_prepend (env/path.sh) keeps exactly one copy on PATH, so a reload doesn't add it again.
path_prepend "$BASH_DIR/scripts/tests"
path_prepend "$BASH_DIR/scripts"

# Source local machine-specific settings
# These settings shouldn't be in version control
# if [ -f file ]: tests if the file exists and is a regular file
# then: begins the block of code to execute if the test is true
# fi: ends the if block
if [ -f ~/.bash_local ]; then
    source ~/.bash_local
fi

# Source Theme Configuration
# Install and Setup Oh My Posh (Custom Prompt Tool to add themes to the terminal)
# Check if 'setup_oh_my_posh.sh' file exists. If it does, source it.
SETUP_THEME_SCRIPT="$BASH_DIR/config/themes/oh-my-posh/setup_oh_my_posh.sh"
if [ -f "$SETUP_THEME_SCRIPT" ]; then
    # Same debug line source_sh_files prints, so verbose reloads still list this file -- and
    # x-run-all-tests-bash-repo.sh, which builds its file list from these lines, still runs its @check lines.
    [[ $DEBUG == true ]] && printf "Sourcing [%s (%s/%s)]: %s\n" "Theme" "oh-my-posh" "setup_oh_my_posh.sh" "$SETUP_THEME_SCRIPT"
    source "$SETUP_THEME_SCRIPT"
else
    # echo -e "⚠️ Warning: '$SETUP_THEME_SCRIPT' not found! Please check your installation.\n"
    #\e[31 - sets text to red color. \e[0m resets the color to default
    echo -e "\e[31m⚠️  Warning: '$SETUP_THEME_SCRIPT' not found! Please check your installation.\e[0m ⚠️\n"
fi

# ======================================================================
# Source all scripts in tools (except excluded files or directories)
# ======================================================================
# Previous name for tools: Plugin /Tool / Module / Package
source_sh_files "Tools: CLI Tools Config Files" "$BASH_DIR/tools"
echo ""

# Run fastfetch when a new interactive shell starts -- but not on a reload (src / r / reload) of a
# shell that already showed it. _BASH_REPO_LOADED is set at the very end of this file and is NOT
# exported, so every new shell (including one started from this one) still shows it.
if [[ -z ${_BASH_REPO_LOADED:-} ]] && command -v fastfetch > /dev/null 2>&1; then
    fastfetch
    echo ""
fi

# Reminder (verbose mode only, so `reload -s` stays silent): how to check that everything still works.
# \e[2m = dim, \e[0m = reset. The script lives in scripts/tests/, so it is on PATH and shows up in the `x` picker.
if [[ $DEBUG == true ]]; then
    printf '\e[2mTo check everything still works, run x and pick x-run-all-tests-bash-repo.sh (or just type its name). It takes ~15 s and checks syntax + shellcheck, clean load and reload, cd aliases, and each tool.\e[0m\n'
fi

# Marks this shell as loaded, so the next source of this file knows it's a reload (see fastfetch above).
_BASH_REPO_LOADED=1
