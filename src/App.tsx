/// <reference types="vite/client" />
import { useMemo, useState } from "react";

// The game itself is a native Roblox Studio project in /Ragdoll-Crash-Lab.
// This page is only a source browser so every file can be read, copied or downloaded individually.
const raw = import.meta.glob("../Ragdoll-Crash-Lab/**/*.{lua,md,json,mjs}", {
  query: "?raw",
  import: "default",
  eager: true,
}) as Record<string, string>;

const files = Object.entries(raw)
  .map(([key, content]) => ({ path: key.replace("../Ragdoll-Crash-Lab/", ""), content }))
  .sort((a, b) => {
    const rank = (p: string) => (p.endsWith(".md") ? 0 : p.startsWith("src/") ? 1 : 2);
    return rank(a.path) - rank(b.path) || a.path.localeCompare(b.path);
  });

function kind(path: string) {
  if (path.endsWith(".server.lua")) return "Script";
  if (path.endsWith(".client.lua")) return "LocalScript";
  if (path.endsWith(".lua")) return "ModuleScript";
  return path.split(".").pop()?.toUpperCase() ?? "";
}

const badge: Record<string, string> = {
  Script: "bg-sky-500/20 text-sky-300",
  LocalScript: "bg-emerald-500/20 text-emerald-300",
  ModuleScript: "bg-amber-500/20 text-amber-300",
};

export default function App() {
  const [selected, setSelected] = useState(files[0]?.path ?? "");
  const [copied, setCopied] = useState(false);
  const current = useMemo(() => files.find((f) => f.path === selected), [selected]);

  const download = () => {
    if (!current) return;
    const blob = new Blob([current.content], { type: "text/plain" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = current.path.split("/").pop() ?? "file.txt";
    a.click();
    URL.revokeObjectURL(a.href);
  };

  const copy = async () => {
    if (!current) return;
    await navigator.clipboard.writeText(current.content);
    setCopied(true);
    setTimeout(() => setCopied(false), 1200);
  };

  return (
    <div className="flex h-screen flex-col bg-slate-950 text-slate-100">
      <header className="border-b border-slate-800 bg-gradient-to-r from-blue-900 via-blue-800 to-blue-900 px-5 py-3">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="text-xl font-extrabold tracking-tight">
              <span className="text-yellow-300">RAGDOLL CRASH LAB</span> — Roblox Studio source
            </h1>
            <p className="text-xs text-blue-200">
              Native Luau project (not a browser game). Open the .rbxlx in Studio, or use Rojo / copy the scripts. Nothing has
              been run in Studio yet — see README for exactly what was and wasn’t verified.
            </p>
          </div>
          <a
            href="/RagdollCrashLab.rbxlx"
            download
            className="rounded-lg bg-yellow-400 px-4 py-2 text-sm font-bold text-slate-900 shadow hover:bg-yellow-300"
          >
            Download RagdollCrashLab.rbxlx
          </a>
        </div>
      </header>

      <div className="flex min-h-0 flex-1">
        <nav className="w-72 shrink-0 overflow-y-auto border-r border-slate-800 bg-slate-900 p-2 text-sm">
          {files.map((f) => {
            const k = kind(f.path);
            return (
              <button
                key={f.path}
                onClick={() => setSelected(f.path)}
                className={`mb-1 w-full rounded-md px-2 py-1.5 text-left transition ${
                  f.path === selected ? "bg-blue-600 text-white" : "hover:bg-slate-800"
                }`}
              >
                <div className="truncate font-mono text-[12px]">{f.path.replace("src/", "")}</div>
                <span className={`mt-0.5 inline-block rounded px-1.5 text-[10px] font-semibold ${badge[k] ?? "bg-slate-700 text-slate-300"}`}>
                  {k}
                </span>
                <span className="ml-2 text-[10px] text-slate-500">{f.content.split("\n").length} lines</span>
              </button>
            );
          })}
        </nav>

        <main className="flex min-w-0 flex-1 flex-col">
          <div className="flex items-center justify-between border-b border-slate-800 bg-slate-900 px-4 py-2">
            <span className="truncate font-mono text-sm text-slate-300">{current?.path}</span>
            <div className="flex gap-2">
              <button onClick={copy} className="rounded bg-slate-700 px-3 py-1 text-xs font-semibold hover:bg-slate-600">
                {copied ? "Copied!" : "Copy"}
              </button>
              <button onClick={download} className="rounded bg-blue-600 px-3 py-1 text-xs font-semibold hover:bg-blue-500">
                Download
              </button>
            </div>
          </div>
          <pre className="min-h-0 flex-1 overflow-auto p-4 font-mono text-[12px] leading-5 text-slate-200">
            {current?.content.split("\n").map((line, i) => (
              <div key={i} className="flex">
                <span className="w-10 shrink-0 select-none pr-3 text-right text-slate-600">{i + 1}</span>
                <span className="whitespace-pre">{line || " "}</span>
              </div>
            ))}
          </pre>
        </main>
      </div>
    </div>
  );
}
