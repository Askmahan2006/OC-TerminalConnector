#!/usr/bin/env bash
set -eu

PREFIX="${PREFIX:-/usr/local}"                 # override: PREFIX=$HOME/.local ./install.sh
BIN_DIR="$PREFIX/bin"
TARGET="$BIN_DIR/vpn"
CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/vpn-cli/config"

# Directory this script lives in (so it works from any current directory).
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"

# Refuse to run as root: $HOME would point to /root and the config would
# be created in the wrong place.
if [ "$(id -u)" -eq 0 ]; then
    echo "Please run this script as a normal user, not root/sudo." >&2
    exit 1
fi

# Use sudo only if we cannot write to the install directory.
SUDO=""
if [ ! -w "$BIN_DIR" ] 2>/dev/null; then
    SUDO="sudo"
fi

# ---- Uninstall --------------------------------------------------------------
if [ "${1:-}" = "--uninstall" ]; then
    $SUDO rm -f "$TARGET"
    echo "Removed $TARGET"
    echo "Your config ($CONFIG_FILE) was kept. Delete it manually if you want."
    exit 0
fi

# ---- Check dependencies -----------------------------------------------------
OS="$(uname -s)"
case "$OS" in
    Darwin) deps="bash openconnect expect sudo perl" ;;
    Linux)  deps="bash openconnect expect sudo setsid" ;;
    *)      echo "Unsupported system: $OS" >&2; exit 1 ;;
esac

find_missing() {
    missing=""
    for cmd in $deps; do
        command -v "$cmd" >/dev/null 2>&1 || missing="$missing $cmd"
    done
}
find_missing

# macOS: install what is missing with Homebrew (brew must NOT run as root).
if [ -n "$missing" ] && [ "$OS" = "Darwin" ]; then
    if ! command -v brew >/dev/null 2>&1; then
        echo "Missing dependencies:$missing"
        echo "Install Homebrew first (https://brew.sh), then run this script again."
        exit 1
    fi
    for cmd in $missing; do
        case "$cmd" in
            openconnect|expect) brew install "$cmd" ;;
        esac
    done
    find_missing
fi

if [ -n "$missing" ]; then
    echo "Missing dependencies:$missing"
    if [ "$OS" = "Linux" ]; then
        echo "Install them first, for example:"
        echo "  Debian/Ubuntu : sudo apt install openconnect expect"
        echo "  Fedora/RHEL   : sudo dnf install openconnect expect"
        echo "  Arch          : sudo pacman -S openconnect expect"
    fi
    exit 1
fi

# ---- Install the script -----------------------------------------------------
$SUDO mkdir -p "$BIN_DIR"
$SUDO install -m 755 "$SRC_DIR/bin/vpn" "$TARGET"
echo "Installed $TARGET"

# ---- Config ------------------------------------------------------------------
# No config is created here. The first time you run `vpn`, it asks for your
# server, username and password and saves them (private, chmod 600) to:
#   ~/.config/vpn-cli/config
if [ -f "$CONFIG_FILE" ]; then
    echo "Existing config found, leaving it untouched: $CONFIG_FILE"
fi

# ---- Make sure `vpn` can be run from ANY directory ---------------------------
# The command works everywhere as long as its folder is listed in $PATH.
# (/usr/local/bin is in $PATH on virtually every Linux system.)
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        echo
        echo "WARNING: $BIN_DIR is not in your PATH, so 'vpn' will only work"
        echo "if you type its full path. Add this line to ~/.bashrc (or ~/.zshrc):"
        echo "    export PATH=\"$BIN_DIR:\$PATH\""
        echo "then open a new terminal."
        ;;
esac

echo
echo "Done. Open a new terminal (or run: hash -r) and type 'vpn' from any folder."
echo "On first run it will ask for your login details."
