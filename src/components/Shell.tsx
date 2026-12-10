"use client";

import { useEffect, useRef, useState, type ReactNode } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  Archive, Bell, Check, ChevronsUpDown, CircleHelp, FileText, FolderKanban, Inbox, LayoutDashboard, LogOut, Menu as MenuIcon,
  MessageSquare, Plus, Search, Settings, ShieldCheck, Users, UserRound, X, Share2, PenTool,
} from "lucide-react";
import { Avatar, Button, Field, Modal, Time, useRun } from "@/components/ui";
import { logout } from "@/app/actions/auth";
import { createWorkspace, markAllNotificationsRead, markNotificationRead, switchWorkspace } from "@/app/actions/workspace";
import { cx, inputCls, notifHref, projectHref, type NotifItem } from "@/lib/ui";

type U = { id: string; name: string; email: string; title: string | null; avatarFileId: string | null; accountType: string };
type WS = { id: string; name: string; role: string; logoFileId: string | null };

const STAFF_NAV = [
  { href: "/dashboard", label: "Overview", icon: LayoutDashboard },
  { href: "/projects", label: "Projects", icon: FolderKanban },
  { href: "/shared", label: "Shared with me", icon: Share2 },
  { href: "/feedback", label: "Feedback", icon: MessageSquare },
  { href: "/approvals", label: "Approvals", icon: ShieldCheck },
  { href: "/files", label: "Files", icon: FileText },
  { href: "/archive", label: "Archive", icon: Archive },
];
const STAFF_BOTTOM = [
  { href: "/team", label: "Team", icon: Users },
  { href: "/settings", label: "Settings", icon: Settings },
  { href: "/help", label: "Help Centre", icon: CircleHelp },
];
const CLIENT_NAV = [
  { href: "/portal", label: "Overview", icon: LayoutDashboard },
  { href: "/portal/projects", label: "My Projects", icon: FolderKanban },
  { href: "/portal/files", label: "Shared Files", icon: FileText },
  { href: "/portal/feedback", label: "Feedback", icon: MessageSquare },
  { href: "/portal/approvals", label: "Approvals", icon: ShieldCheck },
  { href: "/portal/notifications", label: "Notifications", icon: Bell },
  { href: "/portal/profile", label: "Profile", icon: UserRound },
];

export function Shell({ mode, user, workspaces, current, unread, notifications, children }: { mode: "staff" | "client"; user: U; workspaces: WS[]; current: WS | null; unread: number; notifications: NotifItem[]; children: ReactNode }) {
  const [open, setOpen] = useState(false);
  const pathname = usePathname();
  const router = useRouter();
  useEffect(() => setOpen(false), [pathname]);
  useEffect(() => {
    const t = setInterval(() => document.visibilityState === "visible" && router.refresh(), 20000);
    return () => clearInterval(t);
  }, [router]);

  const nav = mode === "staff" ? STAFF_NAV : CLIENT_NAV;
  const isActive = (href: string) => (href === "/dashboard" || href === "/portal" ? pathname === href : pathname === href || pathname.startsWith(href + "/"));
  const item = (n: { href: string; label: string; icon: typeof Inbox }) => (
    <Link key={n.href} href={n.href} className={cx("flex items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium transition-colors", isActive(n.href) ? "bg-soft text-accent" : "text-muted hover:bg-subtle hover:text-ink")}>
      <n.icon size={17} strokeWidth={isActive(n.href) ? 2.2 : 1.8} />
      {n.label}
    </Link>
  );

  const sidebar = (
    <div className="flex h-full flex-col">
      <div className="flex h-14 items-center gap-2 px-4">
        <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-accent text-white"><PenTool size={15} /></span>
        <span className="text-[15px] font-semibold tracking-[0.12em]">DRAFTLY</span>
      </div>
      <nav className="flex-1 space-y-0.5 overflow-y-auto px-3 py-2" aria-label="Main">
        {mode === "client" && <p className="px-2.5 pb-1.5 pt-1 text-[11px] font-medium uppercase tracking-wider text-muted">Client portal</p>}
        {nav.map(item)}
      </nav>
      <div className="space-y-0.5 border-t border-line px-3 py-3">
        {mode === "staff" && STAFF_BOTTOM.map(item)}
        <div className="mt-2 flex items-center gap-2.5 rounded-lg px-2.5 py-2">
          <Avatar name={user.name} fileId={user.avatarFileId} size={30} />
          <Link href={mode === "staff" ? "/profile" : "/portal/profile"} className="min-w-0 flex-1">
            <p className="truncate text-sm font-medium leading-tight">{user.name}</p>
            <p className="truncate text-xs text-muted">{user.title ?? (mode === "client" ? "Client" : user.email)}</p>
          </Link>
        </div>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen">
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-60 border-r border-line bg-white lg:block">{sidebar}</aside>
      {open && (
        <div className="fixed inset-0 z-40 lg:hidden">
          <div className="absolute inset-0 bg-ink/30" onClick={() => setOpen(false)} />
          <aside className="fade-in absolute inset-y-0 left-0 w-64 border-r border-line bg-white shadow-xl">
            <button onClick={() => setOpen(false)} aria-label="Close menu" className="absolute right-2 top-3 rounded-md p-1.5 text-muted hover:bg-subtle"><X size={18} /></button>
            {sidebar}
          </aside>
        </div>
      )}
      <div className="lg:pl-60">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-2 border-b border-line bg-bg/90 px-3 backdrop-blur sm:gap-3 sm:px-6">
          <button onClick={() => setOpen(true)} aria-label="Open menu" className="rounded-md p-2 text-muted hover:bg-subtle lg:hidden"><MenuIcon size={20} /></button>
          {mode === "staff" ? <WorkspaceSwitcher workspaces={workspaces} current={current} /> : <span className="hidden text-sm font-medium text-muted sm:block">Client portal</span>}
          <SearchBox accountType={user.accountType} />
          <div className="ml-auto flex items-center gap-1.5">
            <Bell_ unread={unread} items={notifications} accountType={user.accountType} />
            <ProfileMenu user={user} mode={mode} />
          </div>
        </header>
        <main className="mx-auto w-full max-w-[1280px] px-4 py-6 sm:px-6 sm:py-8">{children}</main>
      </div>
    </div>
  );
}

