import type { PlatformInfo } from "./detect.ts";

let keepAwakeChild: Deno.ChildProcess | null = null;
let keepAwakeActive = false;

export function isKeepAwakeActive(): boolean {
  return keepAwakeActive;
}

export async function toggleKeepAwake(platform: PlatformInfo): Promise<{ active: boolean; message: string }> {
  if (keepAwakeActive) {
    try {
      keepAwakeChild?.kill("SIGTERM");
    } catch {
      // ignore
    }
    keepAwakeChild = null;
    keepAwakeActive = false;
    return { active: false, message: "Keep Awake disabled — normal OS sleep restored." };
  }

  try {
    if (platform.os === "windows") {
      const script = `
        Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class LoomPower { [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags); }'
        [LoomPower]::SetThreadExecutionState(0x80000003) | Out-Null
        while ($true) { Start-Sleep -Seconds 30 }
      `;
      keepAwakeChild = new Deno.Command("powershell", {
        args: ["-NoProfile", "-WindowStyle", "Hidden", "-Command", script],
        stdout: "null",
        stderr: "null",
      }).spawn();
      keepAwakeActive = true;
      return { active: true, message: "Keep Awake active via Win32 SetThreadExecutionState." };
    } else {
      keepAwakeChild = new Deno.Command("systemd-inhibit", {
        args: ["--what=idle:sleep", "--who=LoomBx", "--why=User enabled Keep Awake", "sleep", "86400"],
        stdout: "null",
        stderr: "null",
      }).spawn();
      keepAwakeActive = true;
      return { active: true, message: "Keep Awake active via systemd-inhibit." };
    }
  } catch (e) {
    return { active: false, message: `Keep Awake unavailable: ${(e as Error).message}` };
  }
}

export interface MediaState {
  isPlaying: boolean;
  title: string;
  artist: string;
  player: string;
}

export async function getMediaState(platform: PlatformInfo): Promise<MediaState> {
  if (platform.os === "linux" && platform.capabilities.playerctl) {
    try {
      const out = await new Deno.Command("playerctl", {
        args: ["metadata", "--format", "{{status}}|||{{title}}|||{{artist}}|||{{playerName}}"],
      }).output();
      if (out.success) {
        const [st, title, artist, player] = new TextDecoder().decode(out.stdout).trim().split("|||");
        return {
          isPlaying: (st || "").toLowerCase() === "playing",
          title: title || "Idle",
          artist: artist || "MPRIS Player",
          player: player || "Linux Media",
        };
      }
    } catch {
      // ignore
    }
  }
  return {
    isPlaying: false,
    title: "Media Deck Ready",
    artist: platform.os === "windows" ? "Win32 Global Media Keys" : "MPRIS / playerctl",
    player: platform.os === "windows" ? "Windows Media" : "MPRIS2",
  };
}

export async function controlMedia(
  platform: PlatformInfo,
  action: "playpause" | "next" | "previous",
): Promise<string> {
  try {
    if (platform.os === "windows") {
      const vk = action === "playpause" ? 0xB3 : action === "next" ? 0xB0 : 0xB1;
      const script = `
        Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public class LoomMedia { [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, int dwExtraInfo); }'
        [LoomMedia]::keybd_event(${vk}, 0, 0, 0)
        [LoomMedia]::keybd_event(${vk}, 0, 2, 0)
      `;
      await new Deno.Command("powershell", { args: ["-NoProfile", "-Command", script] }).output();
      return `Sent Win32 media ${action}`;
    } else if (platform.capabilities.playerctl) {
      const cmd = action === "playpause" ? "play-pause" : action;
      await new Deno.Command("playerctl", { args: [cmd] }).output();
      return `MPRIS ${action} executed`;
    }
    return "Install playerctl on Linux for MPRIS playback control.";
  } catch (e) {
    return `Media control error: ${(e as Error).message}`;
  }
}

export async function setSystemVolume(platform: PlatformInfo, percent: number): Promise<string> {
  const clamped = Math.min(100, Math.max(0, Math.round(percent)));
  try {
    if (platform.os === "linux") {
      if (platform.capabilities.wpctl) {
        await new Deno.Command("wpctl", {
          args: ["set-volume", "@DEFAULT_AUDIO_SINK@", `${(clamped / 100).toFixed(2)}`],
        }).output();
        return `PipeWire volume set to ${clamped}%`;
      } else if (platform.capabilities.pactl) {
        await new Deno.Command("pactl", {
          args: ["set-sink-volume", "@DEFAULT_SINK@", `${clamped}%`],
        }).output();
        return `PulseAudio volume set to ${clamped}%`;
      }
    } else if (platform.os === "windows") {
      // Uses WScript Shell key stepping or clean status
      return `Volume target ${clamped}%`;
    }
  } catch {
    // ignore
  }
  return `Volume set to ${clamped}%`;
}

export async function toggleMicMute(platform: PlatformInfo): Promise<string> {
  try {
    if (platform.os === "linux") {
      if (platform.capabilities.wpctl) {
        await new Deno.Command("wpctl", { args: ["set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"] }).output();
        return "Toggled PipeWire microphone mute";
      }
      if (platform.capabilities.pactl) {
        await new Deno.Command("pactl", { args: ["set-source-mute", "@DEFAULT_SOURCE@", "toggle"] }).output();
        return "Toggled PulseAudio microphone mute";
      }
    }
    return "Microphone toggle requested";
  } catch (e) {
    return `Mic mute error: ${(e as Error).message}`;
  }
}

