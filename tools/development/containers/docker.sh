#!/bin/bash

# @requires: docker
# @check: completion_is_lazy docker
# @check: completion_loads_on_first_tab docker
#   ^ named checks: see "CHECK HELPERS" in scripts/tests/x-run-all-tests-bash-repo.sh, or run  x-run-all-tests-bash-repo.sh --helpers

# docker - the Docker CLI: build, run and manage containers and images (includes Docker Compose v2).
# Github: https://github.com/docker/cli
# Docs:   https://docs.docker.com/reference/cli/docker/

# --- ENVIRONMENT VARIABLES ---

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# Docker CLI, including Docker Compose v2 ("docker compose exec <TAB>" lists the running services).
# Loaded lazily on the first TAB from the startup cache (lazy_complete, functions/startup-cache.sh).
lazy_complete docker -- docker completion bash
