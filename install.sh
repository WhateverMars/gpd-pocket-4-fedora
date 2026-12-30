#!/bin/bash

set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
USERNAME="$(whoami)"
SCRIPT_DEST="$HOME/.local/bin"
USER_SYSTEMD="$HOME/.config/systemd/user"
SYSTEM_SYSTEMD="/etc/systemd/system"

# Ensure directories exist
mkdir -p "$HOME/.local/bin"
mkdir -p "$USER_SYSTEMD"

check_dependencies() {
  echo "Checking dependencies..."
  local missing=0

  if ! command -v monitor-sensor &>/dev/null; then
    echo "  MISSING: monitor-sensor (sudo dnf install iio-sensor-proxy)"
    missing=1
  fi

  if ! command -v jq &>/dev/null; then
    echo "  MISSING: jq (sudo dnf install jq)"
    missing=1
  fi

  if [ $missing -eq 1 ]; then
    echo "Please install missing dependencies and re-run."
    exit 1
  fi

  echo "All dependencies found."
}

# rotate-screen.sh and the lib files it needs, shared by every component.
# `install` replaces an existing symlink instead of writing through it.
install_common_scripts() {
  mkdir -p "$SCRIPT_DEST/lib"
  install -m 755 "$REPO_DIR/scripts/rotate-screen.sh" "$SCRIPT_DEST/rotate-screen.sh"
  install -m 644 "$REPO_DIR/scripts/lib/orientation.sh" "$SCRIPT_DEST/lib/orientation.sh"
  install -m 644 "$REPO_DIR/scripts/lib/monitors.jq" "$SCRIPT_DEST/lib/monitors.jq"
}

install_orientation_fix() {
  echo "Installing orientation fix on resume..."

  install_common_scripts

  # tee would write through an existing symlink, so remove it first
  sudo rm -f "$SYSTEM_SYSTEMD/fix-orientation-resume.service"
  sed -e "s|INSTALL_USER|$USERNAME|g" -e "s|INSTALL_HOME|$HOME|g" \
    "$REPO_DIR/systemd/fix-orientation-resume.service" |
    sudo tee "$SYSTEM_SYSTEMD/fix-orientation-resume.service" >/dev/null

  sudo systemctl daemon-reload
  sudo systemctl enable fix-orientation-resume.service
  echo "Orientation fix installed and enabled."
}

install_auto_rotate() {
  echo "Installing auto-rotate screen..."

  install_common_scripts
  install -m 755 "$REPO_DIR/scripts/rotate-screen-ongoing.sh" "$SCRIPT_DEST/rotate-screen-ongoing.sh"
  install -m 644 "$REPO_DIR/systemd/auto-rotate-screen.service" "$USER_SYSTEMD/auto-rotate-screen.service"

  # re-applies the rotation when monitors are plugged/unplugged or the lid opens
  install -m 755 "$REPO_DIR/scripts/rotate-screen-on-display-change.sh" "$SCRIPT_DEST/rotate-screen-on-display-change.sh"
  install -m 644 "$REPO_DIR/systemd/fix-orientation-display-change.service" "$USER_SYSTEMD/fix-orientation-display-change.service"

  systemctl --user daemon-reload
  systemctl --user enable auto-rotate-screen.service fix-orientation-display-change.service
  # restart so an upgrade doesn't keep running the old script
  systemctl --user restart auto-rotate-screen.service fix-orientation-display-change.service
  echo "Auto-rotate installed and running."
}

install_all() {
  install_orientation_fix
  install_auto_rotate
}

check_dependencies

echo "GPD Pocket 4 Fedora fixes installer"
echo "===================================="
echo "  1) Orientation fix on resume from sleep"
echo "  2) Auto-rotate screen"
echo "  3) Everything"
read -rp "Choice [1/2/3]: " choice

case $choice in
1) install_orientation_fix ;;
2) install_auto_rotate ;;
3) install_all ;;
*) echo "Invalid choice, exiting." && exit 1 ;;
esac

echo "Done!"
