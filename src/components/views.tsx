import Link from "next/link";
import { eq } from "drizzle-orm";
import { AlertTriangle, CalendarClock, CheckCircle2, Clock, MessageSquare, Plus, ShieldCheck } from "lucide-react";
import { db } from "@/db";
import { userPreferences } from "@/db/schema";
import type { SessionUser } from "@/lib/auth";
import { getDashboard, getNotifications, listApprovals, listFeedback, listFiles, listProjects, type Scope } from "@/lib/queries";
import { Avatar, Badge, Card, EmptyState, PageHeader, ProgressBar, StatusBadge, Thumb, Time } from "@/components/ui";
import { DueLabel, ProjectsExplorer } from "@/components/ProjectsExplorer";
import { FeedbackExplorer, FilesExplorer, NotificationList, ProfileForm, QuickActions } from "@/components/Explorers";
import { btnCls, cx, firstName, projectHref } from "@/lib/ui";

const TONE = { danger: "text-danger bg-danger/10", warning: "text-warning bg-warning/10", accent: "text-accent bg-soft" };
const ICON = { feedback: MessageSquare, revision: AlertTriangle, approval: ShieldCheck, deadline: CalendarClock };

export async function DashboardView({ user, mode }: { user: SessionUser; mode: "staff" | "client" }) {
  const d = await getDashboard(user, mode === "client" ? "all" : "workspace");
  const client = mode === "client";
  const stats = client
    ? [["Active projects", d.stats.active], ["Awaiting your review", d.stats.awaitingApproval], ["Pending feedback", d.stats.pendingFeedback], ["Approved projects", d.stats.approved + d.stats.completed]]
    : [["Active projects", d.stats.active], ["Pending feedback", d.stats.pendingFeedback], ["Awaiting approval", d.stats.awaitingApproval], ["Completed projects", d.stats.completed + d.stats.approved]];
  const attention = d.attention.filter((a) => !client || a.kind !== "revision").slice(0, 8);
  return (
    <div className="space-y-6">
      <PageHeader title={`Good morning, ${firstName(user.name)}.`} text="Here's what's happening across your projects." actions={!client ? <Link href="/projects/new" className={btnCls("primary")}><Plus size={15} /> New project</Link> : undefined} />
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {stats.map(([l, v]) => (
          <Card key={l as string} className="p-4"><p className="text-sm text-muted">{l}</p><p className="mt-1 text-3xl font-semibold tracking-tight">{v}</p></Card>
        ))}
      </div>
      <div className="grid gap-6 lg:grid-cols-[1fr_380px]">
        <div className="space-y-6">
          <section>
            <div className="mb-3 flex items-center justify-between"><h2 className="text-[15px] font-semibold">Recent projects</h2><Link href={client ? "/portal/projects" : "/projects"} className="text-sm font-medium text-accent hover:underline">View all</Link></div>
            {d.recent.length === 0 ? <EmptyState title="No projects yet" text={client ? "Projects shared with you will appear here." : "Create your first project to get started."} action={!client ? <Link href="/projects/new" className={btnCls("primary")}>Create project</Link> : undefined} /> : (
              <Card className="overflow-hidden">
                {d.recent.map((p) => (
                  <Link key={p.id} href={projectHref(user.accountType, p.id)} className="flex flex-wrap items-center gap-x-4 gap-y-2 border-b border-line px-4 py-3 last:border-0 hover:bg-bg">
                    <Thumb fileId={p.thumbnailFileId} name={p.name} className="h-11 w-16 shrink-0 rounded-md border border-line" />
                    <div className="min-w-0 flex-1 basis-40"><p className="truncate text-sm font-medium">{p.name}</p><p className="truncate text-xs text-muted">{p.clientName ?? "No client"} · updated <Time date={p.lastActivity} /></p></div>
                    <StatusBadge status={p.status} />
                    <div className="hidden w-28 items-center gap-2 sm:flex"><ProgressBar value={p.progress} /><span className="text-xs text-muted">{p.progress}%</span></div>
                    <span className="hidden w-28 text-right text-xs md:block"><DueLabel due={p.dueDate} status={p.status} /></span>
                  </Link>
                ))}
              </Card>
            )}
          </section>
          <section>
            <h2 className="mb-3 text-[15px] font-semibold">{client ? "Recent updates" : "Recent activity"}</h2>
            {d.activity.length === 0 ? <EmptyState title="No activity yet" /> : (
              <Card className="divide-y divide-line">
                {d.activity.map((a) => (
                  <Link key={a.id} href={projectHref(user.accountType, a.projectId, { tab: "activity" })} className="flex items-start gap-3 px-4 py-3 hover:bg-bg">
                    <Avatar name={a.userName ?? "?"} fileId={a.userAvatar} size={26} />
                    <p className="min-w-0 flex-1 text-sm"><span className="font-medium">{a.userName ?? "Someone"}</span> {a.message} <span className="text-muted">· {a.projectName}</span></p>
                    <span className="shrink-0 text-xs text-muted"><Time date={a.createdAt} /></span>
                  </Link>
                ))}
              </Card>
            )}
          </section>
        </div>
        <div className="space-y-6">
          <section>
            <h2 className="mb-3 text-[15px] font-semibold">{client ? "Needs your attention" : "Attention required"}</h2>
            {attention.length === 0 ? <Card className="flex items-center gap-2.5 p-4 text-sm text-muted"><CheckCircle2 size={18} className="text-success" /> Nothing needs attention right now.</Card> : (
              <Card className="divide-y divide-line">
                {attention.map((a) => {
                  const I = ICON[a.kind];
                  return (
                    <Link key={a.key} href={projectHref(user.accountType, a.projectId, { tab: a.tab })} className="flex items-start gap-3 px-4 py-3 hover:bg-bg">
                      <span className={cx("mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-md", TONE[a.tone])}><I size={14} /></span>
                      <span className="min-w-0"><span className="block text-sm font-medium">{a.title}</span><span className="block truncate text-xs text-muted">{a.detail}</span></span>
                    </Link>
                  );
                })}
              </Card>
            )}
          </section>
          {!client && (
            <section>
              <h2 className="mb-3 text-[15px] font-semibold">Quick actions</h2>
              <QuickActions projects={d.all.map((p) => ({ id: p.id, name: p.name }))} />
            </section>
          )}
          {client && d.all.some((p) => p.pendingApproval) && (
            <section>
              <h2 className="mb-3 text-[15px] font-semibold">Awaiting your review</h2>
              <Card className="divide-y divide-line">
                {d.all.filter((p) => p.pendingApproval).map((p) => (
                  <Link key={p.id} href={projectHref(user.accountType, p.id)} className="flex items-center gap-3 px-4 py-3 hover:bg-bg"><Clock size={16} className="text-warning" /><span className="flex-1 truncate text-sm font-medium">{p.name}</span><Badge tone="accent">Review V{p.latestVersion}</Badge></Link>
                ))}
              </Card>
            </section>
          )}
        </div>
      </div>
    </div>
  );
}

