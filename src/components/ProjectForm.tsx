"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Check, Copy } from "lucide-react";
import { Button, Field, useRun, useToast } from "@/components/ui";
import { createProject } from "@/app/actions/projects";
import { CATEGORIES, btnCls, inputCls } from "@/lib/ui";

export function CopyLink({ path }: { path: string }) {
  const toast = useToast();
  const url = typeof window !== "undefined" ? window.location.origin + path : path;
  return (
    <div className="flex items-center gap-2">
      <input readOnly value={url} className={inputCls + " text-xs"} onFocus={(e) => e.target.select()} aria-label="Invitation link" />
      <Button type="button" size="sm" onClick={() => navigator.clipboard.writeText(url).then(() => toast.success("Link copied"))}><Copy size={14} /> Copy</Button>
    </div>
  );
}

export function ProjectForm({ clients, defaultCategory }: { clients: { id: string; name: string; email: string }[]; defaultCategory: string }) {
  const router = useRouter();
  const { run, pending } = useRun();
  const [mode, setMode] = useState<"none" | "existing" | "invite">(clients.length ? "existing" : "invite");
  const [err, setErr] = useState("");
  const [created, setCreated] = useState<{ id: string; link: string } | null>(null);
  const today = new Date().toISOString().slice(0, 10);

  if (created) {
    return (
      <div className="max-w-xl rounded-xl border border-line bg-white p-6">
        <span className="mb-3 flex h-9 w-9 items-center justify-center rounded-full bg-success/10 text-success"><Check size={18} /></span>
        <h2 className="text-lg font-semibold">Project created</h2>
        <p className="mt-1 text-sm text-muted">Your client doesn&apos;t have a Draftly account yet. Email isn&apos;t configured in this environment, so share this sign-up link with them. When they register with the invited email, the project appears in their portal automatically.</p>
        <div className="mt-4"><CopyLink path={created.link} /></div>
        <Link href={`/projects/${created.id}`} className={btnCls("primary") + " mt-5"}>Open project workspace</Link>
      </div>
    );
  }

  return (
    <form
      className="grid max-w-3xl gap-5 rounded-xl border border-line bg-white p-5 sm:p-6"
      onSubmit={(e) => {
        e.preventDefault();
        setErr("");
        const fd = new FormData(e.currentTarget);
        fd.set("clientMode", mode);
        run(() => createProject(fd), { success: "Project created", onFail: setErr, onOk: (r) => (r.inviteLink ? setCreated({ id: r.id, link: r.inviteLink }) : router.push(`/projects/${r.id}`)) });
      }}
    >
      {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
      <div className="grid gap-4 sm:grid-cols-2">
        <Field label="Project name" className="sm:col-span-2"><input name="name" required minLength={2} maxLength={120} className={inputCls} placeholder="e.g. Aurora Studio Website" /></Field>
        <Field label="Short description" className="sm:col-span-2"><textarea name="description" rows={3} maxLength={600} className={inputCls} placeholder="What are you delivering?" /></Field>
        <Field label="Category"><select name="category" defaultValue={defaultCategory} className={inputCls}>{CATEGORIES.map((c) => <option key={c}>{c}</option>)}</select></Field>
        <Field label="Initial status">
          <select name="status" defaultValue="planning" className={inputCls}>
            <option value="planning">Planning</option><option value="in_progress">In progress</option><option value="in_review">In review</option><option value="revision_required">Revision required</option>
          </select>
        </Field>
        <Field label="Start date"><input name="startDate" type="date" defaultValue={today} className={inputCls} /></Field>
        <Field label="Due date"><input name="dueDate" type="date" className={inputCls} /></Field>
      </div>

      <fieldset className="rounded-lg border border-line p-4">
        <legend className="px-1 text-[13px] font-medium">Client</legend>
        <div className="mb-3 flex flex-wrap gap-2">
          {([["existing", "Existing client", clients.length > 0], ["invite", "Invite new client", true], ["none", "Add later", true]] as const).filter((x) => x[2]).map(([v, l]) => (
            <button type="button" key={v} onClick={() => setMode(v)} aria-pressed={mode === v} className={mode === v ? btnCls("soft", "sm") : btnCls("secondary", "sm")}>{l}</button>
          ))}
        </div>
        {mode === "existing" && <select name="clientId" required className={inputCls} defaultValue={clients[0]?.id}>{clients.map((c) => <option key={c.id} value={c.id}>{c.name} — {c.email}</option>)}</select>}
        {mode === "invite" && (
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Client name"><input name="clientName" required className={inputCls} /></Field>
            <Field label="Client email"><input name="clientEmail" type="email" required className={inputCls} /></Field>
          </div>
        )}
        {mode === "none" && <p className="text-sm text-muted">You can invite a client from the project page at any time.</p>}
      </fieldset>

      <div className="grid gap-4 sm:grid-cols-2">
        <Field label="Project thumbnail" hint="Optional. Defaults to the latest preview."><input name="thumbnail" type="file" accept="image/png,image/jpeg,image/webp,image/gif" className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
        <Field label="Initial preview (V1)" hint="Optional PNG, JPG, WEBP or GIF up to 10 MB. Clients annotate this image."><input name="preview" type="file" accept="image/png,image/jpeg,image/webp,image/gif" className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
      </div>
      <div className="flex justify-end gap-2 border-t border-line pt-4">
        <Link href="/projects" className={btnCls("secondary")}>Cancel</Link>
        <Button type="submit" variant="primary" loading={pending}>Create project</Button>
      </div>
    </form>
  );
}
