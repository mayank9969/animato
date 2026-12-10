export const STATUSES = [
  { value: "planning", label: "Planning", tone: "neutral" },
  { value: "in_progress", label: "In progress", tone: "accent" },
  { value: "in_review", label: "In review", tone: "warning" },
  { value: "revision_required", label: "Revision required", tone: "danger" },
  { value: "approved", label: "Approved", tone: "success" },
  { value: "completed", label: "Completed", tone: "success" },
  { value: "archived", label: "Archived", tone: "neutral" },
] as const;

export type ProjectStatus = (typeof STATUSES)[number]["value"];
export const ACTIVE_STATUSES: string[] = ["planning", "in_progress", "in_review", "revision_required"];
export const DONE_STATUSES: string[] = ["approved", "completed"];

export const CATEGORIES = [
  "Web design",
  "Web development",
  "UI/UX design",
  "Branding",
  "Graphic design",
  "E-commerce",
  "Illustration",
  "Other",
];

export const ROLE_LABEL: Record<string, string> = {
  owner: "Owner",
  admin: "Admin",
  creator: "Creator",
  client: "Client",
};

export const REVISION_STATUS: Record<string, { label: string; tone: string }> = {
  shared: { label: "Shared", tone: "accent" },
  in_review: { label: "In review", tone: "warning" },
  changes_requested: { label: "Changes requested", tone: "danger" },
  approved: { label: "Approved", tone: "success" },
  superseded: { label: "Superseded", tone: "neutral" },
};

export function statusMeta(value: string) {
  return STATUSES.find((s) => s.value === value) ?? STATUSES[0];
}

export function projectHref(accountType: string, projectId: string, params?: Record<string, string | null | undefined>) {
  const base = accountType === "client" ? `/portal/projects/${projectId}` : `/projects/${projectId}`;
  const q = new URLSearchParams();
  for (const [k, v] of Object.entries(params ?? {})) if (v) q.set(k, v);
  const s = q.toString();
  return s ? `${base}?${s}` : base;
}

export function formatBytes(n: number) {
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(0)} KB`;
  return `${(n / 1024 / 1024).toFixed(1)} MB`;
}

export function firstName(name: string) {
  return name.trim().split(/\s+/)[0] ?? name;
}

export function initials(name: string) {
  const p = name.trim().split(/\s+/);
  return ((p[0]?.[0] ?? "") + (p.length > 1 ? p[p.length - 1][0] : "")).toUpperCase();
}

export function fileKind(mime: string, name = ""): "image" | "pdf" | "document" | "design" | "archive" | "other" {
  const ext = name.split(".").pop()?.toLowerCase() ?? "";
  if (mime.startsWith("image/")) return "image";
  if (mime === "application/pdf") return "pdf";
  if (["fig", "sketch", "psd", "ai", "xd"].includes(ext)) return "design";
  if (["doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "md", "csv"].includes(ext)) return "document";
  if (ext === "zip") return "archive";
  return "other";
}

export function isOverdue(due: string | null, status: string) {
  if (!due || !ACTIVE_STATUSES.includes(status)) return false;
  return due < new Date().toISOString().slice(0, 10);
}

export function daysUntil(due: string) {
  const d = new Date(due + "T00:00:00").getTime();
  const t = new Date(new Date().toISOString().slice(0, 10) + "T00:00:00").getTime();
  return Math.round((d - t) / 86400000);
}

export function timeAgo(date: Date | string) {
  const d = new Date(date).getTime();
  const s = Math.max(0, Math.round((Date.now() - d) / 1000));
  if (s < 60) return "just now";
  const m = Math.round(s / 60);
  if (m < 60) return `${m}m ago`;
  const h = Math.round(m / 60);
  if (h < 24) return `${h}h ago`;
  const days = Math.round(h / 24);
  if (days < 30) return `${days}d ago`;
  return new Date(date).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });
}

export function fmtDate(date: Date | string | null | undefined) {
  if (!date) return "—";
  const d = typeof date === "string" && date.length === 10 ? new Date(date + "T00:00:00") : new Date(date);
  return d.toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });
}

export function fmtDateTime(date: Date | string) {
  return new Date(date).toLocaleString("en-GB", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
}

export const cx = (...a: (string | false | null | undefined)[]) => a.filter(Boolean).join(" ");

export const TONES: Record<string, string> = {
  neutral: "bg-subtle text-muted",
  accent: "bg-soft text-accent",
  success: "bg-success/10 text-success",
  warning: "bg-warning/10 text-warning",
  danger: "bg-danger/10 text-danger",
};

export function btnCls(variant: "primary" | "secondary" | "ghost" | "danger" | "soft" = "secondary", size: "sm" | "md" = "md") {
  const base = "inline-flex items-center justify-center gap-1.5 whitespace-nowrap rounded-lg font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed focus:outline-none focus-visible:ring-2 focus-visible:ring-accent/40";
  const sizes = size === "sm" ? "h-8 px-3 text-[13px]" : "h-9 px-3.5 text-sm";
  const v = {
    primary: "bg-accent text-white hover:bg-accent-hover",
    secondary: "border border-line bg-white text-ink hover:bg-subtle",
    ghost: "text-muted hover:bg-subtle hover:text-ink",
    danger: "border border-danger/30 bg-white text-danger hover:bg-danger/5",
    soft: "bg-soft text-accent hover:bg-accent/15",
  }[variant];
  return `${base} ${sizes} ${v}`;
}

export const inputCls =
  "w-full rounded-lg border border-line bg-white px-3 py-2 text-sm text-ink placeholder:text-muted/70 focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/20 disabled:bg-subtle";

export type NotifItem = {
  id: string; type: string; title: string; body: string; projectId: string | null; tab: string | null;
  commentId: string | null; readAt: Date | null; createdAt: Date;
};

export function notifHref(accountType: string, n: NotifItem) {
  if (n.projectId) return projectHref(accountType, n.projectId, { tab: n.tab, c: n.commentId });
  return accountType === "client" ? "/portal/notifications" : "/notifications";
}
