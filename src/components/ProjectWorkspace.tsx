"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Archive, ArrowLeft, Check, CheckCircle2, Clock, ImagePlus, MoreHorizontal, Pencil, Send, Trash2, Undo2, Upload, UserPlus, XCircle } from "lucide-react";
import { Annotator } from "@/components/Annotator";
import { FileTable, UploadFilesModal } from "@/components/FileParts";
import { CopyLink } from "@/components/ProjectForm";
import { DueLabel } from "@/components/ProjectsExplorer";
import { Avatar, Badge, Button, Card, ConfirmDialog, DemoBadge, EmptyState, Field, Menu, MenuItem, Modal, ProgressBar, StatusBadge, Thumb, Time, useRun } from "@/components/ui";
import { archiveProject, completeProject, deleteProject, inviteClient, updateProject } from "@/app/actions/projects";
import { cancelApprovalRequest, respondToApproval, submitForApproval, uploadRevision } from "@/app/actions/revisions";
import type { ProjectDetail } from "@/lib/queries";
import { IMAGE_ACCEPT } from "@/lib/storage-client";
import { CATEGORIES, REVISION_STATUS, cx, fmtDate, inputCls, projectHref, statusMeta } from "@/lib/ui";

type Modalname = null | "upload" | "edit" | "invite" | "submit" | "approve" | "changes" | "archive" | "delete" | "file";
const TABS = [["overview", "Overview"], ["feedback", "Preview & Feedback"], ["files", "Files"], ["revisions", "Revisions"], ["approvals", "Approvals"], ["activity", "Activity"]] as const;
const errCls = "rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger";
const fileCls = "block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium";

