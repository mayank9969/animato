import { eq } from "drizzle-orm";
import { redirect } from "next/navigation";
import { db } from "@/db";
import { workspaceSettings } from "@/db/schema";
import { SettingsForm } from "@/components/TeamManager";
import { getWorkspaceContext, isAdminRole } from "@/lib/access";
import { requireStaff } from "@/lib/auth";

export default async function Page() {
  const user = await requireStaff();
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current) redirect("/dashboard");
  const [s] = await db.select().from(workspaceSettings).where(eq(workspaceSettings.workspaceId, ctx.current.id)).limit(1);
  return (
    <SettingsForm key={ctx.current.id} ws={{ name: ctx.current.name, logoFileId: ctx.current.logoFileId }} settings={{ defaultCategory: s?.defaultCategory ?? "Web design", deadlineWarningDays: s?.deadlineWarningDays ?? 7 }} canEdit={isAdminRole(ctx.current.role)} role={ctx.current.role} />
  );
}
