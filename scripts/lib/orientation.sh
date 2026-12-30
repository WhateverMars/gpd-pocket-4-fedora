#!/bin/bash

export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus

LIB_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
OSK_KEY="org.gnome.desktop.a11y.applications screen-keyboard-enabled"
MUTTER=(org.gnome.Mutter.DisplayConfig /org/gnome/Mutter/DisplayConfig org.gnome.Mutter.DisplayConfig)

# rotate the built-in panel to a Mutter transform (0-3), leaving other monitors alone
rotate_builtin() {
  local state args
  state=$(busctl --user --json=short call "${MUTTER[@]}" GetCurrentState) || return 1
  mapfile -t args < <(jq -r --argjson target "$1" -f "$LIB_DIR/monitors.jq" <<<"$state")
  (( ${#args[@]} )) || return 0    # panel off or already correct -> nothing to do
  busctl --user call "${MUTTER[@]}" ApplyMonitorsConfig \
    'uua(iiduba(ssa{sv}))a{sv}' "${args[@]}"
}

apply() {
  case "$1" in
  right-up)
    rotate_builtin 3
    gsettings set $OSK_KEY false
    ;;
  normal)
    rotate_builtin 0
    gsettings set $OSK_KEY true
    ;;
  bottom-up)
    rotate_builtin 2
    gsettings set $OSK_KEY true
    ;;
  left-up)
    rotate_builtin 1
    gsettings set $OSK_KEY false
    ;;
  undefined) ;; # device lying flat -> keep the current rotation
  *) echo "Unknown orientation: $1" && exit 1 ;;
  esac
}