function useOutside(onOut: () => void) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const h = (e: MouseEvent) => !ref.current?.contains(e.target as Node) && onOut();
    document.addEventListener("mousedown", h);
    return () => document.removeEventListener("mousedown", h);
  });
  return ref;
}

function WorkspaceSwitcher({ workspaces, current }: { workspaces: WS[]; current: WS | null }) {
  const [open, setOpen] = useState(false);
  const [creating, setCreating] = useState(false);
  const [name, setName] = useState("");
  const { run, pending } = useRun();
  const ref = useOutside(() => setOpen(false));
  return (
    <div className="relative" ref={ref}>
      <button onClick={() => setOpen((o) => !o)} className="flex h-9 max-w-[200px] items-center gap-2 rounded-lg border border-line bg-white px-2.5 text-sm font-medium hover:bg-subtle" aria-label="Switch workspace">
        <WsLogo ws={current} />
        <span className="hidden truncate sm:block">{current?.name ?? "No workspace"}</span>
        <ChevronsUpDown size={14} className="shrink-0 text-muted" />
      </button>
      {open && (
        <div className="fade-in absolute left-0 top-full z-40 mt-1.5 w-64 rounded-lg border border-line bg-white p-1 shadow-lg">
          <p className="px-2.5 py-1.5 text-[11px] font-medium uppercase tracking-wider text-muted">Workspaces</p>
          {workspaces.map((w) => (
            <button key={w.id} onClick={() => { setOpen(false); run(() => switchWorkspace(w.id), { success: `Switched to ${w.name}` }); }} className="flex w-full items-center gap-2 rounded-md px-2.5 py-2 text-left text-sm hover:bg-subtle">
              <WsLogo ws={w} />
              <span className="flex-1 truncate">{w.name}</span>
              <span className="text-xs capitalize text-muted">{w.role}</span>
              {w.id === current?.id && <Check size={14} className="text-accent" />}
            </button>
          ))}
          <button onClick={() => { setOpen(false); setCreating(true); }} className="mt-1 flex w-full items-center gap-2 rounded-md border-t border-line px-2.5 py-2 text-left text-sm text-accent hover:bg-subtle">
            <Plus size={15} /> New workspace
          </button>
        </div>
      )}
      <Modal open={creating} onClose={() => setCreating(false)} title="Create workspace" footer={<><Button onClick={() => setCreating(false)}>Cancel</Button><Button variant="primary" loading={pending} onClick={() => run(() => createWorkspace(name), { success: "Workspace created", onOk: () => { setCreating(false); setName(""); } })}>Create workspace</Button></>}>
        <Field label="Workspace name"><input autoFocus className={inputCls} value={name} onChange={(e) => setName(e.target.value)} placeholder="e.g. Northlight Studio" /></Field>
      </Modal>
    </div>
  );
}

