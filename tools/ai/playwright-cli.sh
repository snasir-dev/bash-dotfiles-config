#!/bin/bash

# @requires: playwright-cli
# @check: playwright-cli --version > /dev/null

# playwright-cli - Microsoft's Playwright as one-command-at-a-time shell calls (built for coding agents).
# Github:  https://github.com/microsoft/playwright-cli
# Install: npm install -g @playwright/cli@latest     (npm only -- no Scoop or winget package exists)
# Update:  npm install -g @playwright/cli@latest
#          It installs into the ACTIVE nvm4w Node (needs Node 20+). After `nvm use <other>`,
#          playwright-cli is gone until it is installed again under that version.
#
# BROWSER: `open --browser=chrome|msedge|firefox|webkit` picks one. If it reports a missing browser:
#   playwright-cli install-browser chromium    -> Playwright's own Chromium in %LOCALAPPDATA%\ms-playwright
#   (avoid `install-browser chrome` -- that installs Google Chrome itself, system-wide)
#
# HOW IT WORKS: `open` starts a background browser; every later command talks to that same tab.
#   Loop: open -> snapshot (refs like e21) -> click/fill/check e21 -> snapshot again. Targets can also
#   be a unique selector. Headless by default (`open --headed` to watch); a headless session exits after
#   ~1 hour idle. `playwright-cli show` opens a dashboard of every running session.
#   Agent skill: `playwright-cli install --skills` (into .claude/skills) -- or just point the agent at --help.
#
# GIT BASH GOTCHA: MSYS rewrites arguments that look like Unix paths (//xpath, /something) before
#   node sees them. Prefix with MSYS_NO_PATHCONV=1 if a selector or value starts with /.

# --- ENVIRONMENT VARIABLES ---
# Nothing is set here -- uncomment to use. Precedence (lowest -> highest): ~/.playwright/cli.config.json
#   -> .playwright/cli.config.json (in the working folder) or --config=<file>  -> env vars -> CLI flags.
#   They are read when a session starts (`open` / `attach`), not by a session already running.
#
# export PLAYWRIGHT_CLI_SESSION=default                   # session name used when -s=<name> is not passed
# export PLAYWRIGHT_MCP_BROWSER=chrome                    # chrome, msedge, chromium, firefox, webkit
# export PLAYWRIGHT_MCP_HEADLESS=false                    # show the browser by default
# export PLAYWRIGHT_MCP_EXECUTABLE_PATH="C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
# export PLAYWRIGHT_MCP_OUTPUT_DIR="$HOME/Pictures/playwright-cli"  # where unnamed screenshots/PDFs go
# export PLAYWRIGHT_MCP_IDLE_TIMEOUT=0                    # ms; 0 = never shut a headless session down
# export PLAYWRIGHT_MCP_ALLOWED_ORIGINS="https://example.com"  # convenience filter, NOT a security boundary
# export PLAYWRIGHT_MCP_DEVICE="iPhone 15"                # emulate a device

# --- FUNCTIONS ---

# --- ALIASES ---

# --- COMPLETIONS ---
# playwright-cli ships no bash completion generator as of v0.1.26 (nothing in `playwright-cli --help`).
# Re-check after upgrading; if one appears, add:  lazy_complete playwright-cli -- playwright-cli completion bash
