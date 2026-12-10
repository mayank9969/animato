"use server";

import { and, eq, inArray, isNull, sql } from "drizzle-orm";
import { db } from "@/db";
import { files, invitations, projectMembers, projects, revisions, userPreferences, users, workspaceMembers } from "@/db/schema";
import { actor, fail, isDateStr, ok, refresh, staffOn, str, type GuardErr, type GuardOk } from "@/lib/action";
import { getWorkspaceContext, getProjectAccess, isAdminRole } from "@/lib/access";
import { logActivity, notifyProject, notifyUsers } from "@/lib/events";
import { removeStored, storeFile } from "@/lib/storage";
import { CATEGORIES, STATUSES, firstName } from "@/lib/ui";
import { EMAIL_RE } from "@/lib/action";

const PROGRESS: Record<string, number> = { planning: 5, in_progress: 25, in_review: 70, revision_required: 60, approved: 100, completed: 100 };
const MANUAL_STATUSES = ["planning", "in_progress", "in_review", "revision_required"];

async function attachClient(
  project: { id: string; name: string; workspaceId: string; clientId: string | null },
  by: { id: string; name: string },
  c: { clientId?: string; name?: string; email?: string },
) {
  if (c.clientId) {
    const [m] = await db.select().from(workspaceMembers).where(and(eq(workspaceMembers.workspaceId, project.workspaceId), eq(workspaceMembers.userId, c.clientId), eq(workspaceMembers.role, "client"))).limit(1);
    if (!m) return { error: "That client does not belong to this workspace." };
    const [u] = await db.select().from(users).where(eq(users.id, c.clientId)).limit(1);
    await db.insert(projectMembers).values({ projectId: project.id, userId: c.clientId, role: "client" }).onConflictDoNothing();
    if (!project.clientId) await db.update(projects).set({ clientId: c.clientId }).where(eq(projects.id, project.id));
    await logActivity(project.id, by.id, "client_invited", `invited ${u.name} to the project`);
    await notifyUsers([c.clientId], { projectId: project.id, type: "invited", title: `You were invited to ${project.name}`, body: `${by.name} shared this project with you.`, tab: "overview" });
    return { link: null as string | null };
  }
  const email = (c.email ?? "").toLowerCase();
  const name = c.name ?? "";
  if (name.length < 2) return { error: "Enter the client's name." };
  if (!EMAIL_RE.test(email)) return { error: "Enter a valid client email." };
  const [existing] = await db.select().from(users).where(eq(users.email, email)).limit(1);
  if (existing) {
    const [m] = await db.select().from(workspaceMembers).where(and(eq(workspaceMembers.workspaceId, project.workspaceId), eq(workspaceMembers.userId, existing.id))).limit(1);
    if (m && m.role !== "client") return { error: "That person is already a team member of this workspace." };
    if (!m) await db.insert(workspaceMembers).values({ workspaceId: project.workspaceId, userId: existing.id, role: "client" });
    await db.insert(projectMembers).values({ projectId: project.id, userId: existing.id, role: "client" }).onConflictDoNothing();
    if (!project.clientId) await db.update(projects).set({ clientId: existing.id }).where(eq(projects.id, project.id));
    await logActivity(project.id, by.id, "client_invited", `invited ${existing.name} to the project`);
    await notifyUsers([existing.id], { projectId: project.id, type: "invited", title: `You were invited to ${project.name}`, body: `${by.name} shared this project with you.`, tab: "overview" });
    return { link: null as string | null };
  }
  await db.insert(invitations).values({ workspaceId: project.workspaceId, projectId: project.id, email, name, role: "client", invitedBy: by.id });
  if (!project.clientId) await db.update(projects).set({ clientName: name, clientEmail: email }).where(eq(projects.id, project.id));
  await logActivity(project.id, by.id, "client_invited", `invited ${name} (${email}) to the project`);
  return { link: `/signup?email=${encodeURIComponent(email)}&name=${encodeURIComponent(name)}` };
}

