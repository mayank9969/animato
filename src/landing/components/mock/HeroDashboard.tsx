import { useState } from "react";
import { cn } from "../../utils/cn";
import { Icon, type IconName } from "../Icon";
import { LogoMark } from "../ui";
import { Avatar, Frame, MockLabel, Progress, StatusPill, type Status } from "./primitives";

type Comment = { who: string; text: string; time: string; pin: number; tone: number };
type Project = {
  name: string;
  client: string;
  status: Status;
  progress: number;
  pending: number;
  last: string;
  comments: Comment[];
};

const projects: Project[] = [
  {
    name: "Aurora Studio Website",
    client: "Olivia Bennett",
    status: "review",
    progress: 78,
    pending: 4,
    last: "12 minutes ago",
    comments: [
      { who: "Olivia Bennett", text: "Could the hero headline be a touch larger on mobile?", time: "12 min ago", pin: 1, tone: 0 },
      { who: "Olivia Bennett", text: "Love the new palette. Can we try the CTA in the darker blue?", time: "1 hr ago", pin: 2, tone: 0 },
      { who: "Liam Foster", text: "Footer links should match the sitemap we shared.", time: "3 hr ago", pin: 3, tone: 2 },
      { who: "Olivia Bennett", text: "Please swap the team photo for the updated one.", time: "Yesterday", pin: 4, tone: 0 },
    ],
  },
  { name: "Brand Identity Refresh", client: "Marcus Reed", status: "approved", progress: 100, pending: 0, last: "2 days ago", comments: [] },
  {
    name: "Kestrel Onboarding Flow",
    client: "Sana Iqbal",
    status: "progress",
    progress: 42,
    pending: 2,
    last: "3 hours ago",
    comments: [
      { who: "Sana Iqbal", text: "Step 2 feels long. Can we split the form in two?", time: "3 hr ago", pin: 1, tone: 1 },
      { who: "Sana Iqbal", text: "The progress dots are great. Keep them.", time: "5 hr ago", pin: 2, tone: 1 },
    ],
  },
  {
    name: "Fieldnotes Packaging",
    client: "Tom Alvarez",
    status: "revisions",
    progress: 64,
    pending: 3,
    last: "Yesterday",
    comments: [
      { who: "Tom Alvarez", text: "The kraft tone reads too orange on screen.", time: "Yesterday", pin: 1, tone: 3 },
      { who: "Tom Alvarez", text: "Can the logo sit 4mm lower on the box lid?", time: "Yesterday", pin: 2, tone: 3 },
      { who: "Tom Alvarez", text: "Add the recycling icon to the back panel.", time: "2 days ago", pin: 3, tone: 3 },
    ],
  },
];

const nav: { icon: IconName; label: string; badge?: number; active?: boolean }[] = [
  { icon: "home", label: "Overview" },
  { icon: "layers", label: "Projects", active: true },
  { icon: "chat", label: "Feedback", badge: 4 },
  { icon: "circleCheck", label: "Approvals", badge: 2 },
  { icon: "folder", label: "Files" },
  { icon: "users", label: "Clients" },
];

