import Link from "next/link";
import { redirect } from "next/navigation";
import { ArrowRight, MessageSquarePlus, History, ShieldCheck, PenTool } from "lucide-react";
import { DemoButtons } from "@/components/AuthForms";
import { getCurrentUser } from "@/lib/auth";
import { btnCls } from "@/lib/ui";
import { ensureSeed } from "@/lib/seed";

export default async function Home() {
  await ensureSeed();
  const u = await getCurrentUser();
  if (u) redirect(u.onboarded ? (u.accountType === "client" ? "/portal" : "/dashboard") : "/onboarding");
  return (
    <div className="min-h-screen">
      <header className="mx-auto flex h-16 max-w-5xl items-center justify-between px-5">
        <span className="flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-accent text-white"><PenTool size={15} /></span>
          <span className="text-[15px] font-semibold tracking-[0.12em]">DRAFTLY</span>
        </span>
        <nav className="flex items-center gap-2">
          <Link href="/login" className={btnCls("ghost")}>Sign in</Link>
          <Link href="/signup" className={btnCls("primary")}>Get started</Link>
        </nav>
      </header>
      <main className="mx-auto max-w-5xl px-5 pb-20 pt-16 sm:pt-24">
        <p className="text-sm font-medium text-accent">Client collaboration &amp; approval software</p>
        <h1 className="mt-3 max-w-3xl text-4xl font-semibold leading-[1.08] tracking-tight sm:text-6xl">Less chasing. <span className="text-accent">More creating.</span></h1>
        <p className="mt-5 max-w-xl text-lg text-muted">Share a design, let your client pin feedback right on it, ship a revision, and get a recorded sign-off — without a single email thread.</p>
        <div className="mt-8 flex flex-wrap gap-3">
          <Link href="/signup" className={btnCls("primary")}>Create your workspace <ArrowRight size={16} /></Link>
          <Link href="/login" className={btnCls("secondary")}>Sign in</Link>
        </div>
        <div className="mt-16 grid gap-4 sm:grid-cols-3">
          {[
            [MessageSquarePlus, "Visual feedback", "Click on any uploaded preview to drop a numbered pin and start a thread."],
            [History, "Revisions", "Every version is kept. Comments stay on the version they were written for."],
            [ShieldCheck, "Approvals", "Clients explicitly approve or request changes. Creators get notified instantly."],
          ].map(([I, t, d]) => {
            const Icon = I as typeof ShieldCheck;
            return (
              <div key={t as string} className="rounded-xl border border-line bg-white p-5">
                <span className="flex h-9 w-9 items-center justify-center rounded-lg bg-soft text-accent"><Icon size={18} /></span>
                <h3 className="mt-4 text-[15px] font-semibold">{t as string}</h3>
                <p className="mt-1 text-sm text-muted">{d as string}</p>
              </div>
            );
          })}
        </div>
        <div className="mt-12 max-w-md rounded-xl border border-line bg-white p-5">
          <h2 className="mb-3 text-[15px] font-semibold">Try the demo</h2>
          <DemoButtons />
        </div>
      </main>
    </div>
  );
}