export function ProjectWorkspace({ detail, user, initialTab, initialRevision, initialComment }: {
  detail: ProjectDetail; user: { id: string; name: string; accountType: string }; initialTab: string; initialRevision?: string; initialComment?: string;
}) {
  const { project, role, revisions, comments, requests, records } = detail;
  const staff = role !== "client";
  const isAdmin = role === "owner" || role === "admin";
  const router = useRouter();
  const { run, pending } = useRun();
  const [tab, setTabState] = useState(initialTab);
  const [revId, setRevId] = useState<string | null>(initialRevision && revisions.some((r) => r.id === initialRevision) ? initialRevision : revisions.at(-1)?.id ?? null);
  const [modal, setModal] = useState<Modalname>(null);
  useEffect(() => setTabState(initialTab), [initialTab]);
  useEffect(() => {
    if (initialRevision && revisions.some((r) => r.id === initialRevision)) setRevId(initialRevision);
  }, [initialRevision, revisions]);
  const latest = revisions.at(-1);
  const pendingReq = requests.find((r) => r.status === "pending");
  const openCount = comments.filter((c) => c.status === "open").length;
  const archived = project.status === "archived";
  const base = user.accountType === "client" ? "/portal/projects" : "/projects";

  const setTab = (t: string) => {
    setTabState(t);
    window.history.replaceState(null, "", projectHref(user.accountType, project.id, { tab: t }));
  };
  const openRevision = (id: string) => { setRevId(id); setTab("feedback"); };
  const close = () => setModal(null);

  return (
    <div>
      <Link href={base} className="mb-3 inline-flex items-center gap-1 text-sm text-muted hover:text-ink"><ArrowLeft size={14} /> {user.accountType === "client" ? "My projects" : "Projects"}</Link>
      <div className="mb-5 flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-2.5">
            <h1 className="text-[22px] font-semibold tracking-tight sm:text-2xl">{project.name}</h1>
            <StatusBadge status={project.status} />
            {project.isDemo && <DemoBadge />}
          </div>
          <p className="mt-1.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-sm text-muted">
            <span>{detail.client?.name ?? project.clientName ?? "No client yet"}{!detail.client && project.clientName ? " (invited)" : ""}</span>
            <span>·</span><span>{project.category}</span><span>·</span><span>Due <DueLabel due={project.dueDate} status={project.status} /></span>
          </p>
        </div>
        {staff && (
          <div className="flex flex-wrap items-center gap-2">
            {!archived && <Button variant="primary" onClick={() => setModal("upload")}><Upload size={15} /> {latest ? "Upload revision" : "Upload preview"}</Button>}
            {!archived && <Button onClick={() => setModal("invite")}><UserPlus size={15} /> Invite client</Button>}
            <Menu trigger={<Button aria-label="More actions" className="px-2.5"><MoreHorizontal size={16} /></Button>}>
              <MenuItem onClick={() => setModal("edit")}><Pencil size={15} /> Edit details</MenuItem>
              <MenuItem onClick={() => setModal("file")}><Upload size={15} /> Upload files</MenuItem>
              {!archived && <MenuItem onClick={() => setModal("archive")}><Archive size={15} /> Archive project</MenuItem>}
              {isAdmin && <MenuItem danger onClick={() => setModal("delete")}><Trash2 size={15} /> Delete project</MenuItem>}
            </Menu>
          </div>
        )}
      </div>

      {!archived ? (
        <ApprovalBar detail={detail} staff={staff} onSubmit={() => setModal("submit")} onApprove={() => setModal("approve")} onChanges={() => setModal("changes")} onComplete={() => run(() => completeProject(project.id), { success: "Project marked as completed" })} onWithdraw={() => pendingReq && run(() => cancelApprovalRequest(pendingReq.id), { success: "Approval request withdrawn" })} busy={pending} openCount={openCount} />
      ) : <p className="mb-5 rounded-lg border border-line bg-subtle px-4 py-3 text-sm text-muted">This project is archived. {staff ? <>Restore it from the <Link href="/archive" className="font-medium text-accent">Archive</Link> to continue working.</> : null}</p>}

      <div className="scroll-thin -mx-4 mb-5 overflow-x-auto border-b border-line px-4 sm:mx-0 sm:px-0" role="tablist">
        <div className="flex min-w-max gap-1">
          {TABS.map(([k, l]) => (
            <button key={k} role="tab" aria-selected={tab === k} onClick={() => setTab(k)} className={cx("relative whitespace-nowrap px-3 py-2.5 text-sm font-medium transition-colors", tab === k ? "text-accent" : "text-muted hover:text-ink")}>
              {l}
              {k === "feedback" && openCount > 0 && <span className="ml-1.5 rounded-full bg-soft px-1.5 py-0.5 text-[11px] text-accent">{openCount}</span>}
              {tab === k && <span className="absolute inset-x-2 -bottom-px h-0.5 rounded bg-accent" />}
            </button>
          ))}
        </div>
      </div>

      {tab === "overview" && <Overview detail={detail} onOpen={openRevision} setTab={setTab} />}
      {tab === "feedback" && <Annotator detail={detail} userId={user.id} revisionId={revId} onRevisionChange={setRevId} initialCommentId={initialComment} onUpload={staff && !archived ? () => setModal("upload") : undefined} />}
      {tab === "files" && (
        <div>
          <div className="mb-3 flex items-center justify-between"><p className="text-sm text-muted">{staff ? "Files you share are visible to the client; internal files stay private." : "Files your creator has shared with you."}</p>{staff && <Button onClick={() => setModal("file")}><Upload size={15} /> Upload files</Button>}</div>
          <FileTable files={detail.files.map((f) => ({ id: f.id, name: f.name, mime: f.mime, size: f.size, shared: f.shared, kind: "asset", createdAt: f.createdAt, uploaderName: f.uploader }))} accountType={user.accountType} canManage={staff} emptyText="No files have been shared on this project yet." />
        </div>
      )}
      {tab === "revisions" && <Revisions detail={detail} staff={staff && !archived} onOpen={openRevision} onUpload={() => setModal("upload")} />}
      {tab === "approvals" && <ApprovalsTab detail={detail} />}
      {tab === "activity" && (
        <Card className="p-5">
          {detail.activity.length === 0 ? <p className="text-sm text-muted">No activity yet.</p> : (
            <ol className="relative space-y-5 border-l border-line pl-5">
              {detail.activity.map((a) => (
                <li key={a.id} className="relative">
                  <span className="absolute -left-[26px] top-1 h-2.5 w-2.5 rounded-full border-2 border-white bg-accent ring-1 ring-line" />
                  <p className="text-sm"><span className="font-medium">{a.userName ?? "Someone"}</span> {a.message}</p>
                  <p className="text-xs text-muted"><Time date={a.createdAt} mode="datetime" /></p>
                </li>
              ))}
            </ol>
          )}
        </Card>
      )}

      {staff && <UploadRevisionModal open={modal === "upload"} onClose={close} projectId={project.id} nextVersion={(latest?.version ?? 0) + 1} canSubmit={detail.members.some((m) => m.role === "client")} />}
      {staff && <EditModal open={modal === "edit"} onClose={close} detail={detail} />}
      {staff && <InviteModal open={modal === "invite"} onClose={close} projectId={project.id} />}
      {staff && <UploadFilesModal open={modal === "file"} onClose={close} fixedProjectId={project.id} />}
      {staff && <SubmitModal open={modal === "submit"} onClose={close} projectId={project.id} version={latest?.version ?? 0} />}
      {!staff && pendingReq && <RespondModal key={modal ?? "x"} open={modal === "approve" || modal === "changes"} mode={modal === "changes" ? "changes" : "approve"} onClose={close} requestId={pendingReq.id} version={pendingReq.version} openCount={openCount} />}
      <ConfirmDialog open={modal === "archive"} onClose={close} busy={pending} title="Archive project" message="The project moves to the Archive and becomes read-only until restored. Clients keep access to what was shared." confirmLabel="Archive" onConfirm={() => run(() => archiveProject(project.id), { success: "Project archived", onOk: () => { close(); router.push("/archive"); } })} />
      <ConfirmDialog open={modal === "delete"} onClose={close} danger busy={pending} title="Delete project permanently" message={`“${project.name}”, including all revisions, comments, files and approval records, will be permanently deleted. This can't be undone.`} confirmLabel="Delete project" onConfirm={() => run(() => deleteProject(project.id), { success: "Project deleted", onOk: () => router.push("/projects") })} />
    </div>
  );
}