export function HeroDashboard() {
  const [sel, setSel] = useState(0);
  const p = projects[sel];

  return (
    <Frame url="app.draftly.io/projects" className="text-left">
      <div className="flex">
        {/* Sidebar */}
        <aside className="hidden w-[200px] shrink-0 flex-col border-r border-line bg-paper p-3 md:flex">
          <div className="flex items-center gap-2 rounded-lg px-2 py-1.5">
            <LogoMark size={22} />
            <span className="text-[13px] font-semibold">Hale Studio</span>
            <Icon name="chevronDown" size={14} className="ml-auto text-slate" />
          </div>
          <nav className="mt-4 flex flex-col gap-0.5" aria-label="Mock workspace navigation">
            {nav.map((n) => (
              <div
                key={n.label}
                className={cn(
                  "flex items-center gap-2.5 rounded-md px-2 py-1.5 text-[13px] font-medium transition-colors",
                  n.active ? "bg-white text-ink shadow-[0_0_0_1px_var(--color-line)]" : "text-slate hover:bg-mist hover:text-ink"
                )}
              >
                <Icon name={n.icon} size={16} className={n.active ? "text-cobalt" : ""} />
                {n.label}
                {n.badge && <span className="ml-auto rounded bg-mist px-1.5 text-[11px] text-slate">{n.badge}</span>}
              </div>
            ))}
          </nav>
          <div className="mt-auto pt-8">
            <div className="rounded-lg border border-line bg-white p-3">
              <MockLabel>This week</MockLabel>
              <p className="mt-1.5 text-[13px] font-semibold">9 comments resolved</p>
              <Progress value={72} className="mt-2" />
            </div>
            <div className="mt-3 flex items-center gap-2 px-1">
              <Avatar name="Maya Hale" size={24} tone={2} />
              <span className="text-xs font-medium">Maya Hale</span>
            </div>
          </div>
        </aside>

        {/* Main */}
        <main className="min-w-0 flex-1 p-4 sm:p-5">
          <div className="flex items-center justify-between gap-3">
            <div>
              <h3 className="text-[17px] font-semibold tracking-tight">Projects</h3>
              <p className="text-xs text-slate">4 active · 1 awaiting approval</p>
            </div>
            <div className="flex items-center gap-2">
              <div className="hidden h-8 w-36 items-center gap-2 rounded-md border border-line px-2.5 text-xs text-slate sm:flex">
                <Icon name="search" size={14} /> Search
              </div>
              <div className="flex h-8 items-center gap-1.5 rounded-md bg-ink px-3 text-xs font-medium text-white">
                <Icon name="plus" size={14} /> New project
              </div>
            </div>
          </div>

          <div className="mt-4 grid grid-cols-3 gap-2 sm:gap-3">
            {[
              { l: "Pending comments", v: "9", s: "across 3 projects" },
              { l: "Awaiting approval", v: "1", s: "Aurora Studio" },
              { l: "Approved this month", v: "6", s: "+2 vs last month" },
            ].map((s) => (
              <div key={s.l} className="rounded-lg border border-line p-2.5 sm:p-3">
                <p className="truncate text-[11px] text-slate sm:text-xs">{s.l}</p>
                <p className="mt-1 text-xl font-semibold leading-none tracking-tight sm:text-2xl">{s.v}</p>
                <p className="mt-1.5 hidden truncate text-[11px] text-slate sm:block">{s.s}</p>
              </div>
            ))}
          </div>

          <div className="mt-4 overflow-hidden rounded-lg border border-line">
            <div className="hidden grid-cols-[minmax(0,1.4fr)_140px_minmax(70px,.8fr)] items-center gap-4 border-b border-line bg-paper px-3.5 py-2 xl:grid-cols-[minmax(0,1.5fr)_140px_minmax(90px,1fr)_92px] md:grid">
              <MockLabel>Project</MockLabel>
              <MockLabel>Status</MockLabel>
              <MockLabel>Progress</MockLabel>
              <MockLabel className="hidden xl:block">Activity</MockLabel>
            </div>
            <ul>
              {projects.map((r, i) => (
                <li key={r.name} className="border-b border-line last:border-b-0">
                  <button
                    onClick={() => setSel(i)}
                    aria-pressed={sel === i}
                    className={cn(
                      "relative grid w-full grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 gap-y-2.5 px-3.5 py-3 text-left transition-colors md:grid-cols-[minmax(0,1.4fr)_140px_minmax(70px,.8fr)] xl:grid-cols-[minmax(0,1.5fr)_140px_minmax(90px,1fr)_92px]",
                      sel === i ? "bg-cobalt-soft/60" : "hover:bg-paper"
                    )}
                  >
                    {sel === i && <span className="absolute inset-y-0 left-0 w-0.5 bg-cobalt" />}
                    <div className="flex min-w-0 items-center gap-2.5">
                      <Avatar name={r.client} size={26} tone={i} />
                      <div className="min-w-0">
                        <p className="truncate text-[13px] font-semibold">{r.name}</p>
                        <p className="truncate text-xs text-slate">{r.client}</p>
                      </div>
                    </div>
                    <StatusPill status={r.status} className="justify-self-end md:justify-self-start" />
                    <div className="col-span-2 flex items-center gap-2.5 md:col-span-1">
                      <Progress value={r.progress} tone={r.progress === 100 ? "ok" : "cobalt"} />
                      <span className="w-8 shrink-0 text-right text-xs font-medium tabular-nums">{r.progress}%</span>
                    </div>
                    <span className="hidden truncate text-xs text-slate xl:block">{r.last}</span>
                  </button>
                </li>
              ))}
            </ul>
          </div>
          <div className="mt-4 rounded-lg border border-line p-3.5">
            <div className="flex items-center justify-between">
              <p className="text-[13px] font-semibold">Recent activity</p>
              <span className="text-xs text-slate">Today</span>
            </div>
            <ul className="mt-3 flex flex-col gap-2.5">
              {[
                ["Olivia Bennett", "commented on Aurora Studio Website", "12 min ago", 0],
                ["Sana Iqbal", "requested a change on Kestrel Onboarding", "3 hr ago", 1],
                ["Marcus Reed", "approved Brand Identity Refresh", "2 days ago", 2],
              ].map(([w, t, ti, tone]) => (
                <li key={t as string} className="flex items-center gap-2.5 text-xs">
                  <Avatar name={w as string} size={20} tone={tone as number} />
                  <span className="min-w-0 flex-1 truncate">
                    <span className="font-semibold">{w}</span> <span className="text-slate">{t}</span>
                  </span>
                  <span className="hidden shrink-0 text-[11px] text-slate sm:block">{ti}</span>
                </li>
              ))}
            </ul>
          </div>
        </main>

        {/* Comment panel */}
        <aside className="hidden w-[290px] shrink-0 flex-col border-l border-line bg-paper lg:flex">
          <CommentPanel p={p} />
        </aside>
      </div>
      {/* stacked panel on small screens */}
      <div className="border-t border-line bg-paper lg:hidden">
        <CommentPanel p={p} compact />
      </div>
    </Frame>
  );
}