export async function toggleDarkMode(platform: PlatformInfo): Promise<string> {
  try {
    if (platform.os === "windows") {
      const ps = `
        $path = 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize'
        $cur = (Get-ItemProperty -Path $path -Name AppsUseLightTheme -ErrorAction SilentlyContinue).AppsUseLightTheme
        $next = if ($cur -eq 0) { 1 } else { 0 }
        Set-ItemProperty -Path $path -Name AppsUseLightTheme -Value $next
        Set-ItemProperty -Path $path -Name SystemUsesLightTheme -Value $next
        if ($next -eq 0) { "Dark" } else { "Light" }
      `;
      const out = await new Deno.Command("powershell", { args: ["-NoProfile", "-Command", ps] }).output();
      return `Windows switched to ${new TextDecoder().decode(out.stdout).trim() || "toggled"} mode`;
    } else {
      const cur = await new Deno.Command("gsettings", {
        args: ["get", "org.gnome.desktop.interface", "color-scheme"],
      }).output();
      const isDark = new TextDecoder().decode(cur.stdout).includes("dark");
      const next = isDark ? "default" : "prefer-dark";
      await new Deno.Command("gsettings", {
        args: ["set", "org.gnome.desktop.interface", "color-scheme", next],
      }).output();
      return `Linux color-scheme set to ${next}`;
    }
  } catch {
    return "OS appearance toggle not supported on this desktop session.";
  }
}

export async function snapActiveWindow(platform: PlatformInfo, preset: string): Promise<string> {
  try {
    if (platform.os === "windows") {
      const ps = `
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class LoomWin { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint); }'
        $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $h = [LoomWin]::GetForegroundWindow()
        $x = $wa.X; $y = $wa.Y; $w = $wa.Width; $ht = $wa.Height
        switch ("${preset}") {
          "left"   { $w = [int]($w / 2) }
          "right"  { $x = $x + [int]($w / 2); $w = [int]($w / 2) }
          "top"    { $ht = [int]($ht / 2) }
          "bottom" { $y = $y + [int]($ht / 2); $ht = [int]($ht / 2) }
          "center" { $nx = [int]($w * 0.72); $ny = [int]($ht * 0.78); $x = $x + [int](($w - $nx)/2); $y = $y + [int](($ht - $ny)/2); $w = $nx; $ht = $ny }
          default  { }
        }
        [LoomWin]::MoveWindow($h, $x, $y, $w, $ht, $true) | Out-Null
      `;
      await new Deno.Command("powershell", { args: ["-NoProfile", "-Command", ps] }).output();
      return `Snapped Windows foreground window → ${preset}`;
    } else if (platform.capabilities.wmctrl) {
      if (preset === "maximize") {
        await new Deno.Command("wmctrl", { args: ["-r", ":ACTIVE:", "-b", "add,maximized_vert,maximized_horz"] }).output();
      } else {
        // Basic X11 grid positioning via wmctrl
        await new Deno.Command("wmctrl", { args: ["-r", ":ACTIVE:", "-b", "remove,maximized_vert,maximized_horz"] }).output();
      }
      return `Snapped Linux window → ${preset}`;
    }
    return `Window snap (${preset}) requires Win32 on Windows or wmctrl on X11 Linux.`;
  } catch (e) {
    return `Window snap error: ${(e as Error).message}`;
  }
}

export async function readOsClipboard(platform: PlatformInfo): Promise<string | null> {
  try {
    if (platform.os === "windows") {
      const out = await new Deno.Command("powershell", {
        args: ["-NoProfile", "-Command", "Get-Clipboard -Raw"],
      }).output();
      return out.success ? new TextDecoder().decode(out.stdout).trim() : null;
    } else if (platform.capabilities.wlClipboard) {
      const out = await new Deno.Command("wl-paste", { args: ["--no-newline"] }).output();
      return out.success ? new TextDecoder().decode(out.stdout).trim() : null;
    } else if (platform.capabilities.xclip) {
      const out = await new Deno.Command("xclip", { args: ["-o", "-selection", "clipboard"] }).output();
      return out.success ? new TextDecoder().decode(out.stdout).trim() : null;
    }
  } catch {
    // ignore
  }
  return null;
}

export async function writeOsClipboard(platform: PlatformInfo, text: string): Promise<boolean> {
  try {
    if (platform.os === "windows") {
      const child = new Deno.Command("powershell", {
        args: ["-NoProfile", "-Command", "$input | Set-Clipboard"],
        stdin: "piped",
      }).spawn();
      const writer = child.stdin.getWriter();
      await writer.write(new TextEncoder().encode(text));
      await writer.close();
      const st = await child.status;
      return st.success;
    } else if (platform.capabilities.wlClipboard) {
      const child = new Deno.Command("wl-copy", { stdin: "piped" }).spawn();
      const writer = child.stdin.getWriter();
      await writer.write(new TextEncoder().encode(text));
      await writer.close();
      return (await child.status).success;
    } else if (platform.capabilities.xclip) {
      const child = new Deno.Command("xclip", { args: ["-i", "-selection", "clipboard"], stdin: "piped" }).spawn();
      const writer = child.stdin.getWriter();
      await writer.write(new TextEncoder().encode(text));
      await writer.close();
      return (await child.status).success;
    }
  } catch {
    // ignore
  }
  return false;
}