/* ---------------- Approval bar ---------------- */
function ApprovalBar({ detail, staff, onSubmit, onApprove, onChanges, onComplete, onWithdraw, busy, openCount }: {
  detail: ProjectDetail; staff: boolean; onSubmit: () => void; onApprove: () => void; onChanges: () => void; onComplete: () => void; onWithdraw: () => void; busy: boolean; openCount: number;
}) {
  const { project, revisions, requests, records } = detail;
  const latest = revisions.at(-1);
  const pending = requests.find((r) => r.status === "pending");
  const approved = records.find((r) => r.decision === "approved");
  const lastChanges = records.find((r) => r.decision === "changes_requested");
  const shell = "mb-5 flex flex-wrap items-center gap-x-4 gap-y-3 rounded-xl border px-4 py-3.5";

  if (!latest) return staff ? null : <div className={cx(shell, "border-line bg-white text-sm text-muted")}><Clock size={16} /> Nothing to review yet — you&apos;ll be notified when a preview is shared.</div>;

  if (!staff && pending) {
    return (
      <div className={cx(shell, "border-accent/30 bg-soft")} data-testid="review-card">
        <div className="min-w-0 flex-1 basis-72">
          <p className="text-sm font-semibold text-accent">Ready for your review · V{pending.version} — {latest.title}</p>
          <p className="mt-0.5 text-[13px] text-ink/80">{latest.notes || pending.message || "Please review the latest version."}</p>
          <p className="mt-1 text-xs text-muted">{openCount > 0 ? `${openCount} outstanding comment${openCount > 1 ? "s" : ""} still open` : "No outstanding feedback"} · requested by {pending.requester} <Time date={pending.createdAt} /></p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button onClick={onChanges} className="bg-white"><XCircle size={15} /> REQUEST CHANGES</Button>
          <Button variant="primary" onClick={onApprove}><Check size={15} /> APPROVE DESIGN</Button>
        </div>
      </div>
    );
  }
  if (project.status === "approved" || project.status === "completed") {
    return (
      <div className={cx(shell, "border-success/30 bg-success/5")} data-testid="approval-record">
        <CheckCircle2 size={20} className="text-success" />
        <div className="min-w-0 flex-1 basis-64">
          <p className="text-sm font-semibold text-success">{project.status === "completed" ? "Completed" : "Approved"}{approved ? ` · V${approved.version}` : ""}</p>
          <p className="text-[13px] text-ink/80">{approved ? `Approved by ${approved.userName} on ${fmtDate(approved.createdAt)}.` : "Approved."}{approved?.note ? ` “${approved.note}”` : ""}</p>
        </div>
        {staff && project.status === "approved" && <Button variant="primary" loading={busy} onClick={onComplete}><Check size={15} /> Mark as completed</Button>}
      </div>
    );
  }
  if (pending) {
    return (
      <div className={cx(shell, "border-warning/30 bg-warning/5")}>
        <Clock size={20} className="text-warning" />
        <div className="min-w-0 flex-1 basis-64"><p className="text-sm font-semibold text-warning">Awaiting client approval · V{pending.version}</p><p className="text-[13px] text-ink/80">Submitted <Time date={pending.createdAt} />. The client can approve or request changes from their portal.</p></div>
        <Button loading={busy} onClick={onWithdraw}><Undo2 size={15} /> Withdraw request</Button>
      </div>
    );
  }
  if (project.status === "revision_required" && lastChanges) {
    return (
      <div className={cx(shell, "border-danger/25 bg-danger/5")}>
        <XCircle size={20} className="text-danger" />
        <div className="min-w-0 flex-1 basis-64"><p className="text-sm font-semibold text-danger">Changes requested on V{lastChanges.version}</p><p className="text-[13px] text-ink/80">{lastChanges.userName}: “{lastChanges.note}”</p>{staff && <p className="mt-0.5 text-xs text-muted">Resolve the feedback, upload a new revision, then submit it for approval.</p>}</div>
        {staff && <Button variant="primary" onClick={onSubmit}><Send size={15} /> Submit V{latest.version} for approval</Button>}
      </div>
    );
  }
  if (staff) {
    return (
      <div className={cx(shell, "border-line bg-white")}>
        <Send size={18} className="text-muted" />
        <div className="min-w-0 flex-1 basis-64"><p className="text-sm font-semibold">V{latest.version} isn&apos;t submitted for approval yet</p><p className="text-[13px] text-muted">When feedback is resolved, send it to the client for an explicit sign-off.</p></div>
        <Button variant="primary" onClick={onSubmit}><Send size={15} /> Submit for approval</Button>
      </div>
    );
  }
  return <div className={cx(shell, "border-line bg-white text-sm text-muted")}><Clock size={16} /> Nothing needs your approval right now. Leave feedback on the latest preview any time.</div>;
}

