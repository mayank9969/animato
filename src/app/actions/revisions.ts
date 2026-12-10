"use server";

import { and, desc, eq, inArray } from "drizzle-orm";
import { db } from "@/db";
import { approvalRecords, approvalRequests, projectMembers, projects, revisions } from "@/db/schema";
import { fail, memberOn, ok, refresh, staffOn, str } from "@/lib/action";
import { isUuid } from "@/lib/access";
import { logActivity, notifyProject } from "@/lib/events";
import { storeFile } from "@/lib/storage";
import { firstName } from "@/lib/ui";

async function latestRevision(projectId: string) {
  const [r] = await db.select().from(revisions).where(eq(revisions.projectId, projectId)).orderBy(desc(revisions.version)).limit(1);
  return r;
}

async function submitCore(project: { id: string; name: string; progress: number }, user: { id: string; name: string }, message: string) {
  const rev = await latestRevision(project.id);
  if (!rev) return { error: "Upload a preview before requesting approval." };
  if (rev.status === "approved") return { error: "This version is already approved." };
  const [pending] = await db.select().from(approvalRequests).where(and(eq(approvalRequests.projectId, project.id), eq(approvalRequests.status, "pending"))).limit(1);
  if (pending) return { error: "An approval request is already waiting for the client." };
  const clients = await db.select().from(projectMembers).where(and(eq(projectMembers.projectId, project.id), eq(projectMembers.role, "client"))).limit(1);
  if (!clients.length) return { error: "Invite a client to this project before requesting approval." };
  const [req] = await db.insert(approvalRequests).values({ projectId: project.id, revisionId: rev.id, requestedBy: user.id, message }).returning();
  await db.update(revisions).set({ status: "in_review" }).where(eq(revisions.id, rev.id));
  await db.update(projects).set({ status: "in_review", progress: Math.max(project.progress, 70) }).where(eq(projects.id, project.id));
  await logActivity(project.id, user.id, "approval_requested", `submitted V${rev.version} for client approval`, req.id);
  await notifyProject(project.id, user.id, { type: "approval_requested", title: `Approval requested for ${project.name}`, body: `${firstName(user.name)} submitted V${rev.version} for your review.`, tab: "overview", audience: "client" });
  return { id: req.id };
}

export async function uploadRevision(fd: FormData) {
  const g = await staffOn(str(fd.get("projectId"), 40));
  if ("error" in g) return fail(g.error);
  const file = fd.get("file");
  if (!(file instanceof File) || file.size === 0) return fail("Choose an image to upload.");
  const notes = str(fd.get("notes"), 2000);
  const prev = await latestRevision(g.project.id);
  const version = (prev?.version ?? 0) + 1;
  const title = str(fd.get("title"), 120) || (version === 1 ? "Initial design" : `Revision ${version - 1}`);
  const stored = await storeFile(file, { kind: "preview", uploadedBy: g.user.id, projectId: g.project.id, sharedWithClient: true });
  if ("error" in stored) return fail(stored.error);
  const [rev] = await db.insert(revisions).values({ projectId: g.project.id, version, title, notes, fileId: stored.row.id, uploadedBy: g.user.id }).returning();
  // A newer version supersedes any version still waiting on client review.
  const open = await db.select().from(approvalRequests).where(and(eq(approvalRequests.projectId, g.project.id), eq(approvalRequests.status, "pending")));
  if (open.length) {
    await db.update(approvalRequests).set({ status: "cancelled", respondedAt: new Date() }).where(inArray(approvalRequests.id, open.map((o) => o.id)));
    await db.update(revisions).set({ status: "superseded" }).where(inArray(revisions.id, open.map((o) => o.revisionId)));
  }
  if (!g.project.thumbnailFileId) await db.update(projects).set({ thumbnailFileId: stored.row.id }).where(eq(projects.id, g.project.id));
  if (["planning", "approved", "in_review", "completed"].includes(g.project.status)) {
    await db.update(projects).set({ status: "in_progress", progress: Math.min(g.project.progress, 90), completedAt: null }).where(eq(projects.id, g.project.id));
  }
  await logActivity(g.project.id, g.user.id, "revision_uploaded", `uploaded V${version} — ${title}`, rev.id);
  await notifyProject(g.project.id, g.user.id, { type: "revision_uploaded", title: `A new revision was uploaded to ${g.project.name}`, body: `V${version} — ${title}`, tab: "feedback", audience: "client" });
  if (fd.get("submit") === "1") {
    const res = await submitCore({ id: g.project.id, name: g.project.name, progress: Math.min(g.project.progress, 90) }, g.user, notes);
    if ("error" in res) {
      refresh();
      return fail(`V${version} uploaded, but approval was not requested: ${res.error}`);
    }
  }
  refresh();
  return ok({ id: rev.id, version });
}