export async function ProjectsView({ user, scope, q, mode }: { user: SessionUser; scope: Scope; q?: string; mode: "projects" | "shared" | "archive" }) {
  const [all, prefs] = await Promise.all([listProjects(user, scope), db.select().from(userPreferences).where(eq(userPreferences.userId, user.id)).limit(1)]);
  const projects = all.filter((p) => (mode === "archive" ? p.status === "archived" : p.status !== "archived"));
  const client = user.accountType === "client";
  const titles = { projects: client ? "My projects" : "Projects", shared: "Shared with me", archive: "Archive" };
  const texts = { projects: "All of your client work in one place.", shared: "Projects other people have invited you to collaborate on.", archive: "Archived projects are read-only until restored." };
  return (
    <div>
      <PageHeader title={titles[mode]} text={texts[mode]} actions={mode === "projects" && !client ? <Link href="/projects/new" className={btnCls("primary")}><Plus size={15} /> New project</Link> : undefined} />
      <ProjectsExplorer projects={projects} accountType={user.accountType} initialView={prefs[0]?.projectView ?? "grid"} initialSort={prefs[0]?.projectSort ?? "updated"} initialQuery={q} canCreate={mode === "projects" && !client} restore={mode === "archive"}
        emptyTitle={mode === "archive" ? "Nothing archived" : mode === "shared" ? "Nothing shared with you yet" : "No projects yet"}
        emptyText={mode === "archive" ? "Archive finished projects from their workspace to tidy up." : mode === "shared" ? "When another workspace adds you to a project, it will show up here." : client ? "Projects you're invited to will appear here." : "Create a project to start collecting feedback."} />
    </div>
  );
}

