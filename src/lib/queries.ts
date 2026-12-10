import { and, asc, count, desc, eq, ilike, inArray, isNull, max, or, sql } from "drizzle-orm";
import { alias } from "drizzle-orm/pg-core";
import { db } from "@/db";
import {
  activityEvents, approvalRecords, approvalRequests, comments, files, invitations, notifications, projectMembers,
  projects, replies, revisions, users, workspaceMembers, workspaceSettings, workspaces,
} from "@/db/schema";
import { accessFilter, getProjectAccess, getWorkspaceContext } from "@/lib/access";
import type { SessionUser } from "@/lib/auth";
import { ACTIVE_STATUSES, DONE_STATUSES, daysUntil } from "@/lib/ui";

export type Scope = "workspace" | "shared" | "all";

async function scopeWhere(user: SessionUser, scope: Scope) {
  const base = accessFilter(user.id);
  if (user.accountType === "client" || scope === "all") return base;
  if (scope === "shared") {
    return and(
      base,
      sql`${projects.createdBy} <> ${user.id}`,
      sql`${projects.workspaceId} not in (select workspace_id from workspace_members where user_id = ${user.id} and role in ('owner','admin'))`,
    )!;
  }
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current) return sql`false`;
  return and(base, eq(projects.workspaceId, ctx.current.id))!;
}

export type ProjectSummary = {
  id: string; name: string; description: string; category: string; status: string; progress: number;
  startDate: string | null; dueDate: string | null; clientName: string | null; clientPending: boolean;
  thumbnailFileId: string | null; openComments: number; pendingApproval: boolean; latestVersion: number | null;
  lastActivity: Date; createdAt: Date; updatedAt: Date; workspaceName: string; isDemo: boolean; clientId: string | null;
};

export async function listProjects(user: SessionUser, scope: Scope = "workspace"): Promise<ProjectSummary[]> {
  const where = await scopeWhere(user, scope);
  const client = alias(users, "client");
  const rows = await db
    .select({ p: projects, clientName: client.name, wsName: workspaces.name })
    .from(projects)
    .leftJoin(client, eq(client.id, projects.clientId))
    .innerJoin(workspaces, eq(workspaces.id, projects.workspaceId))
    .where(where)
    .orderBy(desc(projects.updatedAt));
  const ids = rows.map((r) => r.p.id);
  if (!ids.length) return [];
  const [open, pending, revs, acts] = await Promise.all([
    db.select({ projectId: comments.projectId, n: count() }).from(comments).where(and(inArray(comments.projectId, ids), eq(comments.status, "open"))).groupBy(comments.projectId),
    db.select({ projectId: approvalRequests.projectId }).from(approvalRequests).where(and(inArray(approvalRequests.projectId, ids), eq(approvalRequests.status, "pending"))),
    db.select({ projectId: revisions.projectId, version: revisions.version, fileId: revisions.fileId }).from(revisions).where(inArray(revisions.projectId, ids)).orderBy(desc(revisions.version)),
    db.select({ projectId: activityEvents.projectId, last: max(activityEvents.createdAt) }).from(activityEvents).where(inArray(activityEvents.projectId, ids)).groupBy(activityEvents.projectId),
  ]);
  return rows.map(({ p, clientName, wsName }) => {
    const latest = revs.find((r) => r.projectId === p.id);
    return {
      id: p.id, name: p.name, description: p.description, category: p.category, status: p.status, progress: p.progress,
      startDate: p.startDate, dueDate: p.dueDate,
      clientName: clientName ?? p.clientName, clientPending: !clientName && !!p.clientName, clientId: p.clientId,
      thumbnailFileId: p.thumbnailFileId ?? latest?.fileId ?? null,
      openComments: open.find((o) => o.projectId === p.id)?.n ?? 0,
      pendingApproval: pending.some((x) => x.projectId === p.id),
      latestVersion: latest?.version ?? null,
      lastActivity: acts.find((a) => a.projectId === p.id)?.last ?? p.updatedAt,
      createdAt: p.createdAt, updatedAt: p.updatedAt, workspaceName: wsName, isDemo: p.isDemo,
    };
  });
}

