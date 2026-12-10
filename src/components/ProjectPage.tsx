import type { SessionUser } from "@/lib/auth";
import { getProjectDetail } from "@/lib/queries";
import { ProjectWorkspace } from "@/components/ProjectWorkspace";

export async function ProjectPage({ user, id, sp }: { user: SessionUser; id: string; sp: Record<string, string | undefined> }) {
  const detail = await getProjectDetail(user, id);
  if (!detail) return null;
  const tabs = ["overview", "feedback", "files", "revisions", "approvals", "activity"];
  return (
    <ProjectWorkspace
      detail={detail}
      user={{ id: user.id, name: user.name, accountType: user.accountType }}
      initialTab={tabs.includes(sp.tab ?? "") ? sp.tab! : "overview"}
      initialRevision={sp.rev}
      initialComment={sp.c}
    />
  );
}
