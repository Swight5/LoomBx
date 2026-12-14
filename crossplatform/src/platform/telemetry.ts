export interface TelemetrySnapshot {
  cpuPercent: number;
  memoryUsedGB: number;
  memoryTotalGB: number;
  memoryPercent: number;
  diskFreeGB: number;
  diskTotalGB: number;
  networkDownKBps: number;
  networkUpKBps: number;
  batteryPercent: number | null;
  isCharging: boolean;
  temperatureC: number | null;
  thermalLabel: string;
  uptimeFormatted: string;
  osLabel: string;
}

let prevCpuTotal = 0;
let prevCpuIdle = 0;
let prevNetRx = 0;
let prevNetTx = 0;
let prevNetTime = 0;

function formatUptime(sec: number): string {
  const s = Math.max(0, Math.floor(sec));
  const d = Math.floor(s / 86400);
  const h = Math.floor((s % 86400) / 3600);
  const m = Math.floor((s % 3600) / 60);
  return d > 0 ? `${d}d ${h}h` : `${h}h ${m}m`;
}

async function sampleLinux(): Promise<TelemetrySnapshot> {
  // 1. CPU from /proc/stat
  let cpuPercent = 0;
  try {
    const stat = await Deno.readTextFile("/proc/stat");
    const first = stat.split("\n")[0] || "";
    const parts = first.trim().split(/\s+/).slice(1).map(Number);
    if (parts.length >= 4) {
      const idle = parts[3] + (parts[4] || 0);
      const total = parts.reduce((a, b) => a + (Number.isFinite(b) ? b : 0), 0);
      if (prevCpuTotal > 0 && total > prevCpuTotal) {
        const dTotal = total - prevCpuTotal;
        const dIdle = idle - prevCpuIdle;
        cpuPercent = Math.min(100, Math.max(0, ((dTotal - dIdle) / dTotal) * 100));
      }
      prevCpuTotal = total;
      prevCpuIdle = idle;
    }
  } catch {
    const load = Deno.loadavg()[0] || 0;
    cpuPercent = Math.min(100, (load / Math.max(1, navigator.hardwareConcurrency || 4)) * 100);
  }

  // 2. Memory via Deno.systemMemoryInfo()
  const mem = Deno.systemMemoryInfo();
  const totalGB = mem.total / (1024 * 1024);
  const availGB = (mem.available || mem.free) / (1024 * 1024);
  const usedGB = Math.max(0, totalGB - availGB);
  const memPct = totalGB > 0 ? Math.min(100, (usedGB / totalGB) * 100) : 0;

  // 3. Network from /proc/net/dev
  let downKBps = 0;
  let upKBps = 0;
  try {
    const netText = await Deno.readTextFile("/proc/net/dev");
    let rx = 0;
    let tx = 0;
    for (const line of netText.split("\n").slice(2)) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith("lo:")) continue;
      const cols = trimmed.split(/[:\s]+/).filter(Boolean);
      if (cols.length >= 10) {
        rx += Number(cols[1]) || 0;
        tx += Number(cols[9]) || 0;
      }
    }
    const now = performance.now();
    if (prevNetTime > 0) {
      const dt = Math.max(0.2, (now - prevNetTime) / 1000);
      downKBps = Math.max(0, (rx - prevNetRx) / 1024 / dt);
      upKBps = Math.max(0, (tx - prevNetTx) / 1024 / dt);
    }
    prevNetRx = rx;
    prevNetTx = tx;
    prevNetTime = now;
  } catch {
    // ignore
  }

  // 4. Battery from /sys/class/power_supply
  let batteryPercent: number | null = null;
  let isCharging = false;
  try {
    for await (const entry of Deno.readDir("/sys/class/power_supply")) {
      if (entry.name.startsWith("BAT")) {
        const cap = await Deno.readTextFile(`/sys/class/power_supply/${entry.name}/capacity`);
        const st = await Deno.readTextFile(`/sys/class/power_supply/${entry.name}/status`).catch(() => "");
        batteryPercent = Math.min(100, Math.max(0, Number(cap.trim())));
        isCharging = st.trim().toLowerCase() === "charging";
        break;
      }
    }
  } catch {
    // desktop PC
  }

  // 5. Thermal zone temperature
  let tempC: number | null = null;
  try {
    for await (const entry of Deno.readDir("/sys/class/thermal")) {
      if (entry.name.startsWith("thermal_zone")) {
        const raw = await Deno.readTextFile(`/sys/class/thermal/${entry.name}/temp`);
        const val = Number(raw.trim());
        if (Number.isFinite(val) && val > 1000 && val < 130000) {
          tempC = Math.round((val / 1000) * 10) / 10;
          break;
        }
      }
    }
  } catch {
    // ignore
  }

  // 6. Disk via df
  let diskFreeGB = 0;
  let diskTotalGB = 0;
  try {
    const out = await new Deno.Command("df", { args: ["-B1", "/"] }).output();
    const lines = new TextDecoder().decode(out.stdout).trim().split("\n");
    if (lines.length >= 2) {
      const cols = lines[1].trim().split(/\s+/);
      diskTotalGB = (Number(cols[1]) || 0) / 1e9;
      diskFreeGB = (Number(cols[3]) || 0) / 1e9;
    }
  } catch {
    // ignore
  }

  const thermalLabel =
    tempC === null ? "Nominal" : tempC >= 85 ? "Hot" : tempC >= 68 ? "Warm" : "Nominal";

  return {
    cpuPercent: Math.round(cpuPercent * 10) / 10,
    memoryUsedGB: Math.round(usedGB * 100) / 100,
    memoryTotalGB: Math.round(totalGB * 10) / 10,
    memoryPercent: Math.round(memPct * 10) / 10,
    diskFreeGB: Math.round(diskFreeGB * 10) / 10,
    diskTotalGB: Math.round(diskTotalGB * 10) / 10,
    networkDownKBps: Math.round(downKBps),
    networkUpKBps: Math.round(upKBps),
    batteryPercent,
    isCharging,
    temperatureC: tempC,
    thermalLabel,
    uptimeFormatted: formatUptime(Deno.osUptime()),
    osLabel: `Linux ${Deno.build.arch} (${Deno.osRelease()})`,
  };
}