function WsLogo({ ws }: { ws: WS | null }) {
  if (ws?.logoFileId) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={`/api/files/${ws.logoFileId}`} alt="" className="h-5 w-5 shrink-0 rounded object-cover" />;
  }
  return <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded bg-soft text-[10px] font-semibold text-accent">{(ws?.name ?? "?")[0]?.toUpperCase()}</span>;
}

type SearchRes = { projects: { id: string; name: string; status: string; clientName: string | null }[]; files: { id: string; name: string; projectId: string; projectName: string }[]; comments: { id: string; body: string; projectId: string; projectName: string; revisionId: string }[] };

function SearchBox({ accountType }: { accountType: string }) {
  const [q, setQ] = useState("");
  const [res, setRes] = useState<SearchRes | null>(null);
  const [open, setOpen] = useState(false);
  const [loading, setLoading] = useState(false);
  const router = useRouter();
  const ref = useOutside(() => setOpen(false));
  useEffect(() => {
    if (q.trim().length < 2) { setRes(null); return; }
    setLoading(true);
    const ctl = new AbortController();
    const t = setTimeout(() => {
      fetch(`/api/search?q=${encodeURIComponent(q.trim())}`, { signal: ctl.signal })
        .then((r) => (r.ok ? r.json() : null))
        .then((d) => { setRes(d); setLoading(false); })
        .catch(() => setLoading(false));
    }, 220);
    return () => { clearTimeout(t); ctl.abort(); };
  }, [q]);
  const go = (href: string) => { setOpen(false); setQ(""); router.push(href); };
  const empty = res && !res.projects.length && !res.files.length && !res.comments.length;
  return (
    <div className="relative min-w-0 flex-1 sm:max-w-sm" ref={ref}>
      <form onSubmit={(e) => { e.preventDefault(); if (q.trim()) go(`${accountType === "client" ? "/portal/projects" : "/projects"}?q=${encodeURIComponent(q.trim())}`); }}>
        <Search size={15} className="pointer-events-none absolute left-2.5 top-1/2 -translate-y-1/2 text-muted" />
        <input value={q} onChange={(e) => { setQ(e.target.value); setOpen(true); }} onFocus={() => setOpen(true)} placeholder="Search projects, files, feedback…" aria-label="Search" className="h-9 w-full rounded-lg border border-line bg-white pl-8 pr-3 text-sm placeholder:text-muted/70 focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/20" />
      </form>
      {open && q.trim().length >= 2 && (
        <div className="fade-in absolute left-0 right-0 top-full z-40 mt-1.5 max-h-[70vh] overflow-y-auto rounded-lg border border-line bg-white p-1 shadow-lg sm:min-w-96">
          {loading && !res && <p className="px-3 py-3 text-sm text-muted">Searching…</p>}
          {empty && <p className="px-3 py-3 text-sm text-muted">No results for “{q}”.</p>}
          {res && res.projects.length > 0 && <Group title="Projects">{res.projects.map((p) => <Row key={p.id} onClick={() => go(projectHref(accountType, p.id))} main={p.name} sub={p.clientName ?? "No client yet"} />)}</Group>}
          {res && res.files.length > 0 && <Group title="Files">{res.files.map((f) => <Row key={f.id} onClick={() => go(projectHref(accountType, f.projectId, { tab: "files" }))} main={f.name} sub={f.projectName} />)}</Group>}
          {res && res.comments.length > 0 && <Group title="Feedback">{res.comments.map((c) => <Row key={c.id} onClick={() => go(projectHref(accountType, c.projectId, { tab: "feedback", rev: c.revisionId, c: c.id }))} main={c.body} sub={c.projectName} />)}</Group>}
        </div>
      )}
    </div>
  );
}
const Group = ({ title, children }: { title: string; children: ReactNode }) => (
  <div className="py-1"><p className="px-3 py-1 text-[11px] font-medium uppercase tracking-wider text-muted">{title}</p>{children}</div>
);
const Row = ({ main, sub, onClick }: { main: string; sub: string; onClick: () => void }) => (
  <button onClick={onClick} className="block w-full rounded-md px-3 py-2 text-left hover:bg-subtle">
    <span className="block truncate text-sm font-medium">{main}</span>
    <span className="block truncate text-xs text-muted">{sub}</span>
  </button>
);

