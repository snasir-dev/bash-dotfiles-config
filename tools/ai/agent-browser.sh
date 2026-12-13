#!/bin/bash

# @requires: agent-browser
# @check: agent-browser --version > /dev/null

# agent-browser - drive a real Chrome from the shell, one short command at a time (built for AI agents).
# Github:  https://github.com/vercel-labs/agent-browser
# Docs:    https://agent-browser.dev   (commands: https://agent-browser.dev/commands)
# Install: scoop install agent-browser      (Scoop `main` bucket -- a native Rust .exe, no Node needed)
# Update:  scoop update agent-browser
#          NOT `agent-browser upgrade` -- it only recognises npm, Homebrew and Cargo installs.
# Verify:  agent-browser doctor             (checks Chrome, ffmpeg for recordings, and a headless launch)
#
# BROWSER: it uses the installed Google Chrome when it finds one (here:
#   C:\Program Files (x86)\Google\Chrome\Application\chrome.exe), always with a fresh profile of its own.
#   `agent-browser install` downloads a pinned "Chrome for Testing" instead -- only needed if Chrome is
#   missing, or if a Chrome auto-update ever breaks something.
#
# HOW IT WORKS: the first command starts a background daemon holding the browser; every later command
#   talks to that same tab. Loop: open -> snapshot -i (refs like @e3) -> click/fill @e3 -> snapshot again.
#   Refs go stale after the page changes. CSS selectors and role locators work too:
#       agent-browser fill 'input[name="search"]' 'hello'
#       agent-browser find role button click --name "Submit"
#   Headless by default (--headed to watch); a headless daemon exits after ~1 hour idle.
#
# GIT BASH GOTCHA: MSYS rewrites arguments that look like Unix paths before a Windows .exe sees them,
#   so an XPath like //button or a value starting with / can get mangled. Prefix the command with
#   MSYS_NO_PATHCONV=1, or use CSS / role locators. Quote CSS selectors in single quotes.

# --- ENVIRONMENT VARIABLES ---
# Nothing is set here -- these are the useful knobs, uncomment to use. Full list: agent-browser --help
# Precedence (lowest -> highest): ~/.agent-browser/config.json  ->  ./agent-browser.json (project)
#   -> AGENT_BROWSER_* env vars  ->  CLI flags. Config keys are the camelCase form of the flags.
#
# export AGENT_BROWSER_HEADED=1                                  # always show the browser window
# export AGENT_BROWSER_EXECUTABLE_PATH="C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"  # pin which Chrome
# export AGENT_BROWSER_SESSION=default                           # separate daemon + browser per session name
# export AGENT_BROWSER_PROFILE="$HOME/.agent-browser/profiles/main"  # persistent profile (keeps logins)
# export AGENT_BROWSER_SCREENSHOT_DIR="$HOME/Pictures/agent-browser"  # where unnamed screenshots go
# export AGENT_BROWSER_DOWNLOAD_PATH="$HOME/Downloads/agent-browser"
# export AGENT_BROWSER_ALLOWED_DOMAINS="example.com,*.example.com"   # refuse to navigate anywhere else
# export AGENT_BROWSER_DEFAULT_TIMEOUT=10000                     # ms to wait for elements
# export AGENT_BROWSER_IDLE_TIMEOUT_MS=0                         # 0 = never shut the daemon down
# export AGENT_BROWSER_AUTO_CONNECT=1                            # attach to your running Chrome instead of launching one
# export AGENT_BROWSER_ENCRYPTION_KEY=...                        # for `auth save`; auto-generated if unset -- keep real keys in ~/.bash_local
# export AGENT_BROWSER_NO_VERSION_CHECK=1                        # skip the "new version available" check

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# agent-browser ships no bash completion generator as of v0.45.0 (nothing in `agent-browser --help`).
# Re-check after upgrading; if one appears, add:  lazy_complete agent-browser -- agent-browser completion bash