export async function getDashboard(user: SessionUser, scope: Scope) {
  const all = (await listProjects(user, scope)).filter((p) => p.status !== "archived");
  const ctx = await getWorkspaceContext(user.id);
  let warn = 7;
  if (ctx.current) {
    const [s] = await db.select().from(workspaceSettings).where(eq(workspaceSettings.workspaceId, ctx.current.id)).limit(1);
    warn = s?.deadlineWarningDays ?? 7;
  }
  const stats = {
    active: all.filter((p) => ACTIVE_STATUSES.includes(p.status)).length,
    pendingFeedback: all.reduce((n, p) => n + p.openComments, 0),
    awaitingApproval: all.filter((p) => p.pendingApproval).length,
    completed: all.filter((p) => p.status === "completed").length,
    approved: all.filter((p) => p.status === "approved").length,
  };
  type Item = { key: string; kind: "feedback" | "revision" | "approval" | "deadline"; projectId: string; title: string; detail: string; tab: string; tone: "danger" | "warning" | "accent" };
  const attention: Item[] = [];
  for (const p of all) {
    if (p.openComments > 0) attention.push({ key: `f${p.id}`, kind: "feedback", projectId: p.id, title: `${p.openComments} unresolved comment${p.openComments > 1 ? "s" : ""}`, detail: p.name, tab: "feedback", tone: "warning" });
    if (p.status === "revision_required") {
      const late = p.dueDate && daysUntil(p.dueDate) < 0;
      attention.push({ key: `r${p.id}`, kind: "revision", projectId: p.id, title: late ? "Revision overdue" : "Revision required", detail: `${p.name} — client requested changes`, tab: "approvals", tone: "danger" });
    }
    if (p.pendingApproval) attention.push({ key: `a${p.id}`, kind: "approval", projectId: p.id, title: "Waiting on client approval", detail: `${p.name} · ${p.clientName ?? "client"}`, tab: "approvals", tone: "accent" });
    if (p.dueDate && ACTIVE_STATUSES.includes(p.status)) {
      const d = daysUntil(p.dueDate);
      if (d < 0) attention.push({ key: `d${p.id}`, kind: "deadline", projectId: p.id, title: `Overdue by ${-d} day${d === -1 ? "" : "s"}`, detail: p.name, tab: "overview", tone: "danger" });
      else if (d <= warn) attention.push({ key: `d${p.id}`, kind: "deadline", projectId: p.id, title: d === 0 ? "Due today" : `Due in ${d} day${d === 1 ? "" : "s"}`, detail: p.name, tab: "overview", tone: "warning" });
    }
  }
  const ids = all.map((p) => p.id);
  const activity = ids.length
    ? await db
        .select({ id: activityEvents.id, type: activityEvents.type, message: activityEvents.message, createdAt: activityEvents.createdAt, projectId: activityEvents.projectId, projectName: projects.name, userName: users.name, userAvatar: users.avatarFileId })
        .from(activityEvents)
        .innerJoin(projects, eq(projects.id, activityEvents.projectId))
        .leftJoin(users, eq(users.id, activityEvents.userId))
        .where(inArray(activityEvents.projectId, ids))
        .orderBy(desc(activityEvents.createdAt))
        .limit(8)
    : [];
  return { stats, attention, activity, recent: all.slice(0, 5), all, warn };
}

