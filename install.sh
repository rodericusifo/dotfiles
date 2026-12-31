#!/bin/bash
# The remote repository is the source of truth: tracked files in $HOME are
# replaced by the remote version. Files that differ are backed up first.
#
# Sync only, without installing packages: SKIP_PACKAGES=1 ./install.sh

set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"
DOTFILES_REPO="${DOTFILES_REPO:-https://github.com/rodericusifo/dotfiles.git}"
DOTFILES_BRANCH="main"
ANTIDOTE_VERSION="v2.3.0"
OH_MY_POSH_VERSION="v33.6.1"
OPTIONAL_PACKAGES="fzf eza bat git-delta zoxide btop fastfetch fnm"

warn() { echo "⚠️  $*" >&2; }

dotfiles() {
    git --git-dir="$DOTFILES_DIR" --work-tree="$HOME" "$@"
}

load_brew() {
    local brew_bin
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
        if [ -x "$brew_bin" ]; then
            eval "$("$brew_bin" shellenv)"
            return
        fi
    done
}

# Install one by one, so a package missing from the repo does not stop the setup
install_optional() {
    local pkg
    for pkg in $OPTIONAL_PACKAGES; do
        "$@" "$pkg" || warn "Skipped $pkg (not available)."
    done
}

install_packages() {
    echo "📦 Installing dependencies..."
    if command -v apt-get &> /dev/null; then
        sudo apt-get update
        sudo apt-get install -y git zsh curl unzip
        install_optional sudo apt-get install -y
    elif command -v pacman &> /dev/null; then
        sudo pacman -S --needed --noconfirm git zsh curl unzip
        install_optional sudo pacman -S --needed --noconfirm
    elif command -v brew &> /dev/null; then
        # macOS already ships zsh, curl and unzip
        brew install git
        install_optional brew install
    else
        warn "No supported package manager found; skipping packages."
    fi

    mkdir -p "$HOME/.local/bin"

    # Debian/Ubuntu install bat as batcat
    if command -v batcat &> /dev/null && ! command -v bat &> /dev/null; then
        ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
    fi

    if ! command -v oh-my-posh &> /dev/null; then
        echo "🎨 Installing Oh My Posh $OH_MY_POSH_VERSION..."
        local installer
        installer="$(mktemp)"
        curl -fsSL https://ohmyposh.dev/install.sh -o "$installer"
        bash "$installer" -d "$HOME/.local/bin" -v "$OH_MY_POSH_VERSION"
        rm -f "$installer"
    fi
}

# Back up every tracked file whose content differs from the remote
backup_changed_files() {
    local backup_dir="$1" file
    while IFS= read -r -d '' file; do
        [ -e "$HOME/$file" ] || [ -L "$HOME/$file" ] || continue
        if [ ! -L "$HOME/$file" ] &&
            dotfiles cat-file -e "FETCH_HEAD:$file" 2> /dev/null &&
            dotfiles show "FETCH_HEAD:$file" | cmp -s - "$HOME/$file"; then
            continue
        fi
        mkdir -p "$backup_dir/$(dirname "$file")"
        cp -pPR "$HOME/$file" "$backup_dir/$file"
        echo "💾 Backed up ~/$file"
    done < <(
        {
            dotfiles ls-tree -r -z --name-only --full-tree FETCH_HEAD
            dotfiles ls-files -z --full-name -- "$HOME"
        } | sort -zu
    )
}

sync_dotfiles() {
    local stamp backup_dir
    stamp="$(date +%Y%m%d-%H%M%S)-$$"
    backup_dir="$HOME/.dotfiles-backup/$stamp"

    echo "⚙️  Syncing dotfiles from $DOTFILES_REPO..."
    if [ ! -d "$DOTFILES_DIR" ]; then
        git clone --bare "$DOTFILES_REPO" "$DOTFILES_DIR"
    fi

    dotfiles config status.showUntrackedFiles no
    dotfiles config remote.origin.url "$DOTFILES_REPO"
    dotfiles config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"
    dotfiles config "branch.$DOTFILES_BRANCH.remote" origin
    dotfiles config "branch.$DOTFILES_BRANCH.merge" "refs/heads/$DOTFILES_BRANCH"
    dotfiles fetch origin "$DOTFILES_BRANCH"

    backup_changed_files "$backup_dir"

    # Keep local commits that were never pushed
    if ! dotfiles merge-base --is-ancestor HEAD FETCH_HEAD; then
        dotfiles branch "backup/$stamp" HEAD
        warn "Unpushed commits kept in branch backup/$stamp"
    fi

    dotfiles reset --hard FETCH_HEAD
    if [ -d "$backup_dir" ]; then
        echo "💾 Backup: $backup_dir"
    fi
}

install_plugins() {
    if [ ! -d "$HOME/.antidote" ]; then
        echo "🔌 Installing Antidote $ANTIDOTE_VERSION..."
        git -c advice.detachedHead=false clone --depth=1 --branch "$ANTIDOTE_VERSION" \
            https://github.com/mattmc3/antidote.git "$HOME/.antidote"
    fi

    echo "⚡ Building Zsh plugins..."
    # shellcheck disable=SC2016  # expanded by zsh, not bash
    zsh -fc '
        source "$HOME/.antidote/antidote.zsh" &&
        antidote bundle <"$HOME/.zsh_plugins.txt" >|"$HOME/.zsh_plugins.zsh.tmp" &&
        mv -f "$HOME/.zsh_plugins.zsh.tmp" "$HOME/.zsh_plugins.zsh"
    '
}

set_default_shell() {
    local zsh_path
    zsh_path="$(command -v zsh)"
    case "${SHELL:-}" in
        */zsh) return ;;
    esac
    echo "🐚 Changing default shell to Zsh..."
    if ! grep -qxF "$zsh_path" /etc/shells; then
        warn "$zsh_path is not in /etc/shells. Add it, then run: chsh -s $zsh_path"
    elif ! chsh -s "$zsh_path"; then
        warn "Could not change the shell. Run manually: chsh -s $zsh_path"
    fi
}

# Wrapped in main so `curl | bash` reads the whole script before running it
main() {
    load_brew
    if [ "${SKIP_PACKAGES:-0}" != 1 ]; then
        install_packages
    fi
    sync_dotfiles
    install_plugins
    set_default_shell
    echo "✅ Setup complete! Open a new terminal or run: exec zsh"
}

main "$@"
