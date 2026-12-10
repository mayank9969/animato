import { getCurrentUser } from "@/lib/auth";
import { searchAll } from "@/lib/queries";

export const dynamic = "force-dynamic";

export async function GET(req: Request) {
  const user = await getCurrentUser();
  if (!user) return Response.json({ error: "Unauthorized" }, { status: 401 });
  const q = (new URL(req.url).searchParams.get("q") ?? "").trim().slice(0, 80);
  if (q.length < 2) return Response.json({ projects: [], files: [], comments: [] });
  return Response.json(await searchAll(user, q));
}