export async function FeedbackView({ user, scope }: { user: SessionUser; scope: Scope }) {
  const items = await listFeedback(user, scope);
  return (
    <div>
      <PageHeader title="Feedback" text="Every comment pinned on a preview, across your projects." />
      <FeedbackExplorer items={items} accountType={user.accountType} />
    </div>
  );
}

export async function FilesView({ user, scope }: { user: SessionUser; scope: Scope }) {
  const client = user.accountType === "client";
  const [rows, projects] = await Promise.all([listFiles(user, scope), client ? Promise.resolve([]) : listProjects(user, scope)]);
  return (
    <FilesExplorer accountType={user.accountType} canManage={!client}
      projects={projects.filter((p) => p.status !== "archived").map((p) => ({ id: p.id, name: p.name }))}
      files={rows.map((f) => ({ id: f.id, name: f.name, mime: f.mime, size: f.size, shared: f.shared, kind: f.kind, createdAt: f.createdAt, uploaderName: f.uploaderName ?? "Unknown", projectId: f.projectId, projectName: f.projectName }))} />
  );
}

export async function ApprovalsView({ user, scope }: { user: SessionUser; scope: Scope }) {
  const { pending, history } = await listApprovals(user, scope);
  const client = user.accountType === "client";
  return (
    <div className="space-y-8">
      <PageHeader title="Approvals" text={client ? "Designs waiting for your sign-off, and your decisions so far." : "Review requests sent to clients, and their decisions."} />
      <section>
        <h2 className="mb-3 text-[15px] font-semibold">{client ? "Awaiting your review" : "Awaiting client approval"}</h2>
        {pending.length === 0 ? <EmptyState icon={<ShieldCheck size={18} />} title="No pending approvals" text={client ? "You're all caught up." : "Submit a revision for approval from a project workspace."} /> : (
          <Card className="divide-y divide-line">
            {pending.map((p) => (
              <Link key={p.id} href={projectHref(user.accountType, p.projectId, { tab: "approvals" })} className="flex flex-wrap items-center gap-3 px-4 py-3.5 hover:bg-bg">
                <div className="min-w-0 flex-1 basis-56"><p className="text-sm font-medium">{p.projectName} · V{p.version}</p><p className="truncate text-xs text-muted">Requested by {p.requester} <Time date={p.createdAt} />{p.message ? ` — “${p.message}”` : ""}</p></div>
                <Badge tone="warning">Pending</Badge><span className="text-sm font-medium text-accent">{client ? "Review" : "Open"} →</span>
              </Link>
            ))}
          </Card>
        )}
      </section>
      <section>
        <h2 className="mb-3 text-[15px] font-semibold">Approval history</h2>
        {history.length === 0 ? <EmptyState title="No decisions yet" /> : (
          <Card className="divide-y divide-line">
            {history.map((h) => (
              <Link key={h.id} href={projectHref(user.accountType, h.projectId, { tab: "approvals" })} className="flex flex-wrap items-start gap-3 px-4 py-3.5 hover:bg-bg">
                <div className="min-w-0 flex-1 basis-56"><p className="text-sm font-medium">{h.projectName} · V{h.version}</p><p className="text-xs text-muted">{h.userName} · <Time date={h.createdAt} mode="datetime" /></p>{h.note && <p className="mt-1 text-sm">“{h.note}”</p>}</div>
                <Badge tone={h.decision === "approved" ? "success" : "danger"}>{h.decision === "approved" ? "Approved" : "Changes requested"}</Badge>
              </Link>
            ))}
          </Card>
        )}
      </section>
    </div>
  );
}

export async function NotificationsView({ user }: { user: SessionUser }) {
  const n = await getNotifications(user.id, 100);
  return <NotificationList items={n.rows} accountType={user.accountType} />;
}

export function ProfileView({ user }: { user: SessionUser }) {
  return (
    <div>
      <PageHeader title="Profile" text="Your personal details." />
      <ProfileForm user={user} />
    </div>
  );
}
