import type { ReactNode } from "react";
import { getWorkspaceContext } from "@/lib/access";
import { requireClient, requireStaff } from "@/lib/auth";
import { getNotifications } from "@/lib/queries";
import { Shell } from "@/components/Shell";

export async function Frame({ mode, children }: { mode: "staff" | "client"; children: ReactNode }) {
  const user = mode === "staff" ? await requireStaff() : await requireClient();
  const [ctx, notifs] = await Promise.all([getWorkspaceContext(user.id), getNotifications(user.id, 8)]);
  const ws = ctx.memberships.map((m) => ({ id: m.id, name: m.name, role: m.role, logoFileId: m.logoFileId }));
  const current = ctx.current ? { id: ctx.current.id, name: ctx.current.name, role: ctx.current.role, logoFileId: ctx.current.logoFileId } : null;
  return (
    <Shell
      mode={mode}
      user={{ id: user.id, name: user.name, email: user.email, title: user.title, avatarFileId: user.avatarFileId, accountType: user.accountType }}
      workspaces={ws}
      current={current}
      unread={notifs.unread}
      notifications={notifs.rows}
    >
      {children}
    </Shell>
  );
}
