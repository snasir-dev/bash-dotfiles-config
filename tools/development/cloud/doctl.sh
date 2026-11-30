#!/bin/bash

# @requires: doctl
# @check: declare -F _doctl_lazy_complete > /dev/null
# @check: complete -p doctl > /dev/null

# doctl - DigitalOcean's official CLI (Droplets, Kubernetes/DOKS, Apps, Container Registry, ...).
# Github: https://github.com/digitalocean/doctl
# Docs:   https://docs.digitalocean.com/reference/doctl/
#
# EVERYTHING doctl-related lives in THIS file: install hint, env, functions, aliases, completion.
# Startup cost is ~0 ms -- nothing at the top level of this file runs doctl or searches PATH.
#
# INSTALL:  scoop install doctl     (scoop 'main' bucket; scoop's shims dir is already on PATH, so
#                                    it works in the SAME terminal -- no reload needed)
# AUTH (one-time, after install):  doctl auth init     -> paste a DigitalOcean API token
#   Never put a token in this file. A DIGITALOCEAN_ACCESS_TOKEN export belongs in ~/.bash_local.

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# HOOK: a function named after the command runs INSTEAD of the command, so this file can react to
# doctl being missing without touching anything else (bash allows only ONE command_not_found_handle
# per shell, which is why this file doesn't use that hook -- see AGENTS.md / the plan for the why).
#   - doctl missing   -> print how to install it and where this config lives; return 127 (the same
#                        status bash gives for "command not found", so `||` and $? behave normally).
#   - doctl installed -> delete this wrapper (`unset -f`) and hand off to the real binary, so every
#                        later `doctl` call in this shell goes straight to the .exe with no overhead.
# `type -P` is a builtin that searches PATH only (ignores functions/aliases) -- no subprocess.
# `command doctl` runs the real binary; a bare `doctl` here would call this function forever.
# Not exported, so standalone scripts in BASH_SCRIPTS/ get bash's normal behaviour.
doctl() {
    if type -P doctl > /dev/null; then
        unset -f doctl
        command doctl "$@"
        return
    fi
    printf 'bash: doctl: command not found\n  install: %s\n  config:  %s\n' \
        "scoop install doctl" "${BASH_SOURCE[0]#"$BASH_DIR"/}" >&2
    return 127
}

# --- ALIASES ---

# --- COMPLETIONS ---

# LAZY completion: `doctl completion bash` takes ~120-150 ms, so running it at startup (like
# completions/completions.sh does for kubectl/helm/...) would add that to EVERY new shell. Instead:
#   1. Startup:    `complete -F _doctl_lazy_complete doctl` below just registers a placeholder.
#   2. First TAB:  generate the real completion once, cache it, load it, and return 124 -- bash's
#                  "completion spec changed, retry this TAB from scratch" signal.
#   3. Later shells: the first TAB only sources the cached file; doctl itself is never run.
# doctl missing -> offers nothing (no output, no error). Cache is rebuilt if the doctl binary is
# newer than it; that check is best-effort (a scoop shim's timestamp may not change on upgrade),
# so after upgrading doctl you can force it:  rm ~/.cache/bash-completions/doctl.bash
_doctl_lazy_complete() {
    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/bash-completions"
    local cache_file="$cache_dir/doctl.bash"
    local bin tmp

    bin=$(type -P doctl) || return 0

    if [[ ! -s $cache_file || $bin -nt $cache_file ]]; then
        mkdir -p "$cache_dir" || return 0
        # Write to a temp file and rename, so a failed or interrupted run never leaves a truncated cache.
        tmp=$(mktemp "$cache_file.XXXXXX") || return 0
        if command doctl completion bash > "$tmp" 2> /dev/null && [[ -s $tmp ]]; then
            mv -f "$tmp" "$cache_file"
        else
            rm -f "$tmp"
            return 0
        fi
    fi

    complete -r doctl # drop this placeholder; the cached script registers doctl's real completion
    # shellcheck disable=SC1090  # cache path is computed at runtime
    source "$cache_file"
    return 124
}
complete -F _doctl_lazy_complete doctl
