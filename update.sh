#!/usr/bin/env bash
# X-Seti - Dec 2026 - SmartLife Controller: install the widget, or update it, from this folder
#this belongs in update.sh - Version: 3
# Usage: bash update.sh      then add "SmartLife Controller" to the panel; it shows the setup command
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
mkdir "$STAGE/w"; cp -r "$HERE/metadata.json" "$HERE/contents" "$STAGE/w/"
if [ -d "$HOME/.local/share/plasma/plasmoids/org.mooheda.smartlife" ]; then ACTION=-u; else ACTION=-i; fi
kpackagetool6 -t Plasma/Applet $ACTION "$STAGE/w"
install -Dm644 "$HERE/contents/icons/org.mooheda.smartlife.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/org.mooheda.smartlife.svg"
rm -rf "$HOME/.cache/plasmashell/qmlcache"
if [ -x "$HOME/.local/bin/smartlife" ]; then bash "$HERE/contents/code/setup.sh" --update; fi
if [ "$ACTION" = -u ]; then systemctl --user restart plasma-plasmashell.service; fi
echo "Done"
