import { detectPlatform } from "./platform/detect.ts";
import { sampleTelemetry } from "./platform/telemetry.ts";
import {
  controlMedia,
  getMediaState,
  isKeepAwakeActive,
  readOsClipboard,
  setSystemVolume,
  snapActiveWindow,
  toggleDarkMode,
  toggleKeepAwake,
  toggleMicMute,
  writeOsClipboard,
} from "./platform/os_actions.ts";
import {
  applyFolderTidy,
  convertMediaWithFFmpeg,
  hashFileSHA256,
  previewFolderTidy,
  undoFolderTidy,
  zipLocalPath,
} from "./platform/file_ops.ts";
import { renderAppHTML } from "./ui/app_bundle.ts";
import { LOOMBX_ICON_DATA_URI } from "./ui/icon_data.ts";

const args = new Set(Deno.args);
if (args.has("--version") || args.has("-v")) {
  console.log(`LoomBx 1.0.0 (${Deno.build.os}/${Deno.build.arch}) — 100% Local Desktop Utility`);
  Deno.exit(0);
}

const sessionToken = Array.from(crypto.getRandomValues(new Uint8Array(24)))
  .map((b) => b.toString(16).padStart(2, "0"))
  .join("");

const platform = await detectPlatform();
const html = renderAppHTML(sessionToken, LOOMBX_ICON_DATA_URI);

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

async function launchNativeDesktopWindow(url: string) {
  if (args.has("--headless") || args.has("--no-open")) return;
  const appFlag = `--app=${url}`;
  const sizeFlag = "--window-size=1180,760";

  if (Deno.build.os === "windows") {
    const candidates = [
      "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe",
      "C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe",
      "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe",
      "C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe",
    ];
    for (const exe of candidates) {
      try {
        await Deno.stat(exe);
        new Deno.Command(exe, { args: [appFlag, sizeFlag], stdout: "null", stderr: "null" }).spawn();
        return;
      } catch {
        // try next
      }
    }
    try {
      new Deno.Command("cmd", { args: ["/c", "start", "", url], stdout: "null", stderr: "null" }).spawn();
    } catch {
      // ignore
    }
  } else if (Deno.build.os === "linux") {
    const browsers = ["google-chrome", "chromium", "chromium-browser", "brave-browser", "microsoft-edge"];
    for (const b of browsers) {
      try {
        const check = await new Deno.Command("which", { args: [b], stdout: "null", stderr: "null" }).output();
        if (check.success) {
          new Deno.Command(b, { args: [appFlag, sizeFlag], stdout: "null", stderr: "null" }).spawn();
          return;
        }
      } catch {
        // try next
      }
    }
    try {
      new Deno.Command("xdg-open", { args: [url], stdout: "null", stderr: "null" }).spawn();
    } catch {
      // ignore
    }
  } else if (Deno.build.os === "darwin") {
    new Deno.Command("open", { args: [url], stdout: "null", stderr: "null" }).spawn();
  }
}

const server = Deno.serve(
  {
    hostname: "127.0.0.1",
    port: 0,
    onListen({ hostname, port }) {
      const url = `http://${hostname}:${port}/`;
      console.log(`LoomBx running locally at ${url} (${platform.os}/${platform.arch})`);
      launchNativeDesktopWindow(url);
    },
  },
  async (req: Request): Promise<Response> => {
    const u = new URL(req.url);

    if (u.pathname === "/" && req.method === "GET") {
      return new Response(html, {
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "no-store",
          "X-Content-Type-Options": "nosniff",
        },
      });
    }

    if (u.pathname.startsWith("/api/")) {
      if (req.headers.get("X-LoomBx-Token") !== sessionToken) {
        return json({ error: "Unauthorized local session token" }, 403);
      }

      try {
        if (u.pathname === "/api/platform" && req.method === "GET") {
          return json(platform);
        }
        if (u.pathname === "/api/telemetry" && req.method === "GET") {
          return json(await sampleTelemetry());
        }
        if (u.pathname === "/api/keep-awake") {
          if (req.method === "GET") return json({ active: isKeepAwakeActive() });
          return json(await toggleKeepAwake(platform));
        }
        if (u.pathname === "/api/dark-mode" && req.method === "POST") {
          return json({ message: await toggleDarkMode(platform) });
        }
        if (u.pathname === "/api/media") {
          if (req.method === "GET") return json(await getMediaState(platform));
          const body = await req.json();
          return json({ message: await controlMedia(platform, body.action) });
        }
        if (u.pathname === "/api/volume" && req.method === "POST") {
          const body = await req.json();
          return json({ message: await setSystemVolume(platform, Number(body.percent)) });
        }
        if (u.pathname === "/api/mic-mute" && req.method === "POST") {
          return json({ message: await toggleMicMute(platform) });
        }
        if (u.pathname === "/api/snap" && req.method === "POST") {
          const body = await req.json();
          return json({ message: await snapActiveWindow(platform, String(body.preset || "maximize")) });
        }
        if (u.pathname === "/api/clipboard" && req.method === "GET") {
          return json({ text: await readOsClipboard(platform) });
        }
        if (u.pathname === "/api/clipboard/set" && req.method === "POST") {
          const body = await req.json();
          const ok = await writeOsClipboard(platform, String(body.text || ""));
          return json({ ok });
        }
        if (u.pathname === "/api/tidy/preview" && req.method === "POST") {
          const body = await req.json();
          return json({ moves: await previewFolderTidy(String(body.folder)) });
        }
        if (u.pathname === "/api/tidy/apply" && req.method === "POST") {
          const body = await req.json();
          return json(await applyFolderTidy(String(body.folder)));
        }
        if (u.pathname === "/api/tidy/undo" && req.method === "POST") {
          const body = await req.json();
          return json(await undoFolderTidy(String(body.folder)));
        }
        if (u.pathname === "/api/file/hash" && req.method === "POST") {
          const body = await req.json();
          return json({ sha256: await hashFileSHA256(String(body.path)) });
        }
        if (u.pathname === "/api/file/zip" && req.method === "POST") {
          const body = await req.json();
          return json({ output: await zipLocalPath(platform, String(body.path)) });
        }
        if (u.pathname === "/api/file/convert" && req.method === "POST") {
          const body = await req.json();
          return json({ output: await convertMediaWithFFmpeg(platform, String(body.path), body.mode) });
        }
      } catch (e) {
        return json({ error: (e as Error).message }, 400);
      }
    }

    return new Response("Not Found", { status: 404 });
  },
);

await server.finished;
