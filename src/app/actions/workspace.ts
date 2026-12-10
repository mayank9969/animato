"use server";

import { cookies } from "next/headers";
import { and, eq, inArray } from "drizzle-orm";
import { db } from "@/db";
import { invitations, notifications, projectMembers, projects, users, workspaceMembers, workspaceSettings, workspaces } from "@/db/schema";
import { EMAIL_RE, actor, fail, ok, refresh, str } from "@/lib/action";
import { getWorkspaceContext, getWorkspaceRole, isAdminRole, isUuid } from "@/lib/access";
import { WS_COOKIE, type SessionUser } from "@/lib/auth";
import { storeFile } from "@/lib/storage";
import { CATEGORIES } from "@/lib/ui";
import { createWorkspaceFor } from "@/lib/workspace";
import { notifyUsers } from "@/lib/events";

export async function switchWorkspace(workspaceId: string) {
  const user = await actor();
  if (!user) return fail("Please sign in again.");
  const role = await getWorkspaceRole(user.id, workspaceId);
  if (!role || role === "client") return fail("You don't have access to that workspace.");
  (await cookies()).set(WS_COOKIE, workspaceId, { httpOnly: true, sameSite: "lax", path: "/", maxAge: 86400 * 365 });
  refresh();
  return ok();
}

export async function createWorkspace(name: string) {
  const user = await actor();
  if (!user || user.accountType === "client") return fail("You don't have permission to create workspaces.");
  const n = str(name, 80);
  if (n.length < 2) return fail("Give the workspace a name.");
  const ws = await createWorkspaceFor(user.id, n);
  (await cookies()).set(WS_COOKIE, ws.id, { httpOnly: true, sameSite: "lax", path: "/", maxAge: 86400 * 365 });
  refresh();
  return ok({ id: ws.id });
}

type WsOk = { user: SessionUser; ws: { id: string; name: string; logoFileId: string | null; ownerId: string; role: string } };
async function adminOfCurrent(): Promise<{ error: string } | WsOk> {
  const user = await actor();
  if (!user) return { error: "Please sign in again." } as const;
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current || !isAdminRole(ctx.current.role)) return { error: "Only workspace owners and admins can do that." } as const;
  return { user, ws: ctx.current } as const;
}

export async function updateWorkspace(fd: FormData) {
  const g = await adminOfCurrent();
  if ("error" in g) return fail(g.error);
  const name = str(fd.get("name"), 80);
  const category = str(fd.get("defaultCategory"), 60);
  const days = Math.round(Number(fd.get("deadlineWarningDays")));
  if (name.length < 2) return fail("Workspace name is too short.");
  if (!CATEGORIES.includes(category)) return fail("Choose a valid default category.");
  if (!(days >= 1 && days <= 60)) return fail("Deadline warning must be between 1 and 60 days.");
  let logoFileId: string | undefined;
  const logo = fd.get("logo");
  if (logo instanceof File && logo.size > 0) {
    const r = await storeFile(logo, { kind: "logo", uploadedBy: g.user.id });
    if ("error" in r) return fail(r.error);
    logoFileId = r.row.id;
  }
  await db.update(workspaces).set({ name, ...(logoFileId ? { logoFileId } : {}) }).where(eq(workspaces.id, g.ws.id));
  await db.insert(workspaceSettings).values({ workspaceId: g.ws.id, defaultCategory: category, deadlineWarningDays: days }).onConflictDoUpdate({ target: workspaceSettings.workspaceId, set: { defaultCategory: category, deadlineWarningDays: days } });
  refresh();
  return ok();
}

export async function inviteMember(input: { email: string; name?: string; role: string }) {
  const g = await adminOfCurrent();
  if ("error" in g) return fail(g.error);
  const email = str(input.email, 200).toLowerCase();
  if (!EMAIL_RE.test(email)) return fail("Enter a valid email address.");
  if (!["admin", "creator"].includes(input.role)) return fail("Choose a role.");
  if (input.role === "admin" && g.ws.role !== "owner") return fail("Only the workspace owner can add admins.");
  const [existing] = await db.select().from(users).where(eq(users.email, email)).limit(1);
  if (existing) {
    if (existing.accountType === "client") return fail("That email belongs to a client account. Invite clients from a project instead.");
    const [m] = await db.select().from(workspaceMembers).where(and(eq(workspaceMembers.workspaceId, g.ws.id), eq(workspaceMembers.userId, existing.id))).limit(1);
    if (m) return fail("They are already a member of this workspace.");
    await db.insert(workspaceMembers).values({ workspaceId: g.ws.id, userId: existing.id, role: input.role });
    await notifyUsers([existing.id], { type: "invited", title: `You were added to ${g.ws.name}`, body: `${g.user.name} added you as ${input.role}.` });
    refresh();
    return ok({ link: null as string | null });
  }
  await db.insert(invitations).values({ workspaceId: g.ws.id, email, name: str(input.name, 100) || null, role: input.role, invitedBy: g.user.id });
  refresh();
  return ok({ link: `/signup?email=${encodeURIComponent(email)}` });
}

