import { redirect } from "next/navigation";
import { TeamManager } from "@/components/TeamManager";
import { getWorkspaceContext } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { getTeam } from "@/lib/queries";

export default async function Page() {
  const user = await requireStaff();
  const ctx = await getWorkspaceContext(user.id);
  if (!ctx.current) redirect("/dashboard");
  const t = await getTeam(ctx.current.id);
  return <TeamManager wsName={ctx.current.name} myRole={ctx.current.role} myId={user.id} members={t.members} invites={t.invites} access={t.access} projects={t.projects} />;
}
