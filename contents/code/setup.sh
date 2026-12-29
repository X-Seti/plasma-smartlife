#!/usr/bin/env bash
# X-Seti - Dec 2026 - SmartLife Controller: set up your Smart Life / Tuya devices
#this belongs in contents/code/setup.sh - Version: 2
#
# Makes a small Python folder of its own in ~/.local/share/plasma-smartlife and a ~/.local/bin/smartlife
# command, then asks for your Smart Life User Code and shows a QR code to scan. The command runs the program
# inside the installed widget, so a widget update from the KDE Store updates it too.
# Usage: bash setup.sh            install and set up (run again to sign in again)
#        bash setup.sh --update   only refresh the program (keeps your devices)
#        bash setup.sh --remove   sign out and remove everything but the widget itself
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="$HOME/.local/share/plasma-smartlife"
BIN="$HOME/.local/bin/smartlife"
ICON="$HOME/.local/share/icons/hicolor/scalable/apps/org.mooheda.smartlife.svg"

if [ "${1:-}" = "--remove" ]; then
    [ -x "$BIN" ] && { "$BIN" signout || true; }
    rm -rf "$DIR" "$HOME/.config/plasma-smartlife"
    rm -f "$BIN" "$ICON"
    echo "Removed. Take the widget off the panel, and uninstall it from Add Widgets."
    exit 0
fi

command -v python3 >/dev/null || { echo "Python 3 is needed: install python3 and run this again"; exit 1; }
mkdir -p "$DIR" "$HOME/.local/bin" "$(dirname "$ICON")"
install -m644 "$HERE/smartlife.py" "$DIR/smartlife.py"
[ -f "$HERE/../icons/org.mooheda.smartlife.svg" ] && install -m644 "$HERE/../icons/org.mooheda.smartlife.svg" "$ICON"
if [ ! -x "$DIR/venv/bin/pip" ]; then
    rm -rf "$DIR/venv"
    python3 -m venv "$DIR/venv" || { rm -rf "$DIR/venv"; echo; echo "On Debian and Ubuntu, first run:  sudo apt install python3-venv"; exit 1; }
fi
echo "Getting the Python packages it needs (tinytuya, tuya-device-sharing-sdk, qrcode)..."
"$DIR/venv/bin/pip" install -q --disable-pip-version-check tinytuya tuya-device-sharing-sdk qrcode
cat > "$BIN" <<'EOF'
#!/bin/sh
# SmartLife Controller: runs the program inside the installed widget, or the copy made at setup
D="$HOME/.local/share/plasma-smartlife"
for P in "$HOME/.local/share/plasma/plasmoids/org.mooheda.smartlife" /usr/share/plasma/plasmoids/org.mooheda.smartlife; do
    [ -f "$P/contents/code/smartlife.py" ] && exec "$D/venv/bin/python" -B "$P/contents/code/smartlife.py" "$@"
done
exec "$D/venv/bin/python" -B "$D/smartlife.py" "$@"
EOF
chmod 755 "$BIN"
[ "${1:-}" = "--update" ] || "$BIN" setup