export async function submitForApproval(input: { projectId: string; message: string }) {
  const g = await staffOn(input.projectId);
  if ("error" in g) return fail(g.error);
  const res = await submitCore(g.project, g.user, str(input.message, 1000));
  if ("error" in res) return fail(res.error ?? "Could not submit.");
  refresh();
  return ok();
}

export async function cancelApprovalRequest(requestId: string) {
  if (!isUuid(requestId)) return fail("Request not found.");
  const [req] = await db.select().from(approvalRequests).where(eq(approvalRequests.id, requestId)).limit(1);
  if (!req) return fail("Request not found.");
  const g = await staffOn(req.projectId);
  if ("error" in g) return fail(g.error);
  if (req.status !== "pending") return fail("This request has already been answered.");
  await db.update(approvalRequests).set({ status: "cancelled", respondedAt: new Date() }).where(eq(approvalRequests.id, req.id));
  await db.update(revisions).set({ status: "shared" }).where(eq(revisions.id, req.revisionId));
  await db.update(projects).set({ status: "in_progress" }).where(eq(projects.id, req.projectId));
  await logActivity(req.projectId, g.user.id, "approval_cancelled", "withdrew the approval request");
  refresh();
  return ok();
}

/** Only a client member of the project may respond. Enforced here, not in the UI. */
export async function respondToApproval(input: { requestId: string; decision: "approved" | "changes_requested"; note: string }) {
  if (!isUuid(input.requestId)) return fail("Request not found.");
  const [req] = await db.select().from(approvalRequests).where(eq(approvalRequests.id, input.requestId)).limit(1);
  if (!req) return fail("Request not found.");
  const g = await memberOn(req.projectId);
  if ("error" in g) return fail(g.error);
  if (g.role !== "client") return fail("Only the client can approve or request changes.");
  if (req.status !== "pending") return fail("This request has already been answered.");
  const latest = await latestRevision(req.projectId);
  if (!latest || latest.id !== req.revisionId) return fail("A newer version has been uploaded. Please review the latest version.");
  const note = str(input.note, 2000);
  const approve = input.decision === "approved";
  if (!approve && note.length < 3) return fail("Please explain what should change.");
  await db.update(approvalRequests).set({ status: approve ? "approved" : "changes_requested", respondedAt: new Date() }).where(eq(approvalRequests.id, req.id));
  const [rec] = await db.insert(approvalRecords).values({ requestId: req.id, projectId: req.projectId, revisionId: req.revisionId, userId: g.user.id, decision: input.decision, note }).returning();
  await db.update(revisions).set({ status: approve ? "approved" : "changes_requested" }).where(eq(revisions.id, req.revisionId));
  await db
    .update(projects)
    .set(approve ? { status: "approved", progress: 100 } : { status: "revision_required", progress: Math.min(g.project.progress, 65) })
    .where(eq(projects.id, req.projectId));
  await logActivity(req.projectId, g.user.id, approve ? "approved" : "changes_requested", approve ? `approved V${latest.version} — ${latest.title}` : `requested changes on V${latest.version}`, rec.id);
  await notifyProject(req.projectId, g.user.id, {
    type: approve ? "approved" : "changes_requested",
    title: approve ? `${firstName(g.user.name)} approved ${g.project.name}` : `${firstName(g.user.name)} requested changes on ${g.project.name}`,
    body: approve ? `V${latest.version} — ${latest.title} was approved.${note ? ` “${note.slice(0, 120)}”` : ""}` : note.slice(0, 160),
    tab: "approvals", audience: "staff",
  });
  refresh();
  return ok();
}
