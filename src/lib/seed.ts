import { eq, sql } from "drizzle-orm";
import { db } from "@/db";
import {
  activityEvents, approvalRecords, approvalRequests, comments, files, notifications, projectMembers, projects,
  replies, revisions, userPreferences, users, workspaceMembers, workspaceSettings, workspaces,
} from "@/db/schema";
import { hashPassword } from "@/lib/auth";

export const DEMO_PASSWORD = "draftly-demo";
export const DEMO_ACCOUNTS = {
  creator: { email: "maya@draftly.demo", label: "Maya Chen — studio owner" },
  client: { email: "olivia@draftly.demo", label: "Olivia Bennett — client" },
};

const ago = (days: number, hours = 0) => new Date(Date.now() - days * 86400000 - hours * 3600000);
const inDays = (d: number) => new Date(Date.now() + d * 86400000).toISOString().slice(0, 10);

let seeding: Promise<void> | null = null;
export function ensureSeed() {
  seeding ??= run().finally(() => (seeding = null));
  return seeding;
}

async function run() {
  const [{ n }] = await db.select({ n: sql<number>`count(*)::int` }).from(users).where(eq(users.isDemo, true));
  if (n > 0) return;
  const pw = hashPassword(DEMO_PASSWORD);
  const mk = async (name: string, email: string, title: string, type: string) =>
    (await db.insert(users).values({ name, email, title, accountType: type, passwordHash: pw, onboarded: true, isDemo: true }).returning())[0];

  const maya = await mk("Maya Chen", "maya@draftly.demo", "Product designer", "creator");
  const jonas = await mk("Jonas Weber", "jonas@draftly.demo", "Front-end developer", "creator");
  const olivia = await mk("Olivia Bennett", "olivia@draftly.demo", "Founder, Aurora Studio", "client");
  const ethan = await mk("Ethan Carter", "ethan@draftly.demo", "Director, Carter & Co", "client");
  const mia = await mk("Mia Thompson", "mia@draftly.demo", "Head of e-commerce, Northstar", "client");
  const daniel = await mk("Daniel Brooks", "daniel@draftly.demo", "Photographer", "client");
  const alex = await mk("Alex Rivera", "alex@draftly.demo", "Brand strategist", "agency");
  const sam = await mk("Sam Wright", "sam@draftly.demo", "Client at Rival Studio", "client");

  const [ws] = await db.insert(workspaces).values({ name: "Northlight Studio", ownerId: maya.id, isDemo: true }).returning();
  const [ws2] = await db.insert(workspaces).values({ name: "Rival Studio", ownerId: alex.id, isDemo: true }).returning();
  await db.insert(workspaceSettings).values([{ workspaceId: ws.id }, { workspaceId: ws2.id }]);
  await db.insert(workspaceMembers).values([
    { workspaceId: ws.id, userId: maya.id, role: "owner" },
    { workspaceId: ws.id, userId: jonas.id, role: "creator" },
    ...[olivia, ethan, mia, daniel].map((u) => ({ workspaceId: ws.id, userId: u.id, role: "client" })),
    { workspaceId: ws2.id, userId: alex.id, role: "owner" },
    { workspaceId: ws2.id, userId: sam.id, role: "client" },
  ]);
  await db.insert(userPreferences).values([{ userId: maya.id }, { userId: olivia.id }]);

  const file = async (projectId: string, kind: string, name: string, mime: string, key: string, by: string, shared: boolean, at: Date, size = 240000) =>
    (await db.insert(files).values({ projectId, kind, name, mime, size, storageKey: "seed:" + key, uploadedBy: by, sharedWithClient: shared, isDemo: true, createdAt: at }).returning())[0];
  const proj = async (v: Partial<typeof projects.$inferInsert> & { name: string; workspaceId: string; createdBy: string }) =>
    (await db.insert(projects).values({ ...v, isDemo: true }).returning())[0];
  const rev = async (projectId: string, version: number, title: string, notes: string, fileId: string, by: string, status: string, at: Date) =>
    (await db.insert(revisions).values({ projectId, version, title, notes, fileId, uploadedBy: by, status, createdAt: at }).returning())[0];
  const com = async (p: string, r: string, number: number, by: string, body: string, x: number, y: number, status: string, at: Date, resolver?: string) =>
    (await db.insert(comments).values({ projectId: p, revisionId: r, number, authorId: by, body, x, y, status, createdAt: at, resolvedBy: status === "resolved" ? resolver : null, resolvedAt: status === "resolved" ? new Date(at.getTime() + 7200000) : null }).returning())[0];
  const act = (projectId: string, userId: string, type: string, message: string, at: Date, relatedId?: string) =>
    db.insert(activityEvents).values({ projectId, userId, type, message, createdAt: at, relatedId });
  const members = (projectId: string, client: string, ...creators: string[]) =>
    db.insert(projectMembers).values([{ projectId, userId: client, role: "client" }, ...creators.map((c) => ({ projectId, userId: c, role: "creator" }))]);

  // ---- 1. Aurora Studio Website
  const aurora = await proj({ workspaceId: ws.id, createdBy: maya.id, name: "Aurora Studio Website", description: "Marketing website for Aurora Studio — homepage, services and journal templates.", clientId: olivia.id, category: "Web design", status: "in_review", progress: 78, startDate: inDays(-30), dueDate: inDays(9), createdAt: ago(30) });
  await members(aurora.id, olivia.id, maya.id);
  const a1f = await file(aurora.id, "preview", "aurora-homepage-v1.svg", "image/svg+xml", "aurora-1", maya.id, true, ago(24));
  const a2f = await file(aurora.id, "preview", "aurora-homepage-v2.svg", "image/svg+xml", "aurora-2", maya.id, true, ago(3));
  await db.update(projects).set({ thumbnailFileId: a2f.id }).where(eq(projects.id, aurora.id));
  const a1 = await rev(aurora.id, 1, "Initial design", "First pass of the homepage: hero, services and testimonial.", a1f.id, maya.id, "changes_requested", ago(24));
  const a2 = await rev(aurora.id, 2, "First revision", "Increased section spacing, enlarged the hero heading and refined the mobile nav sketch.", a2f.id, maya.id, "in_review", ago(3));
  const c11 = await com(aurora.id, a1.id, 1, olivia.id, "The hero heading feels a little small for the page.", 30, 12, "resolved", ago(23), maya.id);
  await com(aurora.id, a1.id, 2, olivia.id, "Sections feel cramped together.", 50, 46, "resolved", ago(23, 1), maya.id);
  await db.insert(replies).values({ commentId: c11.id, authorId: maya.id, body: "Agreed — I'll enlarge it in the next version.", createdAt: ago(22) });
  const c1 = await com(aurora.id, a2.id, 1, olivia.id, "Could we increase the spacing between these sections?", 50, 52, "open", ago(2, 4));
  const c2 = await com(aurora.id, a2.id, 2, olivia.id, "Please use a slightly lighter background here.", 78, 20, "open", ago(2, 3));
  const c3 = await com(aurora.id, a2.id, 3, olivia.id, "Can we make the heading more prominent?", 24, 14, "resolved", ago(2, 2), maya.id);
  const c4 = await com(aurora.id, a2.id, 4, olivia.id, "The mobile navigation needs another review.", 83, 71, "open", ago(1, 6));
  await db.insert(replies).values([
    { commentId: c1.id, authorId: maya.id, body: "Good call — I can add another 40px between each block. Does that work?", createdAt: ago(2, 1) },
    { commentId: c3.id, authorId: maya.id, body: "Heading is now larger and set in bold. Marking this resolved.", createdAt: ago(2) },
    { commentId: c4.id, authorId: olivia.id, body: "Specifically the menu icon feels too close to the edge.", createdAt: ago(1, 5) },
  ]);
  const ar1 = (await db.insert(approvalRequests).values({ projectId: aurora.id, revisionId: a1.id, requestedBy: maya.id, message: "First design ready for your review.", status: "changes_requested", createdAt: ago(24), respondedAt: ago(23) }).returning())[0];
  await db.insert(approvalRecords).values({ requestId: ar1.id, projectId: aurora.id, revisionId: a1.id, userId: olivia.id, decision: "changes_requested", note: "Love the direction. Please enlarge the hero heading and add more breathing room.", createdAt: ago(23) });
  await db.insert(approvalRequests).values({ projectId: aurora.id, revisionId: a2.id, requestedBy: maya.id, message: "V2 addresses your earlier notes — please review and approve if happy.", status: "pending", createdAt: ago(3) });
  await file(aurora.id, "asset", "Aurora-brand-guidelines.pdf", "application/pdf", "pdf:Aurora brand guidelines", olivia.id, true, ago(29), 182000);
  await file(aurora.id, "asset", "Aurora-moodboard.svg", "image/svg+xml", "moodboard", maya.id, true, ago(28), 96000);
  await file(aurora.id, "asset", "Internal-estimate.pdf", "application/pdf", "pdf:Internal estimate (not shared)", maya.id, false, ago(20), 64000);
  await act(aurora.id, maya.id, "project_created", "created the project", ago(30));
  await act(aurora.id, maya.id, "client_invited", "invited Olivia Bennett to the project", ago(30));
  await act(aurora.id, maya.id, "revision_uploaded", "uploaded V1 — Initial design", ago(24), a1.id);
  await act(aurora.id, olivia.id, "comment_added", "commented on V1: “The hero heading feels a little small…”", ago(23), c11.id);
  await act(aurora.id, olivia.id, "changes_requested", "requested changes on V1", ago(23), ar1.id);
  await act(aurora.id, maya.id, "revision_uploaded", "uploaded V2 — First revision", ago(3), a2.id);
  await act(aurora.id, maya.id, "approval_requested", "submitted V2 for client approval", ago(3));
  await act(aurora.id, olivia.id, "comment_added", "commented on V2: “Could we increase the spacing…”", ago(2, 4), c1.id);
  await act(aurora.id, maya.id, "comment_resolved", "resolved comment #3 on V2", ago(2), c3.id);
  await act(aurora.id, olivia.id, "comment_added", "commented on V2: “The mobile navigation needs…”", ago(1, 6), c4.id);

  // ---- 2. Brand Identity Refresh
  const brand = await proj({ workspaceId: ws.id, createdBy: maya.id, name: "Brand Identity Refresh", description: "Logo, palette and brand guidelines refresh for Carter & Co.", clientId: ethan.id, category: "Branding", status: "approved", progress: 100, startDate: inDays(-50), dueDate: inDays(-4), createdAt: ago(50) });
  await members(brand.id, ethan.id, maya.id);
  const b1f = await file(brand.id, "preview", "carter-identity-v1.svg", "image/svg+xml", "brand-1", maya.id, true, ago(40));
  const b2f = await file(brand.id, "preview", "carter-identity-v2.svg", "image/svg+xml", "brand-2", maya.id, true, ago(12));
  await db.update(projects).set({ thumbnailFileId: b2f.id }).where(eq(projects.id, brand.id));
  const b1 = await rev(brand.id, 1, "Initial design", "Concept lockup and colour exploration.", b1f.id, maya.id, "superseded", ago(40));
  const b2 = await rev(brand.id, 2, "Final revision", "Warmer accent colour and refined wordmark.", b2f.id, maya.id, "approved", ago(12));
  const bc = await com(brand.id, b1.id, 1, ethan.id, "Could the accent colour be a touch warmer?", 62, 18, "resolved", ago(39), maya.id);
  await db.insert(replies).values({ commentId: bc.id, authorId: maya.id, body: "Done in V2 — swapped to a terracotta tone.", createdAt: ago(13) });
  const br2 = (await db.insert(approvalRequests).values({ projectId: brand.id, revisionId: b2.id, requestedBy: maya.id, message: "Final identity ready for sign-off.", status: "approved", createdAt: ago(12), respondedAt: ago(10) }).returning())[0];
  await db.insert(approvalRecords).values({ requestId: br2.id, projectId: brand.id, revisionId: b2.id, userId: ethan.id, decision: "approved", note: "Perfect. We're thrilled with the result.", createdAt: ago(10) });
  await file(brand.id, "asset", "Carter-logo-pack.pdf", "application/pdf", "pdf:Carter logo pack", maya.id, true, ago(10), 320000);
  await act(brand.id, maya.id, "project_created", "created the project", ago(50));
  await act(brand.id, maya.id, "revision_uploaded", "uploaded V1 — Initial design", ago(40), b1.id);
  await act(brand.id, maya.id, "revision_uploaded", "uploaded V2 — Final revision", ago(12), b2.id);
  await act(brand.id, ethan.id, "approved", "approved V2 — Final revision", ago(10), br2.id);

  // ---- 3. Northstar E-commerce
  const north = await proj({ workspaceId: ws.id, createdBy: maya.id, name: "Northstar E-commerce", description: "Storefront redesign: collection page, product cards and checkout flow.", clientId: mia.id, category: "E-commerce", status: "revision_required", progress: 65, startDate: inDays(-40), dueDate: inDays(3), createdAt: ago(40) });
  await members(north.id, mia.id, maya.id, jonas.id);
  const n1f = await file(north.id, "preview", "northstar-collection-v1.svg", "image/svg+xml", "shop-1", maya.id, true, ago(6));
  await db.update(projects).set({ thumbnailFileId: n1f.id }).where(eq(projects.id, north.id));
  const n1 = await rev(north.id, 1, "Initial design", "Collection page with new product card layout.", n1f.id, maya.id, "changes_requested", ago(6));
  const nc1 = await com(north.id, n1.id, 1, mia.id, "The product cards need more contrast on the price.", 28, 54, "open", ago(4));
  await com(north.id, n1.id, 2, mia.id, "Can the hero banner be shorter so products show above the fold?", 50, 18, "open", ago(4, 1));
  await com(north.id, n1.id, 3, mia.id, "Filter chips look great.", 20, 40, "resolved", ago(4, 2), maya.id);
  await db.insert(replies).values({ commentId: nc1.id, authorId: maya.id, body: "Will darken the price and bump weight. Thanks Mia!", createdAt: ago(3) });
  const nr = (await db.insert(approvalRequests).values({ projectId: north.id, revisionId: n1.id, requestedBy: maya.id, message: "Collection page ready for review.", status: "changes_requested", createdAt: ago(6), respondedAt: ago(4) }).returning())[0];
  await db.insert(approvalRecords).values({ requestId: nr.id, projectId: north.id, revisionId: n1.id, userId: mia.id, decision: "changes_requested", note: "Hero is too tall and prices are hard to read. Otherwise good.", createdAt: ago(4) });
  await file(north.id, "asset", "Northstar-product-copy.pdf", "application/pdf", "pdf:Northstar product copy", mia.id, true, ago(35), 120000);
  await act(north.id, maya.id, "project_created", "created the project", ago(40));
  await act(north.id, maya.id, "revision_uploaded", "uploaded V1 — Initial design", ago(6), n1.id);
  await act(north.id, maya.id, "approval_requested", "submitted V1 for client approval", ago(6));
  await act(north.id, mia.id, "comment_added", "commented on V1: “The product cards need more contrast…”", ago(4), nc1.id);
  await act(north.id, mia.id, "changes_requested", "requested changes on V1", ago(4), nr.id);

  // ---- 4. Portfolio Redesign
  const port = await proj({ workspaceId: ws.id, createdBy: maya.id, name: "Portfolio Redesign", description: "Photography portfolio with a clean project grid and case study pages.", clientId: daniel.id, category: "Web design", status: "in_progress", progress: 45, startDate: inDays(-14), dueDate: inDays(21), createdAt: ago(14) });
  await members(port.id, daniel.id, maya.id, jonas.id);
  const p1f = await file(port.id, "preview", "portfolio-home-v1.svg", "image/svg+xml", "portfolio-1", maya.id, true, ago(1));
  await db.update(projects).set({ thumbnailFileId: p1f.id }).where(eq(projects.id, port.id));
  const p1 = await rev(port.id, 1, "Initial design", "Homepage concept with a two-column project grid.", p1f.id, maya.id, "shared", ago(1));
  await act(port.id, maya.id, "project_created", "created the project", ago(14));
  await act(port.id, maya.id, "revision_uploaded", "uploaded V1 — Initial design", ago(1), p1.id);

  // ---- A private project in another workspace (to demonstrate isolation)
  const priv = await proj({ workspaceId: ws2.id, createdBy: alex.id, name: "Confidential Rebrand", description: "Private project in a different workspace.", clientId: sam.id, category: "Branding", status: "planning", progress: 5, dueDate: inDays(30), createdAt: ago(5) });
  await members(priv.id, sam.id, alex.id);
  await act(priv.id, alex.id, "project_created", "created the project", ago(5));

  await db.insert(notifications).values([
    { userId: maya.id, projectId: aurora.id, type: "comment", title: "Olivia left a new comment", body: "“The mobile navigation needs another review.”", tab: "feedback", commentId: c4.id, createdAt: ago(1, 6) },
    { userId: maya.id, projectId: aurora.id, type: "comment", title: "Olivia left a new comment", body: "“Could we increase the spacing between these sections?”", tab: "feedback", commentId: c1.id, createdAt: ago(2, 4) },
    { userId: maya.id, projectId: north.id, type: "changes_requested", title: "Mia requested changes", body: "Hero is too tall and prices are hard to read.", tab: "approvals", createdAt: ago(4) },
    { userId: maya.id, projectId: brand.id, type: "approved", title: "Ethan approved Brand Identity Refresh", body: "V2 — Final revision was approved.", tab: "approvals", createdAt: ago(10), readAt: ago(9) },
    { userId: olivia.id, projectId: aurora.id, type: "approval_requested", title: "Approval requested for Aurora Studio Website", body: "V2 is ready for your review.", tab: "overview", createdAt: ago(3) },
    { userId: olivia.id, projectId: aurora.id, type: "comment_resolved", title: "Maya resolved a comment", body: "“Can we make the heading more prominent?”", tab: "feedback", createdAt: ago(2) },
  ]);
}
