#!/bin/bash

# @requires: helm
# @check: completion_is_lazy helm
# @check: completion_loads_on_first_tab helm
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# helm - the Kubernetes package manager: installs and upgrades apps on a cluster as "charts".
# Github: https://github.com/helm/helm
# Docs:   https://helm.sh/docs/helm/helm_completion/
# Install: choco install kubernetes-helm

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# Loaded lazily on the first TAB from the startup cache (lazy_complete, functions/startup-cache.sh).
lazy_complete helm -- helm completion bash
