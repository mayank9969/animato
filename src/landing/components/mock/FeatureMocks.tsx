import { useState } from "react";
import { cn } from "../../utils/cn";
import { Icon, type IconName } from "../Icon";
import { Avatar, Frame, Progress, StatusPill, type Status } from "./primitives";

/* ---------- 01 Visual feedback ---------- */

const pins = [
  { id: 1, top: "27%", left: "60%", who: "Olivia Bennett", text: "Could this headline be a touch larger on mobile?", time: "12 min ago", tone: 0 },
  { id: 2, top: "62%", left: "26%", who: "Olivia Bennett", text: "Try the CTA in the darker blue?", time: "1 hr ago", tone: 0 },
  { id: 3, top: "76%", left: "74%", who: "Liam Foster", text: "Use the updated team photo here.", time: "3 hr ago", tone: 2 },
];

export function FeedbackMock() {
  const [active, setActive] = useState(1);
  return (
    <Frame url="preview.draftly.io/aurora-studio">
      <div className="grid sm:grid-cols-[minmax(0,1fr)_210px]">
        <div className="relative min-h-[300px] overflow-hidden bg-white p-4 sm:min-h-[360px]">
          {/* mock website under review */}
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-1.5">
              <span className="h-4 w-4 rounded bg-ink" />
              <span className="text-[11px] font-bold tracking-tight">Aurora</span>
            </div>
            <div className="flex items-center gap-3" aria-hidden="true">
              <span className="h-1 w-8 rounded bg-line" />
              <span className="h-1 w-8 rounded bg-line" />
              <span className="hidden h-1 w-8 rounded bg-line sm:block" />
              <span className="h-5 w-12 rounded-full bg-ink" />
            </div>
          </div>
          <h4 className="mt-8 max-w-[260px] text-[26px] font-bold leading-[1.05] tracking-tight sm:text-[30px]">Design that moves people.</h4>
          <div className="mt-3 flex flex-col gap-1.5" aria-hidden="true">
            <span className="h-1.5 w-[70%] rounded bg-line" />
            <span className="h-1.5 w-[52%] rounded bg-line" />
          </div>
          <span className="mt-5 inline-flex h-7 items-center rounded-md bg-cobalt px-3 text-[11px] font-medium text-white">Book a call</span>
          <div className="mt-6 grid grid-cols-3 gap-2" aria-hidden="true">
            <span className="h-16 rounded-lg bg-mist" />
            <span className="h-16 rounded-lg bg-[#e6e8f7]" />
            <span className="h-16 rounded-lg bg-mist" />
          </div>

          {pins.map((p) => (
            <button
              key={p.id}
              onClick={() => setActive(p.id)}
              aria-label={`Comment ${p.id} from ${p.who}`}
              aria-pressed={active === p.id}
              className={cn(
                "absolute grid h-6 w-6 -translate-x-1/2 -translate-y-1/2 place-items-center rounded-full rounded-bl-none text-[11px] font-semibold text-white shadow-card transition-all duration-200",
                active === p.id ? "pin-pulse z-10 scale-110 bg-cobalt" : "bg-ink hover:scale-110"
              )}
              style={{ top: p.top, left: p.left }}
            >
              {p.id}
            </button>
          ))}
        </div>

        <div className="border-t border-line bg-paper p-3 sm:border-l sm:border-t-0">
          <div className="flex items-center justify-between px-1 pb-2">
            <p className="text-xs font-semibold">Comments</p>
            <span className="text-[11px] text-slate">3 open</span>
          </div>
          <ul className="flex flex-col gap-2">
            {pins.map((p) => (
              <li key={p.id}>
                <button
                  onClick={() => setActive(p.id)}
                  className={cn(
                    "w-full rounded-lg border bg-white p-2.5 text-left transition-all duration-200",
                    active === p.id ? "border-cobalt shadow-[0_0_0_3px_rgba(64,85,232,0.08)]" : "border-line hover:border-ink/20"
                  )}
                >
                  <span className="flex items-center gap-1.5">
                    <span className={cn("grid h-4 w-4 place-items-center rounded-full text-[9px] font-semibold text-white", active === p.id ? "bg-cobalt" : "bg-ink")}>{p.id}</span>
                    <span className="text-[11px] font-medium">{p.who.split(" ")[0]}</span>
                    <span className="ml-auto text-[10px] text-slate">{p.time}</span>
                  </span>
                  <span className="mt-1.5 block text-xs leading-snug">{p.text}</span>
                </button>
              </li>
            ))}
          </ul>
          <div className="mt-3 flex h-8 items-center rounded-lg border border-line bg-white px-2.5 text-xs text-slate">Add a comment…</div>
        </div>
      </div>
    </Frame>
  );
}