/* ---------------- Overview ---------------- */
function Overview({ detail, onOpen, setTab }: { detail: ProjectDetail; onOpen: (id: string) => void; setTab: (t: string) => void }) {
  const { project, revisions, comments, client, members, files, records, activity } = detail;
  const latest = revisions.at(-1);
  const open = comments.filter((c) => c.status === "open").length;
  const last = records[0];
  const row = (l: string, v: React.ReactNode) => <div className="flex items-center justify-between gap-3 py-2 text-sm"><dt className="text-muted">{l}</dt><dd className="text-right font-medium">{v}</dd></div>;
  return (
    <div className="grid gap-5 lg:grid-cols-[1fr_340px]">
      <div className="space-y-5">
        <Card className="overflow-hidden">
          {latest ? (
            <button onClick={() => onOpen(latest.id)} className="block w-full text-left" aria-label="Open preview">
              <Thumb fileId={latest.fileId} name={project.name} className="aspect-[16/8] w-full border-b border-line" />
              <div className="flex flex-wrap items-center justify-between gap-2 p-4"><div><p className="text-sm font-semibold">Current preview · V{latest.version} — {latest.title}</p><p className="text-xs text-muted">Uploaded by {latest.uploader} <Time date={latest.createdAt} /></p></div><Badge tone="accent">{open} open comment{open === 1 ? "" : "s"} — open preview →</Badge></div>
            </button>
          ) : <div className="p-6"><EmptyState icon={<ImagePlus size={18} />} title="No preview yet" text="Upload a preview image in the Preview & Feedback tab." /></div>}
        </Card>
        <Card className="p-5"><h2 className="mb-2 text-sm font-semibold">About this project</h2><p className="whitespace-pre-wrap text-sm text-muted">{project.description || "No description provided."}</p></Card>
        <Card className="p-5">
          <div className="mb-3 flex items-center justify-between"><h2 className="text-sm font-semibold">Shared files</h2><button onClick={() => setTab("files")} className="text-[13px] font-medium text-accent hover:underline">View all</button></div>
          {files.length === 0 ? <p className="text-sm text-muted">No files shared yet.</p> : <ul className="space-y-1.5">{files.slice(0, 4).map((f) => <li key={f.id}><a className="text-sm hover:text-accent" href={`/api/files/${f.id}`} target="_blank" rel="noreferrer">{f.name}</a></li>)}</ul>}
        </Card>
        <Card className="p-5">
          <div className="mb-3 flex items-center justify-between"><h2 className="text-sm font-semibold">Recent activity</h2><button onClick={() => setTab("activity")} className="text-[13px] font-medium text-accent hover:underline">View all</button></div>
          {activity.length === 0 ? <p className="text-sm text-muted">No activity yet.</p> : <ul className="space-y-3">{activity.slice(0, 5).map((a) => <li key={a.id} className="flex gap-2.5"><Avatar name={a.userName ?? "?"} fileId={a.userAvatar} size={22} /><p className="flex-1 text-sm"><span className="font-medium">{a.userName}</span> {a.message}</p><span className="text-xs text-muted"><Time date={a.createdAt} /></span></li>)}</ul>}
        </Card>
      </div>
      <div className="space-y-5">
        <Card className="p-5">
          <h2 className="mb-1 text-sm font-semibold">Details</h2>
          <dl className="divide-y divide-line">
            {row("Status", <StatusBadge status={project.status} />)}
            {row("Progress", <span className="flex items-center gap-2"><span className="w-20"><ProgressBar value={project.progress} /></span>{project.progress}%</span>)}
            {row("Deadline", <DueLabel due={project.dueDate} status={project.status} />)}
            {row("Started", fmtDate(project.startDate))}
            {row("Category", project.category)}
            {row("Workspace", detail.workspaceName)}
            {row("Latest version", latest ? `V${latest.version}` : "—")}
            {row("Feedback", `${open} open · ${comments.length} total`)}
            {row("Last decision", last ? `${last.decision === "approved" ? "Approved" : "Changes requested"} (V${last.version})` : "—")}
          </dl>
        </Card>
        <Card className="p-5">
          <h2 className="mb-3 text-sm font-semibold">Client</h2>
          {client || project.clientName ? (
            <div className="flex items-center gap-3"><Avatar name={client?.name ?? project.clientName ?? "?"} fileId={client?.avatarFileId} size={36} /><div className="min-w-0"><p className="truncate text-sm font-medium">{client?.name ?? project.clientName}</p><p className="truncate text-xs text-muted">{client ? client.title ?? client.email : `${project.clientEmail} · invitation pending`}</p></div></div>
          ) : <p className="text-sm text-muted">No client has been invited yet.</p>}
          <h3 className="mb-2 mt-5 text-[13px] font-medium text-muted">Project members</h3>
          <ul className="space-y-2">{members.map((m) => <li key={m.userId} className="flex items-center gap-2 text-sm"><Avatar name={m.name} fileId={m.avatarFileId} size={22} /><span className="flex-1 truncate">{m.name}</span><span className="text-xs capitalize text-muted">{m.role}</span></li>)}</ul>
        </Card>
      </div>
    </div>
  );
}

