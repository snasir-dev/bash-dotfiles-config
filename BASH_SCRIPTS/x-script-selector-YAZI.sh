#!/bin/bash

# Have added this script to PATH. Can directly call it by stating "x-script-selector-YAZI".
# Aliased/wrapped in aliases/aliases.sh as x-script-selector-yazi / yscripts / xy / XY.

# YAZI-based alternative to x-script-selector.sh: browses bash functions
# (functions/*.sh), standalone scripts (BASH_SCRIPTS/**/*.sh), AND your
# command history ("Command History" -- see BASH_SCRIPTS/yazi-selector/
# build-history.sh) in one Yazi session, using your normal ~/.config/yazi
# keybinds -- no separate Yazi config. Selecting an item (your normal
# "enter" key) opens an action menu instead of blindly running it: execute /
# execute with arguments / open in VS Code for functions & scripts; execute /
# edit & insert into prompt / cd to recorded directory & run / open the raw
# history log in VS Code for a history entry. (Print name / print path /
# copy path were dropped -- Yazi's own default "c" copy submenu already
# covers those.)
#
# Two ways to invoke it, via aliases/aliases.sh:
#   - typed "xy" (x-script-selector-yazi):        runs the selection immediately.
#   - Alt+G (x-script-selector-yazi-insert):       INSERTS it at your cursor
#     instead -- see BASH_SELECTOR_INSERT below and config/bash_keybinds.sh.
#
# See BASH_SCRIPTS/yazi-selector/ for the cache builder (build-index.sh), the
# plugin source (bash-selector-plugin/main.lua), the hover-description/
# linemode source (init-snippet.lua), and descriptions.json -- the file to
# edit when adding or describing entries. Both Lua files are SYMLINKED (not
# copied) into ~/.config/yazi/ -- ~/.config/yazi/plugins/bash-selector.yazi/
# and ~/.config/yazi/bash-selector-ui.lua (dofile'd by init.lua's stub, see
# that file) both point straight back here. That symlink is created ONCE per
# machine by @create-symlinks.ps1 in the DOTFILES/shared-resources repo, not
# by this script -- see its own header comment for the "BASH" entry, which
# these two follow. (Before this, the installed copies were `cp`'d fresh on
# every `xy` run, which meant editing this plugin required a SECOND commit
# in that other repo to check in the regenerated copy, every single time.)
#
# Usage: x-script-selector-YAZI.sh [--rebuild]
#   --rebuild   force the cache to regenerate even if nothing looks stale.

