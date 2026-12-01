#!/bin/bash

# @requires: minikube
# @check: completion_is_lazy minikube
# @check: completion_loads_on_first_tab minikube
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# minikube - runs a local Kubernetes cluster on this machine, for learning and development.
# Github: https://github.com/kubernetes/minikube
# Docs:   https://minikube.sigs.k8s.io/docs/
# Install: choco install minikube

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# Loaded lazily on the first TAB from the startup cache (lazy_complete, functions/startup-cache.sh).
lazy_complete minikube -- minikube completion bash