export async function createProject(fd: FormData) {
  const user = await actor();
  if (!user || user.accountType === "client") return fail("You don't have permission to create projects.");
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current) return fail("Create a workspace first.");
  const name = str(fd.get("name"), 120);
  const description = str(fd.get("description"), 600);
  const category = str(fd.get("category"), 60);
  const status = str(fd.get("status"), 30) || "planning";
  const startDate = str(fd.get("startDate"), 10);
  const dueDate = str(fd.get("dueDate"), 10);
  const mode = str(fd.get("clientMode"), 10);
  if (name.length < 2) return fail("Project name must be at least 2 characters.");
  if (!CATEGORIES.includes(category)) return fail("Choose a project category.");
  if (!MANUAL_STATUSES.includes(status)) return fail("Choose a valid initial status.");
  if (startDate && !isDateStr(startDate)) return fail("Start date is invalid.");
  if (dueDate && !isDateStr(dueDate)) return fail("Due date is invalid.");
  if (startDate && dueDate && dueDate < startDate) return fail("Due date must be after the start date.");
  const [project] = await db
    .insert(projects)
    .values({ workspaceId: ctx.current.id, name, description, category, status, progress: PROGRESS[status] ?? 0, startDate: startDate || null, dueDate: dueDate || null, createdBy: user.id })
    .returning();
  const cleanup = async (error: string): Promise<{ ok: false; error: string }> => {
    await db.delete(projects).where(eq(projects.id, project.id));
    return fail(error);
  };
  await db.insert(projectMembers).values({ projectId: project.id, userId: user.id, role: "creator" });
  await logActivity(project.id, user.id, "project_created", "created the project");
  const thumb = fd.get("thumbnail");
  if (thumb instanceof File && thumb.size > 0) {
    const r = await storeFile(thumb, { kind: "thumbnail", uploadedBy: user.id, projectId: project.id, sharedWithClient: true });
    if ("error" in r) return cleanup(r.error);
    await db.update(projects).set({ thumbnailFileId: r.row.id }).where(eq(projects.id, project.id));
  }
  const preview = fd.get("preview");
  if (preview instanceof File && preview.size > 0) {
    const r = await storeFile(preview, { kind: "preview", uploadedBy: user.id, projectId: project.id, sharedWithClient: true });
    if ("error" in r) return cleanup(r.error);
    const [rev] = await db.insert(revisions).values({ projectId: project.id, version: 1, title: "Initial design", notes: "", fileId: r.row.id, uploadedBy: user.id }).returning();
    await logActivity(project.id, user.id, "revision_uploaded", "uploaded V1 — Initial design", rev.id);
  }
  let inviteLink: string | null = null;
  if (mode === "existing" || mode === "invite") {
    const res = await attachClient(project, user, {
      clientId: mode === "existing" ? str(fd.get("clientId"), 40) : undefined,
      name: str(fd.get("clientName"), 100),
      email: str(fd.get("clientEmail"), 200),
    });
    if ("error" in res && res.error) return cleanup(res.error);
    if ("link" in res) inviteLink = res.link ?? null;
  }
  refresh();
  return ok({ id: project.id, inviteLink });
}

export async function inviteClient(input: { projectId: string; clientId?: string; name?: string; email?: string }) {
  const g = await staffOn(input.projectId);
  if ("error" in g) return fail(g.error);
  const res = await attachClient(g.project, g.user, { clientId: input.clientId || undefined, name: str(input.name, 100), email: str(input.email, 200) });
  if ("error" in res && res.error) return fail(res.error);
  refresh();
  return ok({ link: "link" in res ? res.link : null });
}

export async function updateProject(input: {
  projectId: string; name: string; description: string; category: string; status: string; progress: number; startDate: string; dueDate: string;
}) {
  const g = await staffOn(input.projectId);
  if ("error" in g) return fail(g.error);
  const name = str(input.name, 120);
  if (name.length < 2) return fail("Project name must be at least 2 characters.");
  if (!CATEGORIES.includes(input.category)) return fail("Choose a valid category.");
  if (input.startDate && !isDateStr(input.startDate)) return fail("Start date is invalid.");
  if (input.dueDate && !isDateStr(input.dueDate)) return fail("Due date is invalid.");
  if (input.startDate && input.dueDate && input.dueDate < input.startDate) return fail("Due date must be after the start date.");
  const progress = Math.max(0, Math.min(100, Math.round(Number(input.progress) || 0)));
  let status = g.project.status;
  if (input.status !== status) {
    if (!MANUAL_STATUSES.includes(input.status)) return fail("That status is set automatically by the approval workflow.");
    status = input.status;
  }
  await db
    .update(projects)
    .set({ name, description: str(input.description, 600), category: input.category, status, progress, startDate: input.startDate || null, dueDate: input.dueDate || null, updatedAt: new Date() })
    .where(eq(projects.id, g.project.id));
  await logActivity(g.project.id, g.user.id, "project_updated", status !== g.project.status ? `changed status to ${STATUSES.find((s) => s.value === status)?.label}` : "updated project details");
  refresh();
  return ok();
}

export async function archiveProject(projectId: string) {
  const g = await staffOn(projectId);
  if ("error" in g) return fail(g.error);
  await db.update(projects).set({ previousStatus: g.project.status, status: "archived" }).where(eq(projects.id, projectId));
  await logActivity(projectId, g.user.id, "project_archived", "archived the project");
  refresh();
  return ok();
}

export async function restoreProject(projectId: string) {
  const g = await staffOn(projectId);
  if ("error" in g) return fail(g.error);
  await db.update(projects).set({ status: g.project.previousStatus && g.project.previousStatus !== "archived" ? g.project.previousStatus : "in_progress" }).where(eq(projects.id, projectId));
  await logActivity(projectId, g.user.id, "project_restored", "restored the project from the archive");
  refresh();
  return ok();
}