export async function listFeedback(user: SessionUser, scope: Scope) {
  const where = await scopeWhere(user, scope);
  const rows = await db
    .select({
      id: comments.id, body: comments.body, status: comments.status, number: comments.number, createdAt: comments.createdAt,
      projectId: projects.id, projectName: projects.name, revisionId: comments.revisionId, version: revisions.version,
      authorId: users.id, authorName: users.name, authorAvatar: users.avatarFileId,
    })
    .from(comments)
    .innerJoin(projects, eq(projects.id, comments.projectId))
    .innerJoin(revisions, eq(revisions.id, comments.revisionId))
    .innerJoin(users, eq(users.id, comments.authorId))
    .where(where)
    .orderBy(desc(comments.createdAt))
    .limit(500);
  const ids = rows.map((r) => r.id);
  const rc = ids.length ? await db.select({ commentId: replies.commentId, n: count() }).from(replies).where(inArray(replies.commentId, ids)).groupBy(replies.commentId) : [];
  return rows.map((r) => ({ ...r, replyCount: rc.find((x) => x.commentId === r.id)?.n ?? 0 }));
}

export async function listFiles(user: SessionUser, scope: Scope) {
  const where = await scopeWhere(user, scope);
  const isClient = user.accountType === "client";
  const rows = await db
    .select({
      id: files.id, name: files.name, mime: files.mime, size: files.size, kind: files.kind, shared: files.sharedWithClient,
      createdAt: files.createdAt, uploadedBy: files.uploadedBy, uploaderName: users.name,
      projectId: projects.id, projectName: projects.name, projectStatus: projects.status,
    })
    .from(files)
    .innerJoin(projects, eq(projects.id, files.projectId))
    .leftJoin(users, eq(users.id, files.uploadedBy))
    .where(and(where, inArray(files.kind, ["asset", "preview"]), isClient ? or(eq(files.kind, "preview"), eq(files.sharedWithClient, true)) : undefined))
    .orderBy(desc(files.createdAt))
    .limit(500);
  return rows;
}

export async function listApprovals(user: SessionUser, scope: Scope) {
  const where = await scopeWhere(user, scope);
  const requester = alias(users, "requester");
  const [reqs, recs] = await Promise.all([
    db
      .select({ id: approvalRequests.id, status: approvalRequests.status, message: approvalRequests.message, createdAt: approvalRequests.createdAt, projectId: projects.id, projectName: projects.name, version: revisions.version, requester: requester.name })
      .from(approvalRequests)
      .innerJoin(projects, eq(projects.id, approvalRequests.projectId))
      .innerJoin(revisions, eq(revisions.id, approvalRequests.revisionId))
      .innerJoin(requester, eq(requester.id, approvalRequests.requestedBy))
      .where(and(where, eq(approvalRequests.status, "pending")))
      .orderBy(desc(approvalRequests.createdAt)),
    db
      .select({ id: approvalRecords.id, decision: approvalRecords.decision, note: approvalRecords.note, createdAt: approvalRecords.createdAt, projectId: projects.id, projectName: projects.name, version: revisions.version, userName: users.name })
      .from(approvalRecords)
      .innerJoin(projects, eq(projects.id, approvalRecords.projectId))
      .innerJoin(revisions, eq(revisions.id, approvalRecords.revisionId))
      .innerJoin(users, eq(users.id, approvalRecords.userId))
      .where(where)
      .orderBy(desc(approvalRecords.createdAt))
      .limit(100),
  ]);
  return { pending: reqs, history: recs };
}

export async function getNotifications(userId: string, limit = 50) {
  const [rows, [{ n }]] = await Promise.all([
    db.select().from(notifications).where(eq(notifications.userId, userId)).orderBy(desc(notifications.createdAt)).limit(limit),
    db.select({ n: count() }).from(notifications).where(and(eq(notifications.userId, userId), isNull(notifications.readAt))),
  ]);
  return { rows, unread: n };
}