function CommentPanel({ p, compact }: { p: Project; compact?: boolean }) {
  return (
    <div className="flex h-full flex-col p-4">
      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <MockLabel>Selected project</MockLabel>
          <p className="mt-1 truncate text-sm font-semibold">{p.name}</p>
          <p className="text-xs text-slate">Last activity {p.last}</p>
        </div>
        <StatusPill status={p.status} />
      </div>

      <div className="mt-4 flex items-center justify-between">
        <p className="text-xs font-semibold">Pending feedback</p>
        <span className="rounded bg-white px-1.5 py-0.5 text-[11px] font-medium text-slate shadow-[0_0_0_1px_var(--color-line)]">{p.pending}</span>
      </div>

      {p.comments.length === 0 ? (
        <div className="mt-3 rounded-lg border border-line bg-white p-4">
          <span className="grid h-8 w-8 place-items-center rounded-full bg-ok-soft text-ok">
            <Icon name="check" size={16} stroke={2.2} />
          </span>
          <p className="mt-3 text-[13px] font-semibold">All feedback resolved</p>
          <p className="mt-1 text-xs leading-relaxed text-slate">Approved by {p.client}. Final files were delivered {p.last}.</p>
        </div>
      ) : (
        <ul className="mt-3 flex flex-col gap-2">
          {p.comments.map((c, i) => (
            <li
              key={c.pin + c.text}
              className={cn(
                "rounded-lg border border-line bg-white p-3 transition-colors hover:border-cobalt/40",
                (compact ? i > 1 : i > 2) && "hidden"
              )}
            >
              <div className="flex items-center gap-2">
                <Avatar name={c.who} size={20} tone={c.tone} />
                <span className="text-xs font-medium">{c.who}</span>
                <span className="ml-auto text-[11px] text-slate">{c.time}</span>
              </div>
              <p className="mt-2 text-[13px] leading-snug text-ink">{c.text}</p>
              <div className="mt-2 flex items-center gap-1.5 text-[11px] text-slate">
                <span className="grid h-4 w-4 place-items-center rounded-full bg-cobalt text-[9px] font-semibold text-white">{c.pin}</span>
                Homepage · Pin {c.pin}
              </div>
            </li>
          ))}
        </ul>
      )}

      <div className="mt-auto pt-4">
        <div className="flex h-9 items-center justify-between rounded-lg border border-line bg-white pl-3 pr-1.5 text-xs text-slate">
          Reply to {p.client.split(" ")[0]}…
          <span className="grid h-6 w-6 place-items-center rounded-md bg-cobalt text-white">
            <Icon name="send" size={13} />
          </span>
        </div>
      </div>
    </div>
  );
}
