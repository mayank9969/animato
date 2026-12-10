import { cookies } from "next/headers";
import { cache } from "react";
import { and, eq, sql } from "drizzle-orm";
import { db } from "@/db";
import { projects, workspaceMembers, workspaces, projectMembers } from "@/db/schema";
import { WS_COOKIE } from "@/lib/auth";

export type Role = "owner" | "admin" | "creator" | "client";

export const isUuid = (s: string) => /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);

/** Resolves the caller's role on a project. Returns null if they have no access at all. */
export async function getProjectAccess(userId: string, projectId: string) {
  if (!isUuid(projectId)) return null;
  const [project] = await db.select().from(projects).where(eq(projects.id, projectId)).limit(1);
  if (!project) return null;
  const [wm] = await db
    .select()
    .from(workspaceMembers)
    .where(and(eq(workspaceMembers.workspaceId, project.workspaceId), eq(workspaceMembers.userId, userId)))
    .limit(1);
  if (wm && (wm.role === "owner" || wm.role === "admin")) return { project, role: wm.role as Role };
  const [pm] = await db
    .select()
    .from(projectMembers)
    .where(and(eq(projectMembers.projectId, projectId), eq(projectMembers.userId, userId)))
    .limit(1);
  if (!pm) return null;
  return { project, role: (pm.role === "client" ? "client" : "creator") as Role };
}

export const canManage = (role: Role) => role !== "client";
export const isAdminRole = (role: string) => role === "owner" || role === "admin";

/** SQL predicate: projects the user may see. */
export function accessFilter(userId: string) {
  return sql`(${projects.workspaceId} in (select workspace_id from workspace_members where user_id = ${userId} and role in ('owner','admin')) or ${projects.id} in (select project_id from project_members where user_id = ${userId}))`;
}

export async function getWorkspaceRole(userId: string, workspaceId: string) {
  if (!isUuid(workspaceId)) return null;
  const [wm] = await db
    .select({ role: workspaceMembers.role })
    .from(workspaceMembers)
    .where(and(eq(workspaceMembers.workspaceId, workspaceId), eq(workspaceMembers.userId, userId)))
    .limit(1);
  return (wm?.role as Role | undefined) ?? null;
}

export const getWorkspaceContext = cache(async (userId: string) => {
  const rows = await db
    .select({
      id: workspaces.id,
      name: workspaces.name,
      logoFileId: workspaces.logoFileId,
      ownerId: workspaces.ownerId,
      role: workspaceMembers.role,
    })
    .from(workspaceMembers)
    .innerJoin(workspaces, eq(workspaces.id, workspaceMembers.workspaceId))
    .where(eq(workspaceMembers.userId, userId));
  const staff = rows.filter((r) => r.role !== "client");
  const wanted = (await cookies()).get(WS_COOKIE)?.value;
  const current = staff.find((r) => r.id === wanted) ?? staff[0] ?? null;
  return { memberships: staff, current };
});
