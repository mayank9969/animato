"use client";

import { createContext, useCallback, useContext, useEffect, useRef, useState, useTransition, type ButtonHTMLAttributes, type ReactNode } from "react";
import { useRouter } from "next/navigation";
import { AlertCircle, CheckCircle2, File as FileIcon, FileImage, FileText, FileArchive, Loader2, PenTool, X } from "lucide-react";
import { TONES, btnCls, cx, fileKind, fmtDate, fmtDateTime, initials, statusMeta, timeAgo } from "@/lib/ui";

/* ---------- Toasts ---------- */
type Toast = { id: number; kind: "success" | "error"; msg: string };
const ToastCtx = createContext<{ success: (m: string) => void; error: (m: string) => void }>({ success: () => {}, error: () => {} });
export const useToast = () => useContext(ToastCtx);

export function ToastProvider({ children }: { children: ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([]);
  const push = useCallback((kind: Toast["kind"], msg: string) => {
    const id = Date.now() + Math.random();
    setToasts((t) => [...t, { id, kind, msg }]);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), kind === "error" ? 6000 : 3500);
  }, []);
  const api = useRef({ success: (m: string) => push("success", m), error: (m: string) => push("error", m) }).current;
  return (
    <ToastCtx.Provider value={api}>
      {children}
      <div className="pointer-events-none fixed bottom-4 left-1/2 z-[100] flex w-[min(92vw,420px)] -translate-x-1/2 flex-col gap-2 sm:left-auto sm:right-4 sm:translate-x-0" role="status" aria-live="polite">
        {toasts.map((t) => (
          <div key={t.id} className="fade-in pointer-events-auto flex items-start gap-2.5 rounded-lg border border-line bg-white px-3.5 py-3 text-sm shadow-lg">
            {t.kind === "success" ? <CheckCircle2 size={18} className="mt-px shrink-0 text-success" /> : <AlertCircle size={18} className="mt-px shrink-0 text-danger" />}
            <span className="flex-1">{t.msg}</span>
            <button onClick={() => setToasts((x) => x.filter((y) => y.id !== t.id))} aria-label="Dismiss" className="text-muted hover:text-ink"><X size={16} /></button>
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

/** Runs a server action inside a transition, surfaces errors as toasts and refreshes server data on success. */
export function useRun() {
  const toast = useToast();
  const router = useRouter();
  const [pending, start] = useTransition();
  function run<T extends { ok: boolean }>(fn: () => Promise<T>, o?: { success?: string; onOk?: (r: Extract<T, { ok: true }>) => void; onFail?: (e: string) => void }) {
    start(async () => {
      try {
        const r = await fn();
        if (!r.ok) {
          const e = (r as unknown as { error: string }).error;
          toast.error(e);
          o?.onFail?.(e);
        } else {
          if (o?.success) toast.success(o.success);
          o?.onOk?.(r as Extract<T, { ok: true }>);
          router.refresh();
        }
      } catch (e) {
        if (e && typeof e === "object" && "digest" in e && String((e as { digest: string }).digest).startsWith("NEXT_REDIRECT")) throw e;
        toast.error("Something went wrong. Please try again.");
      }
    });
  }
  return { run, pending };
}

/* ---------- Primitives ---------- */
export function Button({ variant = "secondary", size = "md", loading, className, children, ...rest }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: "primary" | "secondary" | "ghost" | "danger" | "soft"; size?: "sm" | "md"; loading?: boolean }) {
  return (
    <button {...rest} disabled={rest.disabled || loading} className={cx(btnCls(variant, size), className)}>
      {loading && <Loader2 size={15} className="animate-spin" />}
      {children}
    </button>
  );
}

export function Badge({ tone = "neutral", children, className }: { tone?: string; children: ReactNode; className?: string }) {
  return <span className={cx("inline-flex items-center gap-1 whitespace-nowrap rounded-full px-2 py-0.5 text-xs font-medium", TONES[tone] ?? TONES.neutral, className)}>{children}</span>;
}

export function StatusBadge({ status }: { status: string }) {
  const m = statusMeta(status);
  const dot = { neutral: "bg-muted", accent: "bg-accent", warning: "bg-warning", danger: "bg-danger", success: "bg-success" }[m.tone];
  return (
    <Badge tone={m.tone}>
      <span className={cx("h-1.5 w-1.5 rounded-full", dot)} />
      {m.label}
    </Badge>
  );
}

const AV = ["#E3E7FF", "#E6F2EC", "#F6EBD5", "#F4E1E1", "#E4E6EA", "#E8E4F6"];
export function Avatar({ name, fileId, size = 28 }: { name: string; fileId?: string | null; size?: number }) {
  const h = [...name].reduce((a, c) => a + c.charCodeAt(0), 0);
  if (fileId) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={`/api/files/${fileId}`} alt={name} width={size} height={size} className="shrink-0 rounded-full object-cover" style={{ width: size, height: size }} />;
  }
  return (
    <span className="inline-flex shrink-0 items-center justify-center rounded-full font-medium text-ink/70" style={{ width: size, height: size, background: AV[h % AV.length], fontSize: size * 0.38 }} aria-label={name}>
      {initials(name)}
    </span>
  );
}

export function ProgressBar({ value, className }: { value: number; className?: string }) {
  return (
    <div className={cx("h-1.5 w-full overflow-hidden rounded-full bg-subtle", className)} role="progressbar" aria-valuenow={value} aria-valuemin={0} aria-valuemax={100}>
      <div className={cx("h-full rounded-full", value >= 100 ? "bg-success" : "bg-accent")} style={{ width: `${value}%` }} />
    </div>
  );
}

export function Time({ date, mode = "ago" }: { date: Date | string | null; mode?: "ago" | "date" | "datetime" }) {
  if (!date) return <>—</>;
  const text = mode === "ago" ? timeAgo(date) : mode === "date" ? fmtDate(date) : fmtDateTime(date);
  return <time suppressHydrationWarning dateTime={new Date(date).toISOString?.()} title={fmtDateTime(date)}>{text}</time>;
}

export function Thumb({ fileId, name, className }: { fileId: string | null; name: string; className?: string }) {
  if (fileId) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={`/api/files/${fileId}`} alt="" loading="lazy" className={cx("bg-subtle object-cover object-top", className)} />;
  }
  return (
    <div className={cx("flex items-center justify-center bg-soft text-sm font-semibold text-accent", className)} aria-hidden>
      {initials(name) || <PenTool size={16} />}
    </div>
  );
}

export function FileThumb({ id, name, mime, size = 40 }: { id: string; name: string; mime: string; size?: number }) {
  const k = fileKind(mime, name);
  if (k === "image") {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={`/api/files/${id}`} alt="" loading="lazy" className="shrink-0 rounded-md border border-line bg-subtle object-cover object-top" style={{ width: size, height: size }} />;
  }
  const Icon = k === "pdf" || k === "document" ? FileText : k === "archive" ? FileArchive : k === "design" ? FileImage : FileIcon;
  return (
    <span className="inline-flex shrink-0 items-center justify-center rounded-md border border-line bg-subtle text-muted" style={{ width: size, height: size }}>
      <Icon size={size * 0.45} />
    </span>
  );
}

export function EmptyState({ icon, title, text, action }: { icon?: ReactNode; title: string; text?: string; action?: ReactNode }) {
  return (
    <div className="flex flex-col items-center justify-center rounded-xl border border-dashed border-line bg-white/60 px-6 py-12 text-center">
      {icon && <div className="mb-3 flex h-10 w-10 items-center justify-center rounded-full bg-subtle text-muted">{icon}</div>}
      <h3 className="text-sm font-semibold">{title}</h3>
      {text && <p className="mt-1 max-w-sm text-sm text-muted">{text}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

export function Field({ label, hint, children, className }: { label: string; hint?: string; children: ReactNode; className?: string }) {
  return (
    <label className={cx("block", className)}>
      <span className="mb-1.5 block text-[13px] font-medium">{label}</span>
      {children}
      {hint && <span className="mt-1 block text-xs text-muted">{hint}</span>}
    </label>
  );
}

export function Modal({ open, onClose, title, children, footer, wide }: { open: boolean; onClose: () => void; title: string; children: ReactNode; footer?: ReactNode; wide?: boolean }) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && onClose();
    document.addEventListener("keydown", onKey);
    const prev = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.removeEventListener("keydown", onKey);
      document.body.style.overflow = prev;
    };
  }, [open, onClose]);
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-ink/30 sm:items-center sm:p-4" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div role="dialog" aria-modal="true" aria-label={title} className={cx("fade-in flex max-h-[92vh] w-full flex-col rounded-t-2xl border border-line bg-white shadow-xl sm:rounded-xl", wide ? "sm:max-w-2xl" : "sm:max-w-md")}>
        <div className="flex items-center justify-between border-b border-line px-5 py-3.5">
          <h2 className="text-[15px] font-semibold">{title}</h2>
          <button onClick={onClose} aria-label="Close" className="rounded-md p-1 text-muted hover:bg-subtle hover:text-ink"><X size={18} /></button>
        </div>
        <div className="scroll-thin flex-1 overflow-y-auto px-5 py-4">{children}</div>
        {footer && <div className="flex flex-wrap justify-end gap-2 border-t border-line px-5 py-3">{footer}</div>}
      </div>
    </div>
  );
}

