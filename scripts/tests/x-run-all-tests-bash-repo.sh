#!/bin/bash

# x-run-all-tests-bash-repo.sh -- "does this whole repo still work?" in one command (~15 s).
#
# USAGE:  x-run-all-tests-bash-repo.sh             static + shell load + per-file checks
#         x-run-all-tests-bash-repo.sh --static    syntax + shellcheck only (a few seconds, no shell is started)
#         x-run-all-tests-bash-repo.sh --helpers   list the named checks @check lines can use, and what each checks
# ENV:    BASH_TEST_BUDGET_MS         max cold-load time in ms, empty cache (default 5000; ~3000 measured)
#         BASH_TEST_RELOAD_BUDGET_MS  max reload time in ms, warm cache     (default 1000; ~300 measured)
#         BASH_TEST_TIMEOUT           seconds before the child shell is killed (default 60)
# EXIT:   0 = nothing failed (SKIPs are fine), 1 = at least one FAIL
#
# READING THE OUTPUT: every line starts with the seconds since the run began. `>` lines announce a step
# BEFORE it runs, [PASS]/[FAIL]/[SKIP] lines report it, "(took Ns)" shows steps that took >= 0.1 s, and if a
# step goes quiet for 3 s a "still running" line says what it is doing and which file is being sourced.
# A per-phase time summary closes the run.
#
# WHAT IT CHECKS -- it tests the repo this script lives in, NOT ~/.config/bash, so a branch or worktree
# run by its own path tests its own files.
#   1. Static  `bash -n` (syntax) and `shellcheck` over every .sh file git knows about.
#   2. Load    one fresh interactive shell sources main.sh. Anything on stderr, a warning, or a startup
#              slower than the budget is a FAIL. It starts from an EMPTY, throwaway startup cache (see
#              functions/startup-cache.sh), so every tool's setup is generated for real -- and your own
#              ~/.cache/bash-repo is never read or touched.
#   3. Reload  main.sh is sourced a SECOND time in the same shell (what `reload` does), now reading the
#              cache the load just filled -- so its time is roughly what every normal shell start costs,
#              and it has its own, tighter budget. Catches files that
#              error or hang when sourced twice. It can NOT see a function whose body was silently
#              rewritten (the yazi y() bug: an alias expanded inside the body, and it only blew up when
#              y was CALLED) -- assert that kind of thing with a @check, as yazi.sh does.
#   4. Aliases every `alias x='cd <dir>'` must point at a directory that exists.
#   5. Checks  the `# @requires:` / `# @check:` comment lines of every file that was sourced:
#
#        # @requires: doctl                 binaries this file needs. If one is missing the file is SKIPPED
#                                           (a machine difference, not a repo bug).
#        # @check: complete -p doctl        one bash command that must exit 0 in the fully loaded shell.
#                                           Repeat the line for more. Keep checks read-only, fast, offline.
#
#      They are comments in column 0, so they cost nothing at shell startup. A sourced tool file with real
#      code but no @check lines is only listed as "no checks yet" -- never a failure.
#      Keep each @check ONE short statement. Anything with more than one step uses a named helper from
#      the CHECK HELPERS section below (e.g. `# @check: completion_loads_on_first_tab fd`); list them
#      with `x-run-all-tests-bash-repo.sh --helpers`.
#
# HOW IT WORKS: main.sh only loads in an interactive shell, so this script runs itself a second time as
# `bash -i <this file> --child`. The child appends result lines to a TSV file; the parent polls that file
# and prints each line the moment it appears. History expansion is off (+H) so a stray `!` in this file
# can't break the child.
#
# WHY `timeout --foreground`: plain `timeout` runs its command in a BACKGROUND process group. From a real
# terminal, an interactive `bash -i` child then finds /dev/tty, sees it is not the foreground group, and
# stops itself waiting for the terminal -- a silent freeze until the timeout kills it. (Invisible when run
# without a terminal, e.g. from CI or an agent.) --foreground keeps the child in the terminal's group.
# Side effect: Ctrl-C reaches the child, not this script, so it interrupts the child's current step only;
# the run is still always capped by BASH_TEST_TIMEOUT.

# One result record: ts_us <TAB> STATUS <TAB> group <TAB> name <TAB> detail.
# STATUS: PASS FAIL SKIP INFO (a step is starting) NOCHECK. Newlines in detail are stored as \037.
_xtbr_rec() {
    local detail="${4:-}"
    detail="${detail//$'\n'/$'\037'}"
    printf '%s\t%s\t%s\t%s\t%s\n' "${EPOCHREALTIME/[.,]/}" "$1" "$2" "$3" "$detail" >> "$XTBR_RESULTS"
}

