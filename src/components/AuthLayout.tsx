import type { ReactNode } from "react";
import Link from "next/link";
import { MessageSquarePlus, PenTool, ShieldCheck, History } from "lucide-react";

export function AuthLayout({ title, subtitle, children, footer }: { title: string; subtitle?: string; children: ReactNode; footer?: ReactNode }) {
  return (
    <div className="grid min-h-screen lg:grid-cols-[1fr_0.9fr]">
      <div className="flex flex-col px-5 py-8 sm:px-10">
        <Link href="/" className="flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-accent text-white"><PenTool size={15} /></span>
          <span className="text-[15px] font-semibold tracking-[0.12em]">DRAFTLY</span>
        </Link>
        <div className="mx-auto flex w-full max-w-sm flex-1 flex-col justify-center py-10">
          <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
          {subtitle && <p className="mb-6 mt-1.5 text-sm text-muted">{subtitle}</p>}
          {!subtitle && <div className="mb-6" />}
          {children}
          {footer && <div className="mt-6 text-center text-sm text-muted">{footer}</div>}
        </div>
      </div>
      <div className="hidden flex-col justify-center border-l border-line bg-soft px-14 lg:flex">
        <p className="text-3xl font-semibold leading-tight tracking-tight">Less chasing.<br />More creating.</p>
        <p className="mt-3 max-w-md text-[15px] text-muted">Share work, collect pinned feedback straight on the design, manage revisions and get explicit client sign-off — all in one workspace.</p>
        <ul className="mt-8 space-y-4">
          {[
            [MessageSquarePlus, "Pin feedback on the preview", "Clients click exactly where they want a change."],
            [History, "Versioned revisions", "Comments stay attached to the version they were made on."],
            [ShieldCheck, "Explicit approvals", "A recorded sign-off that references the exact revision."],
          ].map(([Icon, t, d]) => {
            const I = Icon as typeof ShieldCheck;
            return (
              <li key={t as string} className="flex gap-3">
                <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-white text-accent"><I size={16} /></span>
                <span><span className="block text-sm font-semibold">{t as string}</span><span className="block text-[13px] text-muted">{d as string}</span></span>
              </li>
            );
          })}
        </ul>
      </div>
    </div>
  );
}
