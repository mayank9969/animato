import { useEffect, useMemo, useState } from 'react'

type Row = { path: string; bytes: number; kind: string; desc: string }
const ZIP = 'RagdollCrashLab_EggRetrieval_AssetPack.zip'
const P = (p: string) => `pack/${p}`

const STATUS: Record<string, { label: string; tone: string }> = {
  'model-glb': { label: 'REAL 3D MODEL', tone: 'bg-emerald-100 text-emerald-900' },
  'model-obj': { label: 'REAL 3D MODEL (OBJ)', tone: 'bg-emerald-100 text-emerald-900' },
  'assembly-glb': { label: 'REAL 3D MODEL (assembly)', tone: 'bg-emerald-100 text-emerald-900' },
  'rig-glb': { label: 'REAL 3D RIG + CLIPS', tone: 'bg-emerald-100 text-emerald-900' },
  'rig-rbxmx': { label: 'ROBLOX RIG + KEYFRAMES', tone: 'bg-sky-100 text-sky-900' },
  script: { label: 'LUAU SCRIPT', tone: 'bg-sky-100 text-sky-900' },
  'anim-json': { label: 'ANIMATION DATA', tone: 'bg-sky-100 text-sky-900' },
  layout: { label: 'LAYOUT DATA', tone: 'bg-sky-100 text-sky-900' },
  texture: { label: 'GAME-READY PNG', tone: 'bg-teal-100 text-teal-900' },
  icon: { label: 'GAME-READY ICON', tone: 'bg-teal-100 text-teal-900' },
  source: { label: 'EDITABLE SOURCE', tone: 'bg-stone-200 text-stone-800' },
  doc: { label: 'DOC', tone: 'bg-stone-200 text-stone-800' },
  generator: { label: 'GENERATOR CODE', tone: 'bg-stone-200 text-stone-800' },
}
const REF = { label: 'REFERENCE ONLY', tone: 'bg-amber-100 text-amber-900' }

const fmt = (b: number) => (b > 1048576 ? (b / 1048576).toFixed(1) + ' MB' : b > 1024 ? Math.round(b / 1024) + ' KB' : b + ' B')

