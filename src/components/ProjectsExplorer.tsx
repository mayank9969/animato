"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import { ArchiveRestore, FolderKanban, LayoutGrid, List, Plus, Search } from "lucide-react";
import { Avatar, Button, DemoBadge, EmptyState, ProgressBar, StatusBadge, Thumb, Time, useRun } from "@/components/ui";
import { restoreProject, setPreferences } from "@/app/actions/projects";
import type { ProjectSummary } from "@/lib/queries";
import { CATEGORIES, STATUSES, btnCls, cx, daysUntil, fmtDate, inputCls, isOverdue, projectHref } from "@/lib/ui";

export function DueLabel({ due, status }: { due: string | null; status: string }) {
  if (!due) return <span className="text-muted">No deadline</span>;
  const over = isOverdue(due, status);
  const d = daysUntil(due);
  return (
    <span className={cx(over ? "text-danger" : d >= 0 && d <= 3 && ["planning", "in_progress", "in_review", "revision_required"].includes(status) ? "text-warning" : "text-muted")}>
      {fmtDate(due)}{over ? " · overdue" : ""}
    </span>
  );
}

export function ProjectsExplorer({ projects, accountType, initialView, initialSort, initialQuery, canCreate, restore, emptyTitle, emptyText }: {
  projects: ProjectSummary[]; accountType: string; initialView: string; initialSort: string; initialQuery?: string; canCreate?: boolean; restore?: boolean; emptyTitle?: string; emptyText?: string;
}) {
  const [q, setQ] = useState(initialQuery ?? "");
  const [status, setStatus] = useState("all");
  const [client, setClient] = useState("all");
  const [category, setCategory] = useState("all");
  const [date, setDate] = useState("any");
  const [sort, setSort] = useState(initialSort);
  const [view, setView] = useState(initialView);
  const { run } = useRun();

  const clients = useMemo(() => [...new Set(projects.map((p) => p.clientName).filter(Boolean) as string[])].sort(), [projects]);
  const list = useMemo(() => {
    const term = q.trim().toLowerCase();
    const cutoff = date === "any" ? 0 : Date.now() - Number(date) * 86400000;
    const out = projects.filter((p) =>
      (!term || [p.name, p.clientName ?? "", p.description, p.category].some((s) => s.toLowerCase().includes(term))) &&
      (status === "all" || p.status === status) && (client === "all" || p.clientName === client) &&
      (category === "all" || p.category === category) && new Date(p.updatedAt).getTime() >= cutoff);
    const by: Record<string, (a: ProjectSummary, b: ProjectSummary) => number> = {
      updated: (a, b) => +new Date(b.lastActivity) - +new Date(a.lastActivity),
      created: (a, b) => +new Date(b.createdAt) - +new Date(a.createdAt),
      name: (a, b) => a.name.localeCompare(b.name),
      due: (a, b) => (a.dueDate ?? "9999").localeCompare(b.dueDate ?? "9999"),
      progress: (a, b) => b.progress - a.progress,
    };
    return out.sort(by[sort] ?? by.updated);
  }, [projects, q, status, client, category, date, sort]);

  const setV = (v: string) => { setView(v); run(() => setPreferences({ projectView: v })); };
  const setS = (v: string) => { setSort(v); run(() => setPreferences({ projectSort: v })); };
  const sel = "h-9 rounded-lg border border-line bg-white px-2.5 text-sm focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/20";
  const filtered = q || status !== "all" || client !== "all" || category !== "all" || date !== "any";

  const meta = (p: ProjectSummary) => (
    <>
      <div className="flex items-center gap-2 text-sm text-muted">
        <Avatar name={p.clientName ?? "?"} size={20} />
        <span className="truncate">{p.clientName ?? "No client"}{p.clientPending ? " (invited)" : ""}</span>
      </div>
    </>
  );

  return (
    <div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <div className="relative min-w-48 flex-1 sm:max-w-xs">
          <Search size={15} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-muted" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search projects or clients" aria-label="Search projects" className={cx(inputCls, "h-9 pl-8")} />
        </div>
        <select className={sel} value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Filter by status">
          <option value="all">All statuses</option>
          {STATUSES.filter((s) => restore ? s.value === "archived" : s.value !== "archived").map((s) => <option key={s.value} value={s.value}>{s.label}</option>)}
        </select>
        <select className={sel} value={client} onChange={(e) => setClient(e.target.value)} aria-label="Filter by client"><option value="all">All clients</option>{clients.map((c) => <option key={c}>{c}</option>)}</select>
        <select className={sel} value={category} onChange={(e) => setCategory(e.target.value)} aria-label="Filter by category"><option value="all">All categories</option>{CATEGORIES.map((c) => <option key={c}>{c}</option>)}</select>
        <select className={sel} value={date} onChange={(e) => setDate(e.target.value)} aria-label="Filter by date"><option value="any">Any time</option><option value="7">Updated last 7 days</option><option value="30">Last 30 days</option><option value="90">Last 90 days</option></select>
        <select className={cx(sel, "sm:ml-auto")} value={sort} onChange={(e) => setS(e.target.value)} aria-label="Sort projects">
          <option value="updated">Sort: Last activity</option><option value="created">Sort: Newest</option><option value="name">Sort: Name</option><option value="due">Sort: Deadline</option><option value="progress">Sort: Progress</option>
        </select>
        <div className="flex overflow-hidden rounded-lg border border-line bg-white" role="group" aria-label="View">
          <button onClick={() => setV("grid")} aria-pressed={view === "grid"} aria-label="Grid view" className={cx("p-2", view === "grid" ? "bg-soft text-accent" : "text-muted hover:bg-subtle")}><LayoutGrid size={16} /></button>
          <button onClick={() => setV("list")} aria-pressed={view === "list"} aria-label="List view" className={cx("border-l border-line p-2", view === "list" ? "bg-soft text-accent" : "text-muted hover:bg-subtle")}><List size={16} /></button>
        </div>
      </div>

      {list.length === 0 ? (
        <EmptyState icon={<FolderKanban size={18} />} title={filtered ? "No projects match your filters" : emptyTitle ?? "No projects yet"} text={filtered ? "Try clearing the search or filters." : emptyText}
          action={filtered ? <Button onClick={() => { setQ(""); setStatus("all"); setClient("all"); setCategory("all"); setDate("any"); }}>Clear filters</Button> : canCreate ? <Link href="/projects/new" className={btnCls("primary")}><Plus size={15} /> New project</Link> : undefined} />
      ) : view === "grid" ? (
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          {list.map((p) => (
            <div key={p.id} className="group overflow-hidden rounded-xl border border-line bg-white transition-shadow hover:shadow-md">
              <Link href={projectHref(accountType, p.id)}>
                <Thumb fileId={p.thumbnailFileId} name={p.name} className="aspect-[16/9] w-full border-b border-line" />
              </Link>
              <div className="space-y-3 p-4">
                <div className="flex items-start justify-between gap-2">
                  <Link href={projectHref(accountType, p.id)} className="min-w-0"><h3 className="truncate text-[15px] font-semibold group-hover:text-accent">{p.name}</h3></Link>
                  <StatusBadge status={p.status} />
                </div>
                {meta(p)}
                <div>
                  <div className="mb-1.5 flex justify-between text-xs text-muted"><span>{p.category}{p.latestVersion ? ` · V${p.latestVersion}` : ""}</span><span>{p.progress}%</span></div>
                  <ProgressBar value={p.progress} />
                </div>
                <div className="flex items-center justify-between text-xs">
                  <DueLabel due={p.dueDate} status={p.status} />
                  <span className="text-muted">Updated <Time date={p.lastActivity} /></span>
                </div>
                {restore && <Button size="sm" className="w-full" onClick={() => run(() => restoreProject(p.id), { success: "Project restored" })}><ArchiveRestore size={14} /> Restore</Button>}
              </div>
            </div>
          ))}
        </div>
      ) : (
        <div className="overflow-hidden rounded-xl border border-line bg-white">
          <div className="hidden grid-cols-[minmax(0,2.4fr)_minmax(0,1.3fr)_minmax(0,1fr)_minmax(0,1.2fr)_minmax(0,1fr)_minmax(0,0.9fr)] gap-4 border-b border-line bg-subtle/60 px-4 py-2.5 text-xs font-medium text-muted md:grid">
            <span>Project</span><span>Client</span><span>Status</span><span>Progress</span><span>Deadline</span><span>Updated</span>
          </div>
          {list.map((p) => (
            <div key={p.id} className="grid items-center gap-x-4 gap-y-2 border-b border-line px-4 py-3 last:border-0 hover:bg-bg md:grid-cols-[minmax(0,2.4fr)_minmax(0,1.3fr)_minmax(0,1fr)_minmax(0,1.2fr)_minmax(0,1fr)_minmax(0,0.9fr)]">
              <Link href={projectHref(accountType, p.id)} className="flex min-w-0 items-center gap-3">
                <Thumb fileId={p.thumbnailFileId} name={p.name} className="h-10 w-14 shrink-0 rounded-md border border-line" />
                <span className="min-w-0"><span className="block truncate text-sm font-medium">{p.name}</span><span className="block truncate text-xs text-muted">{p.category}{p.latestVersion ? ` · V${p.latestVersion}` : ""}</span></span>
              </Link>
              <div className="min-w-0 truncate text-sm">{p.clientName ?? <span className="text-muted">—</span>}</div>
              <div className="flex items-center gap-2"><StatusBadge status={p.status} />{restore && <Button size="sm" onClick={() => run(() => restoreProject(p.id), { success: "Project restored" })}>Restore</Button>}</div>
              <div className="flex items-center gap-2"><ProgressBar value={p.progress} /><span className="w-9 text-xs text-muted">{p.progress}%</span></div>
              <div className="text-sm"><DueLabel due={p.dueDate} status={p.status} /></div>
              <div className="text-xs text-muted"><Time date={p.lastActivity} /></div>
            </div>
          ))}
        </div>
      )}
      {projects.some((p) => p.isDemo) && <p className="mt-4 flex items-center gap-2 text-xs text-muted"><DemoBadge /> Projects marked as demo data were seeded for demonstration.</p>}
    </div>
  );
}
