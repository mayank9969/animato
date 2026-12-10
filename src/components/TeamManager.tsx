"use client";

import { useState } from "react";
import { FolderLock, Trash2, UserPlus, X } from "lucide-react";
import { Avatar, Badge, Button, Card, ConfirmDialog, Field, Modal, PageHeader, Time, useRun } from "@/components/ui";
import { CopyLink } from "@/components/ProjectForm";
import { changeMemberRole, inviteMember, removeMember, revokeInvite, setProjectAccess, updateWorkspace } from "@/app/actions/workspace";
import { CATEGORIES, ROLE_LABEL, inputCls } from "@/lib/ui";

type Member = { userId: string; name: string; email: string; title: string | null; avatarFileId: string | null; role: string; joined: Date };
type Invite = { id: string; email: string; name: string | null; role: string; projectName: string | null; createdAt: Date };

const ROLE_TEXT: [string, string][] = [
  ["owner", "Full workspace control, billing-level settings and admin management."],
  ["admin", "Manage team members, all projects and settings."],
  ["creator", "Create projects, upload files, manage revisions and respond to feedback on assigned projects."],
  ["client", "Access only specifically shared projects, comment and approve work."],
];

export function TeamManager({ wsName, myRole, myId, members, invites, access, projects }: { wsName: string; myRole: string; myId: string; members: Member[]; invites: Invite[]; access: { userId: string; projectId: string }[]; projects: { id: string; name: string }[] }) {
  const { run, pending } = useRun();
  const [invite, setInvite] = useState(false);
  const [err, setErr] = useState("");
  const [link, setLink] = useState<string | null>(null);
  const [role, setRole] = useState("creator");
  const [acc, setAcc] = useState<Member | null>(null);
  const [picked, setPicked] = useState<string[]>([]);
  const [rm, setRm] = useState<Member | null>(null);
  const isAdmin = myRole === "owner" || myRole === "admin";
  const manageable = (m: Member) => isAdmin && m.role !== "owner" && !(m.role === "admin" && myRole !== "owner");
  const countFor = (u: string) => access.filter((a) => a.userId === u).length;
  const sections: [string, Member[]][] = [["Team", members.filter((m) => m.role !== "client")], ["Clients", members.filter((m) => m.role === "client")]];

  return (
    <div className="space-y-6">
      <PageHeader title="Team" text={`People and access in ${wsName}.`} actions={isAdmin ? <Button variant="primary" onClick={() => { setInvite(true); setLink(null); setErr(""); }}><UserPlus size={15} /> Invite member</Button> : undefined} />
      {!isAdmin && <p className="rounded-lg border border-line bg-subtle px-4 py-3 text-sm text-muted">Only workspace owners and admins can change team settings.</p>}
      {sections.map(([title, list]) => (
        <section key={title}>
          <h2 className="mb-3 text-[15px] font-semibold">{title} <span className="font-normal text-muted">· {list.length}</span></h2>
          {list.length === 0 ? <p className="rounded-xl border border-dashed border-line px-4 py-6 text-center text-sm text-muted">No clients yet. Invite one from a project.</p> : (
            <Card className="divide-y divide-line">
              {list.map((m) => (
                <div key={m.userId} className="flex flex-wrap items-center gap-3 px-4 py-3">
                  <Avatar name={m.name} fileId={m.avatarFileId} size={34} />
                  <div className="min-w-0 flex-1 basis-48"><p className="truncate text-sm font-medium">{m.name}{m.userId === myId && <span className="text-muted"> (you)</span>}</p><p className="truncate text-xs text-muted">{m.email} · joined <Time date={m.joined} mode="date" /></p></div>
                  {manageable(m) && m.role !== "client" ? (
                    <select aria-label={`Role for ${m.name}`} value={m.role} disabled={pending} onChange={(e) => run(() => changeMemberRole({ userId: m.userId, role: e.target.value }), { success: "Role updated" })} className="h-8 rounded-lg border border-line bg-white px-2 text-[13px]">
                      {myRole === "owner" && <option value="admin">Admin</option>}{m.role === "admin" && myRole !== "owner" && <option value="admin">Admin</option>}<option value="creator">Creator</option>
                    </select>
                  ) : <Badge tone={m.role === "owner" ? "accent" : "neutral"}>{ROLE_LABEL[m.role]}</Badge>}
                  <span className="w-28 text-xs text-muted">{m.role === "owner" || m.role === "admin" ? "All projects" : `${countFor(m.userId)} of ${projects.length} projects`}</span>
                  {manageable(m) && m.role !== "admin" && <Button size="sm" onClick={() => { setAcc(m); setPicked(access.filter((a) => a.userId === m.userId).map((a) => a.projectId)); }}><FolderLock size={14} /> Access</Button>}
                  {manageable(m) && <button onClick={() => setRm(m)} aria-label={`Remove ${m.name}`} className="rounded-md p-2 text-muted hover:bg-danger/5 hover:text-danger"><Trash2 size={16} /></button>}
                </div>
              ))}
            </Card>
          )}
        </section>
      ))}
      {invites.length > 0 && (
        <section>
          <h2 className="mb-3 text-[15px] font-semibold">Pending invitations</h2>
          <Card className="divide-y divide-line">
            {invites.map((i) => (
              <div key={i.id} className="flex flex-wrap items-center gap-3 px-4 py-3 text-sm">
                <div className="min-w-0 flex-1"><p className="truncate font-medium">{i.name ? `${i.name} · ` : ""}{i.email}</p><p className="text-xs text-muted">{ROLE_LABEL[i.role]}{i.projectName ? ` · ${i.projectName}` : ""} · invited <Time date={i.createdAt} /></p></div>
                <Badge tone="warning">Pending</Badge>
                {isAdmin && <Button size="sm" variant="ghost" onClick={() => run(() => revokeInvite(i.id), { success: "Invitation revoked" })}><X size={14} /> Revoke</Button>}
              </div>
            ))}
          </Card>
        </section>
      )}
      <section>
        <h2 className="mb-3 text-[15px] font-semibold">Roles</h2>
        <Card className="divide-y divide-line">{ROLE_TEXT.map(([r, t]) => <div key={r} className="flex gap-3 px-4 py-3 text-sm"><span className="w-20 shrink-0 font-medium">{ROLE_LABEL[r]}</span><span className="text-muted">{t}</span></div>)}</Card>
      </section>

      <Modal open={invite} onClose={() => setInvite(false)} title="Invite a team member">
        {link ? (
          <div className="space-y-3 text-sm"><p className="text-muted">No account exists for that email yet. Share this sign-up link; they&apos;ll join automatically when they register with the invited email.</p><CopyLink path={link} /><Button onClick={() => setInvite(false)}>Done</Button></div>
        ) : (
          <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); const f = new FormData(e.currentTarget); run(() => inviteMember({ email: String(f.get("email")), role }), { success: "Invitation sent", onFail: setErr, onOk: (r) => (r.link ? setLink(r.link) : setInvite(false)) }); }}>
            {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
            <Field label="Email"><input name="email" type="email" required className={inputCls} /></Field>
            <Field label="Role"><select value={role} onChange={(e) => setRole(e.target.value)} className={inputCls}><option value="creator">Creator</option>{myRole === "owner" && <option value="admin">Admin</option>}</select></Field>
            <div className="flex justify-end gap-2"><Button type="button" onClick={() => setInvite(false)}>Cancel</Button><Button type="submit" variant="primary" loading={pending}>Send invitation</Button></div>
          </form>
        )}
      </Modal>
      <Modal open={!!acc} onClose={() => setAcc(null)} title={`Project access — ${acc?.name ?? ""}`} footer={<><Button onClick={() => setAcc(null)}>Cancel</Button><Button variant="primary" loading={pending} onClick={() => acc && run(() => setProjectAccess({ userId: acc.userId, projectIds: picked }), { success: "Access updated", onOk: () => setAcc(null) })}>Save access</Button></>}>
        {projects.length === 0 ? <p className="text-sm text-muted">No projects in this workspace yet.</p> : (
          <ul className="space-y-1">{projects.map((p) => (
            <li key={p.id}><label className="flex items-center gap-2.5 rounded-md px-2 py-2 text-sm hover:bg-subtle"><input type="checkbox" className="h-4 w-4 accent-[#4055E8]" checked={picked.includes(p.id)} onChange={(e) => setPicked((s) => (e.target.checked ? [...s, p.id] : s.filter((x) => x !== p.id)))} /> {p.name}</label></li>
          ))}</ul>
        )}
      </Modal>
      <ConfirmDialog open={!!rm} onClose={() => setRm(null)} danger busy={pending} title="Remove member" message={`${rm?.name} will lose access to this workspace and all of its projects.`} confirmLabel="Remove" onConfirm={() => rm && run(() => removeMember(rm.userId), { success: "Member removed", onOk: () => setRm(null), onFail: () => setRm(null) })} />
    </div>
  );
}