export async function getProjectDetail(user: SessionUser, id: string) {
  const acc = await getProjectAccess(user.id, id);
  if (!acc) return null;
  const { project, role } = acc;
  const isClient = role === "client";
  const requester = alias(users, "requester");
  const [clientRow, revs, cms, fls, reqs, recs, acts, mem, ws] = await Promise.all([
    project.clientId ? db.select({ id: users.id, name: users.name, email: users.email, title: users.title, avatarFileId: users.avatarFileId }).from(users).where(eq(users.id, project.clientId)).limit(1) : Promise.resolve([]),
    db.select({ r: revisions, uploader: users.name, fileName: files.name, fileMime: files.mime }).from(revisions).innerJoin(users, eq(users.id, revisions.uploadedBy)).innerJoin(files, eq(files.id, revisions.fileId)).where(eq(revisions.projectId, id)).orderBy(asc(revisions.version)),
    db.select({ c: comments, authorName: users.name, authorAvatar: users.avatarFileId }).from(comments).innerJoin(users, eq(users.id, comments.authorId)).where(eq(comments.projectId, id)).orderBy(asc(comments.createdAt)),
    db.select({ f: files, uploader: users.name }).from(files).leftJoin(users, eq(users.id, files.uploadedBy)).where(and(eq(files.projectId, id), eq(files.kind, "asset"), isClient ? eq(files.sharedWithClient, true) : undefined)).orderBy(desc(files.createdAt)),
    db.select({ r: approvalRequests, requester: requester.name, version: revisions.version }).from(approvalRequests).innerJoin(requester, eq(requester.id, approvalRequests.requestedBy)).innerJoin(revisions, eq(revisions.id, approvalRequests.revisionId)).where(eq(approvalRequests.projectId, id)).orderBy(desc(approvalRequests.createdAt)),
    db.select({ r: approvalRecords, userName: users.name, version: revisions.version }).from(approvalRecords).innerJoin(users, eq(users.id, approvalRecords.userId)).innerJoin(revisions, eq(revisions.id, approvalRecords.revisionId)).where(eq(approvalRecords.projectId, id)).orderBy(desc(approvalRecords.createdAt)),
    db.select({ a: activityEvents, userName: users.name, userAvatar: users.avatarFileId }).from(activityEvents).leftJoin(users, eq(users.id, activityEvents.userId)).where(eq(activityEvents.projectId, id)).orderBy(desc(activityEvents.createdAt)).limit(150),
    db.select({ userId: users.id, name: users.name, role: projectMembers.role, avatarFileId: users.avatarFileId }).from(projectMembers).innerJoin(users, eq(users.id, projectMembers.userId)).where(eq(projectMembers.projectId, id)),
    db.select({ name: workspaces.name }).from(workspaces).where(eq(workspaces.id, project.workspaceId)).limit(1),
  ]);
  const cIds = cms.map((c) => c.c.id);
  const reps = cIds.length
    ? await db.select({ r: replies, authorName: users.name, authorAvatar: users.avatarFileId }).from(replies).innerJoin(users, eq(users.id, replies.authorId)).where(inArray(replies.commentId, cIds)).orderBy(asc(replies.createdAt))
    : [];
  const latest = revs[revs.length - 1];
  return {
    role, project, workspaceName: ws[0]?.name ?? "",
    client: clientRow[0] ?? null,
    members: mem,
    revisions: revs.map(({ r, uploader, fileName }) => ({
      id: r.id, version: r.version, title: r.title, notes: r.notes, fileId: r.fileId, fileName, status: r.status, createdAt: r.createdAt,
      uploader, isLatest: r.id === latest?.r.id,
      openCount: cms.filter((c) => c.c.revisionId === r.id && c.c.status === "open").length,
      totalCount: cms.filter((c) => c.c.revisionId === r.id).length,
    })),
    comments: cms.map(({ c, authorName, authorAvatar }) => ({
      id: c.id, revisionId: c.revisionId, number: c.number, authorId: c.authorId, authorName, authorAvatar, body: c.body, x: c.x, y: c.y,
      status: c.status, createdAt: c.createdAt, editedAt: c.editedAt,
      replies: reps.filter((r) => r.r.commentId === c.id).map(({ r, authorName: an, authorAvatar: aa }) => ({ id: r.id, authorId: r.authorId, authorName: an, authorAvatar: aa, body: r.body, createdAt: r.createdAt })),
    })),
    files: fls.map(({ f, uploader }) => ({ id: f.id, name: f.name, mime: f.mime, size: f.size, shared: f.sharedWithClient, createdAt: f.createdAt, uploader: uploader ?? "Unknown", uploadedBy: f.uploadedBy })),
    requests: reqs.map(({ r, requester: rq, version }) => ({ id: r.id, revisionId: r.revisionId, version, status: r.status, message: r.message, createdAt: r.createdAt, respondedAt: r.respondedAt, requester: rq })),
    records: recs.map(({ r, userName, version }) => ({ id: r.id, revisionId: r.revisionId, version, decision: r.decision, note: r.note, createdAt: r.createdAt, userName })),
    activity: acts.map(({ a, userName, userAvatar }) => ({ id: a.id, type: a.type, message: a.message, createdAt: a.createdAt, userName, userAvatar })),
  };
}