export function ConfirmDialog({ open, onClose, title, message, confirmLabel = "Confirm", danger, busy, onConfirm }: { open: boolean; onClose: () => void; title: string; message: string; confirmLabel?: string; danger?: boolean; busy?: boolean; onConfirm: () => void }) {
  return (
    <Modal open={open} onClose={onClose} title={title} footer={<><Button onClick={onClose}>Cancel</Button><Button variant={danger ? "danger" : "primary"} loading={busy} onClick={onConfirm}>{confirmLabel}</Button></>}>
      <p className="text-sm text-muted">{message}</p>
    </Modal>
  );
}

export function Menu({ trigger, children, align = "right" }: { trigger: ReactNode; children: ReactNode; align?: "left" | "right" }) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const h = (e: MouseEvent) => !ref.current?.contains(e.target as Node) && setOpen(false);
    const k = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    document.addEventListener("mousedown", h);
    document.addEventListener("keydown", k);
    return () => {
      document.removeEventListener("mousedown", h);
      document.removeEventListener("keydown", k);
    };
  }, [open]);
  return (
    <div className="relative" ref={ref}>
      <div onClick={() => setOpen((o) => !o)}>{trigger}</div>
      {open && (
        <div onClick={() => setOpen(false)} className={cx("fade-in absolute top-full z-40 mt-1.5 min-w-52 rounded-lg border border-line bg-white p-1 shadow-lg", align === "right" ? "right-0" : "left-0")}>
          {children}
        </div>
      )}
    </div>
  );
}

export function MenuItem({ children, danger, ...rest }: ButtonHTMLAttributes<HTMLButtonElement> & { danger?: boolean }) {
  return (
    <button {...rest} className={cx("flex w-full items-center gap-2 rounded-md px-2.5 py-2 text-left text-sm hover:bg-subtle", danger ? "text-danger" : "text-ink")}>
      {children}
    </button>
  );
}

export function PageHeader({ title, text, actions }: { title: string; text?: string; actions?: ReactNode }) {
  return (
    <div className="mb-6 flex flex-wrap items-end justify-between gap-3">
      <div>
        <h1 className="text-[22px] font-semibold tracking-tight sm:text-2xl">{title}</h1>
        {text && <p className="mt-1 text-sm text-muted">{text}</p>}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
    </div>
  );
}

export const Card = ({ children, className }: { children: ReactNode; className?: string }) => (
  <div className={cx("rounded-xl border border-line bg-white", className)}>{children}</div>
);

export function DemoBadge() {
  return <Badge tone="neutral" className="uppercase tracking-wide">Demo data</Badge>;
}
