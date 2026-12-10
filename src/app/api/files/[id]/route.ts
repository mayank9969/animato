import { eq } from "drizzle-orm";
import { db } from "@/db";
import { files, projects } from "@/db/schema";
import { getProjectAccess, isUuid } from "@/lib/access";
import { getCurrentUser } from "@/lib/auth";
import { readStored } from "@/lib/storage";
import { renderSeed } from "@/lib/seed-art";

export const dynamic = "force-dynamic";

export async function GET(req: Request, ctx: { params: Promise<{ id: string }> }) {
  const { id } = await ctx.params;
  const user = await getCurrentUser();
  if (!user) return new Response("Unauthorized", { status: 401 });
  if (!isUuid(id)) return new Response("Not found", { status: 404 });
  const [f] = await db.select().from(files).where(eq(files.id, id)).limit(1);
  if (!f) return new Response("Not found", { status: 404 });

  // Avatars and workspace logos are visible to any signed-in user; everything else is project-scoped.
  if (f.kind !== "avatar" && f.kind !== "logo") {
    if (!f.projectId) return new Response("Not found", { status: 404 });
    const acc = await getProjectAccess(user.id, f.projectId);
    if (!acc) return new Response("Not found", { status: 404 });
    if (acc.role === "client" && f.kind === "asset" && !f.sharedWithClient) return new Response("Not found", { status: 404 });
  }
  void projects;

  let body: Buffer;
  let mime = f.mime;
  if (f.storageKey.startsWith("seed:")) {
    const art = renderSeed(f.storageKey);
    if (!art) return new Response("Not found", { status: 404 });
    body = art.body;
    mime = art.mime;
  } else {
    try {
      body = await readStored(f.storageKey);
    } catch {
      return new Response("File missing", { status: 404 });
    }
  }
  const download = new URL(req.url).searchParams.get("download") === "1";
  const inline = !download && (mime.startsWith("image/") || mime === "application/pdf");
  return new Response(new Uint8Array(body), {
    headers: {
      "Content-Type": mime,
      "Content-Length": String(body.length),
      "Content-Disposition": `${inline ? "inline" : "attachment"}; filename*=UTF-8''${encodeURIComponent(f.name)}`,
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "sandbox; default-src 'none'; img-src data:; style-src 'unsafe-inline'",
      "Cache-Control": "private, max-age=300",
    },
  });
}
