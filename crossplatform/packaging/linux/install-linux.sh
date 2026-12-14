#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
ICON_BASE="$HOME/.local/share/icons/hicolor"

echo "==> Installing LoomBx (100% local, user-scoped)..."
mkdir -p "$BIN_DIR" "$APP_DIR"
cp "$SCRIPT_DIR/loombx" "$BIN_DIR/loombx"
chmod +x "$BIN_DIR/loombx"

for sz in 64 128 256 512; do
    if [ -f "$SCRIPT_DIR/icons/loombx-${sz}.png" ]; then
        mkdir -p "$ICON_BASE/${sz}x${sz}/apps"
        cp "$SCRIPT_DIR/icons/loombx-${sz}.png" "$ICON_BASE/${sz}x${sz}/apps/loombx.png"
    fi
done

sed "s|^Exec=loombx|Exec=$BIN_DIR/loombx|" "$SCRIPT_DIR/loombx.desktop" > "$APP_DIR/loombx.desktop"
chmod +x "$APP_DIR/loombx.desktop"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APP_DIR" 2>/dev/null || true
fi

echo "==> Installed LoomBx to $BIN_DIR/loombx and registered desktop entry."
echo "    Run 'loombx' or launch LoomBx from your application menu."
