"use server";

import { redirect } from "next/navigation";
import { randomBytes } from "node:crypto";
import { and, eq, gt, isNull, sql } from "drizzle-orm";
import { db } from "@/db";
import { passwordResets, sessions, users, userPreferences } from "@/db/schema";
import { createSession, destroySession, getCurrentUser, hashPassword, sha, verifyPassword } from "@/lib/auth";
import { EMAIL_RE, fail, ok, refresh, str } from "@/lib/action";
import { storeFile } from "@/lib/storage";
import { acceptPendingInvitations, createWorkspaceFor } from "@/lib/workspace";
import { DEMO_ACCOUNTS, ensureSeed } from "@/lib/seed";

function landing(u: { onboarded: boolean; accountType: string }) {
  if (!u.onboarded) return "/onboarding";
  return u.accountType === "client" ? "/portal" : "/dashboard";
}

export async function signup(input: { name: string; email: string; password: string }) {
  const name = str(input.name, 100);
  const email = str(input.email, 200).toLowerCase();
  const password = typeof input.password === "string" ? input.password : "";
  if (name.length < 2) return fail("Please enter your full name.");
  if (!EMAIL_RE.test(email)) return fail("Enter a valid email address.");
  if (password.length < 8) return fail("Password must be at least 8 characters.");
  const [exists] = await db.select({ id: users.id }).from(users).where(eq(users.email, email)).limit(1);
  if (exists) return fail("An account with this email already exists. Try signing in.");
  const [u] = await db.insert(users).values({ name, email, passwordHash: hashPassword(password) }).returning();
  const wasInvitedClient = await acceptPendingInvitations(u);
  if (wasInvitedClient) await db.update(users).set({ accountType: "client", onboarded: true }).where(eq(users.id, u.id));
  await createSession(u.id);
  redirect(wasInvitedClient ? "/portal" : "/onboarding");
}

export async function login(input: { email: string; password: string }) {
  const email = str(input.email, 200).toLowerCase();
  if (!EMAIL_RE.test(email) || !input.password) return fail("Enter your email and password.");
  const [u] = await db.select().from(users).where(eq(users.email, email)).limit(1);
  if (!u || !verifyPassword(input.password, u.passwordHash)) return fail("Incorrect email or password.");
  await acceptPendingInvitations(u);
  await createSession(u.id);
  redirect(landing(u));
}

export async function demoLogin(kind: "creator" | "client") {
  await ensureSeed();
  const acct = DEMO_ACCOUNTS[kind === "client" ? "client" : "creator"];
  const [u] = await db.select().from(users).where(and(eq(users.email, acct.email), eq(users.isDemo, true))).limit(1);
  if (!u) return fail("Demo data is unavailable.");
  await createSession(u.id);
  redirect(landing(u));
}

export async function logout(): Promise<{ ok: true }> {
  await destroySession();
  redirect("/login");
}

export async function forgotPassword(emailInput: string) {
  const email = str(emailInput, 200).toLowerCase();
  if (!EMAIL_RE.test(email)) return fail("Enter a valid email address.");
  const [u] = await db.select().from(users).where(eq(users.email, email)).limit(1);
  let link: string | null = null;
  if (u) {
    const token = randomBytes(32).toString("hex");
    await db.insert(passwordResets).values({ userId: u.id, tokenHash: sha(token), expiresAt: new Date(Date.now() + 3600000) });
    // No email provider is configured in this environment, so the link is shown on screen.
    if (process.env.DRAFTLY_SHOW_RESET_LINK !== "0") link = `/reset-password?token=${token}`;
  }
  return ok({ link });
}

export async function resetPassword(input: { token: string; password: string }) {
  if ((input.password ?? "").length < 8) return fail("Password must be at least 8 characters.");
  const [r] = await db
    .select()
    .from(passwordResets)
    .where(and(eq(passwordResets.tokenHash, sha(str(input.token, 200))), isNull(passwordResets.usedAt), gt(passwordResets.expiresAt, new Date())))
    .limit(1);
  if (!r) return fail("This reset link is invalid or has expired.");
  await db.update(users).set({ passwordHash: hashPassword(input.password) }).where(eq(users.id, r.userId));
  await db.update(passwordResets).set({ usedAt: new Date() }).where(eq(passwordResets.id, r.id));
  await db.delete(sessions).where(eq(sessions.userId, r.userId));
  return ok();
}

export async function completeOnboarding(formData: FormData) {
  const user = await getCurrentUser();
  if (!user) redirect("/login");
  const type = str(formData.get("accountType"), 20);
  if (!["creator", "agency", "client"].includes(type)) return fail("Choose an account type.");
  const name = str(formData.get("name"), 100) || user.name;
  if (type === "client") {
    await db.update(users).set({ accountType: "client", name, onboarded: true }).where(eq(users.id, user.id));
    await db.insert(userPreferences).values({ userId: user.id }).onConflictDoNothing();
    redirect("/portal");
  }
  const workspaceName = str(formData.get("workspaceName"), 80);
  const title = str(formData.get("title"), 80);
  if (workspaceName.length < 2) return fail("Give your workspace a name.");
  if (!title) return fail("Tell us your professional role.");
  let avatarFileId: string | null = null;
  const avatar = formData.get("avatar");
  if (avatar instanceof File && avatar.size > 0) {
    const res = await storeFile(avatar, { kind: "avatar", uploadedBy: user.id });
    if ("error" in res) return fail(res.error);
    avatarFileId = res.row.id;
  }
  await db.update(users).set({ accountType: type, name, title, onboarded: true, ...(avatarFileId ? { avatarFileId } : {}) }).where(eq(users.id, user.id));
  const [{ n }] = await db.execute<{ n: number }>(sql`select count(*)::int as n from workspace_members where user_id = ${user.id} and role <> 'client'`).then((r) => r.rows);
  if (!n) await createWorkspaceFor(user.id, workspaceName);
  refresh();
  redirect("/dashboard");
}