/* ---------- 02 Project tracking ---------- */

type Row = { name: string; client: string; status: Status; progress: number; round: number };
const rows: Row[] = [
  { name: "Aurora Studio Website", client: "Olivia Bennett", status: "review", progress: 78, round: 2 },
  { name: "Brand Identity Refresh", client: "Marcus Reed", status: "approved", progress: 100, round: 3 },
  { name: "Kestrel Onboarding Flow", client: "Sana Iqbal", status: "progress", progress: 42, round: 1 },
  { name: "Fieldnotes Packaging", client: "Tom Alvarez", status: "revisions", progress: 64, round: 2 },
  { name: "Harbor & Pine Menu", client: "Elena Costa", status: "review", progress: 88, round: 1 },
];
const filters: { label: string; value: Status | "all" }[] = [
  { label: "All", value: "all" },
  { label: "In review", value: "review" },
  { label: "Approved", value: "approved" },
  { label: "Revisions", value: "revisions" },
];

export function TrackingMock() {
  const [f, setF] = useState<Status | "all">("all");
  const list = rows.filter((r) => f === "all" || r.status === f);
  return (
    <Frame url="app.draftly.io/projects">
      <div className="p-4 sm:p-5">
        <div className="flex items-center justify-between gap-3">
          <div>
            <p className="text-[15px] font-semibold tracking-tight">Projects</p>
            <p className="text-xs text-slate">5 active this month</p>
          </div>
          <div role="tablist" aria-label="Filter projects" className="no-scrollbar flex gap-0.5 overflow-x-auto rounded-lg bg-mist p-0.5">
            {filters.map((x) => (
              <button
                key={x.value}
                role="tab"
                aria-selected={f === x.value}
                onClick={() => setF(x.value)}
                className={cn(
                  "whitespace-nowrap rounded-md px-2.5 py-1 text-xs font-medium transition-all duration-200",
                  f === x.value ? "bg-white text-ink shadow-[0_0_0_1px_var(--color-line)]" : "text-slate hover:text-ink"
                )}
              >
                {x.label}
              </button>
            ))}
          </div>
        </div>

        <ul className="mt-4 min-h-[320px] divide-y divide-line rounded-lg border border-line">
          {list.map((r) => (
            <li key={r.name} className="landing-fade-in grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-3 gap-y-2 px-3 py-3 transition-colors hover:bg-paper sm:grid-cols-[minmax(0,1fr)_auto_84px]">
              <div className="flex min-w-0 items-center gap-2.5">
                <Avatar name={r.client} size={26} tone={rows.indexOf(r)} />
                <div className="min-w-0">
                  <p className="truncate text-[13px] font-semibold">{r.name}</p>
                  <p className="truncate text-xs text-slate">{r.client}</p>
                </div>
              </div>
              <StatusPill status={r.status} />
              <div className="col-span-2 flex flex-col gap-1.5 sm:col-span-1">
                <div className="flex items-center gap-2">
                  <Progress value={r.progress} tone={r.progress === 100 ? "ok" : "cobalt"} />
                  <span className="w-8 text-right text-xs font-medium tabular-nums">{r.progress}%</span>
                </div>
                <div className="flex items-center gap-1" aria-label={`Revision round ${r.round} of 3`}>
                  {[1, 2, 3].map((n) => (
                    <span key={n} className={cn("h-1 flex-1 rounded-full", n <= r.round ? "bg-ink" : "bg-line")} />
                  ))}
                  <span className="ml-1 whitespace-nowrap text-[10px] text-slate">R{r.round}/3</span>
                </div>
              </div>
            </li>
          ))}
        </ul>
      </div>
    </Frame>
  );
}

/* ---------- 03 File sharing ---------- */

