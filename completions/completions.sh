#!/bin/bash

#==========================================
# BASH GENERAL AUTO COMPLETION SCRIPTS    #
#==========================================
# This file loads ONLY the bash-completion framework (below), which every tool's completion builds on.
# A tool's own tab completion lives in that tool's file under tools/ -- one tool, one file -- usually as
#   lazy_complete <tool> -- <tool> completion bash        (functions/startup-cache.sh)
# e.g. kubectl/k: tools/development/containers/kubernetes.sh, gh: tools/development/gh.sh,
#      terraform: tools/development/cloud/terraform.sh.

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