export type ProjectDetail = NonNullable<Awaited<ReturnType<typeof getProjectDetail>>>;

export async function getClients(workspaceId: string) {
  return db
    .select({ id: users.id, name: users.name, email: users.email })
    .from(workspaceMembers)
    .innerJoin(users, eq(users.id, workspaceMembers.userId))
    .where(and(eq(workspaceMembers.workspaceId, workspaceId), eq(workspaceMembers.role, "client")))
    .orderBy(asc(users.name));
}

export async function getTeam(workspaceId: string) {
  const [members, invites, access, wsProjects] = await Promise.all([
    db.select({ userId: users.id, name: users.name, email: users.email, title: users.title, avatarFileId: users.avatarFileId, role: workspaceMembers.role, joined: workspaceMembers.createdAt }).from(workspaceMembers).innerJoin(users, eq(users.id, workspaceMembers.userId)).where(eq(workspaceMembers.workspaceId, workspaceId)).orderBy(asc(workspaceMembers.createdAt)),
    db.select({ id: invitations.id, email: invitations.email, name: invitations.name, role: invitations.role, projectName: projects.name, createdAt: invitations.createdAt }).from(invitations).leftJoin(projects, eq(projects.id, invitations.projectId)).where(and(eq(invitations.workspaceId, workspaceId), isNull(invitations.acceptedAt))),
    db.select({ userId: projectMembers.userId, projectId: projectMembers.projectId }).from(projectMembers).innerJoin(projects, eq(projects.id, projectMembers.projectId)).where(eq(projects.workspaceId, workspaceId)),
    db.select({ id: projects.id, name: projects.name }).from(projects).where(eq(projects.workspaceId, workspaceId)).orderBy(asc(projects.name)),
  ]);
  return { members, invites, access, projects: wsProjects };
}

export async function searchAll(user: SessionUser, q: string) {
  const term = `%${q.replace(/[%_\\]/g, "\\$&")}%`;
  const accessible = accessFilter(user.id);
  const isClient = user.accountType === "client";
  const [ps, fs, cs] = await Promise.all([
    db.select({ id: projects.id, name: projects.name, status: projects.status, clientName: sql<string | null>`coalesce(${users.name}, ${projects.clientName})` }).from(projects)
      .leftJoin(users, eq(users.id, projects.clientId))
      .where(and(accessible, or(ilike(projects.name, term), ilike(projects.description, term), ilike(users.name, term), ilike(projects.clientName, term)))).limit(6),
    db.select({ id: files.id, name: files.name, projectId: projects.id, projectName: projects.name }).from(files).innerJoin(projects, eq(projects.id, files.projectId))
      .where(and(accessible, inArray(files.kind, ["asset", "preview"]), ilike(files.name, term), isClient ? or(eq(files.kind, "preview"), eq(files.sharedWithClient, true)) : undefined)).limit(5),
    db.select({ id: comments.id, body: comments.body, projectId: projects.id, projectName: projects.name, revisionId: comments.revisionId }).from(comments).innerJoin(projects, eq(projects.id, comments.projectId))
      .where(and(accessible, ilike(comments.body, term))).limit(5),
  ]);
  return { projects: ps, files: fs, comments: cs };
}