function Bell_({ unread, items, accountType }: { unread: number; items: NotifItem[]; accountType: string }) {
  const [open, setOpen] = useState(false);
  const router = useRouter();
  const { run } = useRun();
  const ref = useOutside(() => setOpen(false));
  const all = accountType === "client" ? "/portal/notifications" : "/notifications";
  return (
    <div className="relative" ref={ref}>
      <button onClick={() => setOpen((o) => !o)} aria-label={`Notifications${unread ? `, ${unread} unread` : ""}`} className="relative rounded-lg p-2 text-muted hover:bg-subtle hover:text-ink">
        <Bell size={18} />
        {unread > 0 && <span className="absolute right-0.5 top-0.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-accent px-1 text-[10px] font-semibold text-white">{unread > 9 ? "9+" : unread}</span>}
      </button>
      {open && (
        <div className="fade-in fixed inset-x-3 top-16 z-40 rounded-lg border border-line bg-white shadow-lg sm:absolute sm:inset-x-auto sm:right-0 sm:top-full sm:mt-1.5 sm:w-96">
          <div className="flex items-center justify-between border-b border-line px-3.5 py-2.5">
            <p className="text-sm font-semibold">Notifications</p>
            {unread > 0 && <button onClick={() => run(() => markAllNotificationsRead(), { success: "All caught up" })} className="text-xs font-medium text-accent hover:underline">Mark all as read</button>}
          </div>
          <div className="max-h-96 overflow-y-auto">
            {items.length === 0 && <p className="px-4 py-8 text-center text-sm text-muted">No notifications yet.</p>}
            {items.slice(0, 8).map((n) => (
              <button key={n.id} onClick={() => { setOpen(false); if (!n.readAt) run(() => markNotificationRead(n.id)); router.push(notifHref(accountType, n)); }} className="flex w-full items-start gap-2.5 border-b border-line/60 px-3.5 py-3 text-left last:border-0 hover:bg-subtle">
                <span className={cx("mt-1.5 h-2 w-2 shrink-0 rounded-full", n.readAt ? "bg-transparent" : "bg-accent")} />
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-medium">{n.title}</span>
                  {n.body && <span className="block truncate text-[13px] text-muted">{n.body}</span>}
                  <span className="block text-xs text-muted"><Time date={n.createdAt} /></span>
                </span>
              </button>
            ))}
          </div>
          <Link href={all} onClick={() => setOpen(false)} className="block border-t border-line px-3.5 py-2.5 text-center text-sm font-medium text-accent hover:bg-subtle">View all notifications</Link>
        </div>
      )}
    </div>
  );
}

function ProfileMenu({ user, mode }: { user: U; mode: "staff" | "client" }) {
  const [open, setOpen] = useState(false);
  const { run, pending } = useRun();
  const ref = useOutside(() => setOpen(false));
  return (
    <div className="relative" ref={ref}>
      <button onClick={() => setOpen((o) => !o)} aria-label="Profile menu" className="rounded-full p-0.5 hover:ring-2 hover:ring-line"><Avatar name={user.name} fileId={user.avatarFileId} size={30} /></button>
      {open && (
        <div className="fade-in absolute right-0 top-full z-40 mt-1.5 w-60 rounded-lg border border-line bg-white p-1 shadow-lg">
          <div className="border-b border-line px-2.5 py-2">
            <p className="truncate text-sm font-medium">{user.name}</p>
            <p className="truncate text-xs text-muted">{user.email}</p>
          </div>
          <Link onClick={() => setOpen(false)} href={mode === "staff" ? "/profile" : "/portal/profile"} className="flex items-center gap-2 rounded-md px-2.5 py-2 text-sm hover:bg-subtle"><UserRound size={15} /> Profile</Link>
          {mode === "staff" && <Link onClick={() => setOpen(false)} href="/settings" className="flex items-center gap-2 rounded-md px-2.5 py-2 text-sm hover:bg-subtle"><Settings size={15} /> Workspace settings</Link>}
          <button disabled={pending} onClick={() => run(() => logout())} className="flex w-full items-center gap-2 rounded-md px-2.5 py-2 text-left text-sm hover:bg-subtle"><LogOut size={15} /> Sign out</button>
        </div>
      )}
    </div>
  );
}