export async function revokeInvite(id: string) {
  const g = await adminOfCurrent();
  if ("error" in g) return fail(g.error);
  if (!isUuid(id)) return fail("Invitation not found.");
  await db.delete(invitations).where(and(eq(invitations.id, id), eq(invitations.workspaceId, g.ws.id)));
  refresh();
  return ok();
}

async function targetMember(userId: string): Promise<{ error: string } | (WsOk & { member: typeof workspaceMembers.$inferSelect })> {
  const g = await adminOfCurrent();
  if ("error" in g) return g;
  if (!isUuid(userId)) return { error: "Member not found." } as const;
  const [m] = await db.select().from(workspaceMembers).where(and(eq(workspaceMembers.workspaceId, g.ws.id), eq(workspaceMembers.userId, userId))).limit(1);
  if (!m) return { error: "Member not found." } as const;
  if (m.role === "owner") return { error: "The workspace owner can't be changed." } as const;
  if (m.role === "admin" && g.ws.role !== "owner") return { error: "Only the owner can manage admins." } as const;
  return { ...g, member: m } as const;
}

export async function removeMember(userId: string) {
  const g = await targetMember(userId);
  if ("error" in g) return fail(g.error);
  const ids = (await db.select({ id: projects.id }).from(projects).where(eq(projects.workspaceId, g.ws.id))).map((p) => p.id);
  if (ids.length) await db.delete(projectMembers).where(and(eq(projectMembers.userId, userId), inArray(projectMembers.projectId, ids)));
  await db.delete(workspaceMembers).where(eq(workspaceMembers.id, g.member.id));
  refresh();
  return ok();
}

export async function changeMemberRole(input: { userId: string; role: string }) {
  const g = await targetMember(input.userId);
  if ("error" in g) return fail(g.error);
  if (g.member.role === "client") return fail("Client access is managed per project.");
  if (!["admin", "creator"].includes(input.role)) return fail("Choose a valid role.");
  if (input.role === "admin" && g.ws.role !== "owner") return fail("Only the owner can promote admins.");
  await db.update(workspaceMembers).set({ role: input.role }).where(eq(workspaceMembers.id, g.member.id));
  refresh();
  return ok();
}

export async function setProjectAccess(input: { userId: string; projectIds: string[] }) {
  const g = await targetMember(input.userId);
  if ("error" in g) return fail(g.error);
  const all = (await db.select({ id: projects.id }).from(projects).where(eq(projects.workspaceId, g.ws.id))).map((p) => p.id);
  const wanted = input.projectIds.filter((id) => all.includes(id));
  const role = g.member.role === "client" ? "client" : "creator";
  if (all.length) await db.delete(projectMembers).where(and(eq(projectMembers.userId, input.userId), inArray(projectMembers.projectId, all)));
  if (wanted.length) await db.insert(projectMembers).values(wanted.map((projectId) => ({ projectId, userId: input.userId, role })));
  refresh();
  return ok();
}

export async function markNotificationRead(id: string) {
  const user = await actor();
  if (!user || !isUuid(id)) return fail("Not found.");
  await db.update(notifications).set({ readAt: new Date() }).where(and(eq(notifications.id, id), eq(notifications.userId, user.id)));
  refresh();
  return ok();
}

export async function markAllNotificationsRead() {
  const user = await actor();
  if (!user) return fail("Please sign in again.");
  await db.update(notifications).set({ readAt: new Date() }).where(eq(notifications.userId, user.id));
  refresh();
  return ok();
}

export async function updateProfile(fd: FormData) {
  const user = await actor();
  if (!user) return fail("Please sign in again.");
  const name = str(fd.get("name"), 100);
  if (name.length < 2) return fail("Please enter your name.");
  let avatarFileId: string | undefined;
  const avatar = fd.get("avatar");
  if (avatar instanceof File && avatar.size > 0) {
    const r = await storeFile(avatar, { kind: "avatar", uploadedBy: user.id });
    if ("error" in r) return fail(r.error);
    avatarFileId = r.row.id;
  }
  await db.update(users).set({ name, title: str(fd.get("title"), 80) || null, ...(avatarFileId ? { avatarFileId } : {}) }).where(eq(users.id, user.id));
  refresh();
  return ok();
}
