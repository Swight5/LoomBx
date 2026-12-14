// Embedded zero-dependency Liquid Glass Desktop UI for LoomBx (Windows & Linux)
// 100% local — talks exclusively to 127.0.0.1 with a per-session random CSRF token.

export function renderAppHTML(sessionToken: string, iconDataUri: string): string {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>LoomBx — Local Radial Utility &amp; Desktop Suite</title>
  <link rel="icon" type="image/png" href="${iconDataUri}" />
  <style>
    :root {
      --bg-0: #060913;
      --bg-1: #0c1222;
      --glass: rgba(18, 25, 43, 0.72);
      --glass-strong: rgba(11, 16, 30, 0.9);
      --border: rgba(255, 255, 255, 0.14);
      --border-hi: rgba(255, 255, 255, 0.30);
      --text: #f8fafc;
      --muted: rgba(226, 232, 240, 0.62);
      --c1: #22d3ee;
      --c2: #6366f1;
      --c3: #d946ef;
      --c4: #f59e0b;
      --green: #10b981;
      --danger: #ef4444;
      --radius: 18px;
      --spring: cubic-bezier(0.22, 1, 0.36, 1);
    }
    [data-theme="obsidian"] { --c1: #38bdf8; --c2: #2563eb; --c3: #1d4ed8; --c4: #0ea5e9; }
    [data-theme="aurora"]   { --c1: #2dd4bf; --c2: #818cf8; --c3: #c084fc; --c4: #34d399; }
    [data-theme="graphite"] { --c1: #f8fafc; --c2: #cbd5e1; --c3: #94a3b8; --c4: #e2e8f0; }

    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      height: 100%;
      background: radial-gradient(circle at 18% 12%, rgba(34,211,238,0.16), transparent 42%),
                  radial-gradient(circle at 84% 85%, rgba(217,70,239,0.16), transparent 44%),
                  linear-gradient(145deg, var(--bg-0), var(--bg-1));
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI Variable", "Inter", system-ui, sans-serif;
      overflow: hidden;
      -webkit-font-smoothing: antialiased;
      user-select: none;
    }

    /* Atoll Dynamic Island Pill */
    .island-wrap {
      position: fixed;
      top: 10px;
      left: 50%;
      transform: translateX(-50%);
      z-index: 90;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 8px;
    }
    .island {
      width: 248px;
      height: 38px;
      background: rgba(5, 7, 13, 0.94);
      border: 1px solid rgba(255,255,255,0.16);
      border-radius: 22px;
      box-shadow: 0 12px 34px rgba(0,0,0,0.55);
      backdrop-filter: blur(22px) saturate(180%);
      overflow: hidden;
      transition: width 360ms var(--spring), height 360ms var(--spring), border-radius 360ms var(--spring), border-color 200ms ease;
    }
    .island.expanded {
      width: 540px;
      height: 196px;
      border-radius: 28px;
      border-color: rgba(255,255,255,0.26);
    }
    .island.drag-over {
      border-color: var(--c1);
      box-shadow: 0 0 28px rgba(34,211,238,0.45);
    }
    .island-compact {
      height: 38px;
      padding: 0 14px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      cursor: pointer;
    }
    .island.expanded .island-compact { display: none; }
    .island-expanded {
      display: none;
      height: 100%;
      padding: 12px 16px 14px;
      flex-direction: column;
      gap: 10px;
    }
    .island.expanded .island-expanded { display: flex; }
    .dot-prism {
      width: 9px; height: 9px; border-radius: 50%;
      background: linear-gradient(135deg, var(--c1), var(--c2), var(--c3));
      box-shadow: 0 0 8px var(--c1);
    }
    .island-tabs { display: flex; align-items: center; gap: 6px; }
    .itab {
      background: transparent; border: none; color: var(--muted);
      font-size: 11.5px; font-weight: 600; padding: 5px 11px; border-radius: 999px;
      cursor: pointer; transition: background 150ms, color 150ms;
    }
    .itab.active { background: rgba(255,255,255,0.16); color: #fff; }
    .itab:hover { color: #fff; }
    .island-body { flex: 1; display: flex; align-items: center; gap: 12px; overflow: hidden; }

    /* App Shell */
    .shell {
      display: grid;
      grid-template-columns: 236px 1fr;
      height: 100vh;
      padding-top: 0;
    }
    .sidebar {
      background: rgba(5, 8, 16, 0.56);
      border-right: 1px solid rgba(255,255,255,0.08);
      backdrop-filter: blur(22px);
      padding: 20px 14px 14px;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }
    .brand { display: flex; align-items: center; gap: 11px; padding: 2px 4px; }
    .brand img { width: 38px; height: 38px; border-radius: 10px; }
    .brand h1 { font-size: 17px; font-weight: 800; letter-spacing: -0.02em; }
    .brand small { font-size: 10.5px; color: var(--muted); display: block; }

    .btn-prism {
      border: none; cursor: pointer; color: #fff; font-weight: 700; font-size: 12.5px;
      padding: 10px 13px; border-radius: 13px;
      background: linear-gradient(135deg, var(--c1), var(--c2), var(--c3));
      display: flex; align-items: center; justify-content: space-between;
      box-shadow: 0 8px 22px rgba(99,102,241,0.34);
      transition: transform 140ms var(--spring), filter 140ms;
    }
    .btn-prism:hover { filter: brightness(1.08); transform: translateY(-1px); }
    .btn-prism:active { transform: scale(0.97); }
    .kbd {
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 10px; background: rgba(0,0,0,0.3); padding: 2px 7px; border-radius: 999px;
    }

    .nav { display: flex; flex-direction: column; gap: 3px; }
    .nav-btn {
      background: transparent; border: 1px solid transparent; color: rgba(248,250,252,0.72);
      text-align: left; padding: 9px 12px; border-radius: 11px; font-size: 13px; font-weight: 600;
      cursor: pointer; display: flex; align-items: center; justify-content: space-between;
      transition: background 140ms, color 140ms, border-color 140ms;
    }
    .nav-btn:hover { background: rgba(255,255,255,0.06); color: #fff; }
    .nav-btn.active { background: rgba(255,255,255,0.11); border-color: rgba(255,255,255,0.16); color: #fff; }

    .privacy-badge {
      margin-top: auto;
      padding: 11px 12px;
      border-radius: 13px;
      background: rgba(16,185,129,0.09);
      border: 1px solid rgba(16,185,129,0.28);
      font-size: 11px;
      line-height: 1.4;
    }
    .privacy-badge strong { color: #34d399; display: block; font-size: 11.5px; }

    .main {
      overflow-y: auto;
      padding: 64px 28px 34px;
    }
    .section { display: none; flex-direction: column; gap: 18px; max-width: 1080px; margin: 0 auto; }
    .section.active { display: flex; }

    .card {
      background: var(--glass);
      border: 1px solid var(--border);
      border-top-color: var(--border-hi);
      border-radius: var(--radius);
      padding: 18px;
      backdrop-filter: blur(20px) saturate(160%);
      box-shadow: 0 12px 30px rgba(0,0,0,0.26);
    }
    .hero { display: flex; align-items: center; justify-content: space-between; gap: 20px; }
    .hero h2 { font-size: 25px; letter-spacing: -0.025em; margin-bottom: 5px; }
    .hero p { color: var(--muted); font-size: 13.5px; max-width: 540px; line-height: 1.45; }
    .drop-pad {
      width: 210px; height: 108px; border-radius: 16px;
      border: 1.5px dashed rgba(255,255,255,0.26);
      background: rgba(255,255,255,0.04);
      display: flex; flex-direction: column; align-items: center; justify-content: center;
      gap: 4px; text-align: center; cursor: pointer; transition: all 180ms var(--spring);
      flex-shrink: 0;
    }
    .drop-pad:hover, .drop-pad.over {
      border-color: var(--c1); background: rgba(34,211,238,0.14); transform: scale(1.02);
    }

    .grid-3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
    .grid-2 { display: grid; grid-template-columns: repeat(2, 1fr); gap: 14px; }
    .grid-4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }

    .kpi-head { display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 8px; }
    .kpi-label { font-size: 11px; font-weight: 700; color: var(--muted); text-transform: uppercase; letter-spacing: 0.05em; }
    .kpi-val { font-size: 19px; font-weight: 800; font-variant-numeric: tabular-nums; }

    .mod-card { display: flex; align-items: center; justify-content: space-between; gap: 12px; }
    .mod-card h3 { font-size: 14px; margin-bottom: 2px; }
    .mod-card p { font-size: 11.5px; color: var(--muted); }
    .switch {
      position: relative; width: 42px; height: 24px; border-radius: 999px;
      background: rgba(255,255,255,0.18); border: none; cursor: pointer; flex-shrink: 0;
      transition: background 180ms;
    }
    .switch.on { background: linear-gradient(135deg, var(--c1), var(--c2)); }
    .switch::after {
      content: ""; position: absolute; top: 3px; left: 3px; width: 18px; height: 18px;
      border-radius: 50%; background: #fff; transition: transform 180ms var(--spring);
    }
    .switch.on::after { transform: translateX(18px); }

    .btn {
      background: rgba(255,255,255,0.1); border: 1px solid rgba(255,255,255,0.16);
      color: #fff; padding: 8px 13px; border-radius: 11px; font-size: 12.5px; font-weight: 600;
      cursor: pointer; transition: background 140ms, transform 120ms;
    }
    .btn:hover { background: rgba(255,255,255,0.18); }
    .btn:active { transform: scale(0.97); }
    .btn.accent { background: var(--c2); border-color: transparent; }
    .btn.green  { background: var(--green); border-color: transparent; color: #04130d; }
    .btn.amber  { background: var(--c4); border-color: transparent; color: #1a1000; }

    .input {
      background: rgba(0,0,0,0.34); border: 1px solid rgba(255,255,255,0.16); color: #fff;
      padding: 9px 12px; border-radius: 11px; font-size: 12.5px; outline: none; width: 100%;
    }
    .input:focus { border-color: var(--c1); }

    /* Interactive 8-Petal Radial Loom Ring Modal */
    .ring-backdrop {
      position: fixed; inset: 0; z-index: 120;
      background: rgba(3, 6, 14, 0.56);
      backdrop-filter: blur(8px);
      display: none; align-items: center; justify-content: center;
    }
    .ring-backdrop.open { display: flex; }
    .ring-stage {
      position: relative; width: 420px; height: 420px;
      display: flex; align-items: center; justify-content: center;
    }
    .ring-track {
      position: absolute; width: 344px; height: 344px; border-radius: 50%;
      background: radial-gradient(circle, rgba(16,22,42,0.92), rgba(7,10,20,0.94));
      border: 2px solid rgba(34,211,238,0.45);
      box-shadow: 0 24px 64px rgba(0,0,0,0.68), 0 0 42px rgba(99,102,241,0.28);
    }
    .ring-hub {
      position: relative; z-index: 5; width: 136px; height: 136px; border-radius: 50%;
      background: linear-gradient(145deg, #1b2444, #090d1a);
      border: 1.5px solid rgba(255,255,255,0.34);
      display: flex; flex-direction: column; align-items: center; justify-content: center;
      text-align: center; padding: 12px; cursor: pointer;
      box-shadow: 0 12px 30px rgba(0,0,0,0.55);
    }
    .ring-hub strong { font-size: 13px; margin-top: 4px; }
    .ring-hub span { font-size: 10px; color: var(--muted); margin-top: 2px; max-width: 112px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .petal {
      position: absolute; width: 76px; height: 76px; border-radius: 50%;
      background: rgba(255,255,255,0.09); border: 1.2px solid rgba(255,255,255,0.22);
      color: #fff; cursor: pointer; display: flex; flex-direction: column;
      align-items: center; justify-content: center; gap: 3px; text-align: center;
      transition: transform 180ms var(--spring), background 160ms, border-color 160ms, box-shadow 160ms;
      z-index: 4;
    }
    .petal:hover {
      background: linear-gradient(135deg, var(--c1), var(--c2));
      border-color: #fff;
      box-shadow: 0 0 24px rgba(34,211,238,0.55);
      transform: translate(var(--tx), var(--ty)) scale(1.14) !important;
    }
    .petal b { font-size: 10px; }
    .petal i { font-style: normal; font-size: 19px; }

    .toast {
      background: rgba(8, 12, 22, 0.94); border: 1px solid rgba(255,255,255,0.24);
      border-radius: 999px; padding: 8px 16px; font-size: 12px; font-weight: 600;
      box-shadow: 0 10px 28px rgba(0,0,0,0.5); display: none; align-items: center; gap: 8px;
    }
    .toast.show { display: flex; }

    .list-row {
      display: flex; align-items: center; justify-content: space-between; gap: 10px;
      padding: 10px 12px; border-radius: 12px; background: rgba(255,255,255,0.05);
      border: 1px solid rgba(255,255,255,0.08);
    }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; }
    svg.spark { width: 100%; height: 48px; overflow: visible; }
  </style>
</head>
<body>
  <!-- Dynamic Island HUD -->
  <div class="island-wrap">
    <div id="island" class="island">
      <div class="island-compact" onclick="toggleIsland(true)">
        <div style="display:flex;align-items:center;gap:8px;">
          <div class="dot-prism"></div>
          <span id="islandCompactTitle" style="font-size:12px;font-weight:700;">LoomBx</span>
        </div>
        <div style="display:flex;align-items:center;gap:10px;font-size:11px;color:var(--muted);">
          <span id="islandAwakeDot" style="display:none;color:var(--c4);">☕</span>
          <span id="islandShelfBadge" style="display:none;color:var(--c1);font-weight:700;"></span>
          <span id="islandCompactCpu" class="mono">0%</span>
        </div>
      </div>
      <div class="island-expanded">
        <div style="display:flex;align-items:center;justify-content:space-between;">
          <div class="island-tabs">
            <button class="itab active" data-itab="media" onclick="setIslandTab('media')">Media</button>
            <button class="itab" data-itab="shelf" onclick="setIslandTab('shelf')">Shelf</button>
            <button class="itab" data-itab="stats" onclick="setIslandTab('stats')">HUD</button>
            <button class="itab" data-itab="focus" onclick="setIslandTab('focus')">Focus</button>
          </div>
          <div style="display:flex;gap:6px;">
            <button class="btn" style="padding:4px 9px;font-size:11px;" onclick="openRing()">✦ Ring</button>
            <button class="btn" style="padding:4px 9px;font-size:11px;" onclick="toggleIsland(false)">✕</button>
          </div>
        </div>
        <div id="islandBody" class="island-body"></div>
      </div>
    </div>
    <div id="toast" class="toast"><span id="toastIcon">✦</span><span id="toastText"></span></div>
  </div>

  <!-- Main Shell -->
  <div class="shell">
    <aside class="sidebar">
      <div class="brand">
        <img src="${iconDataUri}" alt="LoomBx" />
        <div>
          <h1>LoomBx</h1>
          <small id="osBadge">Local Desktop Suite</small>
        </div>
      </div>

      <button class="btn-prism" onclick="openRing()">
        <span>✦ Summon Ring</span>
        <span class="kbd">Alt+Space</span>
      </button>

      <nav class="nav">
        <button class="nav-btn active" data-sec="overview" onclick="nav('overview')">Overview</button>
        <button class="nav-btn" data-sec="telemetry" onclick="nav('telemetry')">System Monitor</button>
        <button class="nav-btn" data-sec="clipboard" onclick="nav('clipboard')">Clipboard Vault <span id="clipCount" class="mono" style="font-size:11px;color:var(--muted);">0</span></button>
        <button class="nav-btn" data-sec="windowAudio" onclick="nav('windowAudio')">Windows &amp; Audio</button>
        <button class="nav-btn" data-sec="tidy" onclick="nav('tidy')">Folder Tidy</button>
        <button class="nav-btn" data-sec="settings" onclick="nav('settings')">Themes &amp; Safety</button>
      </nav>

      <div class="privacy-badge">
        <strong>100% Local &amp; Offline</strong>
        Bound strictly to 127.0.0.1 • Zero telemetry • Zero cloud uploads.
      </div>
    </aside>

    <main class="main">
      <!-- Overview -->
      <section id="sec-overview" class="section active">
        <div class="card hero">
          <div>
            <h2>LoomBx Desktop Studio</h2>
            <p>Luma Ring's context-aware radial file tools, Atoll's Dynamic Island HUD &amp; drop shelf, and Vorssaint's modular power-utility switchboard — built natively for your OS &amp; hardware.</p>
            <div style="display:flex;gap:9px;margin-top:14px;flex-wrap:wrap;">
              <button class="btn accent" onclick="openRing()">Open Radial Ring</button>
              <button class="btn" onclick="toggleIsland(true)">Expand Dynamic Island</button>
              <button id="awakeBtn" class="btn" onclick="doKeepAwake()">☕ Keep Awake</button>
              <button class="btn" onclick="doDarkMode()">◐ Toggle OS Theme</button>
            </div>
          </div>
          <label class="drop-pad" id="heroDropPad">
            <input type="file" id="fileInput" multiple style="display:none;" onchange="handleFilePicker(this.files)" />
            <div style="font-size:24px;">⬡</div>
            <strong style="font-size:13px;">Drop or Pick Files</strong>
            <span style="font-size:11px;color:var(--muted);">Converts &amp; processes locally</span>
          </label>
        </div>

        <div class="grid-3">
          <div class="card">
            <div class="kpi-head"><span class="kpi-label">CPU Load</span><span id="kpiCpu" class="kpi-val" style="color:var(--c1);">0%</span></div>
            <svg id="sparkCpu" class="spark"></svg>
          </div>
          <div class="card">
            <div class="kpi-head"><span class="kpi-label">Memory</span><span id="kpiMem" class="kpi-val" style="color:var(--c3);">0 GB</span></div>
            <svg id="sparkMem" class="spark"></svg>
          </div>
          <div class="card">
            <div class="kpi-head"><span class="kpi-label">Disk &amp; Power</span><span id="kpiDisk" class="kpi-val" style="color:var(--green);">—</span></div>
            <div id="kpiSub" style="font-size:12px;color:var(--muted);margin-top:12px;">Sampling hardware sensors…</div>
          </div>
        </div>

        <h3 style="font-size:15px;letter-spacing:-0.01em;">Modular Power Suite (Vorssaint Switchboard)</h3>
        <div id="moduleGrid" class="grid-2"></div>
      </section>

      <!-- Telemetry -->
      <section id="sec-telemetry" class="section">
        <h2>Hardware &amp; OS Telemetry</h2>
        <div class="grid-2">
          <div class="card">
            <div class="kpi-head"><span class="kpi-label">CPU Utilization</span><span id="tCpu" class="kpi-val" style="color:var(--c1);">0%</span></div>
            <svg id="tSparkCpu" class="spark" style="height:86px;"></svg>
          </div>
          <div class="card">
            <div class="kpi-head"><span class="kpi-label">Memory Active</span><span id="tMem" class="kpi-val" style="color:var(--c3);">0 GB</span></div>
            <svg id="tSparkMem" class="spark" style="height:86px;"></svg>
          </div>
        </div>
        <div class="card" id="hwMetaCard" style="display:grid;grid-template-columns:repeat(3,1fr);gap:14px;"></div>
      </section>

      <!-- Clipboard -->
      <section id="sec-clipboard" class="section">
        <div style="display:flex;justify-content:space-between;align-items:center;">
          <h2>Local Clipboard Vault</h2>
          <div style="display:flex;gap:8px;">
            <button class="btn accent" onclick="pollClipboardNow()">Sync OS Clipboard</button>
            <button class="btn" onclick="clearClipboard()">Clear History</button>
          </div>
        </div>
        <input id="clipSearch" class="input" placeholder="Filter local clipboard history…" oninput="renderClipboard()" />
        <div id="clipList" style="display:flex;flex-direction:column;gap:8px;"></div>
      </section>

      <!-- Window Snap & Audio -->
      <section id="sec-windowAudio" class="section">
        <h2>Window Snap Studio &amp; Audio Hub</h2>
        <div class="card">
          <h3 style="font-size:15px;margin-bottom:10px;">Window Layout Snapper</h3>
          <div class="grid-4">
            <button class="btn" onclick="snapWin('left')">◧ Left Half</button>
            <button class="btn" onclick="snapWin('right')">◨ Right Half</button>
            <button class="btn" onclick="snapWin('top')">⬒ Top Half</button>
            <button class="btn" onclick="snapWin('bottom')">⬓ Bottom Half</button>
            <button class="btn" onclick="snapWin('center')">▣ Studio Center</button>
            <button class="btn accent" onclick="snapWin('maximize')">⤢ Maximize</button>
          </div>
        </div>
        <div class="card">
          <h3 style="font-size:15px;margin-bottom:12px;">OS Audio &amp; Media Controls</h3>
          <div style="display:flex;align-items:center;gap:14px;flex-wrap:wrap;">
            <span style="font-size:12.5px;color:var(--muted);">Master Volume</span>
            <input type="range" min="0" max="100" value="65" id="volSlider" onchange="setVol(this.value)" style="width:220px;" />
            <span id="volPct" class="mono">65%</span>
            <button class="btn" onclick="doMicMute()">🎙 Toggle Mic Mute</button>
            <button class="btn" onclick="mediaCmd('previous')">⏮</button>
            <button class="btn accent" onclick="mediaCmd('playpause')">⏯ Play / Pause</button>
            <button class="btn" onclick="mediaCmd('next')">⏭</button>
          </div>
        </div>
      </section>

      <!-- Folder Tidy -->
      <section id="sec-tidy" class="section">
        <h2>Undoable Folder Organizer</h2>
        <div class="card" style="display:flex;flex-direction:column;gap:12px;">
          <div style="display:flex;gap:10px;">
            <input id="tidyPath" class="input mono" placeholder="Enter local folder path (e.g. Downloads)…" />
            <button class="btn accent" onclick="scanTidy()">Scan Preview</button>
            <button class="btn green" onclick="runTidy()">Organize Now</button>
            <button class="btn" onclick="undoTidy()">Undo Last</button>
          </div>
          <div id="tidyPreview" style="display:flex;flex-direction:column;gap:6px;max-height:300px;overflow:auto;"></div>
        </div>
      </section>

      <!-- Settings & Themes -->
      <section id="sec-settings" class="section">
        <h2>Glass Themes &amp; Local Security</h2>
        <div class="card">
          <h3 style="font-size:15px;margin-bottom:10px;">Liquid Glass Aura Theme</h3>
          <div class="grid-4">
            <button class="btn" onclick="setTheme('prism')">✦ Liquid Prism</button>
            <button class="btn" onclick="setTheme('obsidian')">◆ Obsidian Pro</button>
            <button class="btn" onclick="setTheme('aurora')">◈ Aurora Mist</button>
            <button class="btn" onclick="setTheme('graphite')">◻ Graphite Pure</button>
          </div>
        </div>
        <div class="card">
          <h3 style="font-size:15px;color:#34d399;margin-bottom:6px;">Verified Local-Only Execution</h3>
          <p style="font-size:13px;color:var(--muted);line-height:1.55;">
            LoomBx Desktop is compiled with Deno runtime network lockdown (<code>--allow-net=127.0.0.1</code>). Outbound network sockets are blocked at the runtime level. Every conversion, hash, clipboard entry, hardware sample, and folder tidy executes strictly on your local machine.
          </p>
        </div>
      </section>
    </main>
  </div>

  <!-- Floating 8-Petal Radial Command Ring -->
  <div id="ringBackdrop" class="ring-backdrop" onclick="if(event.target===this) closeRing()">
    <div class="ring-stage">
      <div class="ring-track"></div>
      <div id="ringPetals"></div>
      <div class="ring-hub" onclick="ringFiles.length ? (ringFiles=[], renderRing()) : closeRing()">
        <div style="font-size:22px;">⬡</div>
        <strong id="ringHubTitle">System Ring</strong>
        <span id="ringHubSub">Drop files • Esc</span>
      </div>
    </div>
  </div>

  <script>
    const TOKEN = "${sessionToken}";
    const api = async (path, method = "GET", body = null) => {
      const opts = { method, headers: { "X-LoomBx-Token": TOKEN } };
      if (body !== null) {
        opts.headers["Content-Type"] = "application/json";
        opts.body = JSON.stringify(body);
      }
      const res = await fetch(path, opts);
      return await res.json();
    };

    let platformInfo = null;
    let latestTel = null;
    let mediaState = { isPlaying: false, title: "Media Ready", artist: "OS Control", player: "System" };
    let islandTab = "media";
    let shelfFiles = [];
    let ringFiles = [];
    let clipboardItems = [];
    let cpuHist = Array(36).fill(0);
    let memHist = Array(36).fill(0);
    let focusSec = 25 * 60;
    let focusTimer = null;

    const modules = [
      { id: "ring", name: "Loom Radial Ring", desc: "Context-aware 8-petal file & quick-action wheel", on: true },
      { id: "island", name: "Dynamic Island HUD", desc: "Top-center morphing pill, media deck & drop shelf", on: true },
      { id: "clipboard", name: "Clipboard Vault", desc: "Private local clipboard ring with hex swatch preview", on: true },
      { id: "telemetry", name: "Hardware Telemetry", desc: "Real-time OS CPU, memory, battery & thermal graphs", on: true },
      { id: "windows", name: "Window Snap Studio", desc: "Native Win32 / X11 quick layout snapping", on: true },
      { id: "audio", name: "Audio & Media Hub", desc: "PipeWire / PulseAudio / Win32 volume & media keys", on: true },
      { id: "power", name: "Keep Awake & Focus", desc: "OS sleep inhibitor + 25m focus sprint timer", on: true },
      { id: "tidy", name: "Undoable Folder Tidy", desc: "Sort Downloads & Desktop into clean typed buckets", on: true }
    ];

    function toast(msg, icon = "✦") {
      const el = document.getElementById("toast");
      document.getElementById("toastIcon").textContent = icon;
      document.getElementById("toastText").textContent = msg;
      el.classList.add("show");
      clearTimeout(window._tt);
      window._tt = setTimeout(() => el.classList.remove("show"), 3600);
    }

    function nav(id) {
      document.querySelectorAll(".section").forEach(s => s.classList.remove("active"));
      document.getElementById("sec-" + id).classList.add("active");
      document.querySelectorAll(".nav-btn").forEach(b => b.classList.toggle("active", b.dataset.sec === id));
    }

    function setTheme(t) {
      document.documentElement.dataset.theme = t === "prism" ? "" : t;
      toast("Switched glass theme to " + t);
    }

    function renderModules() {
      const grid = document.getElementById("moduleGrid");
      grid.innerHTML = modules.map((m, i) => \`
        <div class="card mod-card">
          <div><h3>\${m.name}</h3><p>\${m.desc}</p></div>
          <button class="switch \${m.on ? "on" : ""}" onclick="toggleMod(\${i})"></button>
        </div>
      \`).join("");
    }
    function toggleMod(i) {
      modules[i].on = !modules[i].on;
      if (modules[i].id === "island") {
        document.getElementById("island").style.display = modules[i].on ? "" : "none";
      }
      renderModules();
    }

    function drawSpark(svgId, vals, color) {
      const svg = document.getElementById(svgId);
      if (!svg) return;
      const w = 300, h = 48;
      svg.setAttribute("viewBox", \`0 0 \${w} \${h}\`);
      const step = w / Math.max(1, vals.length - 1);
      const pts = vals.map((v, i) => \`\${(i * step).toFixed(1)},\${(h - 3 - (Math.min(100, Math.max(0, v)) / 100) * (h - 6)).toFixed(1)}\`).join(" ");
      svg.innerHTML = \`
        <polyline fill="none" stroke="\${color}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" points="\${pts}" />
      \`;
    }

    function toggleIsland(exp) {
      document.getElementById("island").classList.toggle("expanded", exp);
      if (exp) renderIslandBody();
    }
    function setIslandTab(tab) {
      islandTab = tab;
      document.querySelectorAll(".itab").forEach(b => b.classList.toggle("active", b.dataset.itab === tab));
      renderIslandBody();
    }

    function renderIslandBody() {
      const el = document.getElementById("islandBody");
      if (islandTab === "media") {
        el.innerHTML = \`
          <div style="width:58px;height:58px;border-radius:14px;background:linear-gradient(135deg,var(--c1),var(--c2),var(--c3));display:flex;align-items:center;justify-content:center;font-size:24px;flex-shrink:0;">♫</div>
          <div style="flex:1;min-width:0;">
            <div style="font-size:10px;color:var(--c1);font-weight:700;text-transform:uppercase;">\${mediaState.player}</div>
            <div style="font-size:14px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">\${mediaState.title}</div>
            <div style="font-size:11.5px;color:var(--muted);">\${mediaState.artist}</div>
          </div>
          <div style="display:flex;gap:6px;">
            <button class="btn" onclick="mediaCmd('previous')">⏮</button>
            <button class="btn accent" onclick="mediaCmd('playpause')">\${mediaState.isPlaying ? "⏸" : "▶"}</button>
            <button class="btn" onclick="mediaCmd('next')">⏭</button>
          </div>
        \`;
      } else if (islandTab === "shelf") {
        if (!shelfFiles.length) {
          el.innerHTML = \`<div style="width:100%;text-align:center;color:var(--muted);font-size:12px;border:1px dashed rgba(255,255,255,0.22);border-radius:14px;padding:24px;">Drop files onto the Dynamic Island to stage them in your Loom Shelf</div>\`;
        } else {
          el.innerHTML = \`
            <div style="display:flex;gap:8px;overflow-x:auto;flex:1;">
              \${shelfFiles.map((f, idx) => \`<div class="list-row" style="padding:6px 10px;flex-shrink:0;"><span style="font-size:11.5px;">\${f.name}</span><button class="btn" style="padding:2px 6px;font-size:10px;" onclick="shelfFiles.splice(\${idx},1);renderIslandBody();updateShelfBadge()">✕</button></div>\`).join("")}
            </div>
            <button class="btn accent" onclick="ringFiles=[...shelfFiles];openRing()">Ring →</button>
          \`;
        }
      } else if (islandTab === "stats") {
        const t = latestTel || { cpuPercent: 0, memoryUsedGB: 0, batteryPercent: null, thermalLabel: "Nominal" };
        el.innerHTML = \`
          <div class="list-row" style="flex:1;flex-direction:column;align-items:flex-start;"><small style="color:var(--muted);">CPU</small><strong class="mono" style="color:var(--c1);font-size:16px;">\${t.cpuPercent}%</strong></div>
          <div class="list-row" style="flex:1;flex-direction:column;align-items:flex-start;"><small style="color:var(--muted);">RAM</small><strong class="mono" style="color:var(--c3);font-size:16px;">\${t.memoryUsedGB}G</strong></div>
          <div class="list-row" style="flex:1;flex-direction:column;align-items:flex-start;"><small style="color:var(--muted);">POWER</small><strong class="mono" style="color:var(--c4);font-size:16px;">\${t.batteryPercent !== null ? t.batteryPercent + "%" : "AC"}</strong></div>
          <div class="list-row" style="flex:1;flex-direction:column;align-items:flex-start;"><small style="color:var(--muted);">THERMAL</small><strong style="font-size:13px;">\${t.thermalLabel}</strong></div>
        \`;
      } else {
        const mm = String(Math.floor(focusSec / 60)).padStart(2, "0");
        const ss = String(focusSec % 60).padStart(2, "0");
        el.innerHTML = \`
          <div>
            <div style="font-size:10px;color:var(--c4);font-weight:700;">FOCUS SPRINT</div>
            <div class="mono" style="font-size:30px;font-weight:800;">\${mm}:\${ss}</div>
          </div>
          <div style="display:flex;gap:8px;margin-left:auto;">
            <button class="btn amber" onclick="toggleFocus()">\${focusTimer ? "Pause" : "Start"}</button>
            <button class="btn" onclick="resetFocus(25)">25m</button>
            <button class="btn" onclick="resetFocus(45)">45m</button>
          </div>
        \`;
      }
    }

    function toggleFocus() {
      if (focusTimer) { clearInterval(focusTimer); focusTimer = null; }
      else {
        focusTimer = setInterval(() => {
          if (focusSec > 0) focusSec--;
          else { clearInterval(focusTimer); focusTimer = null; toast("Focus sprint complete!", "🎉"); }
          renderIslandBody();
        }, 1000);
      }
      renderIslandBody();
    }
    function resetFocus(m) { clearInterval(focusTimer); focusTimer = null; focusSec = m * 60; renderIslandBody(); }

    // 8-Petal Context-Aware Radial Ring
    function openRing() {
      document.getElementById("ringBackdrop").classList.add("open");
      renderRing();
    }
    function closeRing() {
      document.getElementById("ringBackdrop").classList.remove("open");
    }

    function ringActionsForContext() {
      if (!ringFiles.length) {
        return [
          { icon: "☕", label: "Keep Awake", fn: () => { doKeepAwake(); closeRing(); } },
          { icon: "◐", label: "Dark Mode", fn: () => { doDarkMode(); closeRing(); } },
          { icon: "⏱", label: "Focus 25m", fn: () => { toggleIsland(true); setIslandTab("focus"); toggleFocus(); closeRing(); } },
          { icon: "◧", label: "Snap Left", fn: () => { snapWin("left"); closeRing(); } },
          { icon: "◨", label: "Snap Right", fn: () => { snapWin("right"); closeRing(); } },
          { icon: "⤢", label: "Maximize", fn: () => { snapWin("maximize"); closeRing(); } },
          { icon: "📋", label: "Clipboard", fn: () => { nav("clipboard"); closeRing(); } },
          { icon: "🧹", label: "Tidy Folder", fn: () => { nav("tidy"); closeRing(); } }
        ];
      }
      const f0 = ringFiles[0];
      const isImage = (f0.type || "").startsWith("image/") || /\\.(png|jpe?g|webp|gif|bmp)$/i.test(f0.name);
      if (isImage) {
        return [
          { icon: "🖼", label: "To PNG", fn: () => convertBrowserImage(f0, "image/png", "png", 1.0) },
          { icon: "📷", label: "To JPEG", fn: () => convertBrowserImage(f0, "image/jpeg", "jpg", 0.88) },
          { icon: "🌐", label: "To WebP", fn: () => convertBrowserImage(f0, "image/webp", "webp", 0.82) },
          { icon: "🗜", label: "Compress", fn: () => convertBrowserImage(f0, "image/jpeg", "compressed.jpg", 0.62) },
          { icon: "⤢", label: "Resize 50%", fn: () => convertBrowserImage(f0, "image/png", "half.png", 0.92, 0.5) },
          { icon: "🛡", label: "Scrub EXIF", fn: () => convertBrowserImage(f0, "image/jpeg", "clean.jpg", 0.92) },
          { icon: "#", label: "SHA-256", fn: () => hashBrowserFile(f0) },
          { icon: "📥", label: "To Shelf", fn: () => { shelfFiles.push(...ringFiles); updateShelfBadge(); toast("Pinned to Loom Shelf"); closeRing(); } }
        ];
      }
      return [
        { icon: "#", label: "SHA-256", fn: () => hashBrowserFile(f0) },
        { icon: "📥", label: "To Shelf", fn: () => { shelfFiles.push(...ringFiles); updateShelfBadge(); toast("Pinned to Loom Shelf"); closeRing(); } },
        { icon: "📄", label: "File Info", fn: () => { toast(\`\${f0.name} • \${(f0.size/1024).toFixed(1)} KB\`); closeRing(); } },
        { icon: "📋", label: "Copy Name", fn: () => { navigator.clipboard?.writeText(f0.name); toast("Copied " + f0.name); closeRing(); } },
        { icon: "🧹", label: "Tidy Folder", fn: () => { nav("tidy"); closeRing(); } },
        { icon: "☕", label: "Keep Awake", fn: () => { doKeepAwake(); closeRing(); } },
        { icon: "◐", label: "OS Theme", fn: () => { doDarkMode(); closeRing(); } },
        { icon: "✕", label: "Clear", fn: () => { ringFiles = []; renderRing(); } }
      ];
    }

    function renderRing() {
      const actions = ringActionsForContext();
      const wrap = document.getElementById("ringPetals");
      document.getElementById("ringHubTitle").textContent = ringFiles.length ? (ringFiles[0].type.startsWith("image/") ? "Image Loom" : "File Loom") : "System Ring";
      document.getElementById("ringHubSub").textContent = ringFiles.length ? ringFiles[0].name : "Drop files • Esc";
      const r = 136;
      wrap.innerHTML = "";
      actions.forEach((a, i) => {
        const angle = (i * (360 / actions.length) - 90) * Math.PI / 180;
        const tx = Math.cos(angle) * r;
        const ty = Math.sin(angle) * r;
        const btn = document.createElement("button");
        btn.className = "petal";
        btn.style.setProperty("--tx", tx + "px");
        btn.style.setProperty("--ty", ty + "px");
        btn.style.transform = \`translate(\${tx}px, \${ty}px)\`;
        btn.innerHTML = \`<i>\${a.icon}</i><b>\${a.label}</b>\`;
        btn.onclick = a.fn;
        wrap.appendChild(btn);
      });
    }

    async function convertBrowserImage(file, mime, suffix, quality, scale = 1.0) {
      const img = new Image();
      const url = URL.createObjectURL(file);
      img.onload = () => {
        const c = document.createElement("canvas");
        c.width = Math.max(1, Math.round(img.width * scale));
        c.height = Math.max(1, Math.round(img.height * scale));
        const ctx = c.getContext("2d");
        ctx.drawImage(img, 0, 0, c.width, c.height);
        c.toBlob((blob) => {
          URL.revokeObjectURL(url);
          if (!blob) return toast("Conversion failed", "⚠️");
          const a = document.createElement("a");
          const stem = file.name.replace(/\\.[^.]+$/, "");
          a.href = URL.createObjectURL(blob);
          a.download = \`\${stem}_loom.\${suffix}\`;
          a.click();
          toast(\`Converted locally (\${(blob.size/1024).toFixed(1)} KB)\`, "✓");
          closeRing();
        }, mime, quality);
      };
      img.src = url;
    }

    async function hashBrowserFile(file) {
      const buf = await file.arrayBuffer();
      const hash = await crypto.subtle.digest("SHA-256", buf);
      const hex = Array.from(new Uint8Array(hash)).map(b => b.toString(16).padStart(2, "0")).join("");
      await api("/api/clipboard/set", "POST", { text: hex });
      toast("SHA-256 copied: " + hex.slice(0, 20) + "…", "✓");
      closeRing();
    }

    function handleFilePicker(files) {
      if (!files || !files.length) return;
      ringFiles = Array.from(files);
      openRing();
    }

    function updateShelfBadge() {
      const el = document.getElementById("islandShelfBadge");
      if (shelfFiles.length) { el.style.display = ""; el.textContent = "📥 " + shelfFiles.length; }
      else el.style.display = "none";
    }

    // Native OS API Actions
    async function doKeepAwake() {
      const r = await api("/api/keep-awake", "POST");
      document.getElementById("islandAwakeDot").style.display = r.active ? "" : "none";
      document.getElementById("awakeBtn").classList.toggle("amber", r.active);
      toast(r.message, r.active ? "☕" : "☾");
    }
    async function doDarkMode() { const r = await api("/api/dark-mode", "POST"); toast(r.message, "◐"); }
    async function mediaCmd(action) { const r = await api("/api/media", "POST", { action }); toast(r.message, "♫"); }
    async function setVol(v) { document.getElementById("volPct").textContent = v + "%"; const r = await api("/api/volume", "POST", { percent: Number(v) }); toast(r.message, "🔊"); }
    async function doMicMute() { const r = await api("/api/mic-mute", "POST"); toast(r.message, "🎙"); }
    async function snapWin(preset) { const r = await api("/api/snap", "POST", { preset }); toast(r.message, "◧"); }

    async function pollClipboardNow() {
      const r = await api("/api/clipboard");
      if (r.text && (!clipboardItems.length || clipboardItems[0].text !== r.text)) {
        const isHex = /^#?[0-9a-fA-F]{6}$/.test(r.text.trim());
        clipboardItems.unshift({ text: r.text, hex: isHex ? (r.text.startsWith("#") ? r.text : "#" + r.text) : null, at: new Date().toLocaleTimeString() });
        clipboardItems = clipboardItems.slice(0, 50);
        renderClipboard();
      }
    }
    function renderClipboard() {
      const q = (document.getElementById("clipSearch").value || "").toLowerCase();
      const list = clipboardItems.filter(c => c.text.toLowerCase().includes(q));
      document.getElementById("clipCount").textContent = String(clipboardItems.length);
      document.getElementById("clipList").innerHTML = list.length ? list.map((c, idx) => \`
        <div class="list-row">
          <div style="display:flex;align-items:center;gap:10px;min-width:0;">
            \${c.hex ? \`<span style="width:18px;height:18px;border-radius:50%;background:\${c.hex};border:1px solid #fff;flex-shrink:0;"></span>\` : ""}
            <span style="font-size:12.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">\${c.text.replace(/</g,"&lt;")}</span>
          </div>
          <button class="btn" style="padding:5px 10px;font-size:11px;" onclick="copyBack(\${idx})">Copy</button>
        </div>
      \`).join("") : \`<div class="card" style="text-align:center;color:var(--muted);">Copy text anywhere on your OS to see it in your local vault.</div>\`;
    }
    async function copyBack(i) { await api("/api/clipboard/set", "POST", { text: clipboardItems[i].text }); toast("Copied back to OS clipboard", "✓"); }
    function clearClipboard() { clipboardItems = []; renderClipboard(); toast("Cleared local clipboard vault"); }

    async function scanTidy() {
      const folder = document.getElementById("tidyPath").value.trim();
      const r = await api("/api/tidy/preview", "POST", { folder });
      if (r.error) return toast(r.error, "⚠️");
      const el = document.getElementById("tidyPreview");
      el.innerHTML = r.moves.length
        ? r.moves.map(m => \`<div class="list-row"><span>\${m.name}</span><span class="mono" style="color:var(--c1);font-size:11.5px;">→ \${m.bucket}/</span></div>\`).join("")
        : \`<div style="color:var(--muted);font-size:12.5px;">Folder is already neatly organized!</div>\`;
      toast(\`Found \${r.moves.length} files ready to organize\`);
    }
    async function runTidy() {
      const folder = document.getElementById("tidyPath").value.trim();
      const r = await api("/api/tidy/apply", "POST", { folder });
      toast(r.message || r.error, r.error ? "⚠️" : "✓");
      scanTidy();
    }
    async function undoTidy() {
      const folder = document.getElementById("tidyPath").value.trim();
      const r = await api("/api/tidy/undo", "POST", { folder });
      toast(r.message || r.error, "↩");
      scanTidy();
    }

    async function pollTelemetry() {
      const t = await api("/api/telemetry");
      latestTel = t;
      cpuHist.push(t.cpuPercent); cpuHist.shift();
      memHist.push(t.memoryPercent); memHist.shift();
      document.getElementById("kpiCpu").textContent = t.cpuPercent.toFixed(1) + "%";
      document.getElementById("kpiMem").textContent = \`\${t.memoryUsedGB.toFixed(1)} / \${t.memoryTotalGB.toFixed(0)} GB\`;
      document.getElementById("kpiDisk").textContent = t.diskFreeGB > 0 ? \`\${t.diskFreeGB.toFixed(0)} GB free\` : (t.batteryPercent !== null ? t.batteryPercent + "%" : "Healthy");
      document.getElementById("kpiSub").textContent = \`\${t.osLabel} • Thermal: \${t.thermalLabel} • Up \${t.uptimeFormatted}\`;
      document.getElementById("tCpu").textContent = t.cpuPercent.toFixed(1) + "%";
      document.getElementById("tMem").textContent = \`\${t.memoryUsedGB.toFixed(2)} / \${t.memoryTotalGB.toFixed(0)} GB\`;
      document.getElementById("islandCompactCpu").textContent = Math.round(t.cpuPercent) + "%";
      drawSpark("sparkCpu", cpuHist, "#22d3ee");
      drawSpark("sparkMem", memHist, "#d946ef");
      drawSpark("tSparkCpu", cpuHist, "#22d3ee");
      drawSpark("tSparkMem", memHist, "#d946ef");
      document.getElementById("hwMetaCard").innerHTML = \`
        <div><small class="kpi-label">OS &amp; Arch</small><div style="margin-top:4px;font-weight:700;">\${t.osLabel}</div></div>
        <div><small class="kpi-label">Battery / Power</small><div style="margin-top:4px;font-weight:700;">\${t.batteryPercent !== null ? t.batteryPercent + "% " + (t.isCharging ? "(Charging)" : "(Battery)") : "AC Desktop Power"}</div></div>
        <div><small class="kpi-label">Temperature</small><div style="margin-top:4px;font-weight:700;">\${t.temperatureC !== null ? t.temperatureC + " °C (" + t.thermalLabel + ")" : t.thermalLabel}</div></div>
      \`;
      if (document.getElementById("island").classList.contains("expanded") && islandTab === "stats") renderIslandBody();
    }

    // Drag & drop anywhere onto Hero Pad or Dynamic Island
    const setupDrop = (el, onFiles) => {
      el.addEventListener("dragover", (e) => { e.preventDefault(); el.classList.add("over", "drag-over"); });
      el.addEventListener("dragleave", () => el.classList.remove("over", "drag-over"));
      el.addEventListener("drop", (e) => {
        e.preventDefault(); el.classList.remove("over", "drag-over");
        if (e.dataTransfer?.files?.length) onFiles(Array.from(e.dataTransfer.files));
      });
    };
    setupDrop(document.getElementById("heroDropPad"), (files) => { ringFiles = files; openRing(); });
    setupDrop(document.getElementById("island"), (files) => { shelfFiles.push(...files); updateShelfBadge(); toggleIsland(true); setIslandTab("shelf"); toast("Dropped into Loom Shelf"); });

    // Hotkeys: Alt+Space opens Loom Ring, Esc closes
    window.addEventListener("keydown", (e) => {
      if (e.altKey && e.code === "Space") { e.preventDefault(); openRing(); }
      if (e.key === "Escape") { closeRing(); toggleIsland(false); }
    });

    (async () => {
      renderModules();
      platformInfo = await api("/api/platform");
      document.getElementById("osBadge").textContent = \`\${platformInfo.os.toUpperCase()} \${platformInfo.arch}\`;
      const sep = platformInfo.os === "windows" ? "\\\\" : "/";
      document.getElementById("tidyPath").value = platformInfo.homeDir + sep + "Downloads";
      await pollTelemetry();
      setInterval(pollTelemetry, 2000);
      setInterval(async () => {
        mediaState = await api("/api/media");
        if (document.getElementById("island").classList.contains("expanded") && islandTab === "media") renderIslandBody();
      }, 3000);
      setInterval(pollClipboardNow, 2500);
    })();
  </script>
</body>
</html>`;
}
