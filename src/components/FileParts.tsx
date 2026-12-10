"use client";

import { useState } from "react";
import Link from "next/link";
import { Download, EyeOff, Share2, Trash2, Upload } from "lucide-react";
import { Badge, Button, ConfirmDialog, FileThumb, Field, Modal, Time, useRun } from "@/components/ui";
import { deleteFile, toggleFileShare, uploadFiles } from "@/app/actions/projects";
import { FILE_ACCEPT } from "@/lib/storage-client";
import { fileKind, formatBytes, inputCls, projectHref } from "@/lib/ui";

export type FileRowData = { id: string; name: string; mime: string; size: number; shared: boolean; kind?: string; createdAt: Date; uploaderName: string; projectId?: string; projectName?: string };

export function UploadFilesModal({ open, onClose, projects, fixedProjectId }: { open: boolean; onClose: () => void; projects?: { id: string; name: string }[]; fixedProjectId?: string }) {
  const { run, pending } = useRun();
  const [err, setErr] = useState("");
  return (
    <Modal open={open} onClose={onClose} title="Upload files">
      <form id="upload-form" className="space-y-4" onSubmit={(e) => {
        e.preventDefault();
        setErr("");
        const fd = new FormData(e.currentTarget);
        if (fixedProjectId) fd.set("projectId", fixedProjectId);
        run(() => uploadFiles(fd), { success: "Files uploaded", onFail: setErr, onOk: () => onClose() });
      }}>
        {err && <p role="alert" className="rounded-lg border border-danger/20 bg-danger/5 px-3 py-2 text-sm text-danger">{err}</p>}
        {!fixedProjectId && (
          <Field label="Project"><select name="projectId" required className={inputCls}>{projects?.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></Field>
        )}
        <Field label="Files" hint="Images, PDFs, documents and design exports up to 10 MB each (max 10 files)."><input name="files" type="file" multiple required accept={FILE_ACCEPT} className="block w-full text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-1.5 file:text-sm file:font-medium" /></Field>
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" name="share" value="1" defaultChecked className="h-4 w-4 accent-[#4055E8]" /> Share with client</label>
        <div className="flex justify-end gap-2 pt-1">
          <Button type="button" onClick={onClose}>Cancel</Button>
          <Button type="submit" variant="primary" loading={pending}><Upload size={15} /> Upload</Button>
        </div>
      </form>
    </Modal>
  );
}

export function FileTable({ files, accountType, canManage, showProject, emptyText = "No files yet." }: { files: FileRowData[]; accountType: string; canManage: boolean; showProject?: boolean; emptyText?: string }) {
  const { run, pending } = useRun();
  const [del, setDel] = useState<FileRowData | null>(null);
  if (!files.length) return <p className="rounded-xl border border-dashed border-line bg-white/60 px-6 py-10 text-center text-sm text-muted">{emptyText}</p>;
  return (
    <>
      <ul className="divide-y divide-line overflow-hidden rounded-xl border border-line bg-white">
        {files.map((f) => {
          const asset = f.kind !== "preview";
          return (
            <li key={f.id} className="flex flex-wrap items-center gap-3 px-4 py-3">
              <FileThumb id={f.id} name={f.name} mime={f.mime} />
              <div className="min-w-0 flex-1 basis-48">
                <a href={`/api/files/${f.id}`} target="_blank" rel="noreferrer" className="block truncate text-sm font-medium hover:text-accent">{f.name}</a>
                <p className="truncate text-xs text-muted">
                  <span className="uppercase">{fileKind(f.mime, f.name)}</span> · {formatBytes(f.size)} · {f.uploaderName} · <Time date={f.createdAt} mode="date" />
                  {showProject && f.projectId && <> · <Link className="hover:text-accent" href={projectHref(accountType, f.projectId, { tab: "files" })}>{f.projectName}</Link></>}
                </p>
              </div>
              {f.kind === "preview" && <Badge tone="accent">Preview</Badge>}
              {canManage && asset && <Badge tone={f.shared ? "success" : "neutral"}>{f.shared ? <><Share2 size={11} /> Shared</> : <><EyeOff size={11} /> Internal</>}</Badge>}
              <div className="flex items-center gap-1">
                <a href={`/api/files/${f.id}?download=1`} className="rounded-md p-2 text-muted hover:bg-subtle hover:text-ink" aria-label={`Download ${f.name}`} title="Download"><Download size={16} /></a>
                {canManage && asset && (
                  <>
                    <button disabled={pending} onClick={() => run(() => toggleFileShare(f.id), { success: f.shared ? "No longer shared with client" : "Shared with client" })} className="rounded-md p-2 text-muted hover:bg-subtle hover:text-ink" aria-label={f.shared ? "Stop sharing" : "Share with client"} title={f.shared ? "Stop sharing" : "Share with client"}>{f.shared ? <EyeOff size={16} /> : <Share2 size={16} />}</button>
                    <button onClick={() => setDel(f)} className="rounded-md p-2 text-muted hover:bg-danger/5 hover:text-danger" aria-label={`Remove ${f.name}`} title="Remove"><Trash2 size={16} /></button>
                  </>
                )}
              </div>
            </li>
          );
        })}
      </ul>
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger busy={pending} title="Remove file" message={`“${del?.name}” will be permanently removed from this project.`} confirmLabel="Remove file"
        onConfirm={() => del && run(() => deleteFile(del.id), { success: "File removed", onOk: () => setDel(null), onFail: () => setDel(null) })} />
    </>
  );
}
