import { eq } from "drizzle-orm";
import { redirect } from "next/navigation";
import { db } from "@/db";
import { workspaceSettings } from "@/db/schema";
import { PageHeader } from "@/components/ui";
import { ProjectForm } from "@/components/ProjectForm";
import { getWorkspaceContext } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { getClients } from "@/lib/queries";

export default async function Page() {
  const user = await requireStaff();
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current) redirect("/dashboard");
  const [clients, [s]] = await Promise.all([getClients(ctx.current.id), db.select().from(workspaceSettings).where(eq(workspaceSettings.workspaceId, ctx.current.id)).limit(1)]);
  return (
    <div>
      <PageHeader title="New project" text={`Create a project in ${ctx.current.name}, then invite your client and share a preview.`} />
      <ProjectForm clients={clients} defaultCategory={s?.defaultCategory ?? "Web design"} />
    </div>
  );
}
