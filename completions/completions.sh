#!/bin/bash

# @check: [[ $(complete -p kubectl k gh 2>&1) == *"_lazy_complete_load kubectl"*"_lazy_complete_load k"*"_lazy_complete_load gh"* ]]   # placeholders only: nothing generated at startup
# @check: ! type -P kubectl > /dev/null || { _lazy_complete_load k; (( $? == 124 )) && [[ $(complete -p kubectl) == *__start_kubectl* && $(complete -p k) == "complete -o default -F __start_kubectl k" ]]; }   # first TAB on `k` loads kubectl's real completion for both names
# @check: ! type -P gh > /dev/null || { _lazy_complete_load gh; [[ $(complete -p gh) == *__start_gh* ]]; }

#==========================================
# BASH GENERAL AUTO COMPLETION SCRIPTS    #
# MOSTLY FOR packages TOOLS & SERVICES #
#==========================================

# This section enables general bash completion features.
# Bash completion allows the shell to suggest and auto-complete commands and options.
# For example, typing 'kubectl ge<TAB>' can auto-complete to 'kubectl get'.
# The completion script is usually stored in '/usr/share/bash-completion/bash_completion'.

# General bash-completion script for common commands (e.g., kubectl, Git)
# Download by running following bash command:

# THIS PULLS THE LATEST VERSION OF BASH COMPLETION FROM GITHUB - WAS NOT COMPATIBLE WITH BASH VERSION 4.4.23(1)-release (x86_64-pc-msys)

# RUN THIS COMMAND AFTER UPDATING GIT + BASH
# To Update GIT + BASH DO 'git update-git-for-windows'
# See notes in Notion "UPDATE GIT + GIT BASH FOR WINDOWS" in the "Package Managers Command" Note.

# THIS WAS GENERATED ON 7/24/25 for
# git --version: git version 2.50.1.windows.1
# bash --version: GNU bash, version 5.2.37(1)-release (x86_64-pc-msys)

# COMMAND TO GENERATE BASH COMPLETION SCRIPT (LATEST VERSION):
# curl -Lo "$BASH_DIR/completions/packages/.bash_completion" https://raw.githubusercontent.com/scop/bash-completion/main/bash_completion

# =====================================================

# FOR REFERENCE ONLY, if you want to PULL a SPECIFIC VERSION OF BASH COMPLETION do below
# This was a PRETTY STABLE version that worked with BASH VERSION 4.4.23(1)-release (x86_64-pc-msys)
# Installs the 2.11 BASH_COMPLETION SCRIPT
# curl -Lo "$BASH_DIR/completions/packages/.bash_completion" https://raw.githubusercontent.com/scop/bash-completion/2.11/bash_completion

# ABOVE 2.11 SCRIPT IS REFERENCE COMMAND ONLY, DO NOT USE.
# =====================================================

if [ -f "$BASH_DIR/completions/packages/.bash_completion" ]; then
    source "$BASH_DIR/completions/packages/.bash_completion"
else
    echo "Bash completion file not found. Please make sure the file is located at $BASH_DIR/completions/packages/.bash_completion"
fi

# # Corrected script: Note the '.sh' has been removed
# if [ -f "$BASH_DIR/completions/packages/.bash_completion" ]; then
#     echo "✅ DEBUG: Found the script. Sourcing it now..."
#     source "$BASH_DIR/completions/packages/.bash_completion"
# else
#     echo "❌ DEBUG: FAILED to find $BASH_DIR/completions/packages/.bash_completion"
# fi

#=====================================================================
# CLI TOOL COMPLETIONS -- loaded LAZILY, on the first TAB (all of them)
#=====================================================================
# Each of these tools PRINTS its completion script (`kubectl completion bash`, ...). Running all six at
# every shell start cost ~1 s, because starting a program on Windows is slow. lazy_complete
# (functions/startup-cache.sh) registers a placeholder instead -- no program is run at startup. The
# first TAB on that command in a shell loads the script from ~/.cache/bash-repo/completions/
# (running the tool only if that saved copy is missing or out of date), then completes as normal.
# A tool that isn't installed just gets bash's normal completion -- no error.
#
# lazy_complete <command> [--alias <name>]... -- <command that prints the completion script>

# kubectl -- `k` (defined in aliases/aliases.sh, KUBERNETES ALIASES) completes exactly like kubectl.
# Install: choco install kubernetes-cli
lazy_complete kubectl --alias k -- kubectl completion bash

# Minikube -- install: choco install minikube
lazy_complete minikube -- minikube completion bash

# Docker CLI, including Docker Compose v2 ("docker compose exec <TAB>" lists the running services).
lazy_complete docker -- docker completion bash

# Helm (Kubernetes package manager) -- https://helm.sh/docs/helm/helm_completion/
# Install: choco install kubernetes-helm
lazy_complete helm -- helm completion bash

# Argo CD CLI -- https://argo-cd.readthedocs.io/en/stable/user-guide/commands/argocd_completion/
# Its script is ~530 KB, the biggest here: the first TAB takes ~65 ms once per shell.
# Install: choco install argocd-cli
lazy_complete argocd -- argocd completion bash

# GitHub CLI (gh) -- https://cli.github.com/manual/gh_completion
# Install: winget install --id GitHub.cli
lazy_complete gh -- gh completion -s bash

#=================================================
# Terraform Auto-Completion SCRIPTS              #
#=================================================
# Official Terraform Documentation: https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli#enable-tab-completion
# Also See: https://developer.hashicorp.com/terraform/cli/commands#shell-tab-completion

# The `terraform -install-autocomplete` command would normally add the following to .bashrc:
# complete -C C:\ProgramData\chocolatey\lib\terraform\tools\terraform.exe terraform.exe
# However, this Windows-style path format doesn't work properly in bash on Windows.
#
# To fix this, we need to:
# 1. Get the correct path format using: 'which terraform'
# 2. Update the complete command to use Unix-style path format
# 3. Remove the .exe extension from the command name (use 'terraform' not 'terraform.exe')
# Final command would look as follows: complete -C /c/ProgramData/chocolatey/bin/terraform.exe terraform
#
# This enables tab completion for terraform commands, subcommands, and available options.
# Pre-requisite - Ensure Terraform is installed and available in PATH.
# Can install on Windows with command: choco install terraform
if command -v terraform &> /dev/null; then
    # Note this path is specific to Chocolatey installation on Windows.
    complete -C /c/ProgramData/chocolatey/bin/terraform.exe terraform
fi