# $1 = group, $2 = message: "about to do X" (shown as a `>` line).
_xtbr_info() { _xtbr_rec INFO "$1" "$2"; }

# Remember what the child is doing right now (timestamp<TAB>text), so a hang can be pinned on a step.
_xtbr_phase() { printf '%s\t%s' "${EPOCHREALTIME/[.,]/}" "$1" > "$XTBR_WORK/phase"; }

_xtbr_usage() { sed -n '3,/^# WHAT IT CHECKS/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'; }

# $1 = variable to set, $2 = milliseconds  ->  "12.3s". (printf -v: no subshell, which is slow on Windows.)
_xtbr_fmt() { printf -v "$1" '%d.%ds' $(($2 / 1000)) $((($2 % 1000) / 100)); }

# Print the documentation of the CHECK HELPERS section below (for --helpers): every comment line in it
# -- the intro plus the description above each helper -- with the code dropped, and one blank line
# kept between entries (`cat -s` squeezes the gaps the dropped code leaves behind).
_xtbr_helpers() {
    sed -n '/^# >>> CHECK HELPERS/,/^# <<< CHECK HELPERS/p' "${BASH_SOURCE[0]}" \
        | grep -E '^(#|$)' | cat -s | sed -e '1d' -e '$d' -e 's/^# \{0,1\}//'
}

# >>> CHECK HELPERS ================================================================================
# Named checks that `# @check:` lines can use, so each check reads as one plain statement:
#
#     # @check: completion_loads_on_first_tab fd
#
# - They exist ONLY while this test runs -- never in your normal shells, so they cost nothing at startup.
# - Each exits 0 when the statement is true. Otherwise it prints ONE line saying what it found instead,
#   and the test shows that line under the [FAIL].
# - List them any time with:  x-run-all-tests-bash-repo.sh --helpers
# - Add one here when a check needs more than one step (&&, ;, $?) or the same kind of check is
#   needed in more than one file. Name it as the statement it checks, and put its description
#   (usage line + what it checks) directly above it, like the ones below.

# ---- checks for any tool file ----

# completion_is_lazy <command>...
#     Each command has only the startup placeholder for tab completion (lazy_complete), meaning
#     nothing was generated at shell start.
completion_is_lazy() {
    local cmd spec
    for cmd in "$@"; do
        spec=$(complete -p "$cmd" 2> /dev/null)
        [[ $spec == *"_lazy_complete_load $cmd" ]] && continue
        echo "$cmd: expected the lazy placeholder, found: ${spec:-no tab completion at all}"
        return 1
    done
}

# completion_loads_on_first_tab <command> [--alias <name>]
#     Presses TAB once and checks <command> -- and <name>, if given -- now use the tool's REAL tab
#     completion. Passes without checking when the tool isn't installed on this machine.
completion_loads_on_first_tab() {
    local cmd="$1" alias="" spec alias_spec
    [[ ${2:-} == --alias ]] && alias="${3:-}"
    type -P "$cmd" > /dev/null || return 0
    _lazy_complete_load "${alias:-$cmd}"
    spec=$(complete -p "$cmd" 2> /dev/null)
    if [[ -z $spec || $spec == *_lazy_complete_load* ]]; then
        echo "$cmd: no real tab completion after the first TAB (found: ${spec:-nothing})"
        return 1
    fi
    [[ -z $alias ]] && return 0
    alias_spec=$(complete -p "$alias" 2> /dev/null)
    if [[ ${alias_spec% *} != "${spec% *}" ]]; then
        echo "$alias: should complete like $cmd ('${spec% *}'), found: ${alias_spec:-nothing}"
        return 1
    fi
}

# in_startup_cache <file>...
#     Each file is saved (and not empty) in the startup cache, e.g. init/fzf.bash -- so the tool's setup
#     comes from there instead of starting the tool. (In this test the cache is a throwaway folder.)
in_startup_cache() {
    local f
    for f in "$@"; do
        [[ -s $BASH_REPO_CACHE/$f ]] && continue
        echo "$f: not saved in the startup cache ($BASH_REPO_CACHE)"
        return 1
    done
}