/* ---------------- Revisions + compare ---------------- */
function Revisions({ detail, staff, onOpen, onUpload }: { detail: ProjectDetail; staff: boolean; onOpen: (id: string) => void; onUpload: () => void }) {
  const { revisions } = detail;
  const [a, setA] = useState(revisions.at(-2)?.id ?? revisions[0]?.id);
  const [b, setB] = useState(revisions.at(-1)?.id);
  const [mode, setMode] = useState<"side" | "blend">("side");
  const [mix, setMix] = useState(50);
  const ra = revisions.find((r) => r.id === a);
  const rb = revisions.find((r) => r.id === b);
  if (!revisions.length) return <EmptyState icon={<ImagePlus size={18} />} title="No revisions yet" text="Each uploaded preview becomes a numbered version with its own feedback." action={staff ? <Button variant="primary" onClick={onUpload}><Upload size={15} /> Upload preview</Button> : undefined} />;
  const sel = "h-9 rounded-lg border border-line bg-white px-2.5 text-sm";
  return (
    <div className="space-y-5">
      {revisions.length > 1 && (
        <Card className="p-4 sm:p-5">
          <div className="mb-4 flex flex-wrap items-center gap-2">
            <h2 className="mr-2 text-sm font-semibold">Compare versions</h2>
            <select className={sel} value={a} onChange={(e) => setA(e.target.value)} aria-label="Compare from">{revisions.map((r) => <option key={r.id} value={r.id}>V{r.version} · {r.title}</option>)}</select>
            <span className="text-muted">vs</span>
            <select className={sel} value={b} onChange={(e) => setB(e.target.value)} aria-label="Compare to">{revisions.map((r) => <option key={r.id} value={r.id}>V{r.version} · {r.title}</option>)}</select>
            <div className="ml-auto flex overflow-hidden rounded-lg border border-line">
              {(["side", "blend"] as const).map((m) => <button key={m} onClick={() => setMode(m)} aria-pressed={mode === m} className={cx("px-3 py-1.5 text-[13px] font-medium", mode === m ? "bg-soft text-accent" : "text-muted hover:bg-subtle")}>{m === "side" ? "Side by side" : "Blend"}</button>)}
            </div>
          </div>
          {ra && rb && mode === "side" && (
            <div className="grid gap-3 sm:grid-cols-2">
              {[ra, rb].map((r, i) => (
                <figure key={i} className="overflow-hidden rounded-lg border border-line"><figcaption className="border-b border-line bg-subtle px-3 py-1.5 text-xs font-medium">V{r.version} · {r.title}</figcaption>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <div className="scroll-thin max-h-[60vh] overflow-auto"><img src={`/api/files/${r.fileId}`} alt={`Version ${r.version}`} className="block w-full" /></div></figure>
              ))}
            </div>
          )}
          {ra && rb && mode === "blend" && (
            <div>
              <div className="scroll-thin max-h-[60vh] overflow-auto rounded-lg border border-line">
                <div className="relative">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={`/api/files/${ra.fileId}`} alt={`Version ${ra.version}`} className="block w-full" />
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={`/api/files/${rb.fileId}`} alt={`Version ${rb.version}`} className="absolute inset-0 h-full w-full" style={{ opacity: mix / 100 }} />
                </div>
              </div>
              <div className="mt-3 flex items-center gap-3 text-xs text-muted"><span>V{ra.version}</span><input type="range" min={0} max={100} value={mix} onChange={(e) => setMix(+e.target.value)} aria-label="Blend" className="flex-1 accent-[#4055E8]" /><span>V{rb.version}</span></div>
            </div>
          )}
        </Card>
      )}
      <ol className="space-y-3">
        {revisions.map((r) => (
          <li key={r.id}>
            <Card className={cx("flex flex-wrap items-start gap-4 p-4", r.isLatest && "border-accent/40")}>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={`/api/files/${r.fileId}`} alt="" loading="lazy" className="h-20 w-28 shrink-0 rounded-md border border-line bg-subtle object-cover object-top" />
              <div className="min-w-0 flex-1 basis-60">
                <div className="flex flex-wrap items-center gap-2"><h3 className="text-sm font-semibold">V{r.version} — {r.title}</h3>{r.isLatest && <Badge tone="accent">Latest</Badge>}<Badge tone={REVISION_STATUS[r.status]?.tone}>{REVISION_STATUS[r.status]?.label}</Badge></div>
                <p className="mt-0.5 text-xs text-muted">Uploaded by {r.uploader} · <Time date={r.createdAt} mode="datetime" /> · {r.totalCount} comment{r.totalCount === 1 ? "" : "s"} ({r.openCount} open)</p>
                {r.notes && <p className="mt-2 text-sm">{r.notes}</p>}
              </div>
              <div className="flex gap-2"><Button size="sm" onClick={() => onOpen(r.id)}>{r.isLatest ? "Open & comment" : "Open version"}</Button></div>
            </Card>
          </li>
        ))}
      </ol>
    </div>
  );
}

