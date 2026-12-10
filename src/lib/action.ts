import { revalidatePath } from "next/cache";

export type Res<T extends object = object> = ({ ok: true } & T) | { ok: false; error: string };

export const fail = (error: string) => ({ ok: false as const, error });
export const ok = <T extends object>(extra?: T) => ({ ok: true as const, ...(extra ?? ({} as T)) });

export function str(v: unknown, max = 500) {
  return typeof v === "string" ? v.trim().slice(0, max) : "";
}

export function refresh() {
  revalidatePath("/", "layout");
}

export const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export function isDateStr(v: string) {
  return /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(v));
}

import { getCurrentUser, type SessionUser } from "@/lib/auth";
import { getProjectAccess, type Role } from "@/lib/access";
import type { projects } from "@/db/schema";

export async function actor() {
  const u = await getCurrentUser();
  return u && u.onboarded ? u : null;
}

export type GuardErr = { error: string };
export type GuardOk = { user: SessionUser; project: typeof projects.$inferSelect; role: Role };

/** Authenticated member of the project (any role). */
export async function memberOn(projectId: string): Promise<GuardErr | GuardOk> {
  const user = await actor();
  if (!user) return { error: "Please sign in again." } as const;
  const acc = await getProjectAccess(user.id, projectId);
  if (!acc) return { error: "Project not found." } as const;
  return { user, project: acc.project, role: acc.role } as const;
}

/** Authenticated owner/admin/creator on the project. Clients are rejected server-side. */
export async function staffOn(projectId: string): Promise<GuardErr | GuardOk> {
  const g = await memberOn(projectId);
  if ("error" in g) return g;
  if (g.role === "client") return { error: "You don't have permission to do that." } as const;
  return g;
}
