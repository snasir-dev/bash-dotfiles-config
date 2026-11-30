#!/bin/bash

# @requires: oh-my-posh
# @check: declare -F _omp_hook > /dev/null
# @check: (( $(printf '%s\n' "${PROMPT_COMMAND[@]}" | tr ';' '\n' | grep -cx _omp_hook) == 1 ))   # exactly one hook, even after a reload
# @check: [[ -s $BASH_REPO_CACHE/init/oh-my-posh.bash && $POSH_SESSION_ID =~ ^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$ ]] && ! grep -qF "$POSH_SESSION_ID" "$BASH_REPO_CACHE/init/oh-my-posh.bash"   # each shell gets its OWN session id, not the saved one

# Oh My Posh allows you to use stunning themes in PowerShell, Git Bash, or WSL.
# We are setting Oh My Posh specifically for bash only.
# Windows Installation Instructions: https://ohmyposh.dev/docs/installation/windows
# IMPORTANT: Oh My Posh requires Nerd Fonts to be installed on your system. Oh My Posh dev recommends installing 'meslo' font. You can do it directly from oh-my-posh command line once oh-my-posh is installed.
# Once that is completed, it will show the default theme.
# You can export any theme by running command:
# "oh-my-posh config export --output ./<your-file-name>.json"

show_nerd_font_instructions() {
    # --- Nerd Font Information Message (Moved to the END of the function) ---
    echo -e "\n" # Add an empty line for visual separation
    echo "-------------------------------------------------------------------"
    echo "IMPORTANT: Oh My Posh requires a Nerd Font. Nerd Fonts are popular fonts that are patched to include icons."
    echo "To see the icons displayed in Oh My Posh, install a Nerd Font, and configure your terminal to use it"
    echo -e "\n"
    echo "It's highly recommended to install a Nerd Font, such as Meslo."
    echo "You can install Meslo Nerd Font by running:"
    echo "   oh-my-posh font install meslo"
    echo -e "\n"
    echo "Alternatively, see the official documentation for font installation:"
    echo "   https://ohmyposh.dev/docs/installation/fonts#installation"
    echo -e "\n"
    echo "After installation, set your terminal font to a Nerd Font in your"
    echo "terminal settings (e.g., in VS Code settings: Terminal > Integrated: Font Family). If you use Settings.json in VS Code, add the following line:"
    echo "   \"terminal.integrated.fontFamily\": \"MesloLGM Nerd Font\""
    echo "-------------------------------------------------------------------"
    echo "" # Add an empty line for visual separation
    # echo "Oh My Posh requires Nerd Fonts to be installed on your system."
    # echo "They recommend installing 'meslo' font. You can do it directory from oh-my-posh command line once oh-my-posh is installed."
}

# Function to get valid user input
get_valid_response() {
    local valid_response=false
    local user_input=""

    while ! $valid_response; do
        read -rp "Would you like to install Oh My Posh? (y/n): " user_input

        case "$user_input" in
            [yY])
                valid_response=true
                return 0
                ;;
            [nN])
                valid_response=true
                return 1
                ;;
            *)
                echo "Invalid input.  Please enter either 'Y', 'y', 'N', or 'n'."
                ;;
        esac
    done
}

# Function to install Oh My Posh
install_oh_my_posh() {
    # Check if Oh My Posh is already installed
    if command -v oh-my-posh &> /dev/null; then
        # echo "Oh My Posh is already installed. Skipping installation."
        return 0
    fi

    # Ask user if they want to install Oh My Posh
    echo "The 'oh-my-posh' command could not be found."

    # Call the get_valid_response function to get user input
    if get_valid_response; then
        echo "Proceeding with Oh-My-Posh installation..."
    else
        echo "Oh-My-Posh Installation cancelled."
        return 1
    fi

    # Try installing with winget
    if command -v winget &> /dev/null; then
        echo "Installing Oh My Posh via winget..."

        winget install JanDeDobbeleer.OhMyPosh -s winget

        echo "Oh My Posh installed successfully! However, Be warned! Oh My Posh command might not be immediately available."
        echo "You may need to restart this terminal or source this shell configuration file."

        show_nerd_font_instructions # Show Nerd Font instructions

        return $?
    fi

    # Try installing with chocolatey
    if command -v choco &> /dev/null; then
        echo "" # newline
        echo "Winget installation failed or not available. Trying to install Oh My Posh via chocolatey..."

        choco install oh-my-posh -y

        echo "Oh My Posh installed successfully! However, Be warned! Oh My Posh command might not be immediately available."
        echo "You may need to restart this terminal or source this shell configuration file."

        show_nerd_font_instructions # Show Nerd Font instructions

        return $?
    fi

    # If neither winget nor chocolatey is available
    echo "Unable to install Oh My Posh. Please install winget or chocolatey."

    return 1
}