# prompt_hook_installed_once <hook>...
#     Each hook is in PROMPT_COMMAND exactly once, also counting hooks merged into one entry with `;`
#     (zoxide does that). Runs after the test's reload, so it catches hooks piling up per reload.
prompt_hook_installed_once() {
    local hook n
    for hook in "$@"; do
        n=$(printf '%s\n' "${PROMPT_COMMAND[@]}" | tr ';' '\n' | grep -cxF -- "$hook")
        ((n == 1)) && continue
        echo "$hook: in PROMPT_COMMAND $n times, expected once"
        return 1
    done
}

# fastfetch_shows_once
#     _fastfetch_on_first_prompt shows fastfetch on its first call only, even when the terminal keeps
#     calling it from its own copy of PROMPT_COMMAND (Warp does, so removing the hook isn't enough).
#     fastfetch is replaced by a counter here, so the real tool never runs.
fastfetch_shows_once() {
    local n=0
    fastfetch() { n=$((n + 1)); }
    unset _FASTFETCH_SHOWN
    _fastfetch_on_first_prompt > /dev/null
    _fastfetch_on_first_prompt > /dev/null
    if ((n != 1)); then
        echo "fastfetch ran $n times over two prompts, expected once"
        return 1
    fi
}

# on_path_once <dir>...
#     Each directory is on PATH exactly once (so a reload didn't add another copy).
on_path_once() {
    local dir n
    for dir in "$@"; do
        n=$(tr ':' '\n' <<< "$PATH" | grep -cxF -- "$dir")
        ((n == 1)) && continue
        echo "$dir: on PATH $n times, expected once"
        return 1
    done
}

# posh_session_id_is_fresh
#     oh-my-posh's POSH_SESSION_ID is a valid id and is NOT the one inside the saved init script:
#     every shell must get its own.
posh_session_id_is_fresh() {
    local saved="$BASH_REPO_CACHE/init/oh-my-posh.bash"
    if [[ ! $POSH_SESSION_ID =~ ^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$ ]]; then
        echo "POSH_SESSION_ID is not a valid id: '$POSH_SESSION_ID'"
        return 1
    fi
    if grep -qF -- "$POSH_SESSION_ID" "$saved" 2> /dev/null; then
        echo "this shell uses the session id saved in $saved instead of its own"
        return 1
    fi
}

# ---- self-tests of this repo's own shared helpers ----
# (Each works in its own folder inside the check's subshell, so the BASH_REPO_CACHE / PATH /
#  PROMPT_COMMAND it sets up never leak into the shell being tested.)

# startup_cache_saves_then_reuses
#     The first startup_cache call runs the tool and saves its output (key line first); the second
#     call reuses that saved file instead of running the tool again.
startup_cache_saves_then_reuses() {
    local BASH_REPO_CACHE="$PWD/selftest-saves" first key
    if ! startup_cache t/u -- uname -s || [[ ! -s $REPLY ]]; then
        echo "the first call saved nothing"
        return 1
    fi
    first=$REPLY
    IFS= read -r key < "$first"
    if [[ $key != "# key: "*" | uname -s | bash $BASH_VERSION" ]]; then
        echo "unexpected key line: $key"
        return 1
    fi
    echo "# reuse-marker" >> "$first" # survives only if the second call reuses the file
    startup_cache t/u -- uname -s
    if [[ $REPLY != "$first" ]] || ! grep -q reuse-marker "$first"; then
        echo "the second call ran the tool again instead of reusing $first"
        return 1
    fi
}

# startup_cache_regenerates_when_command_changes
#     Calling the same tool with different arguments replaces the saved output.
startup_cache_regenerates_when_command_changes() {
    local BASH_REPO_CACHE="$PWD/selftest-regenerates" key
    startup_cache t/u -- uname -s
    startup_cache t/u -- uname -m
    IFS= read -r key < "$REPLY"
    if [[ $key != *"| uname -m |"* ]]; then
        echo "still the old output after the command changed: $key"
        return 1
    fi
}

# startup_cache_skips_missing_tools
#     A tool that isn't installed: startup_cache returns 1, saves nothing and prints nothing.
startup_cache_skips_missing_tools() {
    local BASH_REPO_CACHE="$PWD/selftest-missing"
    if startup_cache t/x -- no-such-tool-xyz; then
        echo "returned success for a tool that isn't installed"
        return 1
    fi
    if [[ -n $REPLY || -e $BASH_REPO_CACHE/t/x ]]; then
        echo "left something behind for a tool that isn't installed"
        return 1
    fi
}

