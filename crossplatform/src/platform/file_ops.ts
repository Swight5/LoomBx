import type { PlatformInfo } from "./detect.ts";

export interface TidyMoveItem {
  source: string;
  destination: string;
  bucket: string;
  name: string;
}

function sep(): string {
  return Deno.build.os === "windows" ? "\\" : "/";
}

function joinPath(...parts: string[]): string {
  const s = sep();
  return parts
    .map((p, i) => (i === 0 ? p.replace(/[\\/]+$/, "") : p.replace(/^[\\/]+|[\\/]+$/g, "")))
    .filter(Boolean)
    .join(s);
}

function extOf(name: string): string {
  const idx = name.lastIndexOf(".");
  return idx > 0 ? name.slice(idx + 1).toLowerCase() : "";
}

export function bucketForFile(name: string): string | null {
  if (name.startsWith(".")) return null;
  const ext = extOf(name);
  if (["png", "jpg", "jpeg", "webp", "gif", "heic", "bmp", "svg", "tiff"].includes(ext)) return "Images";
  if (["pdf", "doc", "docx", "txt", "md", "rtf", "xls", "xlsx", "csv", "ppt", "pptx"].includes(ext)) return "Documents";
  if (["mp4", "mov", "mkv", "webm", "avi"].includes(ext)) return "Videos";
  if (["mp3", "m4a", "wav", "flac", "ogg", "aac"].includes(ext)) return "Audio";
  if (["zip", "tar", "gz", "tgz", "7z", "rar", "xz"].includes(ext)) return "Archives";
  if (["exe", "msi", "deb", "rpm", "appimage", "dmg", "pkg", "iso"].includes(ext)) return "Installers";
  if (["ts", "js", "py", "rs", "go", "swift", "c", "cpp", "json", "yaml", "yml", "sh", "ps1", "html", "css"].includes(ext)) return "Code";
  return "Other";
}

export async function previewFolderTidy(folder: string): Promise<TidyMoveItem[]> {
  const moves: TidyMoveItem[] = [];
  for await (const entry of Deno.readDir(folder)) {
    if (!entry.isFile) continue;
    const bucket = bucketForFile(entry.name);
    if (!bucket) continue;
    moves.push({
      source: joinPath(folder, entry.name),
      destination: joinPath(folder, bucket, entry.name),
      bucket,
      name: entry.name,
    });
  }
  return moves.sort((a, b) => a.bucket.localeCompare(b.bucket));
}

export async function applyFolderTidy(folder: string): Promise<{ moved: number; message: string }> {
  const plan = await previewFolderTidy(folder);
  const completed: TidyMoveItem[] = [];
  for (const item of plan) {
    const dir = joinPath(folder, item.bucket);
    await Deno.mkdir(dir, { recursive: true });
    let dest = item.destination;
    try {
      await Deno.stat(dest);
      const dot = item.name.lastIndexOf(".");
      const stem = dot > 0 ? item.name.slice(0, dot) : item.name;
      const ext = dot > 0 ? item.name.slice(dot) : "";
      dest = joinPath(dir, `${stem}_${crypto.randomUUID().slice(0, 4)}${ext}`);
    } catch {
      // destination does not exist yet
    }
    await Deno.rename(item.source, dest);
    completed.push({ ...item, destination: dest });
  }
  if (completed.length > 0) {
    await Deno.writeTextFile(joinPath(folder, ".loombx-tidy-undo.json"), JSON.stringify(completed, null, 2));
  }
  return {
    moved: completed.length,
    message: completed.length > 0
      ? `Organized ${completed.length} files cleanly (Undo saved locally).`
      : "Folder is already clean!",
  };
}

export async function undoFolderTidy(folder: string): Promise<{ restored: number; message: string }> {
  const manifest = joinPath(folder, ".loombx-tidy-undo.json");
  try {
    const items = JSON.parse(await Deno.readTextFile(manifest)) as TidyMoveItem[];
    let restored = 0;
    for (const item of items.reverse()) {
      try {
        await Deno.rename(item.destination, item.source);
        restored++;
      } catch {
        // skip if already moved
      }
    }
    await Deno.remove(manifest).catch(() => {});
    return { restored, message: `Restored ${restored} files back to original paths.` };
  } catch {
    return { restored: 0, message: "No undo manifest found in this folder." };
  }
}

export async function hashFileSHA256(path: string): Promise<string> {
  const bytes = await Deno.readFile(path);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export async function zipLocalPath(platform: PlatformInfo, path: string): Promise<string> {
  const outZip = `${path}.zip`;
  if (platform.os === "windows") {
    const out = await new Deno.Command("powershell", {
      args: ["-NoProfile", "-Command", `Compress-Archive -Path '${path.replaceAll("'", "''")}' -DestinationPath '${outZip.replaceAll("'", "''")}' -Force`],
    }).output();
    if (!out.success) throw new Error("Compress-Archive failed");
  } else {
    const out = await new Deno.Command("zip", { args: ["-r", outZip, path] }).output();
    if (!out.success) {
      // Fallback to tar.gz if zip binary not installed
      const tarOut = `${path}.tar.gz`;
      const t = await new Deno.Command("tar", { args: ["-czf", tarOut, path] }).output();
      if (!t.success) throw new Error("Archive command failed");
      return tarOut;
    }
  }
  return outZip;
}

export async function convertMediaWithFFmpeg(
  platform: PlatformInfo,
  inputPath: string,
  mode: "gif" | "audio" | "compress" | "webp",
): Promise<string> {
  if (!platform.capabilities.ffmpeg) {
    throw new Error("Local ffmpeg not found in PATH — install ffmpeg for native video/WebP transcoding.");
  }
  const dot = inputPath.lastIndexOf(".");
  const stem = dot > 0 ? inputPath.slice(0, dot) : inputPath;
  let outPath = "";
  let args: string[] = [];

  if (mode === "gif") {
    outPath = `${stem}_loom.gif`;
    args = ["-y", "-t", "10", "-i", inputPath, "-vf", "fps=12,scale=540:-1:flags=lanczos", outPath];
  } else if (mode === "audio") {
    outPath = `${stem}_audio.m4a`;
    args = ["-y", "-i", inputPath, "-vn", "-c:a", "aac", "-b:a", "192k", outPath];
  } else if (mode === "webp") {
    outPath = `${stem}.webp`;
    args = ["-y", "-i", inputPath, "-quality", "82", outPath];
  } else {
    outPath = `${stem}_compressed.mp4`;
    args = ["-y", "-i", inputPath, "-vf", "scale='min(1280,iw)':-2", "-crf", "26", outPath];
  }

  const res = await new Deno.Command("ffmpeg", { args }).output();
  if (!res.success) {
    throw new Error(new TextDecoder().decode(res.stderr).slice(-220) || "ffmpeg conversion failed");
  }
  return outPath;
}