/* ---------------- Approvals tab ---------------- */
function ApprovalsTab({ detail }: { detail: ProjectDetail }) {
  const { requests, records } = detail;
  const tone: Record<string, string> = { pending: "warning", approved: "success", changes_requested: "danger", cancelled: "neutral" };
  const label: Record<string, string> = { pending: "Pending", approved: "Approved", changes_requested: "Changes requested", cancelled: "Withdrawn" };
  return (
    <div className="grid gap-5 lg:grid-cols-2">
      <section>
        <h2 className="mb-3 text-sm font-semibold">Approval requests</h2>
        {requests.length === 0 ? <EmptyState title="No approval requests yet" text="Requests appear here when a revision is submitted to the client." /> : (
          <Card className="divide-y divide-line">{requests.map((r) => (
            <div key={r.id} className="px-4 py-3.5"><div className="flex items-center justify-between gap-2"><p className="text-sm font-medium">V{r.version} submitted</p><Badge tone={tone[r.status]}>{label[r.status]}</Badge></div><p className="mt-0.5 text-xs text-muted">By {r.requester} · <Time date={r.createdAt} mode="datetime" /></p>{r.message && <p className="mt-1.5 text-sm">“{r.message}”</p>}</div>
          ))}</Card>
        )}
      </section>
      <section>
        <h2 className="mb-3 text-sm font-semibold">Approval history</h2>
        {records.length === 0 ? <EmptyState title="No decisions yet" text="Approvals and change requests are recorded here with the exact revision." /> : (
          <Card className="divide-y divide-line">{records.map((r) => (
            <div key={r.id} className="px-4 py-3.5"><div className="flex items-center justify-between gap-2"><p className="text-sm font-medium">{r.userName} · V{r.version}</p><Badge tone={r.decision === "approved" ? "success" : "danger"}>{r.decision === "approved" ? "Approved" : "Changes requested"}</Badge></div><p className="mt-0.5 text-xs text-muted"><Time date={r.createdAt} mode="datetime" /></p>{r.note && <p className="mt-1.5 text-sm">“{r.note}”</p>}</div>
          ))}</Card>
        )}
      </section>
    </div>
  );
}

