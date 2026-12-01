#!/bin/bash

# @requires: argocd
# @check: completion_is_lazy argocd
# @check: completion_loads_on_first_tab argocd
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# argocd - the Argo CD CLI: manages GitOps continuous delivery to Kubernetes.
# Github: https://github.com/argoproj/argo-cd
# Docs:   https://argo-cd.readthedocs.io/en/stable/user-guide/commands/argocd_completion/
# Install: choco install argocd-cli

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# Loaded lazily on the first TAB from the startup cache (lazy_complete, functions/startup-cache.sh).
# Its script is ~530 KB, the biggest of all the completions: the first TAB takes ~65 ms once per shell.
lazy_complete argocd -- argocd completion bash
