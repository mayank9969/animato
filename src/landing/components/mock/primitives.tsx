import type { ReactNode } from "react";
import { cn } from "../../utils/cn";

export type Status = "review" | "approved" | "revisions" | "progress" | "pending" | "draft";

const statusStyles: Record<Status, { label: string; cls: string; dot: string }> = {
  review: { label: "In review", cls: "bg-warn-soft text-warn", dot: "bg-warn" },
  approved: { label: "Approved", cls: "bg-ok-soft text-ok", dot: "bg-ok" },
  revisions: { label: "Revisions requested", cls: "bg-rev-soft text-rev", dot: "bg-rev" },
  progress: { label: "In progress", cls: "bg-cobalt-soft text-cobalt", dot: "bg-cobalt" },
  pending: { label: "Awaiting approval", cls: "bg-warn-soft text-warn", dot: "bg-warn" },
  draft: { label: "Draft", cls: "bg-mist text-slate", dot: "bg-slate" },
};

export function StatusPill({ status, label, className }: { status: Status; label?: string; className?: string }) {
  const s = statusStyles[status];
  return (
    <span className={cn("inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-2 py-0.5 text-[11px] font-medium leading-[18px]", s.cls, className)}>
      <span className={cn("h-1.5 w-1.5 rounded-full", s.dot)} />
      {label ?? s.label}
    </span>
  );
}

const avatarTones = ["bg-[#dfe3fb] text-cobalt", "bg-[#e3efe8] text-ok", "bg-[#f5e8d3] text-warn", "bg-[#f3e1dc] text-rev", "bg-mist text-slate"];

export function Avatar({ name, size = 24, tone = 0, className }: { name: string; size?: number; tone?: number; className?: string }) {
  const initials = name
    .split(" ")
    .map((p) => p[0])
    .slice(0, 2)
    .join("");
  return (
    <span
      className={cn("inline-grid shrink-0 place-items-center rounded-full font-semibold", avatarTones[tone % avatarTones.length], className)}
      style={{ width: size, height: size, fontSize: Math.max(9, size * 0.38) }}
      aria-hidden="true"
    >
      {initials}
    </span>
  );
}

export function Progress({ value, tone = "cobalt", className }: { value: number; tone?: "cobalt" | "ok" | "warn"; className?: string }) {
  const color = tone === "ok" ? "bg-ok" : tone === "warn" ? "bg-warn" : "bg-cobalt";
  return (
    <div className={cn("h-1.5 w-full overflow-hidden rounded-full bg-mist", className)} role="progressbar" aria-valuenow={value} aria-valuemin={0} aria-valuemax={100}>
      <div className={cn("bar-grow h-full rounded-full", color)} style={{ width: `${value}%` }} />
    </div>
  );
}

/** Browser-style window frame used around product mockups. */
export function Frame({
  url,
  children,
  className,
  chrome = true,
}: {
  url?: string;
  children: ReactNode;
  className?: string;
  chrome?: boolean;
}) {
  return (
    <div className={cn("overflow-hidden rounded-xl border border-line bg-white shadow-frame", className)}>
      {chrome && (
        <div className="flex h-9 items-center gap-3 border-b border-line bg-paper px-3.5">
          <div className="flex gap-1.5" aria-hidden="true">
            <span className="h-2.5 w-2.5 rounded-full bg-line" />
            <span className="h-2.5 w-2.5 rounded-full bg-line" />
            <span className="h-2.5 w-2.5 rounded-full bg-line" />
          </div>
          {url && (
            <div className="mx-auto flex h-6 max-w-[320px] flex-1 items-center justify-center rounded-md bg-mist px-3 text-[11px] text-slate">
              <span className="truncate">{url}</span>
            </div>
          )}
          <div className="w-10 max-sm:hidden" />
        </div>
      )}
      {children}
    </div>
  );
}

export function MockLabel({ children, className }: { children: ReactNode; className?: string }) {
  return <p className={cn("text-[10px] font-medium uppercase tracking-[0.12em] text-slate", className)}>{children}</p>;
}