/* ---------------- Modals ---------------- */
function UploadRevisionModal({ open, onClose, projectId, nextVersion, canSubmit }: { open: boolean; onClose: () => void; projectId: string; nextVersion: number; canSubmit: boolean }) {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  return (
    <Modal open={open} onClose={onClose} title={`Upload V${nextVersion}`}>
      <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); const fd = new FormData(e.currentTarget); fd.set("projectId", projectId); run(() => uploadRevision(fd), { success: `V${nextVersion} uploaded`, onFail: setErr, onOk: onClose }); }}>
        {err && <p role="alert" className={errCls}>{err}</p>}
        <Field label="Preview image" hint="PNG, JPG, WEBP or GIF up to 10 MB. For websites, upload a full-page screenshot."><input name="file" type="file" required accept={IMAGE_ACCEPT} className={fileCls} /></Field>
        <Field label="Version title"><input name="title" className={inputCls} placeholder={nextVersion === 1 ? "Initial design" : `Revision ${nextVersion - 1}`} maxLength={120} /></Field>
        <Field label="Revision notes" hint="Tell your client what changed."><textarea name="notes" rows={3} className={inputCls} maxLength={2000} /></Field>
        {canSubmit && <label className="flex items-center gap-2 text-sm"><input type="checkbox" name="submit" value="1" className="h-4 w-4 accent-[#4055E8]" /> Also submit for client approval</label>}
        <div className="flex justify-end gap-2"><Button type="button" onClick={onClose}>Cancel</Button><Button type="submit" variant="primary" loading={pending}><Upload size={15} /> Upload</Button></div>
      </form>
    </Modal>
  );
}

function SubmitModal({ open, onClose, projectId, version }: { open: boolean; onClose: () => void; projectId: string; version: number }) {
  const { run, pending } = useRun();
  const [msg, setMsg] = useState("");
  return (
    <Modal open={open} onClose={onClose} title={`Submit V${version} for approval`} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={pending} onClick={() => run(() => submitForApproval({ projectId, message: msg }), { success: "Submitted for client approval", onOk: onClose })}><Send size={15} /> Send to client</Button></>}>
      <p className="mb-3 text-sm text-muted">Your client is notified and can approve the design or request changes. Project status becomes <strong>In review</strong>.</p>
      <Field label="Message to client (optional)"><textarea rows={3} value={msg} onChange={(e) => setMsg(e.target.value)} className={inputCls} /></Field>
    </Modal>
  );
}

function RespondModal({ open, onClose, mode, requestId, version, openCount }: { open: boolean; onClose: () => void; mode: "approve" | "changes"; requestId: string; version: number; openCount: number }) {
  const { run, pending } = useRun();
  const [note, setNote] = useState("");
  const [err, setErr] = useState("");
  const approve = mode === "approve";
  return (
    <Modal open={open} onClose={onClose} title={approve ? `Approve V${version}` : "Request changes"} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={pending} disabled={!approve && note.trim().length < 3} onClick={() => run(() => respondToApproval({ requestId, decision: approve ? "approved" : "changes_requested", note }), { success: approve ? "Design approved — thank you!" : "Changes requested", onFail: setErr, onOk: onClose })}>{approve ? "Approve design" : "Send change request"}</Button></>}>
      {err && <p role="alert" className={cx(errCls, "mb-3")}>{err}</p>}
      {approve ? (
        <p className="mb-3 text-sm text-muted">You&apos;re approving <strong>V{version}</strong> as the final deliverable. This is recorded with your name and the date.{openCount > 0 && <span className="mt-2 block text-warning">There {openCount === 1 ? "is" : "are"} still {openCount} open comment{openCount > 1 ? "s" : ""}. You can still approve.</span>}</p>
      ) : <p className="mb-3 text-sm text-muted">Explain what should change. Your creator is notified and the project moves to <strong>Revision required</strong>.</p>}
      <Field label={approve ? "Note (optional)" : "What needs to change?"}><textarea autoFocus rows={4} value={note} onChange={(e) => setNote(e.target.value)} className={inputCls} maxLength={2000} /></Field>
    </Modal>
  );
}

