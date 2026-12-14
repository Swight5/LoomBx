#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH"
ROOT="/Users/chucklee/.gemini/antigravity/scratch/LoomBx"
CP_DIR="$ROOT/crossplatform"
ASSETS_DIR="$ROOT/assets"
STAGE_DIR="$ROOT/dist/crossplatform"
RELEASE_DIR="$ROOT/dist/releases"

mkdir -p "$STAGE_DIR" "$RELEASE_DIR"

echo "==> [1/4] Preparing embedded Liquid Glass UI & LoomBx icon..."
cp "$ASSETS_DIR/linux/loombx-128.png" "$CP_DIR/icon_128.png"
cd "$CP_DIR"
deno eval '
import { renderAppHTML } from "./src/ui/app_bundle.ts";
const html = renderAppHTML("__LOOMBX_TOKEN__", "__LOOMBX_ICON__");
await Deno.writeTextFile("ui_template.html", html);
console.log("Wrote ui_template.html:", html.length, "bytes");
'

echo "==> [2/4] Cross-compiling native Go Windows releases (x64 & ARM64, GUI subsystem)..."
for ARCH_PAIR in "x64:amd64" "arm64:arm64"; do
    LABEL="${ARCH_PAIR%%:*}"
    GOARCH_VAL="${ARCH_PAIR##*:}"
    WIN_DIR="$STAGE_DIR/LoomBx-1.0.0-windows-${LABEL}"
    rm -rf "$WIN_DIR"
    mkdir -p "$WIN_DIR"

    CGO_ENABLED=0 GOOS=windows GOARCH="$GOARCH_VAL" \
      go build -trimpath -ldflags="-s -w -H=windowsgui" -o "$WIN_DIR/LoomBx.exe" .

    cp "$ASSETS_DIR/LoomBx.ico" "$WIN_DIR/LoomBx.ico"
    cp "$CP_DIR/packaging/windows/install-windows.ps1" "$WIN_DIR/"
    cat > "$WIN_DIR/README-Windows.txt" << TXT
LoomBx 1.0.0 for Windows (${LABEL})
=================================
100% Local Radial Utility, Dynamic Island HUD, and Modular Desktop Suite.
Native zero-dependency executable bound strictly to loopback 127.0.0.1.

Quick Start:
- Double-click LoomBx.exe to launch immediately (portable, zero installation).
- Or right-click install-windows.ps1 -> "Run with PowerShell" to add Start Menu,
  Desktop, and File Explorer "Send To" shortcuts.
TXT

    rm -f "$RELEASE_DIR/LoomBx-1.0.0-windows-${LABEL}.zip"
    (cd "$STAGE_DIR" && zip -qr "$RELEASE_DIR/LoomBx-1.0.0-windows-${LABEL}.zip" "LoomBx-1.0.0-windows-${LABEL}")
done

echo "==> [3/4] Cross-compiling native Go Linux releases (x86_64 & ARM64, static ELF64)..."
for ARCH_PAIR in "x86_64:amd64" "arm64:arm64"; do
    LABEL="${ARCH_PAIR%%:*}"
    GOARCH_VAL="${ARCH_PAIR##*:}"
    LIN_DIR="$STAGE_DIR/LoomBx-1.0.0-linux-${LABEL}"
    rm -rf "$LIN_DIR"
    mkdir -p "$LIN_DIR/icons"

    CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH_VAL" \
      go build -trimpath -ldflags="-s -w" -o "$LIN_DIR/loombx" .

    chmod +x "$LIN_DIR/loombx"
    cp "$ASSETS_DIR/linux/"*.png "$LIN_DIR/icons/"
    cp "$CP_DIR/packaging/linux/loombx.desktop" "$LIN_DIR/"
    cp "$CP_DIR/packaging/linux/install-linux.sh" "$LIN_DIR/"
    chmod +x "$LIN_DIR/install-linux.sh"

    cat > "$LIN_DIR/README-Linux.txt" << TXT
LoomBx 1.0.0 for Linux (${LABEL})
=================================
100% Local Radial Utility, Dynamic Island HUD, and Modular Desktop Suite.
Native static zero-dependency binary bound strictly to loopback 127.0.0.1.

Quick Start:
  ./loombx                # Run immediately (portable)
  ./install-linux.sh      # Install into ~/.local/bin and desktop launcher menu

Optional Linux native desktop enhancers (auto-detected if installed):
  playerctl (MPRIS media), wpctl/pactl (PipeWire/PulseAudio), wl-clipboard/xclip,
  wmctrl (X11 window snap), ffmpeg (local media transcoding).
TXT

    rm -f "$RELEASE_DIR/LoomBx-1.0.0-linux-${LABEL}.tar.gz"
    tar -czf "$RELEASE_DIR/LoomBx-1.0.0-linux-${LABEL}.tar.gz" -C "$STAGE_DIR" "LoomBx-1.0.0-linux-${LABEL}"
done

echo "==> [4/4] Verifying all native binaries & updating SHA256SUMS.txt..."
file "$STAGE_DIR/LoomBx-1.0.0-windows-x64/LoomBx.exe" \
     "$STAGE_DIR/LoomBx-1.0.0-windows-arm64/LoomBx.exe" \
     "$STAGE_DIR/LoomBx-1.0.0-linux-x86_64/loombx" \
     "$STAGE_DIR/LoomBx-1.0.0-linux-arm64/loombx"

cd "$RELEASE_DIR"
shasum -a 256 LoomBx-1.0.0-* > SHA256SUMS.txt
ls -lh "$RELEASE_DIR"
cat SHA256SUMS.txt
