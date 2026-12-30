#!/bin/bash
# Re-apply orientation whenever the set of active displays changes
# (hotplug, lid open/close). Runs once at start to cover login too.

SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"

"$SCRIPT_DIR/rotate-screen.sh"

gdbus monitor --session --dest org.gnome.Mutter.DisplayConfig \
  --object-path /org/gnome/Mutter/DisplayConfig |
while read -r line; do
  [[ $line == *MonitorsChanged* ]] && "$SCRIPT_DIR/rotate-screen.sh"
done