export default function App() {
  const [rows, setRows] = useState<Row[]>([])
  const [q, setQ] = useState('')
  const [open, setOpen] = useState<string | null>('models')

  useEffect(() => {
    fetch(P('MANIFEST.csv'))
      .then((r) => r.text())
      .then((t) => {
        const out: Row[] = []
        for (const line of t.split('\n').slice(1)) {
          const m = line.match(/^"([^"]+)",(\d+),([^,]*),"(.*)"$/)
          if (m) out.push({ path: m[1], bytes: +m[2], kind: m[3], desc: m[4] })
        }
        setRows(out)
      })
      .catch(() => setRows([]))
  }, [])

  const groups = useMemo(() => {
    const g: Record<string, Row[]> = {}
    for (const r of rows) {
      if (r.kind === 'frame' && q === '') continue
      if (q && !(r.path + r.desc).toLowerCase().includes(q.toLowerCase())) continue
      const top = r.path.split('/')[0]
      ;(g[top] = g[top] || []).push(r)
    }
    return g
  }, [rows, q])
  const frames = rows.filter((r) => r.kind === 'frame').length

  return (
    <div className="min-h-screen bg-[#fbf1d6] text-[#0c3f4a]" style={{ fontFamily: 'ui-rounded, "Nunito", system-ui, sans-serif' }}>
      <header className="bg-[#12646e] text-[#fff6dc] border-b-8 border-[#0d3a44]">
        <div className="mx-auto max-w-6xl px-6 py-10">
          <p className="text-sm font-bold tracking-widest text-[#8ef2c8]">STANDALONE ROBLOX ASSET PACK - ORIGINAL ASSETS</p>
          <h1 className="mt-2 text-4xl font-black md:text-6xl">Ragdoll Crash Lab - Egg Retrieval</h1>
          <p className="mt-4 max-w-3xl text-lg text-[#f4e7c5]">
            3D map modules, rigs + animation data, and a full visual design kit - generated as real files. Nothing here was imported into, or tested in, Roblox Studio or the game.
          </p>
          <div className="mt-6 flex flex-wrap gap-3">
            <a href={ZIP} download className="rounded-2xl border-4 border-[#0d3a44] bg-[#ff7a1a] px-6 py-4 text-xl font-black text-[#fff6dc] shadow-[0_6px_0_#0d3a44] hover:translate-y-0.5">
              Download the ZIP (about 63 MB)
            </a>
            <a href={P('README.md')} className="rounded-2xl border-4 border-[#0d3a44] bg-[#f4e7c5] px-6 py-4 text-xl font-black text-[#0c3f4a] shadow-[0_6px_0_#0d3a44]">README.md</a>
            <a href={P('previews/RCL_ContactSheet.png')} className="rounded-2xl border-4 border-[#0d3a44] bg-[#8ef2c8] px-6 py-4 text-xl font-black text-[#0c3f4a] shadow-[0_6px_0_#0d3a44]">Contact sheet</a>
          </div>
        </div>
      </header>

      <main className="mx-auto max-w-6xl space-y-10 px-6 py-10">
        <section className="grid gap-4 md:grid-cols-3">
          <Card title="Ready to import" tone="bg-emerald-50 border-emerald-700">
            <ul className="list-disc space-y-1 pl-5">
              <li><b>84 GLB modules</b> in <code>models/</code> (hub, cannon, lane, nests, both routes, gate, hatchery, guardian props, 6 eggs) + OBJ fallbacks</li>
              <li><b>5 assembled map GLBs</b> + layout JSON + Luau assembler in <code>map-modules/</code></li>
              <li><b>7 rigs</b> as GLB, plus Roblox <code>.rbxmx</code> rigs with KeyframeSequences, JSON and Luau animation data (<b>36 clips</b>)</li>
              <li><b>12 icons</b> (512 + 128 transparent PNG), <b>13 tileable textures</b> + sign faces</li>
            </ul>
          </Card>
          <Card title="Reference only (not assets)" tone="bg-amber-50 border-amber-700">
            <ul className="list-disc space-y-1 pl-5">
              <li>Preview renders of the models and map layout</li>
              <li>Animation frame sheets ({frames || 288} frames): renders of the rig data - <b>not animations</b></li>
              <li>HUD (desktop + phone), results screens, pet cards, egg-hatch card, nest signs, design sheets - <b>not game screenshots</b></li>
            </ul>
          </Card>
          <Card title="Your manual Studio steps" tone="bg-sky-50 border-sky-700">
            <ol className="list-decimal space-y-1 pl-5">
              <li>Import GLBs (Asset Manager &gt; Bulk Import); check size and facing (front = -Z, 1 unit = 1 stud).</li>
              <li>Put models in <code>ReplicatedStorage.RCL_Modules</code>, run <code>RCL_MapAssembler.lua</code>.</li>
              <li>Insert the <code>.rbxmx</code> rig; run clips with the Luau animator, or Animation Editor &gt; Load &gt; Publish.</li>
              <li>Upload icons/textures; rebuild the HUD from the mockups.</li>
            </ol>
          </Card>
        </section>

        <section className="grid gap-6 md:grid-cols-2">
          <Shot src={P('previews/map/RCL_Map_FullAssembled.png')} cap="Full assembled map (preview render of RCL_Map_FullAssembled.glb)" />
          <Shot src={P('previews/map/RCL_Map_LayoutPlan.png')} cap="Layout plan: hub, lane, nests, inner vs outer route, one safe gate" tall />
          <Shot src={P('previews/characters/RCL_Guardian_ModelSheet.png')} cap="Mossback Lantern-Warden model sheet" />
          <Shot src={P('previews/animation/RCL_Guardian_AnimationOverview.png')} cap="Guardian animation frames (reference)" />
          <Shot src={P('mockups/RCL_HUD_Desktop_1920x1080.png')} cap="Desktop HUD mockup (design reference)" />
          <Shot src={P('mockups/RCL_HUD_Phone_2340x1080.png')} cap="Phone HUD mockup (design reference)" />
          <Shot src={P('mockups/RCL_PetConcepts_Sheet.png')} cap="Pet concepts: Wicklow, Peg, Tuckle, Bounder" />
          <Shot src={P('previews/design/RCL_IconKit_Sheet.png')} cap="Icon kit" />
        </section>

        <section>
          <h2 className="text-3xl font-black">Every file</h2>
          <p className="mt-1 text-sm">Click a folder, then a file name to download it. Individual animation preview frames ({frames || 288}) are hidden unless you search.</p>
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search files (e.g. cannon, guardian, icon)..." className="mt-3 w-full rounded-xl border-4 border-[#0d3a44] bg-white px-4 py-3 text-lg" />
          <div className="mt-4 space-y-3">
            {Object.entries(groups).sort().map(([g, list]) => (
              <div key={g} className="rounded-2xl border-4 border-[#0d3a44] bg-[#fff6dc]">
                <button className="flex w-full items-center justify-between px-5 py-3 text-left text-xl font-black" onClick={() => setOpen(open === g ? null : g)}>
                  <span>{g === 'README.md' || g === 'MANIFEST.csv' ? g : g + '/'}</span>
                  <span className="text-sm font-bold text-[#12646e]">{list.length} files {open === g || q ? '-' : '+'}</span>
                </button>
                {(open === g || q) && (
                  <div className="max-h-[32rem] overflow-auto border-t-4 border-[#0d3a44] bg-white">
                    {list.map((r) => {
                      const s = STATUS[r.kind] || REF
                      return (
                        <div key={r.path} className="flex flex-wrap items-start gap-x-3 gap-y-1 border-b border-stone-200 px-4 py-2 text-sm">
                          <a className="font-mono font-bold text-[#12646e] underline" href={P(r.path)} download>{r.path}</a>
                          <span className={`rounded px-2 py-0.5 text-[11px] font-black ${s.tone}`}>{s.label}</span>
                          <span className="text-stone-500">{fmt(r.bytes)}</span>
                          <span className="basis-full text-stone-700">{r.desc}</span>
                        </div>
                      )
                    })}
                  </div>
                )}
              </div>
            ))}
            {rows.length === 0 && <p className="text-sm">Loading file list... (if this stays empty, open the ZIP or <a className="underline" href={P('MANIFEST.csv')}>MANIFEST.csv</a>)</p>}
          </div>
        </section>
      </main>
      <footer className="bg-[#0c3f4a] px-6 py-6 text-center text-sm text-[#f4e7c5]">
        Original designs only. The attached reference ZIP was not available when this pack was generated; pet looks/perk labels are placeholders. Not tested in Roblox Studio.
      </footer>
    </div>
  )
}

function Card({ title, tone, children }: { title: string; tone: string; children: React.ReactNode }) {
  return (
    <div className={`rounded-2xl border-4 p-5 text-sm ${tone}`}>
      <h3 className="mb-2 text-xl font-black">{title}</h3>
      {children}
    </div>
  )
}
function Shot({ src, cap, tall }: { src: string; cap: string; tall?: boolean }) {
  return (
    <a href={src} className={`block overflow-hidden rounded-2xl border-4 border-[#0d3a44] bg-white ${tall ? 'md:row-span-1' : ''}`}>
      <img src={src} alt={cap} loading="lazy" className={tall ? 'mx-auto max-h-[34rem] w-auto' : 'w-full'} />
      <div className="border-t-4 border-[#0d3a44] bg-[#fff6dc] px-3 py-2 text-sm font-bold">{cap}</div>
    </a>
  )
}