async function sampleWindows(): Promise<TelemetrySnapshot> {
  const mem = Deno.systemMemoryInfo();
  const totalGB = mem.total / (1024 * 1024);
  const availGB = (mem.available || mem.free) / (1024 * 1024);
  const usedGB = Math.max(0, totalGB - availGB);
  const memPct = totalGB > 0 ? Math.min(100, (usedGB / totalGB) * 100) : 0;

  let cpuPercent = 0;
  let diskFreeGB = 0;
  let diskTotalGB = 0;
  let batteryPercent: number | null = null;
  let isCharging = false;

  try {
    const ps = `
      $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
      $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
      $bat = Get-CimInstance Win32_Battery | Select-Object -First 1
      [PSCustomObject]@{
        cpu = [double]($cpu)
        diskFree = if ($disk) { [double]$disk.FreeSpace / 1e9 } else { 0 }
        diskTotal = if ($disk) { [double]$disk.Size / 1e9 } else { 0 }
        bat = if ($bat) { [int]$bat.EstimatedChargeRemaining } else { $null }
        chg = if ($bat) { $bat.BatteryStatus -eq 2 } else { $false }
      } | ConvertTo-Json -Compress
    `;
    const out = await new Deno.Command("powershell", {
      args: ["-NoProfile", "-NonInteractive", "-Command", ps],
    }).output();
    if (out.success) {
      const parsed = JSON.parse(new TextDecoder().decode(out.stdout).trim());
      cpuPercent = Number(parsed.cpu) || 0;
      diskFreeGB = Number(parsed.diskFree) || 0;
      diskTotalGB = Number(parsed.diskTotal) || 0;
      batteryPercent = parsed.bat === null || parsed.bat === undefined ? null : Number(parsed.bat);
      isCharging = Boolean(parsed.chg);
    }
  } catch {
    // fallback safely
  }

  return {
    cpuPercent: Math.round(cpuPercent * 10) / 10,
    memoryUsedGB: Math.round(usedGB * 100) / 100,
    memoryTotalGB: Math.round(totalGB * 10) / 10,
    memoryPercent: Math.round(memPct * 10) / 10,
    diskFreeGB: Math.round(diskFreeGB * 10) / 10,
    diskTotalGB: Math.round(diskTotalGB * 10) / 10,
    networkDownKBps: 0,
    networkUpKBps: 0,
    batteryPercent,
    isCharging,
    temperatureC: null,
    thermalLabel: cpuPercent > 85 ? "Elevated" : "Nominal",
    uptimeFormatted: formatUptime(Deno.osUptime()),
    osLabel: `Windows ${Deno.build.arch} (${Deno.osRelease()})`,
  };
}

export async function sampleTelemetry(): Promise<TelemetrySnapshot> {
  if (Deno.build.os === "windows") {
    return await sampleWindows();
  }
  return await sampleLinux();
}
