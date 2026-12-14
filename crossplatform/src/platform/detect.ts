export interface PlatformInfo {
  os: "windows" | "linux" | "darwin";
  arch: string;
  osRelease: string;
  hostname: string;
  cpuCount: number;
  desktopEnv: string;
  homeDir: string;
  capabilities: {
    ffmpeg: boolean;
    magick: boolean;
    playerctl: boolean;
    wpctl: boolean;
    pactl: boolean;
    wlClipboard: boolean;
    xclip: boolean;
    wmctrl: boolean;
    hyprctl: boolean;
    powershell: boolean;
  };
}

async function hasCommand(cmd: string): Promise<boolean> {
  const probe = Deno.build.os === "windows" ? "where" : "which";
  try {
    const out = await new Deno.Command(probe, {
      args: [cmd],
      stdout: "null",
      stderr: "null",
    }).output();
    return out.success;
  } catch {
    return false;
  }
}

export async function detectPlatform(): Promise<PlatformInfo> {
  const os = Deno.build.os as "windows" | "linux" | "darwin";
  const arch = Deno.build.arch;
  const homeDir =
    Deno.env.get("HOME") ||
    Deno.env.get("USERPROFILE") ||
    (os === "windows" ? "C:\\Users\\Public" : "/tmp");

  let desktopEnv = os === "windows" ? "Windows Desktop (Win32/DWM)" : "Unknown";
  if (os === "linux") {
    const xdg = Deno.env.get("XDG_CURRENT_DESKTOP") || Deno.env.get("DESKTOP_SESSION") || "Linux Desktop";
    const session = Deno.env.get("XDG_SESSION_TYPE") || (Deno.env.get("WAYLAND_DISPLAY") ? "wayland" : "x11");
    desktopEnv = `${xdg} (${session})`;
  }

  const [ffmpeg, magick, playerctl, wpctl, pactl, wlClipboard, xclip, wmctrl, hyprctl, powershell] =
    await Promise.all([
      hasCommand("ffmpeg"),
      hasCommand("magick"),
      os === "linux" ? hasCommand("playerctl") : Promise.resolve(false),
      os === "linux" ? hasCommand("wpctl") : Promise.resolve(false),
      os === "linux" ? hasCommand("pactl") : Promise.resolve(false),
      os === "linux" ? hasCommand("wl-paste") : Promise.resolve(false),
      os === "linux" ? hasCommand("xclip") : Promise.resolve(false),
      os === "linux" ? hasCommand("wmctrl") : Promise.resolve(false),
      os === "linux" ? hasCommand("hyprctl") : Promise.resolve(false),
      os === "windows" ? hasCommand("powershell") : Promise.resolve(false),
    ]);

  let hostname = "localhost";
  try {
    hostname = Deno.hostname();
  } catch {
    // ignore
  }

  return {
    os,
    arch,
    osRelease: Deno.osRelease(),
    hostname,
    cpuCount: navigator.hardwareConcurrency || 4,
    desktopEnv,
    homeDir,
    capabilities: {
      ffmpeg,
      magick,
      playerctl,
      wpctl,
      pactl,
      wlClipboard,
      xclip,
      wmctrl,
      hyprctl,
      powershell,
    },
  };
}