export function SettingsForm({ ws, settings, canEdit, role }: { ws: { name: string; logoFileId: string | null }; settings: { defaultCategory: string; deadlineWarningDays: number }; canEdit: boolean; role: string }) {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  return (
    <div>
      <PageHeader title="Workspace settings" text={`You are ${role === "owner" ? "the owner" : `an ${role}`} of this workspace.`} />
      <form className="max-w-xl space-y-4 rounded-xl border border-line bg-white p-5 sm:p-6" onSubmit={(e) => { e.preventDefault(); setErr(""); const fd = new FormData(e.currentTarget); run(() => updateWorkspace(fd), { success: "Settings saved", onFail: setErr }); }}>
        {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
        <div className="flex items-center gap-4">
          {ws.logoFileId ? /* eslint-disable-next-line @next/next/no-img-element */ <img src={`/api/files/${ws.logoFileId}`} alt="Workspace logo" className="h-14 w-14 rounded-lg border border-line object-cover" /> : <span className="flex h-14 w-14 items-center justify-center rounded-lg bg-soft text-lg font-semibold text-accent">{ws.name[0]}</span>}
          <Field label="Workspace logo" hint="PNG, JPG, WEBP or GIF up to 10 MB." className="flex-1"><input name="logo" type="file" disabled={!canEdit} accept="image/png,image/jpeg,image/webp,image/gif" className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
        </div>
        <Field label="Workspace name"><input name="name" required defaultValue={ws.name} disabled={!canEdit} className={inputCls} /></Field>
        <Field label="Default project category"><select name="defaultCategory" defaultValue={settings.defaultCategory} disabled={!canEdit} className={inputCls}>{CATEGORIES.map((c) => <option key={c}>{c}</option>)}</select></Field>
        <Field label="Upcoming deadline warning (days)" hint="Projects due within this window appear under “Attention required”."><input name="deadlineWarningDays" type="number" min={1} max={60} defaultValue={settings.deadlineWarningDays} disabled={!canEdit} className={inputCls} /></Field>
        {canEdit ? <Button type="submit" variant="primary" loading={pending}>Save settings</Button> : <p className="text-sm text-muted">Only owners and admins can change workspace settings.</p>}
      </form>
    </div>
  );
}
