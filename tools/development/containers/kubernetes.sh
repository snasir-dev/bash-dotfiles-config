#!/bin/bash

# @requires: kubectl
# @check: alias k kga kgns > /dev/null
# @check: [[ $KUBECONFIG == "$HOME/.kube/config" ]]
# @check: completion_is_lazy kubectl k
# @check: completion_loads_on_first_tab kubectl --alias k
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# kubectl - the Kubernetes command-line tool: run commands against Kubernetes clusters.
# Github: https://github.com/kubernetes/kubectl
# Docs:   https://kubernetes.io/docs/reference/kubectl/
# Install: choco install kubernetes-cli
#
# Related script: scripts/kubernetes/x-k8s-kube-info.sh. scripts/kubernetes/ is NOT on PATH (only
# scripts/ and scripts/tests/ are), so run it through the picker: type  x  and pick it.

# --- ENVIRONMENT VARIABLES ---

# Config file kubectl reads its clusters/contexts from.
export KUBECONFIG=~/.kube/config

# Editor `kubectl edit` opens (VS Code, waiting until the tab is closed).
export KUBE_EDITOR="code --wait"

# --- FUNCTIONS ---

# --- ALIASES ---
alias k="kubectl"
alias kga="k get all,endpoints,ingress,pv,pvc,cm,secrets,nodes -o wide"
# Get Current Active Namespace
alias "kgns"="kubectl config view --minify | grep namespace"
#alias kga-<your-name-space>="k get all,pv,pvc,cm,secrets,nodes -n <namespace-name> -o wide"
# alias kctx="kubectl config use-context"
# alias kns="kubectl config set-context --current --namespace"

# --- COMPLETIONS ---
# `kubectl completion bash` PRINTS the completion script. lazy_complete (functions/startup-cache.sh)
# registers a placeholder instead, so nothing runs at shell start: the first TAB loads the saved copy
# from ~/.cache/bash-repo/completions/ (running kubectl only if it's missing or out of date).
# `k` (the alias above) completes exactly like kubectl.
lazy_complete kubectl --alias k -- kubectl completion bash
