import { eq, inArray } from "drizzle-orm";
import { db } from "@/db";
import { activityEvents, notifications, projectMembers, projects, workspaceMembers } from "@/db/schema";

export async function logActivity(projectId: string, userId: string | null, type: string, message: string, relatedId?: string) {
  await db.insert(activityEvents).values({ projectId, userId, type, message, relatedId: relatedId ?? null });
  await db.update(projects).set({ updatedAt: new Date() }).where(eq(projects.id, projectId));
}

export async function projectRecipients(projectId: string, audience: "all" | "staff" | "client") {
  const [p] = await db.select({ workspaceId: projects.workspaceId }).from(projects).where(eq(projects.id, projectId)).limit(1);
  if (!p) return [];
  const members = await db.select().from(projectMembers).where(eq(projectMembers.projectId, projectId));
  const set = new Set<string>();
  for (const m of members) {
    if (audience === "all" || (audience === "client") === (m.role === "client")) set.add(m.userId);
  }
  if (audience !== "client") {
    const admins = await db
      .select({ userId: workspaceMembers.userId, role: workspaceMembers.role })
      .from(workspaceMembers)
      .where(eq(workspaceMembers.workspaceId, p.workspaceId));
    for (const a of admins) if (a.role === "owner" || a.role === "admin") set.add(a.userId);
  }
  return [...set];
}

export async function notifyProject(
  projectId: string,
  actorId: string,
  n: { type: string; title: string; body?: string; tab?: string; commentId?: string; audience?: "all" | "staff" | "client" },
) {
  const ids = (await projectRecipients(projectId, n.audience ?? "all")).filter((u) => u !== actorId);
  if (!ids.length) return;
  await db.insert(notifications).values(
    ids.map((userId) => ({
      userId,
      projectId,
      type: n.type,
      title: n.title,
      body: n.body ?? "",
      tab: n.tab ?? null,
      commentId: n.commentId ?? null,
    })),
  );
}

export async function notifyUsers(
  userIds: string[],
  n: { projectId?: string; type: string; title: string; body?: string; tab?: string },
) {
  if (!userIds.length) return;
  await db.insert(notifications).values(
    userIds.map((userId) => ({ userId, projectId: n.projectId ?? null, type: n.type, title: n.title, body: n.body ?? "", tab: n.tab ?? null })),
  );
}

export async function usersByIds(ids: string[]) {
  if (!ids.length) return [];
  const { users } = await import("@/db/schema");
  return db.select().from(users).where(inArray(users.id, ids));
}