# path_prepend_keeps_one_copy_at_front
#     path_prepend on a PATH that already holds the folder 3 times leaves exactly one copy, at the front.
path_prepend_keeps_one_copy_at_front() {
    local PATH="/a:/x:/b:/x:/x"
    path_prepend /x
    if [[ $PATH != "/x:/a:/b" ]]; then
        echo "expected /x:/a:/b, got $PATH"
        return 1
    fi
}

# prompt_command_remove_keeps_other_hooks
#     prompt_command_remove deletes only the named hook -- whole entries and `;` pieces -- and keeps
#     every other hook as it was.
prompt_command_remove_keeps_other_hooks() {
    local -a PROMPT_COMMAND=("a;x" x "x;b" "history -a" "c;history -a;d" "xx;x;x")
    local got
    prompt_command_remove x
    prompt_command_remove "history -a"
    printf -v got '%s|' "${PROMPT_COMMAND[@]}"
    if [[ $got != "a|b|c;d|xx|" ]]; then
        echo "expected a|b|c;d|xx|  got $got"
        return 1
    fi
}
# <<< CHECK HELPERS ================================================================================

# --------------------------------------------------------------------------------------------------
# PARENT: live output
# --------------------------------------------------------------------------------------------------

# Print every result row that has appeared since the last call.
_xtbr_show_new() {
    local -a rows
    local i ts status group name detail at took_ms took="" first line
    local red="" grn="" ylw="" dim="" rst=""
    if [[ -t 1 ]]; then
        red=$'\e[31m' grn=$'\e[32m' ylw=$'\e[33m' dim=$'\e[2m' rst=$'\e[0m'
    fi

    mapfile -t rows < "$XTBR_RESULTS"
    for ((i = XTBR_SHOWN; i < ${#rows[@]}; i++)); do
        IFS=$'\t' read -r ts status group name detail <<< "${rows[i]}"

        # Per-group timing for the summary, and "how long since the previous row".
        if [[ -z ${XTBR_G_FIRST[$group]:-} ]]; then
            XTBR_GROUPS+=("$group")
            XTBR_G_FIRST[$group]=$ts
        fi
        XTBR_G_LAST[$group]=$ts
        took_ms=$(((ts - XTBR_PREV_TS) / 1000))
        XTBR_PREV_TS=$ts

        if [[ $status == NOCHECK ]]; then
            XTBR_NOCHECK+=("$name")
            continue
        fi
        if [[ $group != "$XTBR_LAST_GROUP" ]]; then
            printf '\n%s\n' "$group"
            XTBR_LAST_GROUP="$group"
        fi

        _xtbr_fmt at $(((ts - XTBR_T0) / 1000))
        detail="${detail//$'\037'/$'\n'}"
        first="${detail%%$'\n'*}"
        took=""
        if ((took_ms >= 100)) && [[ $status != INFO ]]; then
            _xtbr_fmt took "$took_ms"
            took=" (took $took)"
        fi

        case $status in
            INFO)
                printf '%7s  %s> %s%s\n' "$at" "$dim" "$name" "$rst"
                ;;
            PASS | SKIP)
                if [[ $status == PASS ]]; then ((XTBR_PASS++)); else ((XTBR_SKIP++)); fi
                line="$name"
                [[ -n $first ]] && line+="  $dim$first$rst"
                if [[ $status == PASS ]]; then
                    printf '%7s  %s[PASS]%s %s%s\n' "$at" "$grn" "$rst" "$line" "$took"
                else
                    printf '%7s  %s[SKIP]%s %s%s\n' "$at" "$ylw" "$rst" "$line" "$took"
                fi
                ;;
            *)
                ((XTBR_FAIL++))
                printf '%7s  %s[FAIL]%s %s%s\n' "$at" "$red" "$rst" "$name" "$took"
                [[ -n $detail ]] && printf '%s\n' "$detail" | sed 's/^/                    /'
                ;;
        esac
    done
    XTBR_SHOWN=${#rows[@]}
}

# $1 = variable to set, $2 = the child's current step. While main.sh is loading, sets it to
# "; last file started: <path>" (taken from main.sh's own "Sourcing [..]: path" lines), else to "".
_xtbr_where() {
    local f last
    printf -v "$1" ''
    [[ $2 == "cold load"* || $2 == reload* ]] || return 0
    f="$XTBR_WORK/load1.out"
    [[ $2 == reload* ]] && f="$XTBR_WORK/load2.out"
    last=$(grep '^Sourcing \[' "$f" 2> /dev/null | tail -n 1)
    last="${last##*]: }"
    [[ -n $last ]] && printf -v "$1" '; last file started: %s' "${last#"$XTBR_TREE"/}"
}

# Printed while the child is silent: what it is doing, for how long, and which file main.sh is on.
_xtbr_heartbeat() {
    local ts="$1" text="$2" now_ms="$3" at step where
    _xtbr_fmt at $((now_ms - XTBR_T0 / 1000))
    _xtbr_fmt step $((now_ms - ts / 1000))
    _xtbr_where where "$text"
    printf '%7s  ... still running: %s -- %s on this step%s (killed at %ss)\n' "$at" "$text" "$step" "$where" "$XTBR_LIMIT"
}

# --------------------------------------------------------------------------------------------------
# PARENT: static phase
# --------------------------------------------------------------------------------------------------
_xtbr_static() {
    local tree="$1" f out rc n total
    local -a files=()

    # Tracked + new-but-untracked files, minus vendored completion scripts we don't own.
    while IFS= read -r -d '' f; do
        [[ $f == completions/packages/* ]] && continue
        [[ -f $tree/$f ]] && files+=("$f")
    done < <(git -C "$tree" ls-files -co --exclude-standard -z -- '*.sh')
    n=${#files[@]}
    if ((n == 0)); then
        _xtbr_rec FAIL Static "find shell files" "git ls-files found no .sh files in $tree"
        _xtbr_show_new
        return
    fi

    _xtbr_info Static "bash -n (syntax) on $n files, 8 at a time..."
    _xtbr_show_new
    out=$(cd "$tree" && printf '%s\0' "${files[@]}" | xargs -0 -n 1 -P 8 bash -n 2>&1)
    rc=$?
    if ((rc == 0)); then
        _xtbr_rec PASS Static "bash -n syntax" "$n files"
    else
        _xtbr_rec FAIL Static "bash -n syntax" "$out"
    fi
    _xtbr_show_new

    if ! command -v shellcheck > /dev/null; then
        _xtbr_rec SKIP Static "shellcheck" "not installed"
        _xtbr_show_new
        return
    fi
    _xtbr_info Static "shellcheck on $n files..."
    _xtbr_show_new
    # Rule opt-outs that apply to the whole repo live in .shellcheckrc, so editors honour them too.
    out=$(cd "$tree" && shellcheck -s bash -S warning -f gcc "${files[@]}" 2>&1)
    rc=$?
    if ((rc == 0)); then
        _xtbr_rec PASS Static "shellcheck (warnings and errors)" "$n files"
    else
        total=$(printf '%s\n' "$out" | wc -l)
        out=$(printf '%s\n' "$out" | head -n 12)
        ((total > 12)) && out+=$'\n'"... and $((total - 12)) more"
        _xtbr_rec FAIL Static "shellcheck (warnings and errors)" "$out"
    fi
    _xtbr_show_new
}

# --------------------------------------------------------------------------------------------------
# PARENT: start the child shell, stream its results, make sure it finished
# --------------------------------------------------------------------------------------------------
_xtbr_shell_phase() {
    local self="$1" pid rc ts text now_ms last_activity last_beat=0 before phase errs where
    XTBR_LIMIT="${BASH_TEST_TIMEOUT:-60}"
    : > "$XTBR_WORK/phase"

    _xtbr_info "Shell load" "starting a fresh interactive shell on this repo (killed if it runs over ${XTBR_LIMIT}s)..."
    _xtbr_show_new

    # Belt and braces: if the terminal were set to stop background writers, our progress lines would freeze us.
    [[ -t 1 ]] && stty -tostop 2> /dev/null

    # -s KILL, not the default TERM: an interactive bash ignores TERM, so TERM would just burn a grace period.
    # The subshell + `2>/dev/null` hides bash's own "Killed" notice when the timeout does kill the child.
    (
        HISTFILE=/dev/null timeout --foreground -s KILL "$XTBR_LIMIT" bash --norc --noprofile +H -i "$self" --child \
            < /dev/null > "$XTBR_WORK/child.out" 2> "$XTBR_WORK/child.err"
        echo $? > "$XTBR_WORK/child.rc"
    ) 2> /dev/null &
    pid=$!

    last_activity=$((${EPOCHREALTIME/[.,]/} / 1000))
    while kill -0 "$pid" 2> /dev/null; do
        before=$XTBR_SHOWN
        _xtbr_show_new
        now_ms=$((${EPOCHREALTIME/[.,]/} / 1000))
        ((XTBR_SHOWN != before)) && last_activity=$now_ms

        ts="" text=""
        IFS=$'\t' read -r ts text < "$XTBR_WORK/phase" || true
        [[ -n $ts ]] && ((ts / 1000 > last_activity)) && last_activity=$((ts / 1000))

        if ((now_ms - last_activity >= 3000 && now_ms - last_beat >= 3000)); then
            _xtbr_heartbeat "${ts:-${XTBR_T0}}" "${text:-starting the shell}" "$now_ms"
            last_beat=$now_ms
        fi
        sleep 0.2
    done
    wait "$pid" 2> /dev/null
    _xtbr_show_new

    [[ -e $XTBR_WORK/done ]] && return 0

    rc=$(< "$XTBR_WORK/child.rc") 2> /dev/null || rc=unknown
    IFS=$'\t' read -r ts phase < "$XTBR_WORK/phase" || true
    _xtbr_where where "$phase"
    if [[ $rc == 124 || $rc == 137 ]]; then
        _xtbr_rec FAIL "Shell load" "shell hung, killed after ${XTBR_LIMIT}s" "stuck on: ${phase:-before running its first step}$where"
    else
        errs=$(grep -v -e 'cannot set terminal process group' -e 'no job control' "$XTBR_WORK/child.err" | head -n 6)
        [[ -n $errs ]] && errs=$'\n'"$errs"
        _xtbr_rec FAIL "Shell load" "shell exited early (exit $rc)" "was doing: ${phase:-before running its first step}$where$errs"
    fi
    _xtbr_show_new
}

# --------------------------------------------------------------------------------------------------
# CHILD: runs inside the interactive shell, after main.sh has been sourced
# --------------------------------------------------------------------------------------------------

# $1 = 1 (cold load) or 2 (reload), $2 = elapsed ms.
_xtbr_load_report() {
    local n="$1" ms="$2" label errf outf warn errs budget budget_var
    errf="$XTBR_WORK/load$n.err"
    outf="$XTBR_WORK/load$n.out"
    if [[ $n == 1 ]]; then
        label="cold load (empty cache)"
        budget=$XTBR_BUDGET_MS budget_var=BASH_TEST_BUDGET_MS
    else
        label="reload (main.sh sourced again, warm cache)"
        budget=$XTBR_RELOAD_BUDGET_MS budget_var=BASH_TEST_RELOAD_BUDGET_MS
    fi

    # The child has no terminal input, so readline is off and every `bind` in config/bash_keybinds.sh warns
    # "line editing not enabled". That is an artefact of this test, not a repo bug, so ignore exactly that.
    errs=$(grep -v 'bind: warning: line editing not enabled' "$errf" | head -n 6)
    if [[ -n $errs ]]; then
        _xtbr_rec FAIL "Shell load" "$label: wrote to stderr" "$errs"
    else
        _xtbr_rec PASS "Shell load" "$label: no errors"
    fi

    if ((ms > budget)); then
        _xtbr_rec FAIL "Shell load" "$label: too slow" "${ms} ms, budget ${budget} ms ($budget_var)"
    else
        _xtbr_rec PASS "Shell load" "$label: ${ms} ms" "budget ${budget} ms"
    fi

    # main.sh/completions.sh report some problems with echo (stdout), not stderr.
    warn=$(grep -v '^Sourcing \[' "$outf" | grep -E 'Warning:|not found' | head -n 4)
    [[ -n $warn ]] && _xtbr_rec FAIL "Shell load" "$label: printed warnings" "$warn"
}

# Every `alias x='cd <dir>'` must target a directory that exists.
_xtbr_cd_aliases() {
    local line name target path total=0 bad=0
    local re="^alias ([^=]+)='cd +(.+)'\$"
    while IFS= read -r line; do
        [[ $line =~ $re ]] || continue
        name="${BASH_REMATCH[1]}"
        target="${BASH_REMATCH[2]}"
        # Skip `cd -`, command substitutions, and multi-command aliases (we eval the target below).
        # shellcheck disable=SC2016  # the single quotes are deliberate: these are literal patterns, not expansions
        case $target in
            - | *'$('* | *'`'* | *[';&|<>']*) continue ;;
        esac
        path=$(eval "printf %s $target" 2> /dev/null)
        ((total++))
        if [[ ! -d $path ]]; then
            ((bad++))
            _xtbr_rec FAIL "cd aliases" "$name" "cd $target  ->  '$path' does not exist"
        fi
    done < <(alias)
    ((bad == 0)) && _xtbr_rec PASS "cd aliases" "all $total cd-alias targets exist"
}

# $1 = file listing every sourced path (taken from main.sh's own "Sourcing [...]: path" debug lines).
_xtbr_file_checks() {
    local list="$1" file rel line bin cmd out rc
    local -a checks reqs missing words
    local re_req='^#[[:space:]]*@requires:[[:space:]]*(.*[^[:space:]])[[:space:]]*$'
    local re_chk='^#[[:space:]]*@check:[[:space:]]*(.*[^[:space:]])[[:space:]]*$'
    local sandbox="$XTBR_WORK/sandbox"
    mkdir -p "$sandbox"

    while IFS= read -r file; do
        [[ -f $file ]] || continue
        rel="${file#"$XTBR_TREE"/}"
        checks=()
        reqs=()
        while IFS= read -r line; do
            if [[ $line =~ $re_req ]]; then
                read -ra words <<< "${BASH_REMATCH[1]}"
                reqs+=("${words[@]}")
            elif [[ $line =~ $re_chk ]]; then
                checks+=("${BASH_REMATCH[1]}")
            fi
        done < "$file"

        if ((${#checks[@]} == 0)); then
            # Only nudge for tool files that contain real code: an empty placeholder has nothing to
            # check, and functions/aliases/env are already covered by the load, reload and alias tests.
            if [[ $rel == tools/* ]] && grep -qvE '^[[:space:]]*(#|$)' "$file"; then
                _xtbr_rec NOCHECK "Tool checks" "$rel"
            fi
            continue
        fi

        missing=()
        for bin in "${reqs[@]}"; do
            type -P "$bin" > /dev/null || missing+=("$bin")
        done
        if ((${#missing[@]})); then
            _xtbr_rec SKIP "Tool checks" "$rel" "needs ${missing[*]} (not installed on this machine)"
            continue
        fi

        for cmd in "${checks[@]}"; do
            _xtbr_phase "check in $rel: $cmd"
            # `builtin cd`: `cd` is aliased to zoxide in the loaded shell. stdin closed so nothing can prompt.
            out=$(builtin cd "$sandbox" && eval "$cmd" < /dev/null 2>&1)
            rc=$?
            if ((rc == 0)); then
                _xtbr_rec PASS "Tool checks" "$rel: $cmd"
            else
                [[ -n $out ]] && out=$'\n'"$(printf '%s\n' "$out" | head -n 4)"
                _xtbr_rec FAIL "Tool checks" "$rel: $cmd" "exit $rc$out"
            fi
        done
    done < "$list"
}

# --------------------------------------------------------------------------------------------------
# PARENT: closing summary
# --------------------------------------------------------------------------------------------------
_xtbr_summary() {
    local g dur total times="" now_ms
    local red="" grn="" rst=""
    if [[ -t 1 ]]; then
        red=$'\e[31m' grn=$'\e[32m' rst=$'\e[0m'
    fi

    for g in "${XTBR_GROUPS[@]}"; do
        _xtbr_fmt dur $(((XTBR_G_LAST[$g] - XTBR_G_FIRST[$g]) / 1000))
        times+="$g $dur  |  "
    done
    now_ms=$((${EPOCHREALTIME/[.,]/} / 1000))
    _xtbr_fmt total $((now_ms - XTBR_T0 / 1000))
    printf '\nTime per phase:  %stotal %s\n' "$times" "$total"

    if ((${#XTBR_NOCHECK[@]})); then
        printf '\nNo checks yet (add "# @check:" lines to these -- not a failure):\n'
        printf '  %s\n' "${XTBR_NOCHECK[@]}"
    fi

    printf '\n'
    if ((XTBR_FAIL)); then
        printf '%sRESULT: %d failed%s, %d passed, %d skipped\n' "$red" "$XTBR_FAIL" "$rst" "$XTBR_PASS" "$XTBR_SKIP"
    else
        printf '%sRESULT: all good%s -- %d passed, %d skipped\n' "$grn" "$rst" "$XTBR_PASS" "$XTBR_SKIP"
    fi
    ((XTBR_FAIL == 0))
}

x-run-all-tests-bash-repo() {
    local mode=full arg self="${BASH_SOURCE[0]}"
    for arg in "$@"; do
        case $arg in
            --static) mode=static ;;
            --helpers)
                _xtbr_helpers
                return 0
                ;;
            -h | --help)
                _xtbr_usage
                return 0
                ;;
            *)
                echo "x-run-all-tests-bash-repo: unknown option '$arg' (try --help)" >&2
                return 2
                ;;
        esac
    done

    # This file is <repo>/scripts/tests/x-run-all-tests-bash-repo.sh, so the repo is two folders up.
    XTBR_TREE=$(cd "$(dirname "$self")/../.." && pwd) || return 2
    XTBR_WORK=$(mktemp -d) || return 2
    XTBR_RESULTS="$XTBR_WORK/results.tsv"
    XTBR_BUDGET_MS="${BASH_TEST_BUDGET_MS:-5000}"
    XTBR_RELOAD_BUDGET_MS="${BASH_TEST_RELOAD_BUDGET_MS:-1000}"
    export XTBR_TREE XTBR_WORK XTBR_RESULTS XTBR_BUDGET_MS XTBR_RELOAD_BUDGET_MS
    # shellcheck disable=SC2064  # expand the temp dir NOW so the trap still works if the variable changes
    trap "rm -rf '$XTBR_WORK'" EXIT
    : > "$XTBR_RESULTS"

    # Live-output state (parent only).
    XTBR_T0=${EPOCHREALTIME/[.,]/}
    XTBR_PREV_TS=$XTBR_T0
    XTBR_SHOWN=0 XTBR_PASS=0 XTBR_FAIL=0 XTBR_SKIP=0 XTBR_LAST_GROUP="" XTBR_LIMIT="${BASH_TEST_TIMEOUT:-60}"
    XTBR_GROUPS=() XTBR_NOCHECK=()
    declare -gA XTBR_G_FIRST=() XTBR_G_LAST=()

    echo "Testing: $XTBR_TREE ($mode)"
    echo "Started $(date +%H:%M:%S). Left column = seconds since start; '>' = step starting; '(took Ns)' = steps over 0.1 s."
    _xtbr_static "$XTBR_TREE"
    [[ $mode == full ]] && _xtbr_shell_phase "$self"
    _xtbr_summary
}

# --- entry point -----------------------------------------------------------------------------------
if [[ ${1:-} == --child ]]; then
    # CHILD MODE (interactive shell started by _xtbr_shell_phase). `source` must stay at the top level,
    # not inside a function: `declare` in a sourced file would otherwise become function-local.
    export BASH_DIR="$XTBR_TREE"

    # A throwaway, EMPTY startup cache (functions/startup-cache.sh): the cold load below generates every
    # tool's setup for real, the reload reads it back, and the user's own ~/.cache/bash-repo is untouched.
    # Removed with $XTBR_WORK when the run ends.
    export BASH_REPO_CACHE="$XTBR_WORK/cache"

    # DEBUG=true makes main.sh print one "Sourcing [..]: path" line per file. We use that as the list of
    # sourced files, and the parent uses it to say which file a slow or hung load is on.
    export DEBUG=true

    _xtbr_phase "cold load of main.sh"
    _xtbr_info "Shell load" "cold load: sourcing main.sh (every file under config, env, functions, aliases, completions, tools)..."
    _t0=${EPOCHREALTIME/[.,]/}
    source "$BASH_DIR/main.sh" > "$XTBR_WORK/load1.out" 2> "$XTBR_WORK/load1.err"
    _t1=${EPOCHREALTIME/[.,]/}
    _xtbr_load_report 1 $(((_t1 - _t0) / 1000))

    _xtbr_phase "reload of main.sh (sourced a 2nd time; a hang here usually means a file recurses on re-source)"
    _xtbr_info "Shell load" "reload: sourcing main.sh a second time, like the 'reload' command..."
    _t0=${EPOCHREALTIME/[.,]/}
    source "$BASH_DIR/main.sh" > "$XTBR_WORK/load2.out" 2> "$XTBR_WORK/load2.err"
    _t1=${EPOCHREALTIME/[.,]/}
    export DEBUG=false
    _xtbr_load_report 2 $(((_t1 - _t0) / 1000))

    _xtbr_phase "cd-alias targets"
    _xtbr_info "cd aliases" "checking that every cd alias points at a real directory..."
    _xtbr_cd_aliases

    sed -n 's/^Sourcing \[[^]]*\]: //p' "$XTBR_WORK/load1.out" > "$XTBR_WORK/sourced.txt"
    _xtbr_info "Tool checks" "running the @requires / @check lines of the $(grep -c . "$XTBR_WORK/sourced.txt") sourced files..."
    _xtbr_file_checks "$XTBR_WORK/sourced.txt"

    : > "$XTBR_WORK/done"
    exit 0
fi

x-run-all-tests-bash-repo "$@"
