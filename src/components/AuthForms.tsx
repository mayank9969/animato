"use client";

import { useState } from "react";
import Link from "next/link";
import { Briefcase, Building2, Check, UserRound } from "lucide-react";
import { Button, Field, useRun } from "@/components/ui";
import { completeOnboarding, demoLogin, forgotPassword, login, resetPassword, signup } from "@/app/actions/auth";
import { cx, inputCls } from "@/lib/ui";

const Err = ({ msg }: { msg: string }) => (msg ? <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{msg}</p> : null);

export function DemoButtons() {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  return (
    <div className="space-y-2">
      <p className="text-center text-xs text-muted">Or explore with seeded demo data (password for all demo accounts: <code className="rounded bg-subtle px-1">draftly-demo</code>)</p>
      <div className="grid grid-cols-2 gap-2">
        <Button loading={pending} onClick={() => run(() => demoLogin("creator"), { onFail: setErr })}>Demo as creator</Button>
        <Button loading={pending} onClick={() => run(() => demoLogin("client"), { onFail: setErr })}>Demo as client</Button>
      </div>
      <Err msg={err} />
    </div>
  );
}

export function LoginForm() {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [err, setErr] = useState("");
  const { run, pending } = useRun();
  return (
    <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); run(() => login({ email, password }), { onFail: setErr }); }}>
      <Err msg={err} />
      <Field label="Email"><input type="email" required autoComplete="email" className={inputCls} value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@studio.com" /></Field>
      <Field label="Password"><input type="password" required autoComplete="current-password" className={inputCls} value={password} onChange={(e) => setPassword(e.target.value)} /></Field>
      <div className="flex justify-end"><Link href="/forgot-password" className="text-[13px] font-medium text-accent hover:underline">Forgot password?</Link></div>
      <Button type="submit" variant="primary" className="w-full" loading={pending}>Sign in</Button>
    </form>
  );
}

export function SignupForm({ email: e0 = "", name: n0 = "" }: { email?: string; name?: string }) {
  const [name, setName] = useState(n0);
  const [email, setEmail] = useState(e0);
  const [password, setPassword] = useState("");
  const [err, setErr] = useState("");
  const { run, pending } = useRun();
  return (
    <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); run(() => signup({ name, email, password }), { onFail: setErr }); }}>
      <Err msg={err} />
      <Field label="Full name"><input required autoComplete="name" className={inputCls} value={name} onChange={(e) => setName(e.target.value)} /></Field>
      <Field label="Email"><input type="email" required autoComplete="email" className={inputCls} value={email} onChange={(e) => setEmail(e.target.value)} /></Field>
      <Field label="Password" hint="At least 8 characters."><input type="password" required minLength={8} autoComplete="new-password" className={inputCls} value={password} onChange={(e) => setPassword(e.target.value)} /></Field>
      <Button type="submit" variant="primary" className="w-full" loading={pending}>Create account</Button>
    </form>
  );
}

export function ForgotForm() {
  const [email, setEmail] = useState("");
  const [err, setErr] = useState("");
  const [done, setDone] = useState<{ link: string | null } | null>(null);
  const { run, pending } = useRun();
  if (done) {
    return (
      <div className="space-y-3 text-sm">
        <p className="rounded-lg border border-success/20 bg-success/5 px-3 py-2.5 text-success">If an account exists for {email}, a reset link has been created.</p>
        {done.link ? (
          <p className="text-muted">Email delivery isn&apos;t configured in this environment, so here is your link: <Link href={done.link} className="font-medium text-accent underline">Reset your password</Link>. It expires in one hour.</p>
        ) : (
          <p className="text-muted">Check your inbox and follow the link to choose a new password.</p>
        )}
      </div>
    );
  }
  return (
    <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); run(() => forgotPassword(email), { onOk: (r) => setDone({ link: r.link }), onFail: setErr }); }}>
      <Err msg={err} />
      <Field label="Email"><input type="email" required className={inputCls} value={email} onChange={(e) => setEmail(e.target.value)} /></Field>
      <Button type="submit" variant="primary" className="w-full" loading={pending}>Send reset link</Button>
    </form>
  );
}

