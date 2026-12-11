// Stage: README.md, README/ guides, MANIFEST.csv, generator source copy.
const fs = require('fs'); const path = require('path');
const O = require('../lib/out.cjs');
const makeRigs = require('../defs/rigs.cjs');
const c = (s) => '`' + s + '`';
const STATUS = { 'model-glb': 'REAL 3D MODEL (GLB)', 'model-obj': 'REAL 3D MODEL (OBJ fallback)', 'assembly-glb': 'REAL 3D MODEL (assembled layout GLB)', 'rig-glb': 'REAL 3D RIG (+ glTF animation clips)', 'rig-rbxmx': 'ROBLOX RIG + KEYFRAMESEQUENCES (untested)', script: 'LUAU SCRIPT (untested)', 'anim-json': 'ANIMATION DATA (JSON)', layout: 'LAYOUT DATA (JSON)', texture: 'GAME-READY TEXTURE (PNG)', icon: 'GAME-READY ICON (PNG)', frame: 'REFERENCE preview frame', spritesheet: 'REFERENCE sprite sheet', 'sheet-meta': 'metadata for reference sheet', pose: 'REFERENCE render', 'model-view': 'REFERENCE render', preview: 'REFERENCE / PREVIEW ONLY', mockup: 'DESIGN MOCKUP / REFERENCE', source: 'EDITABLE SOURCE (SVG)' };
module.exports = async function run() {
  const mf = O.readManifest(); const ROOT = O.ROOT;
  // copy generator source
  const copy = (src, dst) => { fs.mkdirSync(dst, { recursive: true }); for (const f of fs.readdirSync(src)) { const s = path.join(src, f), d = path.join(dst, f); if (fs.statSync(s).isDirectory()) copy(s, d); else { fs.copyFileSync(s, d); mf[path.relative(ROOT, d)] = { bytes: fs.statSync(s).size, kind: 'generator', desc: 'Generator source (Node.js) that produced this pack procedurally' }; } } };
  copy(path.join(__dirname, '..'), path.join(ROOT, 'source/generator'));
  const rigs = makeRigs();
  const entries = Object.entries(mf).filter(([k]) => !k.startsWith('README') && k !== 'MANIFEST.csv').sort(([a], [b]) => a.localeCompare(b));
  const ext = (p) => p.split('.').pop().toUpperCase();
  // ---------- layout guide ----------
  const layout = JSON.parse(fs.readFileSync(path.join(ROOT, 'map-modules/RCL_Map_Layout.json'), 'utf8'));
  const sizes = layout.moduleSizes; const centers = layout.moduleBoundsCenter;
  const modRows = Object.keys(sizes).sort().map((m) => `| ${c(m)} | ${sizes[m].join(' x ')} | ${centers[m] ? centers[m].join(', ') : ''} |`).join('\n');
  const counts = {}; layout.instances.forEach((i) => { counts[i.module] = (counts[i.module] || 0) + 1; });
  const instRows = Object.entries(counts).sort().map(([m, n]) => `| ${c(m)} | ${n} |`).join('\n');
  const LAYOUT = `# Map layout + assembly guide

Units are **studs** (1 glTF unit = 1 stud). Y is up. **Front of every module = -Z** (matches Roblox LookVector). The walking surface is **y = 0**.

## Pivot / origin rule
Origin of every module = centre of its footprint at floor-contact level. Floor tiles, lane sections, boardwalks and plazas have their **top surface at y=0** (thickness goes below). Everything else stands with its lowest point at y=0. Overhead items (beams, hanging lamp) are placed at the Y listed in the layout JSON.

Roblox sets a Model's pivot to the **bounding-box centre** by default after a 3D import, so ${c('RCL_MapAssembler.lua')} adds the module's bounding-box centre (from the table below) before ${c('PivotTo')}. If your import keeps the original origin instead, set ${c('PIVOT_MODE = "ORIGIN"')} in the script.

## World plan (north / up = -Z)
- Hub 80x80 centred (0,0,0): floor x,z in [-40,40]; padded walls on the perimeter; opening in the front wall for the launch lane and for the safe gate side.
- Hatchery room: x -88..-40, z -16..16, entered through the workshop door at (-40,0,0).
- Cannon station: (0,0,-26), barrel points -Z.
- Launch lane: 11 floor sections (16x16) centres z = -48 ... -208, x=0. Distance markers (25/50/100/150) at x=+-12.4. Landing zone pad 32x32 at (0,0,-232).
- Nest area: plateau (80 dia.) centred (20,0,-290). Five nests, five egg models, rocks, trees, cover, guardian area at about (40,0,-322).
- Safe gate arch at (32,0,-52), bank pad under it, two 20x20 plaza tiles at z=-66.
- INNER route (short, narrow, risky): 6-wide path along x=32 from z=-252 to z=-76 (about 176 studs). Rock pieces, stepping stones, hazard markers (triangle signs + cones), hazard barrier.
- OUTER route (long, wide, safer): 12-wide boardwalk from the plateau east side (x~54,z=-270) east to x=92, south along x=92 to z=-66, west to the plaza (x=62). About 275 studs. Rails, cover posts/planters, green lantern markers.
- Both routes end at the same plaza + gate.

## Module table (size in studs, bounding-box centre in module space)
| module | size X x Y x Z | bbox centre |
|---|---|---|
${modRows}

## Instance counts in the reference layout (${layout.instances.length} total)
| module | count |
|---|---|
${instRows}

Full per-instance positions: ${c('map-modules/RCL_Map_Layout.json')} (position = studs, rotationY = degrees about +Y).

## Assembly options
**A. Script (recommended, ~90 Studio imports instead of ~300 copies):** import each module .glb, drop the results in ${c('ReplicatedStorage.RCL_Modules')}, name each exactly as the file, then run ${c('map-modules/RCL_MapAssembler.lua')} (command bar or Script). It clones and places every instance under ${c('Workspace.RCL_Map')}.

**B. Pre-assembled GLBs:** ${c('map-modules/RCL_Map_*.glb')} contain the same layout as one file (Hub+Cannon+Hatchery, LaunchLane, NestArea, Routes+SafeGate, Full). Quick to try, but every instance is a separate copy of the meshes (full map ~ hundreds of parts / many thousand triangles - check mobile budget).

**C. By hand:** use the module table and plan above; grid is 16 studs for hub/lane, 24 for the boardwalk, 16 for the inner path.

## Joining rules
- Floor/lane/inner path: butt together on their edges (no overlap).
- Boardwalk straights are 24 long along Z (rotate 90 for X legs); corner is 12x12 with openings at +Z and +X (rotate 180 / -90 as in the layout).
- The gap between the landing pad (z=-248) and the plateau edge is meant to be filled with terrain/grass in Studio.
`;
  // ---------- animation guide ----------
  const clipRows = rigs.flatMap((r) => r.rig.clips.map((cl) => `| ${r.key} | ${cl.name} | ${cl.dur}s | ${cl.loop ? 'loop' : 'one-shot (holds last pose)'} | ${cl.priority} |`)).join('\n');
  const boneRows = rigs.map((r) => `- **${r.key}** (${r.title}): ${r.rig.bones.map((b) => c(b.name)).join(', ')}`).join('\n');
  const ANIM = `# Animation setup guide

**Honesty note:** the author had no Roblox Studio. None of the Roblox-side steps below were executed. The data and files are real; the import steps are written from Roblox documentation knowledge and may need small adjustments.

## What exists for every rig (${rigs.map((r) => r.key).join(', ')})
| file | what it is |
|---|---|
| ${c('RCL_<Rig>_Rig.rbxmx')} | Roblox model: invisible bone Parts joined by **Motor6D**s, visible blockout Parts welded to bones (MeshParts cannot be referenced from a file without uploading), an ${c('AnimationController')}+${c('Animator')}, and an ${c('AnimSaves')} folder containing one **KeyframeSequence per clip**. |
| ${c('RCL_<Rig>_Rig_Animated.glb')} | The real chunky meshes as a node hierarchy (one node per bone, pivots = joints) + glTF animation clips. Open in Blender / any glTF viewer. Studio's importer may ignore the animation channels. |
| ${c('RCL_<Rig>_Rig_RestPose.glb')} | Same hierarchy, no animation. Import for the final-looking meshes. |
| ${c('RCL_<Rig>_animations.json')} | All keyframes (12 fps) as JSON: ${c('[rx,ry,rz,tx,ty,tz]')} per bone, degrees/studs, relative to rest pose, rotation order = ${c('CFrame.Angles(rx,ry,rz)')}. |
| ${c('lua/RCL_AnimationData.lua')} + ${c('lua/RCL_ProceduralAnimator.lua')} | Plays the same data at runtime by writing ${c('Motor6D.Transform')} - **no upload or Animation Editor needed**. |

## Route 1 - fastest: run the data directly (no upload)
1. Insert ${c('RCL_Guardian_Rig.rbxmx')} (Explorer > right-click Workspace > Insert From File).
2. Unanchor-or-keep ${c('HumanoidRootPart')} anchored (it is anchored so the rig does not fall; unanchor for physics).
3. Put the two Luau files from ${c('rigs-and-animations/lua/')} into ReplicatedStorage as ModuleScripts (${c('RCL_AnimationData')}, ${c('RCL_ProceduralAnimator')}).
4. Run: ${c('local A = require(RS.RCL_ProceduralAnimator).new(workspace.RCL_Guardian_Rig, require(RS.RCL_AnimationData).Guardian); A:Play("Searching")')}

## Route 2 - real Roblox animation assets (KeyframeSequence -> uploaded Animation)
1. Insert the .rbxmx rig. 2. Open the **Animation Editor** (Avatar tab > Animation Editor) and select the rig. 3. In the editor's menu choose **Load** and pick a clip from ${c('AnimSaves')} (e.g. ${c('Guardian_Searching')}). 4. Check the timeline, then **Publish to Roblox** to get an ${c('rbxassetid://')} id. 5. Play with ${c('Animator:LoadAnimation')}. Loop flags and priorities are pre-set (see table).

## Route 3 - from the GLB animation (Blender)
Import the animated GLB into Blender, check clips, export FBX (Apply Transform; Forward -Z, Up Y), then use the Animation Editor's Import from FBX on a rig with matching joint names. Only useful if you want to hand-polish in Blender.

## Using these with a different character (e.g. your R15 player)
The player clips are authored for the supplied chunky ragdoll rig (bone names below). To retarget to R15, map: Torso->UpperTorso, UpperArm_L->LeftUpperArm, LowerArm_L->LeftLowerArm, UpperLeg_L->LeftUpperLeg, LowerLeg_L->LeftLowerLeg, Head->Head, HumanoidRootPart->HumanoidRootPart, and re-key manually; the rotations are in the pose JSON. R15 joint pivots differ, so expect to tweak.

## Bone names per rig
${boneRows}

## Clip table
| rig | clip | duration | loop | priority |
|---|---|---|---|---|
${clipRows}

## Frame sheet conventions (reference only)
Every clip has 8 preview frames at 256x256 transparent PNG, row-major order f00..f07 (sprite sheet 4x2). Loop clips: frame times t = i*duration/8, frame 7 returns to frame 0. One-shot clips: t = i*duration/7 (last frame = clip end). Suggested sprite playback fps = frames/duration (loop) or 7/duration (one-shot); exact numbers are in each ${c('*_spritesheet.json')}. Keyframe data itself is 12 fps. These images are **not animations**; they are renders of the rig data.

## Effects notes
Effects are short, non-violent and mobile-friendly: guardian "!" pop-up (a bone), egg sparkles (4 small bones orbiting), crack lines (3-4 thin boxes) - no particles needed. Lantern-eye brightness/colour changes per state are left to a PointLight (not animated in the data).
`;
  // ---------- design guide ----------
  const DESIGN = `# Visual design guide (summary)

See previews/design/RCL_DesignSystem_1_Palette_Type_Shapes.png and RCL_DesignSystem_2_Materials_Lighting.png (editable SVG next to them).

- **Palette:** Deep Teal #12646E (safe/home), Teal Pad #1B7A83, Teal Night #0C3F4A, Warm Cream #F4E7C5 (readable), Safety Orange #FF7A1A (cannon + primary action), Mint #8EF2C8 (eggs + banking), Amber #FFB320 (guardian), Brass #C99A3F (workshop), Lantern Green #3FD16D, Moss #62A04A, Warm Wood #A8723C, Stone #8F958D, Ink #0D3A44.
- **Typography:** titles/buttons Roblox ${c('FredokaOne')} (previews use Fredoka Bold, OFL); body Builder Sans / Gotham Bold; Ink stroke on busy backdrops.
- **Shape language:** triangle = danger, hexagon = risky inner route, circle = safe outer route, arch = home/gate, dashed + open lock = carried/not banked, solid + closed lock + check = banked.
- **Meaning is never colour-only:** every state has colour + shape + icon + text + motion (table in sheet 1).
- **Materials:** painted metal, padded fabric, warm wood, stone, stitched details - 13 tileable textures in /textures with Roblox Material suggestions.
- **Lighting:** see sheet 2 for suggested Lighting/Atmosphere/Bloom/ColorCorrection values.
- **Icons:** 12 icons x (512 + 128 px PNG + SVG source).
`;
  // ---------- main README ----------
  const modelRows = entries.filter(([, m]) => m.kind === 'model-glb').map(([p, m]) => `| ${c(p)} | GLB | ${m.dim} | ${m.tris} tris, ${m.parts} parts | ${m.desc} |`).join('\n');
  const section = (title, filter) => { const rows = []; const groups = {}; for (const [p, m] of entries.filter(([p]) => filter(p))) { if (m.kind === 'frame') { const g = m.group; (groups[g] = groups[g] || []).push(p); continue; } rows.push(`| ${c(p)} | ${ext(p)} | ${m.dim || (m.bytes > 1024 ? Math.round(m.bytes / 1024) + ' KB' : m.bytes + ' B')} | ${STATUS[m.kind] || m.kind} | ${m.desc || ''} |`); } for (const [g, ps] of Object.entries(groups)) rows.push(`| ${c(g + '/' + path.basename(ps[0]).replace(/_f00\.png$/, '_f00.png') + ' ... _f' + String(ps.length - 1).padStart(2, '0') + '.png')} (${ps.length} files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f${String(ps.length - 1).padStart(2, '0')}; times/fps/loop in the ${c('*_spritesheet.json')} next to the folder |`); return `### ${title}\n| file | format | dimensions / size | status | purpose |\n|---|---|---|---|---|\n${rows.join('\n')}\n`; };
  const README = `# Ragdoll Crash Lab - Egg Retrieval: standalone asset pack

Original assets generated procedurally (code in ${c('source/generator')}). **No game repository, Roblox Studio or the attached reference ZIP (${c('enhance-ragdoll-crash-lab.zip')}) was available to the author.** Nothing here was imported into, tested in, or applied to the game or Studio. The four pet names (Wicklow, Peg, Tuckle, Bounder) were taken from the brief; their looks and "perk labels" are invented placeholders. All designs are original; no third-party characters, logos or assets are used.

## Start here
1. ${c('previews/RCL_ContactSheet.png')} - whole pack at a glance.
2. ${c('README/ROBLOX_IMPORT_GUIDE.md')} (also summarised below), ${c('README/MAP_LAYOUT_GUIDE.md')}, ${c('README/ANIMATION_SETUP.md')}, ${c('README/DESIGN_GUIDE.md')}.

## What is real and what is reference
| category | files | status |
|---|---|---|
| **Real importable 3D models** | ${c('models/**/*.glb')} (${entries.filter(([, m]) => m.kind === 'model-glb').length} modules), ${c('map-modules/*.glb')} (5 assembled layouts), ${c('rigs-and-animations/*/*_Rig_*.glb')} (7 rigs) | glTF 2.0 binary, original geometry, named parts, 1 unit = 1 stud. Not FBX (not produced). OBJ+MTL fallbacks in ${c('models/obj-fallback/')}. Studio import not verified by author. |
| **Animation assets** | ${c('rigs-and-animations/*/*.rbxmx')} (Roblox rigs with KeyframeSequences), ${c('*_animations.json')}, ${c('lua/RCL_AnimationData.lua')} + ${c('RCL_ProceduralAnimator.lua')}, glTF clips inside the animated GLBs | Real animation data for 7 rigs / ${rigs.reduce((s, r) => s + r.rig.clips.length, 0)} clips. The rbxmx/Lua were not run in Studio. The uploaded-asset step (publishing animations) must be done by you. |
| **Game-ready images** | ${c('icons/*.png')} (12 icons x2 sizes, transparent), ${c('textures/*.png')} (13 tileable 512px + sign faces) | PNG |
| **Editable sources** | SVG next to icons/textures/mockups/design sheets; generator code | No PSD/Blender files exist (SVG are the layered/editable sources). |
| **Reference only (NOT assets)** | ${c('previews/**')}, ${c('mockups/**')}, ${c('animation-sheets/**')} | Preview renders, frame sheets, HUD/results/card mockups, contact sheet. Renders come from the model data via a small custom rasterizer. Mockups are design references, **not screenshots of the game**. Frame sheets are **not animations**. |

## Conventions
- **Units:** studs. glTF 1 unit = 1 stud. Roblox's importer may apply its own scale - compare the imported bounding box with the size table; if it differs, scale the whole import by (expected/actual).
- **Orientation:** Y up, **front = -Z**. If something imports facing backwards, rotate the import 180 degrees about Y.
- **Pivots:** footprint centre at floor-contact level (floor-like modules: top surface at y=0). Rigs: root bone ${c('HumanoidRootPart')} at the feet; each bone's pivot is its joint.
- **Colours/materials:** each part uses one flat material colour (glTF baseColorFactor). Signs/markers/banners have their face texture embedded. For richer look apply the textures in ${c('textures/')} via SurfaceAppearance ColorMap (UV 0..1 = 8 studs repeat); mapping suggestions in ${c('previews/design/RCL_DesignSystem_2_Materials_Lighting.png')}.
- **Budget:** modules are low-poly; triangle counts are in the table. Full assembled map is heavy - merge or stream for mobile.

## Importing into Roblox Studio
1. Open a place. **View > Asset Manager > Bulk Import** (or **File > Import 3D** / Avatar tab > Import 3D). Select the .glb files (e.g. everything in ${c('models/')}).
2. In the 3D importer: import as **Model**, keep ${c('Scale')} 1 and check the reported size against the table. Leave "Use Mesh Origin/Pivot" defaults unless you use the assembler (see MAP_LAYOUT_GUIDE).
3. Put imported models in ${c('ReplicatedStorage > RCL_Modules')}, named exactly as the file.
4. If your Studio build cannot read GLB: open the .obj in Blender (File > Import > Wavefront; or glTF), export FBX (Forward -Z, Up Y, Apply Transform), import that FBX.
5. Optional: apply textures from ${c('textures/')} (upload images in Asset Manager > Bulk Import > Image first; uploads need your account and moderation).
6. Icons/HUD: upload ${c('icons/*_512.png')}, use as ImageLabel ${c('Image')} ids. Rebuild the HUD from the mockups with real UI objects (UIStroke ink 4-6px, UICorner radius 24-30, Fredoka One).

## Assembling the map
- Quick: run ${c('map-modules/RCL_MapAssembler.lua')} after step 3 (details + coordinates in ${c('README/MAP_LAYOUT_GUIDE.md')}). Or import ${c('map-modules/RCL_Map_*.glb')}.
- The layout JSON lists every instance's position/rotation.

## Setting up animations
See ${c('README/ANIMATION_SETUP.md')}. Short version: insert the .rbxmx rig; either run clips immediately with the Luau ProceduralAnimator, or open the Animation Editor > Load (AnimSaves) > Publish to get real animation asset ids.

## Manual steps you still must do in Studio
Import models; check scale/orientation; (optionally) add textures; place modules or run assembler; set CollisionFidelity/Anchored/CanCollide on your geometry; add lights per the lighting guide; publish animations; upload icons; wire HUD to game logic; add sound; test on a phone.

## Known limits
- No FBX output; GLB loading in Studio untested. No collision data, sounds, particle emitters, or gameplay scripts are included.
- The .rbxmx rigs use blockout Parts (spheres via SpecialMesh) because meshes cannot be referenced without uploading; import the RestPose GLB for the final meshes and rebuild the joints if you prefer.
- Property names/enums written in the rbxmx (e.g. Material tokens) are from memory of the Roblox file format and may need correcting if Studio complains.
- HUD numbers (62 studs, 48/96 route lengths, coin amounts) are illustrative.

## Model table (${entries.filter(([, m]) => m.kind === 'model-glb').length} modules)
| file | format | size (studs) | complexity | notes |
|---|---|---|---|---|
${modelRows}

# Complete file list
${section('models/', (p) => p.startsWith('models/'))}
${section('map-modules/', (p) => p.startsWith('map-modules/'))}
${section('rigs-and-animations/', (p) => p.startsWith('rigs-and-animations/'))}
${section('animation-sheets/ (reference)', (p) => p.startsWith('animation-sheets/'))}
${section('textures/', (p) => p.startsWith('textures/'))}
${section('icons/', (p) => p.startsWith('icons/'))}
${section('mockups/ (reference)', (p) => p.startsWith('mockups/'))}
${section('previews/ (reference)', (p) => p.startsWith('previews/'))}
### README/ and source/
| file | purpose |
|---|---|
| ${c('README/*.md')} | Guides: import, map layout, animation setup, design |
| ${c('MANIFEST.csv')} | Every file in the pack with size and purpose |
| ${c('source/generator/**')} | Node.js generator (geometry, rigs, animation data, SVG art). Run ${c('node tools/build.cjs')} after ${c('npm i sharp @resvg/resvg-js @expo-google-fonts/fredoka @expo-google-fonts/nunito')} |
`;
  const IMPORT = README.split('## Importing into Roblox Studio')[1].split('## Setting up animations')[0];
  O.write('README.md', README, { kind: 'doc' });
  O.write('README/MAP_LAYOUT_GUIDE.md', LAYOUT, { kind: 'doc' }); O.write('README/ANIMATION_SETUP.md', ANIM, { kind: 'doc' }); O.write('README/DESIGN_GUIDE.md', DESIGN, { kind: 'doc' }); O.write('README/ROBLOX_IMPORT_GUIDE.md', '# Importing into Roblox Studio\n' + IMPORT, { kind: 'doc' });
  const csv = ['path,bytes,kind,description', ...Object.entries(O.readManifest()).sort(([a], [b]) => a.localeCompare(b)).map(([p, m]) => `"${p}",${m.bytes},${m.kind || ''},"${(m.desc || '').replace(/"/g, "'")}"`)].join('\n');
  O.write('MANIFEST.csv', csv, { kind: 'doc' });
};
