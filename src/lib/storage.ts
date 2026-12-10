import fs from "node:fs/promises";
import path from "node:path";
import { randomUUID } from "node:crypto";
import { db } from "@/db";
import { files } from "@/db/schema";

const DIR = path.join(process.cwd(), "storage");
export const MAX_BYTES = 10 * 1024 * 1024;

const MIME: Record<string, string> = {
  png: "image/png",
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  webp: "image/webp",
  gif: "image/gif",
  pdf: "application/pdf",
  doc: "application/msword",
  docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  xls: "application/vnd.ms-excel",
  xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
  ppt: "application/vnd.ms-powerpoint",
  pptx: "application/vnd.openxmlformats-officedocument.presentationml.presentation",
  txt: "text/plain",
  md: "text/plain",
  csv: "text/csv",
  zip: "application/zip",
  fig: "application/octet-stream",
  sketch: "application/octet-stream",
  psd: "application/octet-stream",
  ai: "application/octet-stream",
  xd: "application/octet-stream",
};
const IMAGE_EXT = ["png", "jpg", "jpeg", "webp", "gif"];

export const FILE_ACCEPT = Object.keys(MIME).map((e) => "." + e).join(",");
export const IMAGE_ACCEPT = IMAGE_EXT.map((e) => "." + e).join(",");

function sniff(ext: string, b: Buffer) {
  if (ext === "png") return b.subarray(0, 4).toString("hex") === "89504e47";
  if (ext === "jpg" || ext === "jpeg") return b.subarray(0, 3).toString("hex") === "ffd8ff";
  if (ext === "gif") return b.subarray(0, 4).toString("latin1") === "GIF8";
  if (ext === "webp") return b.subarray(0, 4).toString("latin1") === "RIFF" && b.subarray(8, 12).toString("latin1") === "WEBP";
  if (ext === "pdf") return b.subarray(0, 4).toString("latin1") === "%PDF";
  return true;
}

export async function storeFile(
  file: File,
  meta: {
    kind: "preview" | "asset" | "thumbnail" | "avatar" | "logo";
    uploadedBy: string;
    projectId?: string | null;
    sharedWithClient?: boolean;
    imageOnly?: boolean;
  },
): Promise<{ error: string } | { row: typeof files.$inferSelect }> {
  if (!file || typeof file === "string" || file.size === 0) return { error: "Please choose a file." };
  const ext = (/\.([a-z0-9]+)$/i.exec(file.name)?.[1] ?? "").toLowerCase();
  const imageOnly = meta.imageOnly || meta.kind === "preview" || meta.kind === "thumbnail" || meta.kind === "avatar" || meta.kind === "logo";
  const allowed = imageOnly ? IMAGE_EXT : Object.keys(MIME);
  if (!allowed.includes(ext)) {
    return { error: imageOnly ? "Only PNG, JPG, WEBP or GIF images are supported here." : `“${file.name}” is not a supported file type.` };
  }
  if (file.size > MAX_BYTES) return { error: `“${file.name}” is larger than the 10 MB limit.` };
  const buf = Buffer.from(await file.arrayBuffer());
  if (!sniff(ext, buf)) return { error: `“${file.name}” does not look like a valid .${ext} file.` };
  const key = randomUUID();
  await fs.mkdir(DIR, { recursive: true });
  await fs.writeFile(path.join(DIR, key), buf);
  const [row] = await db
    .insert(files)
    .values({
      projectId: meta.projectId ?? null,
      kind: meta.kind,
      name: file.name.slice(0, 200),
      mime: MIME[ext],
      size: buf.length,
      storageKey: key,
      uploadedBy: meta.uploadedBy,
      sharedWithClient: meta.sharedWithClient ?? false,
    })
    .returning();
  return { row };
}

export async function readStored(key: string) {
  return fs.readFile(path.join(DIR, path.basename(key)));
}

export async function removeStored(keys: string[]) {
  await Promise.all(
    keys
      .filter((k) => !k.startsWith("seed:"))
      .map((k) => fs.unlink(path.join(DIR, path.basename(k))).catch(() => undefined)),
  );
}