export function ResetForm({ token }: { token: string }) {
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [err, setErr] = useState("");
  const [done, setDone] = useState(false);
  const { run, pending } = useRun();
  if (done) return <div className="space-y-3 text-sm"><p className="rounded-lg border border-success/20 bg-success/5 px-3 py-2.5 text-success">Password updated. All other sessions were signed out.</p><Link className={cx("inline-block font-medium text-accent hover:underline")} href="/login">Continue to sign in →</Link></div>;
  return (
    <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); if (password !== confirm) return setErr("Passwords do not match."); run(() => resetPassword({ token, password }), { onOk: () => setDone(true), onFail: setErr }); }}>
      <Err msg={err} />
      <Field label="New password" hint="At least 8 characters."><input type="password" required minLength={8} className={inputCls} value={password} onChange={(e) => setPassword(e.target.value)} /></Field>
      <Field label="Confirm password"><input type="password" required className={inputCls} value={confirm} onChange={(e) => setConfirm(e.target.value)} /></Field>
      <Button type="submit" variant="primary" className="w-full" loading={pending}>Update password</Button>
    </form>
  );
}

const TYPES = [
  { v: "creator", t: "Freelancer / Creator", d: "I deliver design or development work to clients.", icon: Briefcase },
  { v: "agency", t: "Creative agency / Studio", d: "We're a team managing multiple client projects.", icon: Building2 },
  { v: "client", t: "Client", d: "I'm reviewing work someone shared with me.", icon: UserRound },
];

export function OnboardingForm({ name: n0 }: { name: string }) {
  const [type, setType] = useState("creator");
  const [step, setStep] = useState(1);
  const [name, setName] = useState(n0);
  const [ws, setWs] = useState("");
  const [title, setTitle] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [err, setErr] = useState("");
  const { run, pending } = useRun();
  const submit = () => {
    setErr("");
    const fd = new FormData();
    fd.set("accountType", type);
    fd.set("name", name);
    fd.set("workspaceName", ws);
    fd.set("title", title);
    if (file) fd.set("avatar", file);
    run(() => completeOnboarding(fd), { onFail: setErr });
  };
  if (step === 1) {
    return (
      <div className="space-y-3">
        {TYPES.map((t) => (
          <button key={t.v} onClick={() => setType(t.v)} className={cx("flex w-full items-start gap-3 rounded-xl border p-4 text-left transition-colors", type === t.v ? "border-accent bg-soft" : "border-line bg-white hover:bg-subtle")}>
            <t.icon size={20} className={type === t.v ? "text-accent" : "text-muted"} />
            <span className="flex-1"><span className="block text-sm font-semibold">{t.t}</span><span className="block text-[13px] text-muted">{t.d}</span></span>
            {type === t.v && <Check size={18} className="text-accent" />}
          </button>
        ))}
        <Button variant="primary" className="mt-2 w-full" onClick={() => setStep(2)}>Continue</Button>
      </div>
    );
  }
  return (
    <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); submit(); }}>
      <Err msg={err} />
      <Field label="Your name"><input required className={inputCls} value={name} onChange={(e) => setName(e.target.value)} /></Field>
      {type === "client" ? (
        <p className="rounded-lg bg-subtle px-3 py-3 text-sm text-muted">Clients get access through a project invitation. Once a creator invites <strong>this email address</strong>, the shared project appears in your portal automatically.</p>
      ) : (
        <>
          <Field label={type === "agency" ? "Studio / workspace name" : "Workspace name"}><input required className={inputCls} value={ws} onChange={(e) => setWs(e.target.value)} placeholder="e.g. Northlight Studio" /></Field>
          <Field label="Professional role"><input required className={inputCls} value={title} onChange={(e) => setTitle(e.target.value)} placeholder="e.g. UI/UX designer" /></Field>
          <Field label="Profile image (optional)" hint="PNG, JPG, WEBP or GIF, up to 10 MB."><input type="file" accept="image/png,image/jpeg,image/webp,image/gif" onChange={(e) => setFile(e.target.files?.[0] ?? null)} className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
        </>
      )}
      <div className="flex gap-2">
        <Button type="button" onClick={() => setStep(1)}>Back</Button>
        <Button type="submit" variant="primary" className="flex-1" loading={pending}>{type === "client" ? "Open my portal" : "Create workspace"}</Button>
      </div>
    </form>
  );
}