function InviteModal({ open, onClose, projectId }: { open: boolean; onClose: () => void; projectId: string }) {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  const [link, setLink] = useState<string | null>(null);
  return (
    <Modal open={open} onClose={() => { onClose(); setLink(null); }} title="Invite a client">
      {link ? (
        <div className="space-y-3 text-sm"><p className="text-muted">No account exists for that email yet. Email isn&apos;t configured here, so share this sign-up link — the project is attached as soon as they register with the invited email.</p><CopyLink path={link} /><Button onClick={() => { onClose(); setLink(null); }}>Done</Button></div>
      ) : (
        <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); setErr(""); const f = new FormData(e.currentTarget); run(() => inviteClient({ projectId, name: String(f.get("name")), email: String(f.get("email")) }), { success: "Client invited", onFail: setErr, onOk: (r) => (r.link ? setLink(r.link) : onClose()) }); }}>
          {err && <p role="alert" className={errCls}>{err}</p>}
          <Field label="Client name"><input name="name" required className={inputCls} /></Field>
          <Field label="Client email"><input name="email" type="email" required className={inputCls} /></Field>
          <div className="flex justify-end gap-2"><Button type="button" onClick={onClose}>Cancel</Button><Button type="submit" variant="primary" loading={pending}>Send invitation</Button></div>
        </form>
      )}
    </Modal>
  );
}

function EditModal({ open, onClose, detail }: { open: boolean; onClose: () => void; detail: ProjectDetail }) {
  const p = detail.project;
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  const [progress, setProgress] = useState(p.progress);
  const manual = ["planning", "in_progress", "in_review", "revision_required"];
  const options = useMemo(() => (manual.includes(p.status) ? manual : [p.status, ...manual]), [p.status]);
  return (
    <Modal open={open} onClose={onClose} title="Edit project" wide>
      <form className="grid gap-4 sm:grid-cols-2" onSubmit={(e) => {
        e.preventDefault(); setErr("");
        const f = new FormData(e.currentTarget);
        run(() => updateProject({ projectId: p.id, name: String(f.get("name")), description: String(f.get("description")), category: String(f.get("category")), status: String(f.get("status")), progress, startDate: String(f.get("startDate")), dueDate: String(f.get("dueDate")) }), { success: "Project updated", onFail: setErr, onOk: onClose });
      }}>
        {err && <p role="alert" className={cx(errCls, "sm:col-span-2")}>{err}</p>}
        <Field label="Project name" className="sm:col-span-2"><input name="name" required defaultValue={p.name} className={inputCls} /></Field>
        <Field label="Description" className="sm:col-span-2"><textarea name="description" rows={3} defaultValue={p.description} className={inputCls} /></Field>
        <Field label="Category"><select name="category" defaultValue={p.category} className={inputCls}>{CATEGORIES.map((c) => <option key={c}>{c}</option>)}</select></Field>
        <Field label="Status" hint="Approved and Completed are set by the approval workflow."><select name="status" defaultValue={p.status} className={inputCls}>{options.map((s) => <option key={s} value={s} disabled={!manual.includes(s)}>{statusMeta(s).label}</option>)}</select></Field>
        <Field label="Start date"><input name="startDate" type="date" defaultValue={p.startDate ?? ""} className={inputCls} /></Field>
        <Field label="Due date"><input name="dueDate" type="date" defaultValue={p.dueDate ?? ""} className={inputCls} /></Field>
        <Field label={`Progress — ${progress}%`} className="sm:col-span-2"><input type="range" min={0} max={100} step={5} value={progress} onChange={(e) => setProgress(+e.target.value)} className="w-full accent-[#4055E8]" /></Field>
        <div className="flex justify-end gap-2 sm:col-span-2"><Button type="button" onClick={onClose}>Cancel</Button><Button type="submit" variant="primary" loading={pending}>Save changes</Button></div>
      </form>
    </Modal>
  );
}
