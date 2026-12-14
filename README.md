<p align="center">
  <img src="assets/LoomBx-1024.png" width="160" alt="LoomBx Icon" />
</p>

<h1 align="center">LoomBx</h1>

<p align="center">
  <strong>The 100% Local Radial Command Ring, Dynamic Notch Island, and Modular Desktop Power Suite.</strong><br/>
  Native Swift 6 / SwiftUI for macOS (Apple Silicon + Intel) • Standalone Desktop Releases for Windows &amp; Linux.
</p>

<p align="center">
  <a href="https://github.com/Swight5/LoomBx/releases/latest"><strong>Download v1.0.0 Releases →</strong></a>
</p>

---

## Highlights

### 1. Loom Radial Command Ring
Summon an 8-petal Liquid Glass radial wheel directly under your cursor (`⌥ Space` or double-tap `⌥` on macOS; `Alt+Space` on Windows/Linux). Drag files onto the ring, select them in Finder, or open with no selection for instant system actions:
- **Images**: Convert (PNG / JPEG / WebP), smart quality compression, **on-device Apple Vision neural background cutout**, EXIF/GPS privacy scrubber, on-device Vision OCR text copy, 50% resize, and combine images into PDF.
- **PDFs**: Compress, merge, split per page, render pages to PNG, extract text, and AES-256 password-encrypt.
- **Video & Audio**: Compress to 720p MP4, extract M4A audio, convert to animated GIF, mute video track, 15s quick trim, M4A/WAV/MP3 conversion, and codec/bitrate inspection.
- **Folders, Apps & Files**: Undoable Folder Tidy, ZIP archival, SHA-256 checksums, native Share Sheet, safe Trash, and App Leftover Inspector.
- **System Quick Ring**: Keep Awake, Screen OCR, Native Color Loupe, Dark/Light toggle, Focus Sprint, 8-Way **Window Snap Radial Sub-Ring**, Camera Mirror, and Clipboard Vault.

### 2. Dynamic Notch Island
A hardware-hugging interactive capsule anchored to the MacBook notch (or floating cleanly top-center on external monitors, Windows, and Linux):
- **Media Deck**: Live track info, animated equalizer bars, and playback controls (Apple Music, Spotify, Linux MPRIS, Win32 media keys).
- **Loom Drop Shelf**: Drag files into the notch to stage them temporarily, drag out anywhere, or send straight into the Radial Ring.
- **Hardware HUD**: Real-time CPU, memory, battery, thermal state, and network speed.
- **Focus Sprint & Quick Camera Mirror**: Built-in Pomodoro timer plus a local-only live camera preview (never records).

### 3. Modular Control Center
Toggle any of the 8 modules on or off independently — disabled modules consume zero background CPU:
- Real-Time Hardware Telemetry sparklines (Mach/IOKit on macOS, `/proc` & `/sys` on Linux, CIM/WMI on Windows)
- Local Clipboard Vault with automatic hex color swatch detection + Screen Color Loupe
- Window Layout Snapper (`⌃⌥ ←/→/↑/↓/↩/C` on macOS; Win32 / X11 on Windows & Linux)
- Audio Device & Master Volume / Mic Mute Hub (CoreAudio / PipeWire / PulseAudio)
- Undoable Folder Tidy (`.loombx-tidy-undo.json`), Forgotten Screenshot Cleaner, and Safe App Leftover Inspector
- 4 Liquid Glass themes (*Liquid Prism*, *Obsidian Pro*, *Aurora Mist*, *Graphite Pure*)

---

## 100% Local & Safe By Design

- **Zero cloud uploads** — all conversions, Vision neural cutouts, OCR, PDF encryption, and hardware telemetry execute strictly on-device.
- **Zero telemetry & zero auto-update phone-homes**.
- **Non-destructive outputs** — processed files save beside originals with unique suffixes; cleanups move safely to Trash.
- **Windows & Linux runtime network lockdown** — compiled with `--allow-net=127.0.0.1` and a per-session random CSRF token.

---

## Downloads (v1.0.0)

Grab the latest release from [GitHub Releases](https://github.com/Swight5/LoomBx/releases/latest):

| OS & Architecture | Artifact | Notes |
| :--- | :--- | :--- |
| **macOS Universal** (`arm64` + `x86_64`) | `LoomBx-1.0.0-macos-universal.dmg` / `.zip` | Drag `LoomBx.app` into `/Applications` (macOS 14+) |
| **Windows x64** (`x86_64`) | `LoomBx-1.0.0-windows-x64.zip` | Native zero-dep `LoomBx.exe` + `install-windows.ps1` |
| **Windows ARM64** (`aarch64`) | `LoomBx-1.0.0-windows-arm64.zip` | Native ARM64 `LoomBx.exe` + `install-windows.ps1` |
| **Linux x86_64** | `LoomBx-1.0.0-linux-x86_64.tar.gz` | Static ELF64 `loombx` + `.desktop` + `install-linux.sh` |
| **Linux ARM64** (`aarch64`) | `LoomBx-1.0.0-linux-arm64.tar.gz` | Static ELF64 `loombx` + `.desktop` + `install-linux.sh` |

Verify downloads against `SHA256SUMS.txt` included in the release.

---

## Building from Source

### macOS (Swift 6)
```bash
./macos/build_macos.sh
```

### Windows & Linux (Deno)
```bash
./crossplatform/build_releases.sh
```

## License

MIT — see [LICENSE](LICENSE).
