#!/bin/bash

# @requires: dotnet
# @check: alias dnb dnr dnt > /dev/null
# @check: declare -F _dotnet_bash_complete > /dev/null
# @check: complete -p dotnet > /dev/null

# Configuration for the .NET CLI ecosystem

# --- ENVIRONMENT VARIABLES ---
# Put the .NET global tools folder (where `dotnet tool install -g` puts tools) on PATH, if it exists.
# path_prepend (env/path.sh) keeps exactly one copy on PATH, however often this file is re-sourced --
# this file used to carry its own "already on PATH?" case-statement block, twice.
if [ -d "$HOME/.dotnet/tools" ]; then
    path_prepend "$HOME/.dotnet/tools"
fi

# --- FUNCTIONS ---
# Create a new solution and add a minimal API project to it
# Usage: newapi MyAwesomeApi
# newapi() {
#     if [ -z "$1" ]; then
#         echo "Usage: newapi <ProjectName>"
#         return 1
#     fi

#     local project_name="$1"
#     local solution_name="${project_name}Sln"

#     # Create solution and project
#     dotnet new sln -n "$solution_name"
#     dotnet new webapi -minimal -o "$project_name"

#     # Add project to solution
#     dotnet sln "$solution_name.sln" add "$project_name"

#     echo "✅ Created solution '$solution_name' with Minimal API project '$project_name'."
# }

# --- ALIASES ---
alias dn='dotnet'
alias dnb='dotnet build'
alias dnr='dotnet run'
alias dnw='dotnet watch'
alias dnt='dotnet test'
alias dnef='dotnet ef' # For Entity Framework

# --- COMPLETIONS ---
#===============================================
# .NET CLI (dotnet) Auto-Completion Script      #
#===============================================
# Official Docs: https://learn.microsoft.com/en-us/dotnet/core/tools/enable-tab-autocomplete
# This enables bash tab-completion for `dotnet` commands, subcommands, and options.
# Pre-requisite: Ensure `dotnet` is installed and in your PATH.
# You can install .NET on Windows with: winget install Microsoft.DotNet.SDK.8
# Completion script is built into the CLI via `dotnet complete`

# bash parameter completion for the dotnet CLI - Copied directly from the link above
function _dotnet_bash_complete() {
    #   local cur="${COMP_WORDS[COMP_CWORD]}" IFS=$'\n' # On Windows you may need to use use IFS=$'\r\n'
    local cur="${COMP_WORDS[COMP_CWORD]}" IFS=$'\r\n' # On Windows you may need to use use IFS=$'\r\n'
    local candidates

    read -d '' -ra candidates < <(dotnet complete --position "${COMP_POINT}" "${COMP_LINE}" 2> /dev/null)

    read -d '' -ra COMPREPLY < <(compgen -W "${candidates[*]:-}" -- "$cur")
}

complete -f -F _dotnet_bash_complete dotnet
