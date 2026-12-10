"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Bell, CheckCheck, Download, MessageSquare, Plus, Search, Upload, UserPlus } from "lucide-react";
import { Avatar, Badge, Button, EmptyState, Field, Modal, PageHeader, Time, useRun } from "@/components/ui";
import { FileTable, UploadFilesModal, type FileRowData } from "@/components/FileParts";
import { CopyLink } from "@/components/ProjectForm";
import { inviteClient } from "@/app/actions/projects";
import { markAllNotificationsRead, markNotificationRead, updateProfile } from "@/app/actions/workspace";
import { btnCls, cx, fileKind, inputCls, notifHref, projectHref, type NotifItem } from "@/lib/ui";

const sel = "h-9 rounded-lg border border-line bg-white px-2.5 text-sm focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/20";

export type FeedbackItem = { id: string; body: string; status: string; number: number; createdAt: Date; projectId: string; projectName: string; revisionId: string; version: number; authorId: string; authorName: string; authorAvatar: string | null; replyCount: number };

export function FeedbackExplorer({ items, accountType }: { items: FeedbackItem[]; accountType: string }) {
  const [status, setStatus] = useState("open");
  const [author, setAuthor] = useState("all");
  const [project, setProject] = useState("all");
  const [q, setQ] = useState("");
  const authors = useMemo(() => [...new Map(items.map((i) => [i.authorId, i.authorName])).entries()], [items]);
  const projects = useMemo(() => [...new Map(items.map((i) => [i.projectId, i.projectName])).entries()], [items]);
  const list = items.filter((i) => (status === "all" || i.status === status) && (author === "all" || i.authorId === author) && (project === "all" || i.projectId === project) && (!q.trim() || i.body.toLowerCase().includes(q.trim().toLowerCase())));
  return (
    <div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <div className="relative min-w-48 flex-1 sm:max-w-xs"><Search size={15} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-muted" /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search feedback" aria-label="Search feedback" className={cx(inputCls, "h-9 pl-8")} /></div>
        <select className={sel} value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status"><option value="open">Open</option><option value="resolved">Resolved</option><option value="all">All</option></select>
        <select className={sel} value={author} onChange={(e) => setAuthor(e.target.value)} aria-label="Author"><option value="all">All authors</option>{authors.map(([id, n]) => <option key={id} value={id}>{n}</option>)}</select>
        <select className={sel} value={project} onChange={(e) => setProject(e.target.value)} aria-label="Project"><option value="all">All projects</option>{projects.map(([id, n]) => <option key={id} value={id}>{n}</option>)}</select>
        <span className="ml-auto text-sm text-muted">{list.length} item{list.length === 1 ? "" : "s"}</span>
      </div>
      {list.length === 0 ? (
        <EmptyState icon={<MessageSquare size={18} />} title={items.length ? "No feedback matches these filters" : "No feedback yet"} text={items.length ? undefined : "Comments pinned on previews will appear here."} />
      ) : (
        <ul className="divide-y divide-line overflow-hidden rounded-xl border border-line bg-white">
          {list.map((i) => (
            <li key={i.id}>
              <Link href={projectHref(accountType, i.projectId, { tab: "feedback", rev: i.revisionId, c: i.id })} className="flex items-start gap-3 px-4 py-3.5 hover:bg-bg">
                <span className={cx("mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs font-semibold text-white", i.status === "resolved" ? "bg-success" : "bg-accent")}>{i.number}</span>
                <div className="min-w-0 flex-1">
                  <p className="text-sm">{i.body}</p>
                  <p className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-muted">
                    <Avatar name={i.authorName} fileId={i.authorAvatar} size={16} /> {i.authorName} · {i.projectName} · V{i.version} · <Time date={i.createdAt} />
                    {i.replyCount > 0 && <span>· {i.replyCount} repl{i.replyCount === 1 ? "y" : "ies"}</span>}
                  </p>
                </div>
                <Badge tone={i.status === "resolved" ? "success" : "warning"}>{i.status === "resolved" ? "Resolved" : "Open"}</Badge>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export function FilesExplorer({ files, accountType, canManage, projects }: { files: FileRowData[]; accountType: string; canManage: boolean; projects: { id: string; name: string }[] }) {
  const [q, setQ] = useState("");
  const [type, setType] = useState("all");
  const [project, setProject] = useState("all");
  const [date, setDate] = useState("any");
  const [upload, setUpload] = useState(false);
  const cutoff = date === "any" ? 0 : Date.now() - Number(date) * 86400000;
  const list = files.filter((f) => (!q.trim() || f.name.toLowerCase().includes(q.trim().toLowerCase())) && (type === "all" || fileKind(f.mime, f.name) === type) && (project === "all" || f.projectId === project) && +new Date(f.createdAt) >= cutoff);
  const pj = [...new Map(files.map((f) => [f.projectId!, f.projectName!])).entries()];
  return (
    <div>
      <PageHeader title={canManage ? "Files" : "Shared files"} text="Everything uploaded across your projects." actions={canManage && projects.length > 0 ? <Button variant="primary" onClick={() => setUpload(true)}><Upload size={15} /> Upload files</Button> : undefined} />
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <div className="relative min-w-48 flex-1 sm:max-w-xs"><Search size={15} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-muted" /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search files" aria-label="Search files" className={cx(inputCls, "h-9 pl-8")} /></div>
        <select className={sel} value={type} onChange={(e) => setType(e.target.value)} aria-label="File type"><option value="all">All types</option><option value="image">Images</option><option value="pdf">PDFs</option><option value="document">Documents</option><option value="design">Design exports</option><option value="archive">Archives</option><option value="other">Other</option></select>
        <select className={sel} value={project} onChange={(e) => setProject(e.target.value)} aria-label="Project"><option value="all">All projects</option>{pj.map(([id, n]) => <option key={id} value={id}>{n}</option>)}</select>
        <select className={sel} value={date} onChange={(e) => setDate(e.target.value)} aria-label="Upload date"><option value="any">Any date</option><option value="7">Last 7 days</option><option value="30">Last 30 days</option><option value="90">Last 90 days</option></select>
      </div>
      <FileTable files={list} accountType={accountType} canManage={canManage} showProject emptyText={files.length ? "No files match these filters." : "No files yet."} />
      {canManage && <UploadFilesModal open={upload} onClose={() => setUpload(false)} projects={projects} />}
    </div>
  );
}

export function NotificationList({ items, accountType }: { items: NotifItem[]; accountType: string }) {
  const router = useRouter();
  const { run, pending } = useRun();
  const unread = items.filter((n) => !n.readAt).length;
  return (
    <div>
      <PageHeader title="Notifications" text={unread ? `${unread} unread` : "You're all caught up."} actions={unread ? <Button loading={pending} onClick={() => run(() => markAllNotificationsRead(), { success: "All notifications marked as read" })}><CheckCheck size={15} /> Mark all as read</Button> : undefined} />
      {items.length === 0 ? <EmptyState icon={<Bell size={18} />} title="No notifications yet" text="Comments, revisions and approvals will show up here." /> : (
        <ul className="divide-y divide-line overflow-hidden rounded-xl border border-line bg-white">
          {items.map((n) => (
            <li key={n.id} className={cx("flex items-start gap-3 px-4 py-3.5", !n.readAt && "bg-soft/40")}>
              <span className={cx("mt-1.5 h-2 w-2 shrink-0 rounded-full", n.readAt ? "bg-line" : "bg-accent")} />
              <button className="min-w-0 flex-1 text-left" onClick={() => { if (!n.readAt) run(() => markNotificationRead(n.id)); router.push(notifHref(accountType, n)); }}>
                <span className="block text-sm font-medium">{n.title}</span>
                {n.body && <span className="block text-[13px] text-muted">{n.body}</span>}
                <span className="block text-xs text-muted"><Time date={n.createdAt} mode="datetime" /></span>
              </button>
              {!n.readAt && <Button size="sm" variant="ghost" onClick={() => run(() => markNotificationRead(n.id))}>Mark as read</Button>}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export function ProfileForm({ user }: { user: { name: string; email: string; title: string | null; avatarFileId: string | null; accountType: string } }) {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  return (
    <form className="max-w-xl space-y-4 rounded-xl border border-line bg-white p-5 sm:p-6" onSubmit={(e) => { e.preventDefault(); setErr(""); const fd = new FormData(e.currentTarget); run(() => updateProfile(fd), { success: "Profile updated", onFail: setErr }); }}>
      {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
      <div className="flex items-center gap-4"><Avatar name={user.name} fileId={user.avatarFileId} size={56} /><div><p className="font-medium">{user.name}</p><p className="text-sm text-muted capitalize">{user.accountType === "agency" ? "Studio" : user.accountType} account</p></div></div>
      <Field label="Full name"><input name="name" required defaultValue={user.name} className={inputCls} /></Field>
      <Field label="Email" hint="Your sign-in email can't be changed here."><input value={user.email} disabled className={inputCls} /></Field>
      <Field label="Professional role / title"><input name="title" defaultValue={user.title ?? ""} className={inputCls} /></Field>
      <Field label="Profile image" hint="PNG, JPG, WEBP or GIF up to 10 MB."><input name="avatar" type="file" accept="image/png,image/jpeg,image/webp,image/gif" className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
      <Button type="submit" variant="primary" loading={pending}>Save changes</Button>
    </form>
  );
}

export function QuickActions({ projects }: { projects: { id: string; name: string }[] }) {
  const [invite, setInvite] = useState(false);
  const [upload, setUpload] = useState(false);
  const [err, setErr] = useState("");
  const [link, setLink] = useState<string | null>(null);
  const { run, pending } = useRun();
  const tile = "flex items-center gap-2.5 rounded-lg border border-line bg-white px-3 py-2.5 text-left text-sm font-medium hover:bg-subtle";
  return (
    <>
      <div className="grid grid-cols-2 gap-2">
        <Link href="/projects/new" className={tile}><Plus size={16} className="text-accent" /> Create project</Link>
        <button className={tile} disabled={!projects.length} onClick={() => { setLink(null); setErr(""); setInvite(true); }}><UserPlus size={16} className="text-accent" /> Invite client</button>
        <button className={tile} disabled={!projects.length} onClick={() => setUpload(true)}><Upload size={16} className="text-accent" /> Upload files</button>
        <Link href="/feedback" className={tile}><MessageSquare size={16} className="text-accent" /> View all feedback</Link>
      </div>
      <UploadFilesModal open={upload} onClose={() => setUpload(false)} projects={projects} />
      <Modal open={invite} onClose={() => setInvite(false)} title="Invite a client">
        {link ? (
          <div className="space-y-3 text-sm"><p className="text-muted">No account exists for that email yet. Share this sign-up link — the project is attached as soon as they register.</p><CopyLink path={link} /><Button onClick={() => setInvite(false)}>Done</Button></div>
        ) : (
          <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); const f = new FormData(e.currentTarget); run(() => inviteClient({ projectId: String(f.get("projectId")), name: String(f.get("name")), email: String(f.get("email")) }), { success: "Client invited", onFail: setErr, onOk: (r) => (r.link ? setLink(r.link) : setInvite(false)) }); }}>
            {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
            <Field label="Project"><select name="projectId" className={inputCls}>{projects.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></Field>
            <Field label="Client name"><input name="name" required className={inputCls} /></Field>
            <Field label="Client email"><input name="email" type="email" required className={inputCls} /></Field>
            <div className="flex justify-end gap-2"><Button type="button" onClick={() => setInvite(false)}>Cancel</Button><Button type="submit" variant="primary" loading={pending}>Send invitation</Button></div>
          </form>
        )}
      </Modal>
    </>
  );
}

void Download;
void btnCls;