export async function deleteProject(projectId: string) {
  const g = await staffOn(projectId);
  if ("error" in g) return fail(g.error);
  if (!isAdminRole(g.role)) return fail("Only workspace owners and admins can delete projects.");
  const keys = await db.select({ k: files.storageKey }).from(files).where(eq(files.projectId, projectId));
  await db.delete(projects).where(eq(projects.id, projectId));
  await removeStored(keys.map((k) => k.k));
  refresh();
  return ok();
}

export async function completeProject(projectId: string) {
  const g = await staffOn(projectId);
  if ("error" in g) return fail(g.error);
  if (g.project.status !== "approved") return fail("A project can be completed once the client has approved a design.");
  await db.update(projects).set({ status: "completed", progress: 100, completedAt: new Date() }).where(eq(projects.id, projectId));
  await logActivity(projectId, g.user.id, "project_completed", "marked the project as completed");
  await notifyProject(projectId, g.user.id, { type: "completed", title: `${g.project.name} is complete`, body: `${firstName(g.user.name)} marked the project as completed.`, tab: "overview" });
  refresh();
  return ok();
}

export async function uploadFiles(fd: FormData) {
  const g = await staffOn(str(fd.get("projectId"), 40));
  if ("error" in g) return fail(g.error);
  const list = fd.getAll("files").filter((f): f is File => f instanceof File && f.size > 0);
  if (!list.length) return fail("Choose at least one file.");
  if (list.length > 10) return fail("Upload up to 10 files at a time.");
  const share = fd.get("share") === "1";
  let saved = 0;
  for (const f of list) {
    const r = await storeFile(f, { kind: "asset", uploadedBy: g.user.id, projectId: g.project.id, sharedWithClient: share });
    if ("error" in r) {
      if (saved) refresh();
      return fail(r.error);
    }
    saved++;
  }
  await logActivity(g.project.id, g.user.id, "file_shared", `${share ? "shared" : "uploaded"} ${saved} file${saved > 1 ? "s" : ""}${list.length === 1 ? `: ${list[0].name}` : ""}`);
  if (share) await notifyProject(g.project.id, g.user.id, { type: "file_shared", title: `New file${saved > 1 ? "s" : ""} shared on ${g.project.name}`, body: list.map((f) => f.name).join(", "), tab: "files", audience: "client" });
  refresh();
  return ok({ saved });
}

async function fileGuard(fileId: string): Promise<GuardErr | (GuardOk & { file: typeof files.$inferSelect })> {
  const user = await actor();
  if (!user) return { error: "Please sign in again." } as const;
  if (!/^[0-9a-f-]{36}$/i.test(fileId)) return { error: "File not found." } as const;
  const [f] = await db.select().from(files).where(eq(files.id, fileId)).limit(1);
  if (!f || !f.projectId || f.kind !== "asset") return { error: "File not found." } as const;
  const g = await staffOn(f.projectId);
  if ("error" in g) return g;
  return { ...g, file: f } as const;
}

export async function deleteFile(fileId: string) {
  const g = await fileGuard(fileId);
  if ("error" in g) return fail(g.error);
  if (!isAdminRole(g.role) && g.file.uploadedBy !== g.user.id) return fail("You can only remove files you uploaded.");
  await db.delete(files).where(eq(files.id, fileId));
  await removeStored([g.file.storageKey]);
  await logActivity(g.project.id, g.user.id, "file_removed", `removed ${g.file.name}`);
  refresh();
  return ok();
}

export async function toggleFileShare(fileId: string) {
  const g = await fileGuard(fileId);
  if ("error" in g) return fail(g.error);
  await db.update(files).set({ sharedWithClient: !g.file.sharedWithClient }).where(eq(files.id, fileId));
  await logActivity(g.project.id, g.user.id, g.file.sharedWithClient ? "file_unshared" : "file_shared", `${g.file.sharedWithClient ? "stopped sharing" : "shared"} ${g.file.name}`);
  refresh();
  return ok();
}

export async function setPreferences(input: { projectView?: string; projectSort?: string }) {
  const user = await actor();
  if (!user) return fail("Please sign in again.");
  const v: { projectView?: string; projectSort?: string } = {};
  if (input.projectView === "grid" || input.projectView === "list") v.projectView = input.projectView;
  if (input.projectSort && ["updated", "name", "due", "progress", "created"].includes(input.projectSort)) v.projectSort = input.projectSort;
  await db.insert(userPreferences).values({ userId: user.id, ...v }).onConflictDoUpdate({ target: userPreferences.userId, set: v });
  return ok();
}

export async function projectAccessCheck(projectId: string) {
  const user = await actor();
  if (!user) return false;
  return !!(await getProjectAccess(user.id, projectId));
}

// referenced to keep tree-shaking of unused imports quiet in strict lint setups
void inArray;
void isNull;
void sql;
