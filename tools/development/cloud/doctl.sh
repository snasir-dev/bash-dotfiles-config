#!/bin/bash

# @requires: doctl
# @check: [[ $(complete -p doctl) == *_lazy_complete_load* ]]
# @check: _lazy_complete_load doctl; (( $? == 124 )) && [[ $(complete -p doctl) != *_lazy_complete_load* ]]   # first TAB loads doctl's real completion (doctl() wrapper and all)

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

# LAZY completion: `doctl completion bash` takes ~120-150 ms, so running it at every shell start
# would add that to EVERY new shell. lazy_complete (functions/startup-cache.sh -- this file used to
# carry its own copy of the same idea) registers a placeholder instead:
#   1. Startup:      a placeholder only -- doctl isn't run and PATH isn't searched.
#   2. First TAB:    load ~/.cache/bash-repo/completions/doctl.bash (generating it once if it's missing
#                    or doctl was upgraded), then complete as normal.
#   3. Later shells: the first TAB only reads that saved file; doctl itself is never run.
# doctl missing -> bash's normal completion, no error. If an upgrade isn't noticed (a scoop shim can
# keep its old timestamp), `reload --rebuild` regenerates it.
lazy_complete doctl -- doctl completion bash
