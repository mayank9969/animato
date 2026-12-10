import { cn } from "../../utils/cn";
import { Icon, type IconName } from "../Icon";
import { LogoMark } from "../ui";
import { Avatar, Frame, MockLabel, Progress, StatusPill } from "./primitives";

const nav: { icon: IconName; label: string; badge?: number; active?: boolean }[] = [
  { icon: "home", label: "Overview" },
  { icon: "layers", label: "Projects", active: true },
  { icon: "chat", label: "Feedback", badge: 9 },
  { icon: "circleCheck", label: "Approvals", badge: 2 },
  { icon: "folder", label: "Files" },
  { icon: "chart", label: "Analytics" },
];

const stages = [
  { l: "Brief", s: "done" },
  { l: "Design", s: "done" },
  { l: "Build", s: "done" },
  { l: "Review", s: "current" },
  { l: "Launch", s: "todo" },
] as const;

const timeline: { icon: IconName; who: string; what: string; detail: string; time: string; tone: number }[] = [
  { icon: "chat", who: "Olivia Bennett", what: "commented on Homepage", detail: "“Could the hero headline be a touch larger on mobile?”", time: "12 min ago", tone: 0 },
  { icon: "upload", who: "Maya Hale", what: "uploaded Homepage_Design.fig", detail: "Version 3 · 24.8 MB", time: "1 hr ago", tone: 2 },
  { icon: "chat", who: "Liam Foster", what: "commented on Footer", detail: "“Footer links should match the sitemap.”", time: "3 hr ago", tone: 1 },
  { icon: "check", who: "Maya Hale", what: "resolved 3 comments", detail: "Navigation, spacing and colour tweaks", time: "Yesterday", tone: 2 },
  { icon: "circleCheck", who: "Olivia Bennett", what: "approved Brand guidelines", detail: "Version 2", time: "Mon", tone: 0 },
];