type FileItem = { name: string; ext: string; size: string; who: string; time: string; cat: "Design" | "Documents" | "Assets"; v?: string; color: string };
const files: FileItem[] = [
  { name: "Homepage_Design.fig", ext: "FIG", size: "24.8 MB", who: "Maya", time: "Today", cat: "Design", v: "v3", color: "bg-[#ece8fb] text-[#6a4fd8]" },
  { name: "Brand_Guidelines.pdf", ext: "PDF", size: "6.2 MB", who: "Maya", time: "Yesterday", cat: "Documents", v: "v2", color: "bg-rev-soft text-rev" },
  { name: "Hero_Illustration.svg", ext: "SVG", size: "380 KB", who: "Olivia", time: "Mon", cat: "Assets", color: "bg-warn-soft text-warn" },
  { name: "Content_Brief.docx", ext: "DOC", size: "92 KB", who: "Olivia", time: "Mon", cat: "Documents", color: "bg-cobalt-soft text-cobalt" },
  { name: "Logo_Pack.zip", ext: "ZIP", size: "14.1 MB", who: "Maya", time: "Last week", cat: "Assets", v: "v1", color: "bg-mist text-slate" },
];
const cats = ["All", "Design", "Documents", "Assets"] as const;

export function FilesMock() {
  const [cat, setCat] = useState<(typeof cats)[number]>("All");
  const list = files.filter((f) => cat === "All" || f.cat === cat);
  return (
    <Frame url="app.draftly.io/aurora-studio/files">
      <div className="p-4 sm:p-5">
        <div className="flex items-center justify-between gap-3">
          <div className="flex min-w-0 items-center gap-2">
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-lg bg-mist text-ink">
              <Icon name="folder" size={16} />
            </span>
            <div className="min-w-0">
              <p className="truncate text-[15px] font-semibold tracking-tight">Aurora Studio Website</p>
              <p className="text-xs text-slate">{files.length} files · shared with Olivia</p>
            </div>
          </div>
          <div className="flex h-8 shrink-0 items-center gap-1.5 rounded-md bg-ink px-3 text-xs font-medium text-white">
            <Icon name="upload" size={14} /> <span className="max-sm:hidden">Upload</span>
          </div>
        </div>

        <div role="tablist" aria-label="File categories" className="mt-4 flex gap-4 border-b border-line">
          {cats.map((c) => (
            <button
              key={c}
              role="tab"
              aria-selected={cat === c}
              onClick={() => setCat(c)}
              className={cn(
                "relative -mb-px border-b-2 pb-2 text-xs font-medium transition-colors",
                cat === c ? "border-cobalt text-ink" : "border-transparent text-slate hover:text-ink"
              )}
            >
              {c}
            </button>
          ))}
        </div>

        <ul className="mt-2 min-h-[260px]">
          {list.map((f) => (
            <li key={f.name} className="landing-fade-in group flex items-center gap-3 rounded-lg px-2 py-2.5 transition-colors hover:bg-paper">
              <span className={cn("grid h-9 w-9 shrink-0 place-items-center rounded-lg text-[10px] font-bold tracking-wide", f.color)}>{f.ext}</span>
              <div className="min-w-0 flex-1">
                <p className="truncate text-[13px] font-medium">{f.name}</p>
                <p className="truncate text-xs text-slate">
                  {f.size} · {f.who} · {f.time}
                </p>
              </div>
              {f.v && <span className="rounded bg-mist px-1.5 py-0.5 text-[11px] font-medium text-slate">{f.v}</span>}
              <span className="grid h-7 w-7 place-items-center rounded-md border border-line bg-white text-slate opacity-0 transition-opacity duration-150 group-hover:opacity-100 max-sm:opacity-100">
                <Icon name="download" size={14} />
              </span>
            </li>
          ))}
        </ul>

        <div className="mt-3 border-t border-line pt-3">
          <div className="flex items-center justify-between text-[11px] text-slate">
            <span>Workspace storage</span>
            <span>2.4 GB of 50 GB</span>
          </div>
          <Progress value={5} className="mt-1.5" />
        </div>
      </div>
    </Frame>
  );
}

/* ---------- 04 Client approvals ---------- */

type Decision = "pending" | "approved" | "revisions";
const initial: { name: string; meta: string; icon: IconName; state: Decision; note?: string }[] = [
  { name: "Homepage design", meta: "Version 3 · submitted today", icon: "image", state: "pending" },
  { name: "Brand guidelines", meta: "Version 2 · submitted Mon", icon: "file", state: "approved" },
  { name: "Pricing page layout", meta: "Version 1 · submitted Fri", icon: "layers", state: "revisions", note: "“Please add a yearly billing option to the toggle.”" },
];
const stateStatus: Record<Decision, Status> = { pending: "pending", approved: "approved", revisions: "revisions" };

