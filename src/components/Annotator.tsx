"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { Check, CornerDownRight, ExternalLink, ImagePlus, MessageSquarePlus, Pencil, RotateCcw, Trash2, X } from "lucide-react";
import { Avatar, Badge, Button, ConfirmDialog, EmptyState, Time, useRun } from "@/components/ui";
import { addComment, addReply, deleteComment, editComment, setCommentStatus } from "@/app/actions/feedback";
import { REVISION_STATUS, cx, inputCls } from "@/lib/ui";
import type { ProjectDetail } from "@/lib/queries";

type Comment = ProjectDetail["comments"][number];

export function Annotator({ detail, userId, revisionId, onRevisionChange, initialCommentId, onUpload }: {
  detail: ProjectDetail; userId: string; revisionId: string | null; onRevisionChange: (id: string) => void; initialCommentId?: string; onUpload?: () => void;
}) {
  const { revisions, comments, role, project } = detail;
  const rev = revisions.find((r) => r.id === revisionId) ?? revisions[revisions.length - 1];
  const isLatest = !!rev?.isLatest;
  const { run, pending } = useRun();
  const [selected, setSelected] = useState<string | null>(initialCommentId ?? null);
  const [draft, setDraft] = useState<{ x: number; y: number } | null>(null);
  const [text, setText] = useState("");
  const [filter, setFilter] = useState<"all" | "open" | "resolved">("all");
  const [editing, setEditing] = useState<string | null>(null);
  const [editText, setEditText] = useState("");
  const [replyText, setReplyText] = useState<Record<string, string>>({});
  const [del, setDel] = useState<Comment | null>(null);
  const listRef = useRef<HTMLDivElement>(null);

  const all = useMemo(() => comments.filter((c) => c.revisionId === rev?.id).sort((a, b) => a.number - b.number), [comments, rev?.id]);
  const shown = all.filter((c) => filter === "all" || c.status === filter);
  const open = all.filter((c) => c.status === "open").length;
  const nextNumber = (all.at(-1)?.number ?? 0) + 1;

  useEffect(() => {
    if (!initialCommentId) return;
    setSelected(initialCommentId);
    setTimeout(() => document.getElementById("c-" + initialCommentId)?.scrollIntoView({ block: "nearest" }), 50);
  }, [initialCommentId]);

  if (!rev) {
    return (
      <EmptyState icon={<ImagePlus size={18} />} title="No preview uploaded yet"
        text={role === "client" ? "Your creator hasn't shared a preview yet. You'll be notified when one is available." : "Upload a PNG, JPG, WEBP or GIF to start collecting pinned feedback. Websites can be shared as screenshots."}
        action={onUpload ? <Button variant="primary" onClick={onUpload}><ImagePlus size={15} /> Upload preview</Button> : undefined} />
    );
  }

  function place(e: React.MouseEvent<HTMLDivElement>) {
    if (!isLatest || (e.target as HTMLElement).closest("[data-pin]")) return;
    const r = e.currentTarget.getBoundingClientRect();
    setDraft({ x: Math.max(0, Math.min(100, ((e.clientX - r.left) / r.width) * 100)), y: Math.max(0, Math.min(100, ((e.clientY - r.top) / r.height) * 100)) });
    setSelected(null);
    setText("");
  }
  function pick(id: string, scroll = false) {
    setSelected((s) => (s === id && !scroll ? null : id));
    setDraft(null);
    if (scroll) document.getElementById("c-" + id)?.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }
  function submit() {
    if (!draft || !rev) return;
    run(() => addComment({ projectId: project.id, revisionId: rev.id, x: draft.x, y: draft.y, body: text }), {
      success: "Comment added", onOk: (r) => { setDraft(null); setText(""); setSelected(r.id); },
    });
  }

  const visiblePins = all.filter((c) => filter === "all" || c.status === filter || c.id === selected);

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_360px]">
      <div className="min-w-0">
        <div className="mb-3 flex flex-wrap items-center gap-2">
          <select aria-label="Version" value={rev.id} onChange={(e) => { onRevisionChange(e.target.value); setSelected(null); setDraft(null); }} className="h-9 rounded-lg border border-line bg-white px-2.5 text-sm font-medium focus:border-accent focus:outline-none">
            {[...revisions].reverse().map((r) => <option key={r.id} value={r.id}>V{r.version} · {r.title}{r.isLatest ? " (latest)" : ""}</option>)}
          </select>
          <Badge tone={REVISION_STATUS[rev.status]?.tone}>{REVISION_STATUS[rev.status]?.label}</Badge>
          <a href={`/api/files/${rev.fileId}`} target="_blank" rel="noreferrer" className="ml-auto inline-flex items-center gap-1 text-[13px] font-medium text-muted hover:text-accent"><ExternalLink size={14} /> Full size</a>
        </div>
        {isLatest ? (
          <p className="mb-3 flex items-center gap-2 rounded-lg bg-soft px-3 py-2 text-[13px] text-accent"><MessageSquarePlus size={15} className="shrink-0" /> Click or tap anywhere on the preview to drop a pin and leave feedback.</p>
        ) : (
          <p className="mb-3 flex flex-wrap items-center gap-2 rounded-lg border border-warning/30 bg-warning/5 px-3 py-2 text-[13px] text-warning">
            You&apos;re viewing V{rev.version}, an earlier version. Its feedback is kept here as read-only history.
            <button className="font-medium underline" onClick={() => onRevisionChange(revisions[revisions.length - 1].id)}>Go to latest</button>
          </p>
        )}
        <div className="scroll-thin overflow-auto rounded-xl border border-line bg-white lg:max-h-[78vh]">
          <div className={cx("relative", isLatest ? "cursor-crosshair" : "cursor-default")} onClick={place} data-testid="preview-surface">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={`/api/files/${rev.fileId}`} alt={`${project.name} version ${rev.version}`} draggable={false} className="block h-auto w-full select-none" />
            {visiblePins.map((c) => (
              <button key={c.id} data-pin onClick={(e) => { e.stopPropagation(); pick(c.id, true); }} aria-label={`Comment ${c.number}: ${c.body}`} aria-pressed={selected === c.id}
                className={cx("absolute flex h-8 w-8 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border-2 border-white text-xs font-semibold text-white shadow-md transition-transform sm:h-7 sm:w-7", c.status === "resolved" ? "bg-success" : "bg-accent", selected === c.id ? "z-20 scale-125 ring-4 ring-accent/30" : "z-10 hover:scale-110", c.status === "resolved" && selected !== c.id && "opacity-70")}
                style={{ left: `${c.x}%`, top: `${c.y}%` }}>
                {c.status === "resolved" ? <Check size={14} /> : c.number}
              </button>
            ))}
            {draft && (
              <div data-pin className="absolute z-30" style={{ left: `${draft.x}%`, top: `${draft.y}%` }} onClick={(e) => e.stopPropagation()}>
                <span className="absolute flex h-8 w-8 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border-2 border-dashed border-accent bg-white text-xs font-semibold text-accent shadow-md sm:h-7 sm:w-7">{nextNumber}</span>
                <div className={cx("fade-in absolute w-64 rounded-xl border border-line bg-white p-3 shadow-xl sm:w-72", draft.x > 50 ? "right-[-14px]" : "left-[-14px]", draft.y > 65 ? "bottom-5" : "top-5")}>
                  <textarea autoFocus rows={3} value={text} onChange={(e) => setText(e.target.value)} maxLength={2000} placeholder="Leave feedback on this spot…" aria-label="Comment text" className={inputCls}
                    onKeyDown={(e) => { if (e.key === "Enter" && (e.metaKey || e.ctrlKey) && text.trim()) submit(); if (e.key === "Escape") setDraft(null); }} />
                  <div className="mt-2 flex justify-end gap-2">
                    <Button size="sm" onClick={() => setDraft(null)}>Cancel</Button>
                    <Button size="sm" variant="primary" loading={pending} disabled={!text.trim()} onClick={submit}>Comment</Button>
                  </div>
                </div>
              </div>
            )}
          </div>
        </div>
        {rev.notes && <p className="mt-3 rounded-lg bg-subtle px-3 py-2.5 text-sm"><span className="font-medium">Revision notes · </span>{rev.notes}</p>}
      </div>

      <aside className="flex min-h-0 flex-col rounded-xl border border-line bg-white lg:sticky lg:top-20 lg:max-h-[calc(100vh-6rem)]" aria-label="Feedback">
        <div className="border-b border-line p-3.5">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-semibold">Feedback <span className="font-normal text-muted">· V{rev.version}</span></h3>
            <span className="text-xs text-muted">{open} open</span>
          </div>
          <div className="mt-2.5 flex gap-1" role="tablist">
            {(["all", "open", "resolved"] as const).map((f) => (
              <button key={f} role="tab" aria-selected={filter === f} onClick={() => setFilter(f)} className={cx("rounded-md px-2.5 py-1 text-xs font-medium capitalize", filter === f ? "bg-soft text-accent" : "text-muted hover:bg-subtle")}>
                {f} <span className="opacity-60">{f === "all" ? all.length : all.filter((c) => c.status === f).length}</span>
              </button>
            ))}
          </div>
        </div>
        <div ref={listRef} className="scroll-thin flex-1 divide-y divide-line overflow-y-auto">
          {shown.length === 0 && <p className="px-4 py-10 text-center text-sm text-muted">{all.length ? `No ${filter} comments.` : isLatest ? "No comments yet. Click on the preview to add the first one." : "No comments were left on this version."}</p>}
          {shown.map((c) => {
            const sel = selected === c.id;
            const mine = c.authorId === userId;
            const canDelete = mine || role === "owner" || role === "admin";
            return (
              <div key={c.id} id={"c-" + c.id} className={cx("p-3.5 transition-colors", sel ? "bg-soft/50" : "hover:bg-bg")}>
                <div className="flex cursor-pointer items-start gap-2.5" onClick={() => pick(c.id)} role="button" tabIndex={0} onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && pick(c.id)}>
                  <span className={cx("mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs font-semibold text-white", c.status === "resolved" ? "bg-success" : "bg-accent")}>{c.number}</span>
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-1.5 text-xs">
                      <Avatar name={c.authorName} fileId={c.authorAvatar} size={18} />
                      <span className="font-medium">{c.authorName}</span>
                      <span className="text-muted">· <Time date={c.createdAt} />{c.editedAt ? " · edited" : ""}</span>
                    </div>
                    {editing === c.id ? null : <p className="mt-1 whitespace-pre-wrap break-words text-sm">{c.body}</p>}
                    <div className="mt-1.5 flex items-center gap-2 text-xs text-muted">
                      <Badge tone={c.status === "resolved" ? "success" : "warning"}>{c.status === "resolved" ? "Resolved" : "Open"}</Badge>
                      <span>{c.replies.length} repl{c.replies.length === 1 ? "y" : "ies"}</span>
                    </div>
                  </div>
                </div>
                {editing === c.id && (
                  <div className="mt-2 space-y-2">
                    <textarea rows={3} value={editText} onChange={(e) => setEditText(e.target.value)} className={inputCls} aria-label="Edit comment" />
                    <div className="flex justify-end gap-2"><Button size="sm" onClick={() => setEditing(null)}>Cancel</Button><Button size="sm" variant="primary" loading={pending} disabled={!editText.trim()} onClick={() => run(() => editComment({ commentId: c.id, body: editText }), { success: "Comment updated", onOk: () => setEditing(null) })}>Save</Button></div>
                  </div>
                )}
                {sel && editing !== c.id && (
                  <div className="fade-in mt-3 space-y-3 pl-8">
                    {c.replies.map((r) => (
                      <div key={r.id} className="flex gap-2">
                        <Avatar name={r.authorName} fileId={r.authorAvatar} size={20} />
                        <div className="min-w-0 flex-1 rounded-lg bg-subtle px-2.5 py-2"><p className="text-xs"><span className="font-medium">{r.authorName}</span> <span className="text-muted">· <Time date={r.createdAt} /></span></p><p className="mt-0.5 whitespace-pre-wrap break-words text-sm">{r.body}</p></div>
                      </div>
                    ))}
                    <div className="flex items-start gap-2">
                      <CornerDownRight size={14} className="mt-2.5 shrink-0 text-muted" />
                      <textarea rows={1} value={replyText[c.id] ?? ""} onChange={(e) => setReplyText((s) => ({ ...s, [c.id]: e.target.value }))} placeholder="Reply…" aria-label="Reply" className={cx(inputCls, "min-h-9 resize-y")}
                        onKeyDown={(e) => { if (e.key === "Enter" && (e.metaKey || e.ctrlKey) && replyText[c.id]?.trim()) run(() => addReply({ commentId: c.id, body: replyText[c.id] }), { onOk: () => setReplyText((s) => ({ ...s, [c.id]: "" })) }); }} />
                      <Button size="sm" variant="primary" loading={pending} disabled={!replyText[c.id]?.trim()} onClick={() => run(() => addReply({ commentId: c.id, body: replyText[c.id] }), { success: "Reply sent", onOk: () => setReplyText((s) => ({ ...s, [c.id]: "" })) })}>Reply</Button>
                    </div>
                    <div className="flex flex-wrap gap-1.5">
                      {c.status === "open"
                        ? <Button size="sm" variant="soft" loading={pending} onClick={() => run(() => setCommentStatus({ commentId: c.id, status: "resolved" }), { success: "Marked as resolved" })}><Check size={14} /> Resolve</Button>
                        : <Button size="sm" loading={pending} onClick={() => run(() => setCommentStatus({ commentId: c.id, status: "open" }), { success: "Comment reopened" })}><RotateCcw size={14} /> Reopen</Button>}
                      {mine && <Button size="sm" variant="ghost" onClick={() => { setEditing(c.id); setEditText(c.body); }}><Pencil size={13} /> Edit</Button>}
                      {canDelete && <Button size="sm" variant="ghost" className="text-danger hover:text-danger" onClick={() => setDel(c)}><Trash2 size={13} /> Delete</Button>}
                    </div>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </aside>
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger busy={pending} title="Delete comment" message={`Comment #${del?.number} and its ${del?.replies.length ?? 0} repl${del?.replies.length === 1 ? "y" : "ies"} will be permanently deleted.`} confirmLabel="Delete comment"
        onConfirm={() => del && run(() => deleteComment(del.id), { success: "Comment deleted", onOk: () => { setDel(null); setSelected(null); }, onFail: () => setDel(null) })} />
    </div>
  );
}

void X;