# Shortens a realpath for display in the "what just ran" banner (see
# _bash_selector_banner() below): strips the $BASH_DIR/ prefix so repo files
# show as "functions/foo.sh" instead of a full Windows path, else collapses
# $HOME to "~". Functions additionally get ":$line" appended (scripts are
# always cached at line 1, so it'd be pure noise there).
_bash_selector_display_path() {
    local kind="$1" realpath="$2" line="$3"
    local shortened="$realpath"
    if [[ -n "$BASH_DIR" && "$shortened" == "$BASH_DIR"/* ]]; then
        shortened="${shortened#"$BASH_DIR"/}"
    elif [[ -n "$HOME" && "$shortened" == "$HOME"/* ]]; then
        # shellcheck disable=SC2088  # a literal "~/" is wanted here: this string is only displayed, never used as a path
        shortened="~/${shortened#"$HOME"/}"
    fi
    [[ "$kind" == "functions" ]] && shortened="$shortened:$line"
    printf '%s' "$shortened"
}

# Prints a compact "what's about to run" banner immediately before a
# function/script/history selection executes, so scrollback always makes
# clear WHICH command produced the output that follows it. This is the
# whole point: short, similar-looking path-jump functions/abbreviations are
# otherwise indistinguishable after the fact -- and a bare `cd`-style
# function prints NOTHING of its own, so without this the scrollback record
# is just a blank prompt.
#
# Colors are defined LOCALLY, not sourced from tools/development/git.sh's
# BOLD_ORANGE: `xy` invokes this script BY PATH (aliases.sh), so it runs as
# a fresh, non-interactive bash subprocess that never sees anything only
# exported to interactive shells. Same pattern as function_list_all_table()
# in functions/_general-functions.sh ("Color definitions matching git.sh
# styling"). Respects NO_COLOR (see env/env.sh's interactive-shell guard)
# and falls back to plain text when stdout isn't a terminal.
#
# Args: label display meta_label meta_value desc
#   label        "Function" / "Script" / "History"
#   display      the exact callable text about to run (typed args included)
#   meta_label   "Path" or "Dir" -- pass "" (with meta_value "") to omit the row
#   meta_value   the already-shortened path/dir value
#   desc         one-line description, or "" to omit the Desc: row
_bash_selector_banner() {
    local label="$1" display="$2" meta_label="$3" meta_value="$4" desc="$5"

    local BOLD_ORANGE DIM RESET
    if [[ -n "$NO_COLOR" || ! -t 1 ]]; then
        BOLD_ORANGE=""
        DIM=""
        RESET=""
    else
        BOLD_ORANGE='\033[1;38;2;249;179;0m' # matches tools/development/git.sh's BOLD_ORANGE
        DIM='\033[2m'
        RESET='\033[0m'
    fi

    # Repeat-character rule via `printf '─%.0s' {1..N}`, same technique
    # build-index.sh:202 uses for its own 60-char '=' separator.
    local rule
    rule="── xy · x-script-selector-YAZI $(printf '─%.0s' {1..28})"

    echo -e "\n${DIM}${rule}${RESET}"
    echo -e "${BOLD_ORANGE}$(printf '%-11s' "${label}:")${RESET}${display}"
    if [[ -n "$meta_label" && -n "$meta_value" ]]; then
        echo -e "${BOLD_ORANGE}$(printf '%-11s' "${meta_label}:")${RESET}${DIM}${meta_value}${RESET}"
    fi
    if [[ -n "$desc" ]]; then
        echo -e "${BOLD_ORANGE}$(printf '%-11s' "Desc:")${RESET}${DIM}${desc}${RESET}"
    fi
    echo -e "${BOLD_ORANGE}$(printf '%-11s' "Output:")${RESET}"
}

x-script-selector-YAZI() {
    local sel_dir="$BASH_DIR/BASH_SCRIPTS/yazi-selector"
    local cache="$HOME/.cache/bash-selector"
    local yazi_home="${YAZI_CONFIG_HOME:-$HOME/.config/yazi}"
    local plug_src="$sel_dir/bash-selector-plugin/main.lua"
    local plug_dst="$yazi_home/plugins/bash-selector.yazi"
    local ui_src="$sel_dir/init-snippet.lua"
    local ui_dst="$yazi_home/bash-selector-ui.lua"

    if [[ ! -f "$sel_dir/descriptions.json" ]]; then
        echo "❌ Error: selector directory not found at '$sel_dir'" >&2
        return 1
    fi

    # $plug_dst and $ui_dst are supposed to be real symlinks straight back
    # into this repo -- set up ONCE per machine by @create-symlinks.ps1 in
    # the DOTFILES/shared-resources repo (its "BASH" $Links entry is the
    # template these two follow), NOT by this script. This is just a sanity
    # check so a missing link fails with a clear message here instead of
    # Yazi silently not finding the plugin.
    if [[ ! -e "$plug_dst" ]]; then
        echo "⚠️  Warning: $plug_dst is missing -- run @create-symlinks.ps1 (should symlink to $(dirname "$plug_src"))." >&2
    fi
    if [[ ! -e "$ui_dst" ]]; then
        echo "⚠️  Warning: $ui_dst is missing -- run @create-symlinks.ps1 (should symlink to $ui_src)." >&2
    fi

    # shellcheck source=yazi-selector/build-index.sh
    source "$sel_dir/build-index.sh" "$1" # forwards --rebuild if given

    mkdir -p "$cache"
    local out="$cache/.out"
    : > "$out"

    # Env vars are only set for this one command, so nothing leaks into the
    # calling shell -- the plugin (same process tree) reads them via getenv.
    # BASH_SELECTOR_BASH/_HISTORY_SCRIPT: Yazi is a native Windows binary, so
    # the plugin needs Windows-style paths (via `cygpath -w`) to shell out to
    # bash.exe and run build-history.sh when "Command History" is entered --
    # see bash-selector-plugin/main.lua's entry() and build-history.sh's own header for why
    # that's a real, felt wait, not instant.
    BASH_SELECTOR_OUT="$out" BASH_SELECTOR_CACHE="$cache" \
        BASH_SELECTOR_BASH="$(cygpath -w "$(command -v bash)")" \
        BASH_SELECTOR_HISTORY_SCRIPT="$(cygpath -w "$sel_dir/build-history.sh")" \
        command yazi "$cache/tree"

    if [[ ! -s "$out" ]]; then
        echo "🚫 Nothing selected."
        return 0
    fi

    local action kind invoke realpath line desc params
    {
        read -r action
        read -r kind
        read -r invoke
        read -r realpath
        read -r line
        read -r desc
        read -r params
    } < "$out"

    # `kind` (not `realpath`) is the right emptiness check here: a history
    # entry legitimately CAN have an empty realpath (recorded cwd), when the
    # command was seeded from ~/.bash_history before any directory was ever
    # logged for it -- but `kind` is only ever empty when nothing was
    # actually resolved (ya.which cancelled, or $out never got written).
    if [[ -z "$kind" ]]; then
        echo "❌ Error: selector produced no usable selection." >&2
        return 1
    fi

    # History entries carry their command text ESCAPED (backslash/newline/
    # tab -- see bash-history-log.sh) in `invoke`, exactly as it sits in
    # history.tsv and history.lua. Decode it HERE, once, in the one place
    # every history action (exec/insert/cd) needs it -- NOT via `printf %b`
    # or sequential sed/gsub passes: unescaping \\, \n, \t as three SEPARATE
    # global substitutions is ambiguous whenever a literal backslash in the
    # original command precedes an 'n' or 't' (e.g. `printf "\n"`,
    # `sed 's/\t/ /'`) -- a later pass can't tell "backslash that came from
    # doubling an original backslash" apart from "backslash that starts a
    # still-unprocessed \n/\t marker". A single left-to-right scan (below)
    # doesn't have that ambiguity: once it consumes a `\\` pair as one
    # literal backslash, it never re-examines the second byte of that pair.
    # (Verified against printf/sed-style adversarial cases -- see
    # build-history.sh's identical decoder for the full write-up.)
    if [[ "$kind" == "history" ]]; then
        invoke=$(awk '
            function unescape(s,    out, i, c, nc, n) {
                out = ""
                n = length(s)
                i = 1
                while (i <= n) {
                    c = substr(s, i, 1)
                    if (c == "\\" && i < n) {
                        nc = substr(s, i + 1, 1)
                        if (nc == "n") { out = out "\n"; i += 2; continue }
                        if (nc == "t") { out = out "\t"; i += 2; continue }
                        if (nc == "\\") { out = out "\\"; i += 2; continue }
                        out = out c
                        i += 1
                        continue
                    }
                    out = out c
                    i += 1
                }
                return out
            }
            { printf "%s", unescape($0) }
        ' <<< "$invoke")
    fi

    case "$action" in
        code)
            code -g "$realpath:$line"
            ;;
        open-log)
            # kind=history only. Opens the RAW log every Recent/Frequent
            # entry is generated from -- not the cache tree you're currently
            # browsing (that's disposable, rebuilt from this on every
            # rebuild), and not anything in this repo either (it's per-
            # machine data, deliberately not version-controlled). See
            # tools/shell-utility-and-system/bash-history-log.sh for the
            # writer.
            local hist_log="$HOME/.local/share/bash-history/history.tsv"
            if [[ -f "$hist_log" ]]; then
                code -g "$hist_log"
            else
                code "$HOME/.local/share/bash-history"
            fi
            ;;
        cd)
            # kind=history only (see bash-selector-plugin/main.lua's ACTIONS_HISTORY).
            local cmd="cd \"$realpath\" 2>/dev/null; $invoke"
            # Banner skipped under Alt+G (BASH_SELECTOR_INSERT): this action
            # is reachable from the insert widget too, and printing here would
            # corrupt the prompt-line splice x-script-selector-yazi-insert()
            # builds from $BASH_SELECTOR_CMD's contents (see aliases.sh).
            if [[ -z "$BASH_SELECTOR_INSERT" ]]; then
                _bash_selector_banner "History" "$invoke" "Dir" \
                    "$(_bash_selector_display_path "history" "$realpath" "$line")" ""
            fi
            if [[ -n "$BASH_SELECTOR_CMD" ]]; then
                printf '%s\n' "$cmd" > "$BASH_SELECTOR_CMD"
            else
                eval "$cmd"
            fi
            ;;
        insert)
            # kind=history only -- land it at your cursor, editable, and
            # NEVER auto-run, regardless of how `xy` was invoked (unlike
            # exec/args below, whose insert-vs-run split depends on
            # BASH_SELECTOR_INSERT / which alias launched the selector).
            if [[ -n "$BASH_SELECTOR_INSERT" ]]; then
                # Alt+G: the outer wrapper (x-script-selector-yazi-insert in
                # aliases.sh) places $BASH_SELECTOR_CMD's content at
                # READLINE_POINT for us -- nothing more to do here.
                [[ -n "$BASH_SELECTOR_CMD" ]] && printf '%s' "$invoke" > "$BASH_SELECTOR_CMD"
            else
                # Plain `xy`: this runs as a child process the wrapper only
                # `source`s the RESULT of, not an interactive bind -x context
                # -- there's no READLINE_LINE to manipulate from here. `read
                # -e -i` pre-fills an editable line instead (bash 4+), giving
                # the same "land it, keep typing, Enter when ready" feel as
                # fzf's Ctrl-R.
                local edited
                read -r -e -i "$invoke" -p "▶  " edited
                if [[ -n "$BASH_SELECTOR_CMD" ]]; then
                    printf '%s\n' "$edited" > "$BASH_SELECTOR_CMD"
                else
                    eval "$edited"
                fi
            fi
            ;;
        exec | args)
            local cmd
            if [[ -n "$BASH_SELECTOR_INSERT" ]]; then
                # Insert-widget mode (x-script-selector-yazi-insert in aliases.sh):
                # functions are already defined in any normal interactive shell, so
                # just insert the bare callable text -- no source-preamble, nothing
                # ugly ends up on the user's prompt line to edit around.
                if [[ "$kind" == "functions" || "$kind" == "history" ]]; then
                    cmd="$invoke"
                else
                    cmd="\"$realpath\""
                fi
                [[ "$action" == "args" ]] && cmd="$cmd "
            else
                local display
                if [[ "$kind" == "functions" ]]; then
                    cmd="source \"$realpath\" >/dev/null 2>&1; $invoke"
                    display="$invoke"
                elif [[ "$kind" == "history" ]]; then
                    cmd="$invoke"
                    display="$invoke"
                else
                    cmd="\"$realpath\""
                    display="$(basename "$realpath")"
                fi
                if [[ "$action" == "args" ]]; then
                    local extra prompt_text
                    prompt_text="${invoke:-$(basename "$realpath")}"
                    # Params hint (from descriptions.json, via index.lua) prints
                    # as its OWN plain informational line -- NOT appended into
                    # the read -p prompt itself. Folding it into the prompt
                    # ("▶  largest  [count=10]  ▶ ") read as a second command
                    # to retype in full, so typing just the arg (e.g. "10")
                    # after it actually typed "largest 10" -- doubling the
                    # function name into the command. The prompt below is
                    # therefore byte-identical to what it always was: cursor
                    # lands right after the name, type only the argument.
                    if [[ -n "$params" ]]; then
                        local BOLD_ORANGE DIM RESET
                        if [[ -n "$NO_COLOR" || ! -t 1 ]]; then
                            BOLD_ORANGE=""
                            DIM=""
                            RESET=""
                        else
                            BOLD_ORANGE='\033[1;38;2;249;179;0m' # matches tools/development/git.sh's BOLD_ORANGE
                            DIM='\033[2m'
                            RESET='\033[0m'
                        fi
                        echo -e "${BOLD_ORANGE}Params:${RESET} ${DIM}${params}${RESET}"
                    fi
                    read -r -e -p "▶  $prompt_text " extra
                    if [[ -n "$extra" ]]; then
                        cmd="$cmd $extra"
                        display="$display $extra"
                    fi
                fi

                # "What just ran" banner -- see _bash_selector_banner() above.
                # History carries no source path/description of its own (raw
                # history has neither), so both rows are simply omitted there.
                local label
                case "$kind" in
                    functions) label="Function" ;;
                    history) label="History" ;;
                    *) label="Script" ;;
                esac
                if [[ "$kind" == "history" ]]; then
                    _bash_selector_banner "$label" "$display" "" "" ""
                else
                    _bash_selector_banner "$label" "$display" "Path" \
                        "$(_bash_selector_display_path "$kind" "$realpath" "$line")" "$desc"
                fi
            fi
            if [[ -n "$BASH_SELECTOR_CMD" ]]; then
                # Wrapper (aliases.sh) will `source` this in the CURRENT shell,
                # so cd/env changes made by the command actually stick.
                printf '%s\n' "$cmd" > "$BASH_SELECTOR_CMD"
            else
                # Standalone fallback: no wrapper is sourcing our output, so
                # just run it here (any `cd`/env changes won't persist).
                eval "$cmd"
            fi
            ;;
        *)
            echo "❌ Error: unknown action '$action'." >&2
            return 1
            ;;
    esac
}

# CALL FUNCTION
x-script-selector-YAZI "$@"
