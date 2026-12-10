"use server";

import { and, desc, eq } from "drizzle-orm";
import { db } from "@/db";
import { comments, replies, revisions } from "@/db/schema";
import { fail, memberOn, ok, refresh, str, type GuardErr, type GuardOk } from "@/lib/action";
import { isAdminRole, isUuid } from "@/lib/access";
import { logActivity, notifyProject, notifyUsers } from "@/lib/events";
import { firstName } from "@/lib/ui";

const clip = (s: string, n = 90) => (s.length > n ? s.slice(0, n - 1) + "…" : s);

async function commentGuard(commentId: string): Promise<GuardErr | (GuardOk & { comment: typeof comments.$inferSelect })> {
  if (!isUuid(commentId)) return { error: "Comment not found." } as const;
  const [c] = await db.select().from(comments).where(eq(comments.id, commentId)).limit(1);
  if (!c) return { error: "Comment not found." } as const;
  const g = await memberOn(c.projectId);
  if ("error" in g) return g;
  return { ...g, comment: c } as const;
}

export async function addComment(input: { projectId: string; revisionId: string; x: number; y: number; body: string }) {
  const g = await memberOn(input.projectId);
  if ("error" in g) return fail(g.error);
  const body = str(input.body, 2000);
  if (!body) return fail("Write a comment first.");
  const x = Number(input.x);
  const y = Number(input.y);
  if (!Number.isFinite(x) || !Number.isFinite(y)) return fail("Click on the preview to place a pin.");
  if (!isUuid(input.revisionId)) return fail("Revision not found.");
  const [rev] = await db.select().from(revisions).where(and(eq(revisions.id, input.revisionId), eq(revisions.projectId, g.project.id))).limit(1);
  if (!rev) return fail("Revision not found.");
  const [latest] = await db.select({ id: revisions.id }).from(revisions).where(eq(revisions.projectId, g.project.id)).orderBy(desc(revisions.version)).limit(1);
  if (latest.id !== rev.id) return fail("Feedback can only be added to the latest version. Older versions are read-only.");
  const existing = await db.select({ n: comments.number }).from(comments).where(eq(comments.revisionId, rev.id)).orderBy(desc(comments.number)).limit(1);
  const number = (existing[0]?.n ?? 0) + 1;
  const [c] = await db
    .insert(comments)
    .values({ projectId: g.project.id, revisionId: rev.id, number, authorId: g.user.id, body, x: Math.max(0, Math.min(100, x)), y: Math.max(0, Math.min(100, y)) })
    .returning();
  await logActivity(g.project.id, g.user.id, "comment_added", `commented on V${rev.version}: “${clip(body, 70)}”`, c.id);
  await notifyProject(g.project.id, g.user.id, {
    type: "comment", title: `${firstName(g.user.name)} left a new comment`, body: `“${clip(body)}” · ${g.project.name}`, tab: "feedback", commentId: c.id,
    audience: g.role === "client" ? "staff" : "client",
  });
  refresh();
  return ok({ id: c.id, number });
}

export async function addReply(input: { commentId: string; body: string }) {
  const g = await commentGuard(input.commentId);
  if ("error" in g) return fail(g.error);
  const body = str(input.body, 2000);
  if (!body) return fail("Write a reply first.");
  await db.insert(replies).values({ commentId: g.comment.id, authorId: g.user.id, body });
  await logActivity(g.project.id, g.user.id, "reply_added", `replied to comment #${g.comment.number}: “${clip(body, 70)}”`, g.comment.id);
  const others = new Set<string>();
  if (g.comment.authorId !== g.user.id) others.add(g.comment.authorId);
  await notifyUsers([...others], { projectId: g.project.id, type: "reply", title: `${firstName(g.user.name)} replied to your comment`, body: `“${clip(body)}” · ${g.project.name}`, tab: "feedback" });
  await notifyProject(g.project.id, g.user.id, {
    type: "reply", title: `${firstName(g.user.name)} replied on ${g.project.name}`, body: `“${clip(body)}”`, tab: "feedback", commentId: g.comment.id,
    audience: g.role === "client" ? "staff" : "client",
  }).catch(() => undefined);
  refresh();
  return ok();
}

export async function editComment(input: { commentId: string; body: string }) {
  const g = await commentGuard(input.commentId);
  if ("error" in g) return fail(g.error);
  if (g.comment.authorId !== g.user.id) return fail("You can only edit your own comments.");
  const body = str(input.body, 2000);
  if (!body) return fail("Comment can't be empty.");
  await db.update(comments).set({ body, editedAt: new Date() }).where(eq(comments.id, g.comment.id));
  refresh();
  return ok();
}

export async function deleteComment(commentId: string) {
  const g = await commentGuard(commentId);
  if ("error" in g) return fail(g.error);
  if (g.comment.authorId !== g.user.id && !isAdminRole(g.role)) return fail("You can only delete your own comments.");
  await db.delete(comments).where(eq(comments.id, g.comment.id));
  await logActivity(g.project.id, g.user.id, "comment_deleted", `deleted comment #${g.comment.number}`);
  refresh();
  return ok();
}

export async function setCommentStatus(input: { commentId: string; status: "open" | "resolved" }) {
  const g = await commentGuard(input.commentId);
  if ("error" in g) return fail(g.error);
  const resolved = input.status === "resolved";
  await db
    .update(comments)
    .set({ status: resolved ? "resolved" : "open", resolvedBy: resolved ? g.user.id : null, resolvedAt: resolved ? new Date() : null })
    .where(eq(comments.id, g.comment.id));
  await logActivity(g.project.id, g.user.id, resolved ? "comment_resolved" : "comment_reopened", `${resolved ? "resolved" : "reopened"} comment #${g.comment.number}`, g.comment.id);
  await notifyProject(g.project.id, g.user.id, {
    type: resolved ? "comment_resolved" : "comment_reopened",
    title: resolved ? `${firstName(g.user.name)} resolved a feedback item` : `${firstName(g.user.name)} reopened a feedback item`,
    body: `“${clip(g.comment.body)}” · ${g.project.name}`, tab: "feedback", commentId: g.comment.id,
    audience: g.role === "client" ? "staff" : "client",
  });
  refresh();
  return ok();
}