export function ShowcaseDashboard() {
  return (
    <Frame url="app.draftly.io/projects/aurora-studio" className="text-left">
      <div className="flex">
        <aside className="hidden w-[212px] shrink-0 flex-col border-r border-line bg-paper p-3 lg:flex">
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
          <MockLabel className="mt-6 px-2">Active projects</MockLabel>
          <ul className="mt-2 flex flex-col gap-0.5">
            {[
              ["Aurora Studio Website", "bg-warn"],
              ["Brand Identity Refresh", "bg-ok"],
              ["Kestrel Onboarding", "bg-cobalt"],
              ["Fieldnotes Packaging", "bg-rev"],
            ].map(([n, c], i) => (
              <li key={n} className={cn("flex items-center gap-2 truncate rounded-md px-2 py-1.5 text-xs", i === 0 ? "font-medium text-ink" : "text-slate")}>
                <span className={cn("h-1.5 w-1.5 shrink-0 rounded-full", c)} />
                <span className="truncate">{n}</span>
              </li>
            ))}
          </ul>
          <div className="mt-auto flex items-center gap-2 px-1 pt-8">
            <Avatar name="Maya Hale" size={26} tone={2} />
            <div>
              <p className="text-xs font-medium leading-tight">Maya Hale</p>
              <p className="text-[11px] leading-tight text-slate">Pro plan</p>
            </div>
          </div>
        </aside>

        <div className="grid min-w-0 flex-1 xl:grid-cols-[minmax(0,1fr)_260px]">
          <main className="min-w-0 p-4 sm:p-6">
            <p className="text-xs text-slate">
              Projects <span className="mx-1">/</span> <span className="text-ink">Aurora Studio Website</span>
            </p>
            <div className="mt-3 flex flex-wrap items-center justify-between gap-3">
              <div className="flex flex-wrap items-center gap-3">
                <h3 className="text-xl font-semibold tracking-tight sm:text-2xl">Aurora Studio Website</h3>
                <StatusPill status="review" />
              </div>
              <div className="flex gap-2">
                <div className="flex h-8 items-center gap-1.5 rounded-md border border-line bg-white px-3 text-xs font-medium">
                  <Icon name="link" size={14} /> Share preview
                </div>
                <div className="flex h-8 items-center gap-1.5 rounded-md bg-cobalt px-3 text-xs font-medium text-white">
                  <Icon name="circleCheck" size={14} /> Request approval
                </div>
              </div>
            </div>

            {/* stages */}
            <ol className="mt-5 grid grid-cols-5 gap-1.5 sm:gap-2" aria-label="Project stages">
              {stages.map((s) => (
                <li key={s.l}>
                  <div className={cn("h-1 rounded-full", s.s === "done" ? "bg-ok" : s.s === "current" ? "bg-cobalt" : "bg-line")} />
                  <p className={cn("mt-1.5 text-[11px] font-medium sm:text-xs", s.s === "todo" ? "text-slate" : "text-ink")}>
                    {s.l}
                    {s.s === "current" && <span className="ml-1 hidden text-cobalt sm:inline">· now</span>}
                  </p>
                </li>
              ))}
            </ol>

            {/* stats */}
            <div className="mt-5 grid grid-cols-2 gap-2.5 sm:grid-cols-4 sm:gap-3">
              <div className="rounded-lg border border-line p-3">
                <p className="text-xs text-slate">Progress</p>
                <p className="mt-1 text-2xl font-semibold leading-none tracking-tight">78%</p>
                <Progress value={78} className="mt-2.5" />
              </div>
              <div className="rounded-lg border border-line p-3">
                <p className="text-xs text-slate">Pending comments</p>
                <p className="mt-1 text-2xl font-semibold leading-none tracking-tight">4</p>
                <p className="mt-2 text-[11px] text-slate">2 new today</p>
              </div>
              <div className="rounded-lg border border-line p-3">
                <p className="text-xs text-slate">Revision round</p>
                <p className="mt-1 text-2xl font-semibold leading-none tracking-tight">2 of 3</p>
                <div className="mt-2.5 flex gap-1">
                  <span className="h-1.5 flex-1 rounded-full bg-ink" />
                  <span className="h-1.5 flex-1 rounded-full bg-ink" />
                  <span className="h-1.5 flex-1 rounded-full bg-line" />
                </div>
              </div>
              <div className="rounded-lg border border-line p-3">
                <p className="text-xs text-slate">Last activity</p>
                <p className="mt-1 text-2xl font-semibold leading-none tracking-tight">12 min</p>
                <p className="mt-2 text-[11px] text-slate">by Olivia Bennett</p>
              </div>
            </div>

            <div className="mt-5 grid gap-4 lg:grid-cols-[minmax(0,1.15fr)_minmax(0,1fr)]">
              {/* timeline */}
              <section className="rounded-lg border border-line p-4" aria-label="Activity timeline">
                <div className="flex items-center justify-between">
                  <h4 className="text-[13px] font-semibold">Activity</h4>
                  <span className="text-xs text-slate">Last 7 days</span>
                </div>
                <ol className="relative mt-4 flex flex-col gap-4">
                  <span aria-hidden="true" className="absolute bottom-2 left-[11px] top-2 w-px bg-line" />
                  {timeline.map((t, i) => (
                    <li key={t.time + t.what} className={cn("group relative flex gap-3", i > 3 && "max-lg:hidden")}>
                      <span className="relative z-10 grid h-6 w-6 shrink-0 place-items-center rounded-full border border-line bg-white text-slate transition-colors group-hover:border-cobalt group-hover:text-cobalt">
                        <Icon name={t.icon} size={12} stroke={2} />
                      </span>
                      <div className="min-w-0 flex-1">
                        <p className="text-[13px] leading-snug">
                          <span className="font-semibold">{t.who}</span> <span className="text-slate">{t.what}</span>
                        </p>
                        <p className="mt-0.5 truncate text-xs text-slate">{t.detail}</p>
                      </div>
                      <span className="shrink-0 text-[11px] text-slate">{t.time}</span>
                    </li>
                  ))}
                </ol>
              </section>

              <div className="flex flex-col gap-4">
                <section className="rounded-lg border border-line p-4" aria-label="Pending approvals">
                  <div className="flex items-center justify-between">
                    <h4 className="text-[13px] font-semibold">Pending approvals</h4>
                    <span className="rounded bg-warn-soft px-1.5 text-[11px] font-medium text-warn">2</span>
                  </div>
                  <ul className="mt-3 flex flex-col gap-2">
                    {[
                      ["Homepage design", "v3 · due Fri"],
                      ["Mobile navigation", "v2 · due Tue"],
                    ].map(([n, m]) => (
                      <li key={n} className="flex items-center gap-3 rounded-md bg-paper px-3 py-2 transition-colors hover:bg-mist">
                        <Icon name="clock" size={15} className="text-warn" />
                        <div className="min-w-0 flex-1">
                          <p className="truncate text-[13px] font-medium">{n}</p>
                          <p className="text-[11px] text-slate">Awaiting Olivia · {m}</p>
                        </div>
                        <Icon name="arrow" size={14} className="text-slate" />
                      </li>
                    ))}
                  </ul>
                </section>

                <section className="rounded-lg border border-line p-4" aria-label="Recent comments">
                  <div className="flex items-center justify-between">
                    <h4 className="text-[13px] font-semibold">Recent comments</h4>
                    <span className="text-xs font-medium text-cobalt">View all</span>
                  </div>
                  <ul className="mt-3 flex flex-col gap-3">
                    {[
                      ["Olivia Bennett", "Try the CTA in the darker blue?", "1 hr", 0],
                      ["Liam Foster", "Use the updated team photo.", "3 hr", 2],
                    ].map(([w, t, ti, tone]) => (
                      <li key={t as string} className="flex gap-2.5">
                        <Avatar name={w as string} size={24} tone={tone as number} />
                        <div className="min-w-0">
                          <p className="text-xs">
                            <span className="font-semibold">{w}</span> <span className="text-slate">· {ti}</span>
                          </p>
                          <p className="mt-0.5 text-[13px] leading-snug">{t}</p>
                        </div>
                      </li>
                    ))}
                  </ul>
                </section>
              </div>
            </div>
          </main>

          {/* client info */}
          <aside className="border-t border-line bg-paper p-4 sm:p-6 xl:border-l xl:border-t-0 xl:p-5">
            <MockLabel>Client</MockLabel>
            <div className="mt-3 flex items-center gap-3 xl:flex-col xl:items-start">
              <Avatar name="Olivia Bennett" size={44} tone={0} />
              <div>
                <p className="text-[15px] font-semibold leading-tight">Olivia Bennett</p>
                <p className="mt-0.5 text-xs text-slate">Creative Director, Aurora Studio</p>
              </div>
            </div>
            <dl className="mt-4 grid grid-cols-2 gap-x-4 gap-y-3 text-xs xl:grid-cols-1">
              {[
                ["Email", "olivia@aurorastudio.co"],
                ["Local time", "9:42 AM · GMT−5"],
                ["Typically replies", "Within 3 hours"],
                ["Kick-off", "4 Mar"],
                ["Due date", "18 Apr"],
              ].map(([k, v]) => (
                <div key={k} className="min-w-0 border-t border-line pt-2.5">
                  <dt className="text-slate">{k}</dt>
                  <dd className="mt-0.5 truncate font-medium text-ink">{v}</dd>
                </div>
              ))}
            </dl>
            <MockLabel className="mt-5">Team on this project</MockLabel>
            <div className="mt-2.5 flex -space-x-1.5">
              {["Maya Hale", "Liam Foster", "Olivia Bennett"].map((n, i) => (
                <Avatar key={n} name={n} size={26} tone={[2, 1, 0][i]} className="ring-2 ring-paper" />
              ))}
            </div>
          </aside>
        </div>
      </div>
    </Frame>
  );
}