# Function to setup Oh My Posh in bash
setup_oh_my_posh() {
    # --- Bash Shell Integration ---
    # No PATH change needed: `command -v oh-my-posh` below only succeeds when its folder is ALREADY on
    # PATH, so appending that folder again only ever added a duplicate entry (one more per reload).

    # Set Default Theme in Oh My Posh. Theme is specified when initializing the shell.
    # To view popular themes, go to: https://ohmyposh.dev/docs/themes#quick-term

    # TODO: Add logic to quick_term_main_theme.json file to dynamically show different "session" segment information depending on the session type (e.g., SSH, WSL, etc.). Add logic to show different information when using docker (docker context), Kubernetes (k8s context / namespace), or AWS CLI (AWS CLI profile)
    THEMES_DIR="$BASH_DIR/config/themes/oh-my-posh/templates"
    SELECTED_THEME_TEMPLATE_NAME="quick_term_main_theme.json"
    THEME_LOCAL_PATH="$THEMES_DIR/$SELECTED_THEME_TEMPLATE_NAME" # local directory
    # THEME_REMOTE_PATH_URL="https://github.com/JanDeDobbeleer/oh-my-posh/blob/main/themes/lightgreen.omp.json" # remote github directory

    # You can export any theme by running command:
    # "oh-my-posh config export --output ./<your-file-name>.json" # current directory
    # oh-my-posh config export --output $BASH_DIR/config/themes/oh-my-posh/templates/<name>.json

    # The 'command -v oh-my-posh &> /dev/null' checks if oh-my-posh command is installed
    if command -v oh-my-posh &> /dev/null; then
        # Reload safety: oh-my-posh only skips re-installing its hook when it finds an element that is
        # EXACTLY `_omp_hook`, but zoxide merges it into "__zoxide_hook;_omp_hook" -- so every reload
        # added another copy and the prompt rendered once more per reload. Drop ours first.
        prompt_command_remove _omp_hook

        # `oh-my-posh init` PRINTS its setup script. It's saved once in the startup cache
        # (functions/startup-cache.sh) and read back from then on, so oh-my-posh isn't started just to
        # print it. Re-generated when oh-my-posh is upgraded OR the theme file changes (the theme file
        # is passed as a watched input, before the --).
        if startup_cache init/oh-my-posh.bash "$THEME_LOCAL_PATH" -- oh-my-posh init bash --config "$THEME_LOCAL_PATH"; then
            # shellcheck disable=SC1090
            source "$REPLY"
            # The saved script hard-codes the POSH_SESSION_ID of the run that produced it, but each shell
            # must have its own (a fresh `oh-my-posh init` always made a new one). So make one here: a
            # random UUID v4 built from $RANDOM -- builtins only (MSYS has no /proc/sys/kernel/random/uuid).
            printf -v POSH_SESSION_ID '%04x%04x-%04x-4%03x-%04x-%04x%04x%04x' \
                "$RANDOM" "$RANDOM" "$RANDOM" "$((RANDOM & 0xfff))" "$(((RANDOM & 0x3fff) | 0x8000))" \
                "$RANDOM" "$RANDOM" "$RANDOM"
            export POSH_SESSION_ID
        fi
        # eval "$(oh-my-posh init bash --config $THEME_REMOTE_PATH_URL)"

        # echo "Oh My Posh is using Remote URL. THEME_REMOTE_PATH_URL: $THEME_REMOTE_PATH_URL"

    fi
}

# Main installation process
main() {
    install_oh_my_posh # Install Oh My Posh
    setup_oh_my_posh   # Setup Oh My Posh in bash
}

# Run the main function
main
