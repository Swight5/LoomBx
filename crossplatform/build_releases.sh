#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:$PATH"
ROOT="/Users/chucklee/.gemini/antigravity/scratch/LoomBx"
CP_DIR="$ROOT/crossplatform"
ASSETS_DIR="$ROOT/assets"
STAGE_DIR="$ROOT/dist/crossplatform"
RELEASE_DIR="$ROOT/dist/releases"

mkdir -p "$STAGE_DIR" "$RELEASE_DIR"

echo "==> [1/5] Generating embedded base64 LoomBx icon module..."
python3 - << 'PY'
import base64, pathlib
png = pathlib.Path("/Users/chucklee/.gemini/antigravity/scratch/LoomBx/assets/linux/loombx-128.png").read_bytes()
b64 = base64.b64encode(png).decode("ascii")
out = pathlib.Path("/Users/chucklee/.gemini/antigravity/scratch/LoomBx/crossplatform/src/ui/icon_data.ts")
out.write_text(f'export const LOOMBX_ICON_DATA_URI = "data:image/png;base64,{b64}";\n')
print("Wrote icon_data.ts:", len(b64), "bytes base64")
PY

cd "$CP_DIR"
echo "==> [2/5] Type-checking TypeScript sources with deno check..."
deno check src/main.ts

PERMS=(
    --allow-read
    --allow-write
    --allow-env
    --allow-sys
    --allow-run
    --allow-net=127.0.0.1
    --no-remote
)

echo "==> [3/5] Cross-compiling Windows x86_64 release (PE32+, --no-terminal, embedded .ico)..."
WIN_X64_DIR="$STAGE_DIR/LoomBx-1.0.0-windows-x64"
rm -rf "$WIN_X64_DIR"
mkdir -p "$WIN_X64_DIR"
deno compile "${PERMS[@]}" \
    --target x86_64-pc-windows-msvc \
    --no-terminal \
    --icon "$ASSETS_DIR/LoomBx.ico" \
    --app-name LoomBx \
    --output "$WIN_X64_DIR/LoomBx.exe" \
    src/main.ts

cp "$ASSETS_DIR/LoomBx.ico" "$WIN_X64_DIR/LoomBx.ico"
cp "$CP_DIR/packaging/windows/install-windows.ps1" "$WIN_X64_DIR/"
cat > "$WIN_X64_DIR/README-Windows.txt" << 'TXT'
LoomBx 1.0.0 for Windows (x86_64)
=================================
100% Local Radial Utility, Dynamic Island HUD, and Modular Desktop Suite.
Compiled with loopback-only runtime permissions (--allow-net=127.0.0.1).

Quick Start:
- Double-click LoomBx.exe to launch immediately (portable, zero installation).
- Or right-click install-windows.ps1 -> "Run with PowerShell" to add Start Menu,
  Desktop, and File Explorer "Send To" shortcuts.
TXT

rm -f "$RELEASE_DIR/LoomBx-1.0.0-windows-x64.zip"
(cd "$STAGE_DIR" && zip -qr "$RELEASE_DIR/LoomBx-1.0.0-windows-x64.zip" "LoomBx-1.0.0-windows-x64")

echo "==> [4/5] Cross-compiling Linux x86_64 & ARM64 releases (ELF64)..."
for ARCH_PAIR in "x86_64:x86_64-unknown-linux-gnu" "arm64:aarch64-unknown-linux-gnu"; do
    LABEL="${ARCH_PAIR%%:*}"
    TARGET="${ARCH_PAIR##*:}"
    LIN_DIR="$STAGE_DIR/LoomBx-1.0.0-linux-${LABEL}"
    rm -rf "$LIN_DIR"
    mkdir -p "$LIN_DIR/icons"

    deno compile "${PERMS[@]}" \
        --target "$TARGET" \
        --app-name LoomBx \
        --output "$LIN_DIR/loombx" \
        src/main.ts

    chmod +x "$LIN_DIR/loombx"
    cp "$ASSETS_DIR/linux/"*.png "$LIN_DIR/icons/"
    cp "$CP_DIR/packaging/linux/loombx.desktop" "$LIN_DIR/"
    cp "$CP_DIR/packaging/linux/install-linux.sh" "$LIN_DIR/"
    chmod +x "$LIN_DIR/install-linux.sh"

    cat > "$LIN_DIR/README-Linux.txt" << TXT
LoomBx 1.0.0 for Linux (${LABEL})
=================================
100% Local Radial Utility, Dynamic Island HUD, and Modular Desktop Suite.
Compiled with loopback-only runtime permissions (--allow-net=127.0.0.1).

Quick Start:
  ./loombx                # Run immediately (portable)
  ./install-linux.sh      # Install into ~/.local/bin and desktop launcher menu

Optional Linux native desktop enhancers (auto-detected if installed):
  playerctl (MPRIS media), wpctl/pactl (PipeWire/PulseAudio), wl-clipboard/xclip,
  wmctrl (X11 window snap), ffmpeg (local video/WebP transcoding).
TXT

    rm -f "$RELEASE_DIR/LoomBx-1.0.0-linux-${LABEL}.tar.gz"
    tar -czf "$RELEASE_DIR/LoomBx-1.0.0-linux-${LABEL}.tar.gz" -C "$STAGE_DIR" "LoomBx-1.0.0-linux-${LABEL}"
done

echo "==> [5/5] Verifying built cross-platform binaries..."
file "$WIN_X64_DIR/LoomBx.exe" \
     "$STAGE_DIR/LoomBx-1.0.0-linux-x86_64/loombx" \
     "$STAGE_DIR/LoomBx-1.0.0-linux-arm64/loombx"

ls -lh "$RELEASE_DIR"
