// Static module definitions, part 2: nests, terrain, routes, gate, hatchery, guardian props, eggs.
const G = require('../lib/geom.cjs');
const { empty, hash } = G;
const TRI = [[-1, 0], [1, 0], [0, 1.7]];
const ARROW = [[0, 2], [2, 0], [0.8, 0], [0.8, -2], [-0.8, -2], [-0.8, 0], [-2, 0]];
function plate(w, h) { const m = empty(); [[w / 2, h / 2], [-w / 2, h / 2], [-w / 2, -h / 2], [w / 2, -h / 2]].forEach(([x, y]) => { m.pos.push(x, y, 0); m.nor.push(0, 0, -1); m.uv.push(0.5 - x / w, 0.5 - y / h); }); m.idx.push(0, 1, 2, 0, 2, 3); m.prim = { kind: 'box', size: [w, h, 0.05], c: [0, 0, 0] }; return G.fixWinding(m); }
const eggR = (t, w, pointy) => w * Math.sqrt(Math.max(0, 1 - Math.pow(2 * Math.pow(Math.max(0, Math.min(1, t)), 0.75) - 1, 2))) * (1 - pointy * 0.35 * (t - 0.35) - (pointy > 1 ? 0.5 * Math.max(0, t - 0.45) : 0));
function eggProf(h, w, pointy, t0 = 0, t1 = 1, n = 14, wobble = null) { const pts = []; for (let i = 0; i <= n; i++) { const t = t0 + (t1 - t0) * (1 - Math.cos(Math.PI * i / n)) / 2; let r = eggR(t, w, pointy); if (wobble) r *= 1 + wobble(t); pts.push([t <= 0.001 || t >= 0.999 ? 0 : Math.max(0, r), t * h]); } return pts; }
// egg designs: silhouette + pattern are both different (shape, pattern and colour)
const EGGS = {
  MintSpeckle: { h: 3.0, w: 1.25, pointy: 0.3, shell: 'cream', note: 'Round cream egg with mint speckles' },
  TealBanded: { h: 3.7, w: 1.05, pointy: 0.1, shell: 'tealPad', note: 'Tall oval teal egg with two cream bands' },
  AmberTeardrop: { h: 3.5, w: 1.2, pointy: 1.3, shell: 'amber', note: 'Pointed teardrop amber egg with cream dots' },
  MossyPatch: { h: 2.4, w: 1.6, pointy: 0.0, shell: 'moss', note: 'Squat moss-green egg with stone patches and a leaf tuft' },
  BrassStitched: { h: 2.8, w: 1.4, pointy: 0.2, shell: 'cream', note: 'Cream egg with a brass band, stitched seam and brass knob' },
  GlowRibbed: { h: 3.2, w: 1.2, pointy: 0.5, shell: 'mintSoft', note: 'Scalloped mint egg with ribs and a soft glow core' },
};
function buildEgg(b, kind, opt = {}) {
  const E = EGGS[kind]; const { h, w, pointy } = E; const bone = opt.bone;
  const wob = kind === 'GlowRibbed' ? (t) => 0.07 * Math.sin(t * Math.PI * 10) * Math.sin(Math.PI * t) : null;
  const o = opt.o || {};
  b.lat('Egg_Shell', E.shell, eggProf(h, w, pointy, 0, 1, kind === 'GlowRibbed' ? 30 : 14, wob), o, kind === 'GlowRibbed' ? 20 : 16);
  const at = (t, ang, off = 0) => [(eggR(t, w, pointy) + off) * Math.cos(ang), t * h, (eggR(t, w, pointy) + off) * Math.sin(ang)];
  const spot = (name, mat, t, ang, s) => { const p = at(t, ang, -0.03); const M = G.TR(o.p || [0, 0, 0], o.r || [0, 0, 0]); b.sph(name, mat, [s, s * 0.8, s * 0.35], { p: G.xp(M, p), r: [0, -ang * 180 / Math.PI + 90, 0] }, [8, 5]); };
  if (kind === 'MintSpeckle') for (let i = 0; i < 16; i++) spot('Egg_MintSpeckle', 'mint', 0.22 + hash(i * 3) * 0.6, i * 2.4 + hash(i), 0.14 + hash(i + 9) * 0.1);
  if (kind === 'TealBanded') for (const t of [0.36, 0.62]) b.tor('Egg_CreamBand', 'cream', eggR(t, w, pointy) + 0.01, 0.1, { p: G.xp(G.TR(o.p || [0, 0, 0], o.r || [0, 0, 0]), [0, t * h, 0]), r: o.r || [0, 0, 0] }, 20, 6);
  if (kind === 'AmberTeardrop') for (let i = 0; i < 12; i++) spot('Egg_CreamDot', 'cream', 0.25 + (i % 4) * 0.13, i * 0.52 + (i % 4) * 0.3, 0.16);
  if (kind === 'MossyPatch') { for (let i = 0; i < 7; i++) spot('Egg_StonePatch', 'mossStone', 0.25 + hash(i) * 0.5, i * 0.9, 0.3); const T = G.TR(o.p || [0, 0, 0], o.r || [0, 0, 0]); for (let i = 0; i < 3; i++) b.sph('Egg_LeafTuft', 'leaf', [0.12, 0.5, 0.05], { p: G.xp(T, [0.1 * (i - 1), h + 0.15, 0]), r: [0, i * 60, (i - 1) * 28] }, [6, 4]); }
  if (kind === 'BrassStitched') { const T = G.TR(o.p || [0, 0, 0], o.r || [0, 0, 0]); b.tor('Egg_BrassBand', 'brass', eggR(0.5, w, pointy) + 0.02, 0.14, { p: G.xp(T, [0, 0.5 * h, 0]), r: o.r || [0, 0, 0] }, 20, 6); for (let i = 0; i < 18; i++) { const a = i / 18 * Math.PI * 2; b.box('Egg_Stitch', 'stitchCream', [0.05, 0.4, 0.05], { p: G.xp(T, at(0.74, a, 0.0)), r: [0, -a * 180 / Math.PI, 0] }); } b.sph('Egg_BrassKnob', 'brass', 0.2, { p: G.xp(T, [0, h + 0.02, 0]) }); }
  if (kind === 'GlowRibbed') { const T = G.TR(o.p || [0, 0, 0], o.r || [0, 0, 0]); b.sph('Egg_GlowCore', 'mint', [0.4, 0.55, 0.4], { p: G.xp(T, [0, h * 0.5, 0]) }, [8, 6]); }
}
const ringP = (n, R, a0 = 0) => Array.from({ length: n }, (_, i) => { const a = a0 + (i / n) * 2 * Math.PI; return { x: R * Math.cos(a), z: R * Math.sin(a), deg: -a * 180 / Math.PI, a }; });

