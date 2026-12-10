import { cookies } from "next/headers";
import { cache } from "react";
import { redirect } from "next/navigation";
import { createHash, randomBytes, scryptSync, timingSafeEqual } from "node:crypto";
import { and, eq, gt } from "drizzle-orm";
import { db } from "@/db";
import { sessions, users } from "@/db/schema";

export const SESSION_COOKIE = "draftly_session";
export const WS_COOKIE = "draftly_ws";
const DAY = 86400;

export const sha = (s: string) => createHash("sha256").update(s).digest("hex");

export function hashPassword(pw: string) {
  const salt = randomBytes(16).toString("hex");
  return `${salt}:${scryptSync(pw, salt, 64).toString("hex")}`;
}

export function verifyPassword(pw: string, stored: string) {
  const [salt, hash] = stored.split(":");
  if (!salt || !hash) return false;
  const a = Buffer.from(hash, "hex");
  const b = scryptSync(pw, salt, 64);
  return a.length === b.length && timingSafeEqual(a, b);
}

export async function createSession(userId: string) {
  const token = randomBytes(32).toString("hex");
  await db.insert(sessions).values({ id: sha(token), userId, expiresAt: new Date(Date.now() + 30 * DAY * 1000) });
  (await cookies()).set(SESSION_COOKIE, token, { httpOnly: true, sameSite: "lax", path: "/", maxAge: 30 * DAY });
}

export async function destroySession() {
  const jar = await cookies();
  const token = jar.get(SESSION_COOKIE)?.value;
  if (token) await db.delete(sessions).where(eq(sessions.id, sha(token)));
  jar.delete(SESSION_COOKIE);
  jar.delete(WS_COOKIE);
}

export type SessionUser = {
  id: string;
  email: string;
  name: string;
  title: string | null;
  accountType: string;
  avatarFileId: string | null;
  onboarded: boolean;
};

export const getCurrentUser = cache(async (): Promise<SessionUser | null> => {
  const token = (await cookies()).get(SESSION_COOKIE)?.value;
  if (!token) return null;
  const rows = await db
    .select({
      id: users.id,
      email: users.email,
      name: users.name,
      title: users.title,
      accountType: users.accountType,
      avatarFileId: users.avatarFileId,
      onboarded: users.onboarded,
    })
    .from(sessions)
    .innerJoin(users, eq(users.id, sessions.userId))
    .where(and(eq(sessions.id, sha(token)), gt(sessions.expiresAt, new Date())))
    .limit(1);
  return rows[0] ?? null;
});

export async function requireUser() {
  const u = await getCurrentUser();
  if (!u) redirect("/login");
  if (!u.onboarded) redirect("/onboarding");
  return u;
}

export async function requireStaff() {
  const u = await requireUser();
  if (u.accountType === "client") redirect("/portal");
  return u;
}

export async function requireClient() {
  const u = await requireUser();
  if (u.accountType !== "client") redirect("/dashboard");
  return u;
}
