import { and, eq, isNull, sql } from "drizzle-orm";
import { db } from "@/db";
import { invitations, projectMembers, projects, userPreferences, workspaceMembers, workspaceSettings, workspaces } from "@/db/schema";
import { logActivity, notifyUsers, projectRecipients } from "@/lib/events";

export async function createWorkspaceFor(userId: string, name: string) {
  const [ws] = await db.insert(workspaces).values({ name, ownerId: userId }).returning();
  await db.insert(workspaceSettings).values({ workspaceId: ws.id });
  await db.insert(workspaceMembers).values({ workspaceId: ws.id, userId, role: "owner" });
  await db.insert(userPreferences).values({ userId }).onConflictDoNothing();
  return ws;
}

/** Applies any pending invitations that match the user's email. Returns true if a client invite was accepted. */
export async function acceptPendingInvitations(user: { id: string; email: string; name: string }) {
  const pending = await db
    .select()
    .from(invitations)
    .where(and(isNull(invitations.acceptedAt), sql`lower(${invitations.email}) = ${user.email.toLowerCase()}`));
  let client = false;
  for (const inv of pending) {
    await db.insert(workspaceMembers).values({ workspaceId: inv.workspaceId, userId: user.id, role: inv.role }).onConflictDoNothing();
    if (inv.projectId) {
      await db.insert(projectMembers).values({ projectId: inv.projectId, userId: user.id, role: inv.role === "client" ? "client" : "creator" }).onConflictDoNothing();
      if (inv.role === "client") {
        await db.update(projects).set({ clientId: user.id }).where(and(eq(projects.id, inv.projectId), isNull(projects.clientId)));
        client = true;
      }
      await logActivity(inv.projectId, user.id, "client_joined", `${user.name} accepted the invitation and joined the project`);
      const staff = await projectRecipients(inv.projectId, "staff");
      await notifyUsers(staff, { projectId: inv.projectId, type: "invite_accepted", title: `${user.name} joined the project`, body: "They can now view and comment on shared previews.", tab: "overview" });
    }
    await db.update(invitations).set({ acceptedAt: new Date() }).where(eq(invitations.id, inv.id));
    if (inv.role === "client") client = true;
  }
  return client;
}