export function ApprovalMock() {
  const [items, setItems] = useState(initial);
  const set = (i: number, state: Decision) => setItems((cur) => cur.map((x, j) => (j === i ? { ...x, state } : x)));
  const count = (s: Decision) => items.filter((x) => x.state === s).length;
  const changed = items.some((x, i) => x.state !== initial[i].state);

  return (
    <Frame url="review.draftly.io/aurora-studio">
      <div className="p-4 sm:p-5">
        <div className="flex items-center gap-3">
          <Avatar name="Olivia Bennett" size={32} tone={0} />
          <div className="min-w-0">
            <p className="text-[15px] font-semibold tracking-tight">Review deliverables</p>
            <p className="truncate text-xs text-slate">Hi Olivia — 3 items are ready for your decision</p>
          </div>
        </div>

        <div className="mt-4 grid grid-cols-3 divide-x divide-line rounded-lg border border-line text-center">
          {(
            [
              ["Pending", count("pending"), "text-warn"],
              ["Approved", count("approved"), "text-ok"],
              ["Revisions", count("revisions"), "text-rev"],
            ] as const
          ).map(([l, n, c]) => (
            <div key={l} className="py-2.5">
              <p className={cn("text-xl font-semibold leading-none tabular-nums transition-colors", c)}>{n}</p>
              <p className="mt-1 text-[11px] text-slate">{l}</p>
            </div>
          ))}
        </div>

        <ul className="mt-3 flex flex-col gap-2.5">
          {items.map((it, i) => (
            <li key={it.name} className="rounded-lg border border-line p-3 transition-colors hover:border-ink/20">
              <div className="flex items-center gap-3">
                <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-mist text-slate">
                  <Icon name={it.icon} size={16} />
                </span>
                <div className="min-w-0 flex-1">
                  <p className="truncate text-[13px] font-semibold">{it.name}</p>
                  <p className="truncate text-xs text-slate">{it.meta}</p>
                </div>
                <StatusPill status={stateStatus[it.state]} label={it.state === "pending" ? "Pending" : it.state === "approved" ? "Approved" : "Revisions requested"} className="max-sm:hidden" />
              </div>
              <div className="mt-2.5 sm:hidden">
                <StatusPill status={stateStatus[it.state]} label={it.state === "pending" ? "Pending" : it.state === "approved" ? "Approved" : "Revisions requested"} />
              </div>

              {it.state === "pending" && (
                <div className="landing-fade-in mt-3 flex gap-2">
                  <button
                    onClick={() => set(i, "approved")}
                    className="flex h-8 flex-1 items-center justify-center gap-1.5 rounded-md bg-cobalt text-xs font-medium text-white transition-colors hover:bg-cobalt-dark"
                  >
                    <Icon name="check" size={14} stroke={2.2} /> Approve
                  </button>
                  <button
                    onClick={() => set(i, "revisions")}
                    className="flex h-8 flex-1 items-center justify-center gap-1.5 rounded-md border border-line bg-white text-xs font-medium transition-colors hover:border-ink/30"
                  >
                    <Icon name="refresh" size={14} /> Request changes
                  </button>
                </div>
              )}
              {it.state === "approved" && (
                <p className="landing-fade-in mt-2.5 flex items-center justify-between text-xs text-slate">
                  <span>Signed off by Olivia Bennett</span>
                  <button onClick={() => set(i, "pending")} className="font-medium text-cobalt hover:underline">
                    Undo
                  </button>
                </p>
              )}
              {it.state === "revisions" && (
                <div className="landing-fade-in mt-2.5 rounded-md bg-rev-soft/60 px-2.5 py-2 text-xs text-ink">
                  <p className="leading-snug">{it.note ?? "“Changes requested — see comments on the preview.”"}</p>
                  <button onClick={() => set(i, "pending")} className="mt-1 font-medium text-cobalt hover:underline">
                    Undo
                  </button>
                </div>
              )}
            </li>
          ))}
        </ul>
        <div className="mt-3 flex h-4 items-center justify-between text-[11px] text-slate">
          <span>Interactive preview — try approving an item.</span>
          {changed && (
            <button onClick={() => setItems(initial)} className="font-medium text-cobalt hover:underline">
              Reset
            </button>
          )}
        </div>
      </div>
    </Frame>
  );
}