module.exports = function register(reg, ctx) {
  const S = ctx.signMat;
  // ---------- NESTS ----------
  const eggRing = (b, R = 1.6) => b.tor('Nest_EggSpotRing_Mint', 'mint', R, 0.09, { p: [0, 0.62, 0] }, 20, 5);
  reg('RCL_Nest_Twig_Ring', 'nest', 'Nest A: woven twig ring with straw bed and mint egg-spot ring.', (b) => {
    b.cyl('Nest_StrawBed', 'straw', 1.9, 2.1, 0.6, { p: [0, 0.3, 0] }, 16);
    ringP(18, 2.4).forEach((q, i) => b.cyl('Nest_Twig_Lower', i % 2 ? 'wood' : 'woodDark', 0.13, 0.13, 2.4, { p: [q.x, 0.55, q.z], r: [0, q.deg, 90 + (i % 3) * 4] }, 6));
    ringP(14, 2.2, 0.2).forEach((q, i) => b.cyl('Nest_Twig_Upper', i % 2 ? 'woodDark' : 'wood', 0.12, 0.12, 2.3, { p: [q.x, 1.0, q.z], r: [(i % 3 - 1) * 8, q.deg, 90] }, 6));
    eggRing(b);
  });
  reg('RCL_Nest_Moss_Bowl', 'nest', 'Nest B: mossy bowl with straw bed.', (b) => {
    b.lat('Nest_MossBowl', 'moss', [[0, 0], [1.6, 0.05], [2.5, 0.7], [2.9, 1.5], [2.5, 1.8], [2.1, 1.3], [1.4, 0.7], [0, 0.55]], {}, 18);
    ringP(10, 2.6).forEach((q, i) => b.sph('Nest_MossLump', i % 2 ? 'mossDark' : 'moss', [0.55, 0.4, 0.55], { p: [q.x, 1.6, q.z] }, [7, 5])); b.cyl('Nest_StrawBed', 'straw', 1.5, 1.5, 0.15, { p: [0, 0.62, 0] }, 14); eggRing(b, 1.2); 
  });
  reg('RCL_Nest_Stone_Ring', 'nest', 'Nest C: ring of stones with moss dabs.', (b) => {
    b.cyl('Nest_StrawBed', 'straw', 2.0, 2.2, 0.5, { p: [0, 0.25, 0] }, 14);
    ringP(9, 2.8).forEach((q, i) => { b.rock('Nest_RingStone', 'stone', 1.0, i + 3, { p: [q.x, 0.7, q.z], r: [0, q.deg, 0] }, [1.1, 0.8, 0.9]); b.sph('Nest_MossDab', 'moss', [0.45, 0.2, 0.45], { p: [q.x, 1.3, q.z] }, [6, 4]); }); eggRing(b, 1.5);
  });
  reg('RCL_Nest_Log_Hollow', 'nest', 'Nest D: hollow log nest with straw; egg spot in front of the opening (+X).', (b) => {
    b.cyl('Nest_Log', 'woodDark', 1.9, 1.9, 5.2, { p: [0, 1.9, 0], r: [0, 0, 90] }, 14); b.cyl('Nest_LogHollow', 'dark', 1.45, 1.45, 0.2, { p: [2.55, 1.9, 0], r: [0, 0, 90] }, 14); b.cyl('Nest_LogRing', 'wood', 1.75, 1.75, 0.15, { p: [2.62, 1.9, 0], r: [0, 0, 90] }, 14);
    b.cyl('Nest_StrawBed', 'straw', 1.1, 1.3, 0.3, { p: [3.6, 0.15, 0] }, 12); b.sph('Nest_MossTop', 'moss', [2.2, 0.5, 1.4], { p: [-0.3, 3.7, 0] }, [8, 5]); b.tor('Nest_EggSpotRing_Mint', 'mint', 1.0, 0.09, { p: [3.6, 0.35, 0] }, 16, 5);
  });
  // ---------- ROCKS / PLANTS / COVER / TERRAIN ----------
  [['Small', 1.3, 11], ['Medium', 2.6, 12], ['Large', 4.8, 13]].forEach(([n, r, s]) => reg('RCL_Rock_' + n, 'nest', `Faceted ${n.toLowerCase()} rock (${(r * 2).toFixed(1)} studs).`, (b) => { b.rock('Rock_' + n, 'stone', r, s, { p: [0, r * 0.6, 0] }, [1, 0.82, 0.95]); b.sph('Rock_MossCap', 'moss', [r * 0.6, r * 0.18, r * 0.5], { p: [0, r * 1.25, r * 0.05] }, [8, 4]); }));
  reg('RCL_Rock_Slab', 'nest', 'Flat stepping/standing slab 6x1.4x5.', (b) => { b.rock('Rock_Slab', 'stoneDark', 3, 21, { p: [0, 0.6, 0] }, [1, 0.22, 0.85]); });
  reg('RCL_Tree_Round', 'nest', 'Round-canopy tree, ~13 studs tall.', (b) => {
    b.cyl('Tree_Trunk', 'woodDark', 0.6, 1.0, 6, { p: [0, 3, 0] }, 8); b.cyl('Tree_RootFlare', 'woodDark', 1.0, 1.7, 0.8, { p: [0, 0.4, 0] }, 8);
    [[0, 8.5, 0, 3.6, 'leaf'], [-2.2, 7.4, 0.8, 2.5, 'moss'], [2.3, 7.6, -0.6, 2.6, 'leaf'], [0.4, 10.4, 0.3, 2.4, 'moss']].forEach(([x, y, z, r, m]) => b.sph('Tree_Canopy_' + m, m, [r, r * 0.85, r], { p: [x, y, z] }, [10, 7]));
  });
  reg('RCL_Tree_Pine', 'nest', 'Layered pine tree, ~15 studs tall.', (b) => {
    b.cyl('Tree_Trunk', 'woodDark', 0.5, 0.8, 4, { p: [0, 2, 0] }, 8); [[3.6, 5, 3.4], [3.0, 7.4, 3.2], [2.3, 9.6, 3], [1.5, 11.6, 2.6]].forEach(([r, y, h], i) => b.cone('Tree_Layer', i % 2 ? 'mossDark' : 'leaf', r, h, { p: [0, y, 0] }, 9));
  });
  reg('RCL_Decor_GlowMushrooms', 'nest', 'Cluster of glowing mint mushrooms (reserve glow accent).', (b) => {
    [[0, 0, 1.6, 1.0], [1.5, 0.8, 1.1, 0.7], [-1.3, -0.5, 1.3, 0.8]].forEach(([x, z, h, r], i) => { b.cyl('Mushroom_Stem', 'cream', 0.22 * r + 0.1, 0.3 * r + 0.12, h, { p: [x, h / 2, z] }, 8); b.sph('Mushroom_Cap', 'mint', [r, r * 0.55, r], { p: [x, h + 0.05, z] }, [10, 5]); b.sph('Mushroom_Spot', 'cream', 0.15, { p: [x + r * 0.35, h + r * 0.42, z] }, [5, 4]); });
  });
  reg('RCL_Grass_Tuft', 'nest', 'Grass tuft (7 blades).', (b) => { for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2, h = 1.5 + hash(i) * 1.1; b.cone('Grass_Blade', i % 2 ? 'grass' : 'leaf', 0.22, h, { p: [Math.cos(a) * 0.3, h / 2, Math.sin(a) * 0.3], r: [Math.sin(a) * 14, 0, -Math.cos(a) * 14] }, 4); } });
  reg('RCL_Grass_Patch_8x8', 'nest', 'Grass ground patch with blades (8x8).', (b) => {
    b.cyl('Patch_Ground', 'grass', 4, 4.2, 0.4, { p: [0, -0.1, 0] }, 14);
    for (let i = 0; i < 24; i++) { const a = hash(i) * 6.28, d = Math.sqrt(hash(i + 50)) * 3.6, h = 1.2 + hash(i + 7) * 1.2; b.cone('Patch_Blade', i % 3 ? 'grass' : 'leaf', 0.2, h, { p: [Math.cos(a) * d, h / 2, Math.sin(a) * d], r: [(hash(i + 3) - 0.5) * 24, 0, (hash(i + 4) - 0.5) * 24] }, 4); }
  });
  reg('RCL_Fern_Plant', 'nest', 'Fern clump (decor / light cover).', (b) => { for (let i = 0; i < 9; i++) { const a = i / 9 * Math.PI * 2; b.sph('Fern_Frond', i % 2 ? 'moss' : 'leaf', [0.35, 0.08, 1.6], { p: [Math.cos(a) * 1.0, 1.0 + (i % 3) * 0.2, Math.sin(a) * 1.0], r: [-40, -a * 180 / Math.PI + 90, 0] }, [8, 4]); } b.sph('Fern_Core', 'mossDark', 0.5, { p: [0, 0.4, 0] }, [6, 4]); });
  reg('RCL_Bush_Cover', 'nest', 'Leafy bush: soft cover (6x4x5) with mint glow berries.', (b) => {
    [[0, 1.6, 0, 2.4], [-2, 1.2, 0.5, 1.8], [2.1, 1.3, -0.3, 1.9], [0.3, 2.6, 0.2, 1.7], [-0.8, 1.1, -1.7, 1.5]].forEach(([x, y, z, r], i) => b.sph('Bush_Leaves', i % 2 ? 'leaf' : 'moss', [r, r * 0.8, r], { p: [x, y, z] }, [10, 7]));
    for (let i = 0; i < 6; i++) b.sph('Bush_Berry_Mint', 'mint', 0.18, { p: [-2 + i * 0.8, 1.2 + (i % 3) * 0.7, -2.2 + (i % 2) * 0.4] }, [6, 4]);
  });
  reg('RCL_Cover_LogBarrier_8', 'nest', 'Log barrier / low cover, 8 long along X.', (b) => {
    b.cyl('Log_Body', 'woodDark', 1.1, 1.1, 8, { p: [0, 1.1, 0], r: [0, 0, 90] }, 12); for (const s of [-1, 1]) b.cyl('Log_EndRing', 'wood', 0.95, 0.95, 0.1, { p: [s * 4.0, 1.1, 0], r: [0, 0, 90] }, 12);
    for (const x of [-2.8, 2.8]) b.rock('Log_Chock', 'stoneDark', 0.7, x + 9, { p: [x, 0.35, 0.9] }, [1, 0.7, 1]); b.sph('Log_Moss', 'moss', [2, 0.35, 0.7], { p: [0.5, 2.0, 0] }, [8, 4]);
  });
  reg('RCL_Cover_StoneWall_8', 'nest', 'Low stone wall cover, 8x3x1.8.', (b) => {
    for (let r = 0; r < 3; r++) for (let i = 0; i < 4 - (r % 2 ? 1 : 0); i++) b.rbox('Wall_Stone', r % 2 ? 'stone' : 'stoneDark', [1.9, 1, 1.8], 0.28, { p: [(i - (3.5 - (r % 2 ? 1 : 0)) / 2) * 2.0 + (r % 2 ? 0 : 0), 0.5 + r * 1.0, 0] });
    b.sph('Wall_MossTop', 'moss', [3.2, 0.3, 0.8], { p: [0, 3.1, 0] }, [8, 4]);
  });
  reg('RCL_Terrain_Mound_12', 'nest', 'Grassy mound (12 wide, 3.5 tall) for hiding spots.', (b) => { b.sph('Mound_Grass', 'grass', [6, 3.5, 5], { p: [0, 0, 0] }, [16, 8]); for (let i = 0; i < 3; i++) b.rock('Mound_Rock', 'stone', 0.9 + i * 0.3, i + 40, { p: [-3 + i * 3, 0.4, -4 + (i % 2)] }); });
  reg('RCL_Terrain_CliffEdge_16', 'nest', 'Rock wall / cliff edge 16x8x4.', (b) => { for (let i = 0; i < 5; i++) b.rock('Cliff_Rock', i % 2 ? 'stone' : 'stoneDark', 3.2 - (i % 3) * 0.4, i + 60, { p: [-6.4 + i * 3.2, 2.6 + (i % 2) * 0.8, 0] }, [1.1, 1.3, 0.8]); for (let i = 0; i < 3; i++) b.rock('Cliff_Rock_Top', 'mossStone', 2, i + 70, { p: [-4 + i * 4, 6, 0] }, [1.2, 0.8, 0.9]); b.sph('Cliff_MossCap', 'moss', [7, 0.6, 2], { p: [0, 7.4, 0] }, [10, 4]); });
  reg('RCL_Terrain_NestPlateau_80', 'nest', 'Round grassy plateau, 80 diameter (top y=0), stone rim. Base for the nest area.', (b) => {
    b.cyl('Plateau_Top', 'grass', 40, 40, 0.3, { p: [0, -0.15, 0] }, 40); b.cyl('Plateau_Body', 'dirt', 40, 43, 3.7, { p: [0, -2.15, 0] }, 40);
    ringP(26, 40.5).forEach((q, i) => b.rock('Plateau_RimRock', i % 2 ? 'stone' : 'stoneDark', 2.4 + hash(i) * 1.2, i + 80, { p: [q.x, -0.2, q.z] }, [1.3, 0.8, 1]));
  });
  // ---------- ROUTES: inner ----------
  reg('RCL_Route_Inner_Path_6x16', 'routes', 'Inner route: narrow (6 wide) rocky path, 16 long along Z. Flagstones + edge rocks.', (b) => {
    b.box('Path_Gravel', 'stoneDark', [6, 0.5, 16], { p: [0, -0.25, 0] });
    for (let i = 0; i < 6; i++) b.rock('Path_Flagstone', 'stone', 1.3, i + 90, { p: [(hash(i) - 0.5) * 2.2, -0.02, -6.7 + i * 2.7] }, [1.2, 0.16, 1.2]);
    for (let i = 0; i < 8; i++) for (const s of [-1, 1]) if ((i + (s > 0 ? 1 : 0)) % 2 === 0) b.rock('Path_EdgeRock', 'stoneDark', 0.55 + hash(i * 3 + s) * 0.35, i * 2 + (s > 0 ? 1 : 0) + 100, { p: [s * 3.05, 0.3, -7 + i * 2] });
  });
  reg('RCL_Route_Inner_SteppingStones_6x8', 'routes', 'Inner route: stepping-stone hop section over a dark pit (6x8).', (b) => {
    b.box('Pit_Dark', 'dark', [6, 0.2, 8], { p: [0, -0.4, 0] }); for (const [x, z, r] of [[-1, -2.8, 1.2], [1.1, 0, 1.1], [-0.6, 2.8, 1.25]]) b.cyl('Step_Stone', 'stone', r, r + 0.15, 0.8, { p: [x, -0.4, z] }, 7); for (const s of [-1, 1]) b.rock('Pit_EdgeRock', 'stoneDark', 1.0, s + 120, { p: [s * 3.1, 0.2, 0] }, [0.8, 1, 3]);
  });
  reg('RCL_Route_Inner_RockPiece_A', 'routes', 'Inner route obstacle: boulder cluster that half-blocks the path (6 wide).', (b) => { b.rock('Boulder_Big', 'stone', 2.4, 131, { p: [-1.4, 1.5, 0] }, [1, 0.9, 1]); b.rock('Boulder_Mid', 'stoneDark', 1.6, 132, { p: [1.6, 0.9, 1.2] }); b.rock('Boulder_Small', 'stone', 0.9, 133, { p: [1.8, 0.5, -1.4] }); b.sph('Boulder_Moss', 'moss', [1.4, 0.3, 1.2], { p: [-1.4, 3.2, 0] }, [7, 4]); });
  reg('RCL_Route_Inner_RockPiece_B', 'routes', 'Inner route obstacle: low rock ridge with orange paint stripe (jump/hop).', (b) => { for (let i = 0; i < 4; i++) b.rock('Ridge_Rock', i % 2 ? 'stone' : 'stoneDark', 1.5, 140 + i, { p: [-2.4 + i * 1.6, 0.7, (i % 2) * 0.4] }, [1.1, 0.7, 1.4]); b.box('Ridge_OrangePaint', 'orange', [5.4, 0.12, 0.5], { p: [0, 1.5, -1.6], r: [-25, 0, 0] }); });
  reg('RCL_Route_Inner_HazardMarker_Triangle', 'routes', 'Orange triangular hazard sign on striped post (shape = triangle, not colour alone).', (b) => {
    b.rbox('Marker_BaseStone', 'stoneDark', [2.2, 0.8, 2.2], 0.35, { p: [0, 0.4, 0] }); b.cyl('Marker_Post', 'cream', 0.2, 0.2, 3.6, { p: [0, 2.6, 0] }, 8); for (const y of [1.6, 2.6, 3.6]) b.cyl('Marker_PostStripe', 'orange', 0.24, 0.24, 0.35, { p: [0, y, 0] }, 8);
    b.ext('Marker_SignBorder', 'dark', TRI.map(([x, y]) => [x * 1.45, y * 1.45 - 0.35]), 0.3, { p: [0, 4.4, 0.0] }); b.ext('Marker_Sign', 'orange', TRI.map(([x, y]) => [x * 1.2, y * 1.2 - 0.2]), 0.3, { p: [0, 4.4, -0.08] });
    b.box('Marker_Bang_Bar', 'dark', [0.28, 0.9, 0.1], { p: [0, 5.05, -0.28] }); b.sph('Marker_Bang_Dot', 'dark', 0.17, { p: [0, 4.35, -0.28] }, [6, 4]);
  });
  reg('RCL_Route_Inner_HazardMarker_Cone', 'routes', 'Chunky orange hazard cone with cream bands.', (b) => { b.rbox('Cone_Base', 'orangeDark', [2.4, 0.3, 2.4], 0.1, { p: [0, 0.15, 0] }); b.cone('Cone_Body', 'orange', 1.0, 2.6, { p: [0, 1.6, 0] }, 12); b.cyl('Cone_CreamBand', 'cream', 0.78, 0.84, 0.4, { p: [0, 1.7, 0] }, 12); b.cyl('Cone_CreamBand2', 'cream', 0.5, 0.55, 0.3, { p: [0, 2.35, 0] }, 12); });
  reg('RCL_Route_Inner_HazardBarrier_6', 'routes', 'Striped hazard barrier bar across the inner route (6 wide).', (b) => {
    for (const x of [-3, 3]) b.rbox('Barrier_Post', 'dark', [0.5, 3, 0.5], 0.12, { p: [x, 1.5, 0] }); for (let i = 0; i < 10; i++) b.rbox('Barrier_Stripe_' + (i % 2 ? 'Cream' : 'Orange'), i % 2 ? 'cream' : 'orange', [0.6, 0.8, 0.35], 0.08, { p: [-2.7 + i * 0.6, 2.5, 0] });
  });
  // ---------- ROUTES: outer ----------
  const planks = (b, w, l, z0, n, dir) => { for (let i = 0; i < n; i++) b.rbox('Boardwalk_Plank', i % 2 ? 'wood' : 'woodDark', dir ? [w, 0.4, l / n - 0.2] : [l / n - 0.2, 0.4, w], 0.08, { p: dir ? [0, -0.2, z0 - l / 2 + (i + 0.5) * l / n] : [z0 - l / 2 + (i + 0.5) * l / n, -0.2, 0] }); };
  const railAlongZ = (b, x, len, posts) => { b.rbox('Rail_Top', 'cream', [0.4, 0.4, len], 0.12, { p: [x, 2.1, 0] }); b.rbox('Rail_Mid', 'woodDark', [0.3, 0.3, len], 0.1, { p: [x, 1.2, 0] }); posts.forEach((z) => { b.rbox('Rail_Post', 'woodDark', [0.7, 2.5, 0.7], 0.15, { p: [x, 1.25, z] }); b.sph('Rail_BrassCap', 'brass', 0.3, { p: [x, 2.65, z] }, [8, 5]); }); };
  [['RCL_Route_Outer_Boardwalk_12x24_Rails', true], ['RCL_Route_Outer_Boardwalk_12x24_Open', false]].forEach(([id, rails]) => reg(id, 'routes', `Outer route: wide (12) boardwalk straight, 24 long along Z${rails ? ', with rails on both sides' : ', no rails (use for plaza joints or breaks)'}.`, (b) => {
    planks(b, 12, 24, 0, 8, true); for (const x of [-4.6, 4.6]) b.rbox('Boardwalk_Stringer', 'woodDark', [0.7, 0.9, 24], 0.12, { p: [x, -0.85, 0] });
    for (const x of [-5.3, 5.3]) for (const z of [-9, 0, 9]) b.cyl('Boardwalk_SupportPost', 'woodDark', 0.4, 0.5, 3, { p: [x, -2.1, z] }, 8);
    if (rails) for (const x of [-5.8, 5.8]) railAlongZ(b, x, 24, [-11.6, -5.8, 0, 5.8, 11.6]);
  }));
  reg('RCL_Route_Outer_Boardwalk_Corner_12x12', 'routes', 'Outer route 90-degree corner (12x12). Openings at +Z and +X; rails on the -X and -Z outer sides.', (b) => {
    planks(b, 12, 12, 0, 4, true); for (const x of [-4.6, 4.6]) b.rbox('Boardwalk_Stringer', 'woodDark', [0.7, 0.9, 12], 0.12, { p: [x, -0.85, 0] });
    for (const [x, z] of [[-5.3, -5.3], [5.3, -5.3], [-5.3, 5.3]]) b.cyl('Boardwalk_SupportPost', 'woodDark', 0.4, 0.5, 3, { p: [x, -2.1, z] }, 8);
    railAlongZ(b, -5.8, 12, [-5.8, 0, 5.8]); b.rbox('Rail_Top', 'cream', [12, 0.4, 0.4], 0.12, { p: [0, 2.1, -5.8] }); b.rbox('Rail_Mid', 'woodDark', [12, 0.3, 0.3], 0.1, { p: [0, 1.2, -5.8] }); for (const x of [0, 5.8]) { b.rbox('Rail_Post', 'woodDark', [0.7, 2.5, 0.7], 0.15, { p: [x, 1.25, -5.8] }); b.sph('Rail_BrassCap', 'brass', 0.3, { p: [x, 2.65, -5.8] }, [8, 5]); }
  });
  reg('RCL_Route_Outer_CoverPost', 'routes', 'Chunky cover post (2.2x7x2.2) with teal band; blocks line of sight on the outer boardwalk.', (b) => { b.rbox('Post_Body', 'woodDark', [2.2, 7, 2.2], 0.45, { p: [0, 3.5, 0] }); b.rbox('Post_TealBand', 'tealPad', [2.4, 1.1, 2.4], 0.4, { p: [0, 3.2, 0] }); b.rbox('Post_CreamCap', 'cream', [2.6, 0.6, 2.6], 0.25, { p: [0, 7.2, 0] }); b.sph('Post_BrassBolt', 'brass', 0.22, { p: [0, 3.2, -1.25] }, [6, 4]); });
  reg('RCL_Route_Outer_CoverPlanter', 'routes', 'Wooden planter with bush: wide soft cover (5x3.4x2.4).', (b) => { b.rbox('Planter_Box', 'wood', [5, 1.4, 2.4], 0.25, { p: [0, 0.7, 0] }); b.box('Planter_TealStrap', 'tealPaint', [5.1, 0.3, 2.5], { p: [0, 0.7, 0] }); [-1.3, 0, 1.3].forEach((x, i) => b.sph('Planter_Bush', i % 2 ? 'moss' : 'leaf', [1.1, 1, 1.1], { p: [x, 1.9, 0] }, [9, 6])); });
  reg('RCL_Route_Outer_LanternMarker', 'routes', 'Outer route marker: round green lantern on a post (shape = round lantern, not colour alone).', (b) => {
    b.rbox('Post_Base', 'stoneDark', [1.6, 0.6, 1.6], 0.25, { p: [0, 0.3, 0] }); b.rbox('Post_Wood', 'woodDark', [0.55, 6, 0.55], 0.15, { p: [0, 3.4, 0] }); b.rbox('Post_Arm', 'woodDark', [2.0, 0.35, 0.35], 0.1, { p: [0.9, 6.2, 0] });
    b.cyl('Lantern_Chain', 'brass', 0.05, 0.05, 0.6, { p: [1.7, 5.8, 0] }, 5); b.cone('Lantern_Cap', 'brass', 0.65, 0.4, { p: [1.7, 5.45, 0] }, 10); b.sph('Lantern_GreenGlow', 'lantern', 0.8, { p: [1.7, 4.7, 0] }); b.tor('Lantern_Cage', 'brass', 0.82, 0.07, { p: [1.7, 4.7, 0] }, 14, 5); b.tor('Lantern_Cage', 'brass', 0.82, 0.07, { p: [1.7, 4.7, 0], r: [0, 0, 90] }, 14, 5); b.cyl('Lantern_Base', 'brass', 0.4, 0.3, 0.25, { p: [1.7, 3.8, 0] }, 8);
  });
  const frameBoard = (id, cat, desc, frameFn, faceW, faceH, faceY, postH, mat) => reg(id, cat, desc, (b) => {
    for (const x of [-3.4, 3.4]) b.rbox('Sign_Post', 'woodDark', [0.6, postH, 0.6], 0.15, { p: [x, postH / 2, 0.3] }); frameFn(b); b.add('Sign_Face', mat, plate(faceW, faceH), { p: [0, faceY, -0.43] });
    for (const sx of [-1, 1]) b.sph('Sign_BrassBolt', 'brass', 0.2, { p: [sx * (faceW / 2 + 0.2), faceY - faceH / 2 - 0.15, -0.44] }, [6, 4]);
  });
  frameBoard('sign-route-inner', 'routes', 'Route sign: INNER (pointed arrow-top board, orange; textured face). Shape = pointed arrow.', (b) => { b.ext('Sign_BoardFrame', 'orangeDark', [[-5.2, 0], [5.2, 0], [5.2, 4.9], [0, 7.4], [-5.2, 4.9]].map(([x, y]) => [x, y + 4.4]), 0.8, { p: [0, 0, 0.0] }); }, 9.4, 4.2, 6.9, 4.4, S['sign-route-inner']);
  frameBoard('sign-route-outer', 'routes', 'Route sign: OUTER (round-top board, green; textured face). Shape = rounded arch.', (b) => { const pts = [[-5.2, 0], [5.2, 0]]; for (let i = 0; i <= 12; i++) { const a = i / 12 * Math.PI; pts.push([5.2 * Math.cos(a), 5.0 + 2.2 * Math.sin(a)]); } b.ext('Sign_BoardFrame', 'mossDark', pts.map(([x, y]) => [x, y + 4.4]), 0.8, { p: [0, 0, 0] }); }, 9.4, 4.2, 7.1, 4.4, S['sign-route-outer']);
  const nestBoard = (k) => frameBoard('sign-nest-' + k, 'nest', `Nest sign (${k}): distance, egg reward and risk (textured face, 3-tier system).`, (b) => { b.rbox('Sign_BoardFrame', 'tealPaint', [6.0, 4.0, 0.8], 0.3, { p: [0, 5.6, 0] }); b.rbox('Sign_Roof', 'cream', [6.6, 0.4, 1.3], 0.15, { p: [0, 7.8, 0] }); }, 5.4, 3.45, 5.6, 4, S['sign-nest-' + k]);
  ['near', 'mid', 'far'].forEach(nestBoard);
  // ---------- SAFE GATE ----------
  reg('RCL_SafeGate_Arch', 'gate', 'Teal safe-gate arch (opening 12 wide x 14 tall at centre) with mint banking medallion (egg + closed lock) and hanging banner (textured). Players pass along Z.', (b) => {
    const arc = (R0, R1, n = 18) => { const p = []; for (let i = 0; i <= n; i++) { const a = Math.PI * i / n; p.push([R1 * Math.cos(a), 8 + R1 * Math.sin(a)]); } for (let i = n; i >= 0; i--) { const a = Math.PI * i / n; p.push([R0 * Math.cos(a), 8 + R0 * Math.sin(a)]); } return p; };
    b.ext('Gate_Arch', 'tealPaint', arc(6, 8.4), 2.4, { p: [0, 0, 0] }); b.ext('Gate_Arch_MintTrim', 'mint', arc(5.7, 6.0), 2.7, { p: [0, 0, 0] }); b.ext('Gate_Arch_CreamTrim', 'cream', arc(8.4, 8.8), 2.6, { p: [0, 0, 0] });
    for (const s of [-1, 1]) { b.rbox('Gate_Pillar', 'tealPaint', [2.4, 8.4, 2.4], 0.4, { p: [s * 7.2, 4.2, 0] }); b.rbox('Gate_PillarPad', 'tealPad', [2.6, 2.2, 2.6], 0.7, { p: [s * 7.2, 2.4, 0] }); b.rbox('Gate_PillarBase', 'brass', [3.2, 0.7, 3.2], 0.25, { p: [s * 7.2, 0.35, 0] }); b.rbox('Gate_PillarCreamBand', 'cream', [2.6, 0.5, 2.6], 0.2, { p: [s * 7.2, 6.2, 0] }); }
    b.cyl('Gate_Medallion_Brass', 'brass', 2.5, 2.5, 0.5, { p: [0, 15.2, -1.35], r: [90, 0, 0] }, 24); b.cyl('Gate_Medallion_Mint', 'mint', 2.1, 2.1, 0.2, { p: [0, 15.2, -1.65], r: [90, 0, 0] }, 24);
    b.rbox('Gate_Symbol_LockBody', 'tealDark', [1.5, 1.1, 0.25], 0.15, { p: [0, 14.55, -1.9] }); b.tor('Gate_Symbol_LockShackle', 'tealDark', 0.45, 0.13, { p: [0, 15.3, -1.9], r: [90, 0, 0] }, 14, 6); b.lat('Gate_Symbol_Egg', 'cream', eggProf(1.3, 0.5, 0.3, 0, 1, 10), { p: [0, 14.05, -2.1], r: [-90, 0, 0] }, 12);
    b.add('Gate_Banner_Face', S['sign-gate-banner'], plate(8, 1.71), { p: [0, 10.5, -1.45] }); b.rbox('Gate_Banner_Back', 'cream', [8.3, 2.0, 0.3], 0.1, { p: [0, 10.5, -1.2] }); for (const x of [-3.6, 3.6]) b.cyl('Gate_Banner_Chain', 'brass', 0.06, 0.06, 1.6, { p: [x, 12.1, -1.2] }, 5);
    for (const s of [-1, 1]) { b.cyl('Gate_Lantern_Post', 'brass', 0.12, 0.12, 1.2, { p: [s * 7.2, 9.0, -1.0] }, 6); b.sph('Gate_Lantern_Mint', 'mint', 0.55, { p: [s * 7.2, 9.9, -1.0] }, [8, 6]); }
  });
  reg('RCL_SafeGate_BankPad_12x8', 'gate', 'Floor pad under the safe gate: mint glow inlay with arrows (pointing +Z, into the hub).', (b) => {
    b.rbox('BankPad_Base', 'tealPaint', [12, 0.6, 8], 0.15, { p: [0, -0.3, 0] }); b.rbox('BankPad_MintInlay', 'mint', [10.4, 0.12, 6.4], 0.05, { p: [0, 0.02, 0] });
    for (const x of [-3, 0, 3]) b.ext('BankPad_Arrow', 'tealDark', ARROW.map(([px, py]) => [px * 0.7, py * 0.7]), 0.08, { p: [x, 0.1, 0], r: [90, 0, 0] });
  });
  reg('RCL_Route_GatePlaza_Tile_20x20', 'routes', 'Plaza tile (20x20) joining both routes at the safe gate.', (b) => { b.box('Plaza_Base', 'creamDark', [20, 1, 20], { p: [0, -0.5, 0] }); b.rbox('Plaza_Inset', 'cream', [18, 0.12, 18], 0.1, { p: [0, 0.0, 0] }); b.cyl('Plaza_TealMedallion', 'tealPad', 5, 5, 0.16, { p: [0, 0.04, 0] }, 24); b.cyl('Plaza_MintDot', 'mint', 1.2, 1.2, 0.2, { p: [0, 0.06, 0] }, 16); for (const [x, z] of [[-9, -9], [9, -9], [-9, 9], [9, 9]]) b.cyl('Plaza_BrassStud', 'brass', 0.35, 0.35, 0.16, { p: [x, 0.04, z] }, 8); });
  // ---------- HATCHERY ----------
  reg('RCL_Hatchery_Incubator', 'hatchery', 'Incubator: teal padded base, brass frame, glass dome with mint egg, thermometer, control panel and lever (front = -Z).', (b) => {
    b.rbox('Inc_Base', 'tealPad', [7, 2.8, 7], 0.9, { p: [0, 1.4, 0] }); b.rbox('Inc_BaseTrim', 'brass', [7.3, 0.4, 7.3], 0.15, { p: [0, 2.9, 0] }); b.cyl('Inc_Plinth', 'cream', 3.0, 3.1, 0.3, { p: [0, 3.25, 0] }, 20);
    b.sph('Inc_GlassDome', 'glass', 3.0, { p: [0, 3.4, 0] }, [20, 10]); for (const a of [0, 90]) b.tor('Inc_DomeRib', 'brass', 3.02, 0.12, { p: [0, 3.4, 0], r: [90, a, 0] }, 24, 6); b.cyl('Inc_DomeKnob', 'brass', 0.3, 0.3, 0.4, { p: [0, 6.5, 0] }, 8);
    b.lat('Inc_DisplayEgg', 'mintSoft', eggProf(2.4, 1.0, 0.4), { p: [0, 3.5, 0] }, 16); b.sph('Inc_EggGlow', 'mint', [0.6, 0.8, 0.6], { p: [0, 4.6, 0] }, [8, 6]);
    b.rbox('Inc_Panel', 'cream', [3.4, 1.6, 0.4], 0.12, { p: [0, 1.5, -3.6] }); b.cyl('Inc_Dial', 'brass', 0.5, 0.5, 0.2, { p: [-0.9, 1.6, -3.85], r: [90, 0, 0] }, 14); b.cyl('Inc_DialFace', 'white', 0.38, 0.38, 0.05, { p: [-0.9, 1.6, -3.97], r: [90, 0, 0] }, 14);
    b.cyl('Inc_Button_Orange', 'orange', 0.25, 0.25, 0.2, { p: [0.4, 1.9, -3.85], r: [90, 0, 0] }, 10); b.cyl('Inc_Button_Mint', 'mint', 0.25, 0.25, 0.2, { p: [1.1, 1.9, -3.85], r: [90, 0, 0] }, 10); b.cyl('Inc_LeverArm', 'brass', 0.12, 0.12, 1.2, { p: [0.75, 1.15, -3.95], r: [-25, 0, 0] }, 8); b.sph('Inc_LeverKnob', 'orange', 0.26, { p: [0.75, 1.75, -4.15] }, [8, 5]);
    b.cyl('Inc_Thermo_Tube', 'glass', 0.18, 0.18, 2.4, { p: [3.7, 2.0, -2.2] }, 8); b.cyl('Inc_Thermo_Mint', 'mint', 0.1, 0.1, 1.4, { p: [3.7, 1.5, -2.2] }, 8); b.sph('Inc_Thermo_Bulb', 'mint', 0.3, { p: [3.7, 0.7, -2.2] }, [8, 5]);
    b.cyl('Inc_Pipe', 'brass', 0.22, 0.22, 3.6, { p: [-3.8, 3.5, 2.4] }, 8); b.tor('Inc_PipeElbow', 'brass', 0.5, 0.22, { p: [-3.3, 5.3, 2.4], r: [0, 0, 90] }, 10, 6);
  });
  reg('RCL_Hatchery_EggDisplayStand', 'hatchery', 'Egg display stand with cushion, brass plaque and a display egg.', (b) => { b.cyl('Stand_Column', 'cream', 0.9, 1.2, 2.6, { p: [0, 1.3, 0] }, 14); b.cyl('Stand_Base', 'tealPaint', 1.8, 2.0, 0.5, { p: [0, 0.25, 0] }, 14); b.rbox('Stand_Cushion', 'tealPad', [2.6, 0.7, 2.6], 0.3, { p: [0, 2.95, 0] }); b.lat('Stand_Egg', 'mintSoft', eggProf(1.9, 0.78, 0.4), { p: [0, 3.2, 0] }, 14); b.rbox('Stand_Plaque', 'brass', [1.2, 0.5, 0.1], 0.04, { p: [0, 1.4, -1.0], r: [-12, 0, 0] }); });
  reg('RCL_Hatchery_Shelf_8x7', 'hatchery', 'Wooden shelf unit 8x7x2 with eggs, jars and boxes.', (b) => {
    for (const x of [-3.9, 3.9]) b.rbox('Shelf_Side', 'woodDark', [0.4, 7, 2], 0.1, { p: [x, 3.5, 0] }); for (const y of [0.3, 2.5, 4.7, 6.9]) b.rbox('Shelf_Board', 'wood', [8, 0.4, 2], 0.1, { p: [0, y, 0] }); b.box('Shelf_Back', 'creamDark', [7.6, 6.6, 0.15], { p: [0, 3.5, 0.9] });
    [-2.5, 0.4, 2.4].forEach((x, i) => { b.lat('Shelf_Egg', ['mintSoft', 'cream', 'amber'][i], eggProf(1.3, 0.5, 0.4), { p: [x, 2.7, -0.2] }, 10); });
    b.cyl('Shelf_Jar_Glass', 'glass', 0.6, 0.6, 1.3, { p: [-2.6, 5.5, 0] }, 12); b.cyl('Shelf_Jar_Mint', 'mint', 0.45, 0.45, 0.8, { p: [-2.6, 5.3, 0] }, 10); b.rbox('Shelf_Box_Orange', 'orange', [1.4, 1.0, 1.1], 0.15, { p: [0.5, 5.2, 0] }); b.rbox('Shelf_Box_Teal', 'tealPad', [1.3, 0.9, 1.1], 0.15, { p: [2.4, 5.1, 0] }); b.rbox('Shelf_Label', 'brass', [0.7, 0.3, 0.05], 0.03, { p: [0.5, 5.2, -0.6] });
    b.rbox('Shelf_Straw', 'straw', [1.8, 0.5, 1.2], 0.2, { p: [-2.4, 0.75, 0] }); b.rbox('Shelf_Crate', 'wood', [1.6, 1.2, 1.2], 0.15, { p: [2.0, 1.0, 0] });
  });
  reg('RCL_Hatchery_Workbench_8x3', 'hatchery', 'Hatchery workbench with clipboard, mallet and warm lamp.', (b) => { b.rbox('Bench_Top', 'wood', [8, 0.6, 3.2], 0.15, { p: [0, 3.3, 0] }); b.rbox('Bench_Cabinet', 'tealPad', [7.4, 3, 2.8], 0.3, { p: [0, 1.5, 0] }); for (const x of [-2, 0, 2]) b.rbox('Bench_Drawer', 'tealPaint', [2.0, 1.2, 0.2], 0.08, { p: [x, 1.6, -1.45] }); b.rbox('Bench_Clipboard', 'cream', [1.4, 0.1, 1.9], 0.04, { p: [-2.6, 3.65, 0] }); b.rbox('Bench_Mallet', 'orange', [1.2, 0.6, 0.6], 0.15, { p: [1.8, 3.9, -0.3] }); b.cyl('Bench_LampStem', 'brass', 0.1, 0.1, 2.2, { p: [3, 4.7, 0.8] }, 6); b.cone('Bench_LampShade', 'brass', 0.8, 0.8, { p: [3, 5.9, 0.8], r: [0, 0, 0] }, 12); b.sph('Bench_LampBulb', 'amber', 0.35, { p: [3, 5.4, 0.8] }, [8, 5]); });
  reg('RCL_Hatchery_HeatLampRack', 'hatchery', 'Standing heat-lamp rack with two amber lamps.', (b) => { b.cyl('Rack_Base', 'tealPaint', 1.3, 1.5, 0.5, { p: [0, 0.25, 0] }, 12); b.cyl('Rack_Pole', 'brass', 0.17, 0.17, 6.5, { p: [0, 3.5, 0] }, 8); b.rbox('Rack_Arm', 'brass', [3.4, 0.25, 0.25], 0.08, { p: [0, 6.6, 0] }); for (const x of [-1.5, 1.5]) { b.cone('Rack_Shade', 'orange', 0.9, 0.9, { p: [x, 6.0, 0] }, 12); b.sph('Rack_Bulb', 'amber', 0.38, { p: [x, 5.6, 0] }, [8, 5]); } });
  reg('RCL_Hatchery_NestBox_Warmer', 'hatchery', 'Small warming box with straw and two eggs.', (b) => { b.rbox('Box_Wood', 'wood', [4, 1.5, 3.2], 0.2, { p: [0, 0.75, 0] }); b.box('Box_Straw', 'straw', [3.4, 0.2, 2.6], { p: [0, 1.5, 0] }); b.lat('Box_Egg_A', 'cream', eggProf(1.4, 0.55, 0.4), { p: [-0.8, 1.55, 0] }, 10); b.lat('Box_Egg_B', 'mintSoft', eggProf(1.4, 0.55, 0.4), { p: [0.8, 1.55, 0.2] }, 10); b.box('Box_TealStrap', 'tealPaint', [4.1, 0.3, 3.3], { p: [0, 0.6, 0] }); });
  // ---------- GUARDIAN-AREA PROPS ----------
  reg('RCL_Guardian_ZoneMarker_Ring', 'guardian', 'Guardian patrol-area marker: low stone ring with amber rune stones (diameter 14).', (b) => {
    b.cyl('Zone_Floor', 'mossStone', 6.8, 7, 0.16, { p: [0, 0.0, 0] }, 28); b.cyl('Zone_Inner', 'stone', 5.6, 5.6, 0.2, { p: [0, 0.02, 0] }, 28);
    ringP(8, 6.2).forEach((q) => { b.rbox('Zone_Stone', 'stone', [1.3, 1.8, 1.1], 0.3, { p: [q.x, 0.9, q.z], r: [0, q.deg + 90, 0] }); b.sph('Zone_AmberRune', 'amber', [0.28, 0.28, 0.1], { p: [q.x * 0.9, 1.1, q.z * 0.9], r: [0, q.deg + 90, 0] }, [6, 4]); });
    b.ext('Zone_Eye_Mark', 'amber', ARROW.map(([x, y]) => [x * 0.6, y * 0.6]), 0.05, { p: [0, 0.2, 0], r: [-90, 0, 0] });
  });
  reg('RCL_Guardian_LanternPost', 'guardian', 'Stone post with amber lantern (marks where the Lantern-Warden patrols).', (b) => { b.rock('Post_StoneBase', 'stone', 1.2, 151, { p: [0, 0.8, 0] }, [1, 0.9, 1]); b.cyl('Post_Stone', 'stoneDark', 0.55, 0.7, 4.5, { p: [0, 3, 0] }, 7); b.rbox('Post_BrassHolder', 'brass', [1.5, 0.3, 1.5], 0.1, { p: [0, 5.4, 0] }); b.sph('Post_AmberLantern', 'amber', 0.85, { p: [0, 6.3, 0] }); b.tor('Post_LanternCage', 'brass', 0.87, 0.07, { p: [0, 6.3, 0] }, 14, 5); b.tor('Post_LanternCage', 'brass', 0.87, 0.07, { p: [0, 6.3, 0], r: [0, 0, 90] }, 14, 5); b.sph('Post_Moss', 'moss', [0.9, 0.25, 0.9], { p: [0, 5.6, 0] }, [7, 4]); });
  reg('sign-guardian-zone', 'guardian', 'Guardian-area warning sign: amber diamond board (textured face) on a stone post.', (b) => {
    b.rbox('Sign_StoneBase', 'stoneDark', [1.6, 0.8, 1.6], 0.3, { p: [0, 0.4, 0] }); b.rbox('Sign_Post', 'woodDark', [0.6, 4.4, 0.6], 0.15, { p: [0, 2.8, 0.1] });
    b.ext('Sign_Diamond', 'ink' in {} ? 'dark' : 'dark', [[0, -3.6], [3.6, 0], [0, 3.6], [-3.6, 0]], 0.6, { p: [0, 6.4, 0] }); b.add('Sign_Face', S['sign-guardian-zone'], plate(4.4, 4.4), { p: [0, 6.4, -0.33] });
  });
  reg('RCL_Guardian_PerchRock', 'guardian', 'Flat-topped mossy perch rock (guardian resting spot) with ferns.', (b) => { b.rock('Perch_Rock', 'mossStone', 4, 161, { p: [0, 2.2, 0] }, [1.2, 0.75, 1.1]); b.sph('Perch_MossTop', 'moss', [3.6, 0.4, 3.2], { p: [0, 4.4, 0] }, [10, 4]); for (let i = 0; i < 5; i++) { const a = i / 5 * 6.28; b.sph('Perch_Fern', 'leaf', [0.3, 0.07, 1.2], { p: [Math.cos(a) * 2.2, 4.8, Math.sin(a) * 2.0], r: [-35, -a * 180 / Math.PI + 90, 0] }, [6, 4]); } });
  // ---------- EGGS ----------
  Object.keys(EGGS).forEach((k) => reg('RCL_Egg_' + k, 'eggs', `Egg design: ${EGGS[k].note}. Height ${EGGS[k].h} studs. Pivot = bottom centre.`, (b) => buildEgg(b, k)));
};
module.exports.EGGS = EGGS; module.exports.buildEgg = buildEgg; module.exports.eggProf = eggProf; module.exports.eggR = eggR; module.exports.plate = plate;
