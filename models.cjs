// Stage: static 3D modules -> GLB/OBJ, previews, assembled map modules, layout JSON, Luau assembler, plan diagram.
const G = require('../lib/geom.cjs');
const { MATS, M, writeGLB, sceneFromParts, writeOBJ, qFromMat } = require('../lib/glb.cjs');
const R = require('../lib/raster.cjs');
const O = require('../lib/out.cjs');
const { svgPng, dataUri, PAL, esc } = require('../lib/svg.cjs');
const { SIGNS, signSvg } = require('../lib/signs.cjs');
const sharp = require('sharp');

const CAT_DIR = { hub: 'hub', cannon: 'cannon', lane: 'launch-lane', nest: 'nest-area', routes: 'routes', gate: 'safe-gate', hatchery: 'hatchery', guardian: 'guardian-props', eggs: 'eggs' };
const niceName = (id) => id.startsWith('sign-') ? 'RCL_Sign_' + id.slice(5).split('-').map((s) => s[0].toUpperCase() + s.slice(1)).join('_') : id;
const catColor = { hub: '#1b7a83', cannon: '#ff7a1a', lane: '#d8c79a', nest: '#62a04a', routes: '#a8723c', gate: '#12646e', hatchery: '#2fb88a', guardian: '#ffb320', eggs: '#8ef2c8' };

async function previewBg(W, H, title, sub) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fbf1d6"/><stop offset="1" stop-color="#bfe3d6"/></linearGradient></defs><rect width="${W}" height="${H}" fill="url(#g)"/><rect x="0" y="${H - 54}" width="${W}" height="54" fill="#0c3f4a"/><text x="20" y="${H - 29}" font-family="Fredoka" font-weight="700" font-size="22" fill="#fff6dc">${esc(title)}</text><text x="20" y="${H - 9}" font-family="Nunito" font-weight="600" font-size="14" fill="#8ef2c8">${esc(sub)}</text><text x="${W - 14}" y="${H - 20}" text-anchor="end" font-family="Nunito" font-weight="700" font-size="12" fill="#c99a3f">PREVIEW RENDER - NOT AN ASSET</text></svg>`;
  return svgPng(svg, W);
}
async function renderPreview(rparts, W, H, title, sub, az = 32, el = 24, fov = 26, ss = 2) {
  const cam = R.fitCamera(R.pointsOf(rparts), az, el, fov, W / (H - 54), 0.1);
  const fg = await R.renderPNG({ parts: rparts, eye: cam.eye, target: cam.target, fov, W, H: H - 54, ss, outline: 1.4 });
  const bg = await previewBg(W, H, title, sub);
  return sharp(bg).composite([{ input: fg, top: 0, left: 0 }]).png({ compressionLevel: 9 }).toBuffer();
}

module.exports = async function run(ctx) {
  // 1. sign textures
  const signMat = {}; const texReg = [];
  for (const id of Object.keys(SIGNS)) {
    const png = svgPng(signSvg(id), SIGNS[id].w);
    const nm = niceName(id);
    O.write(`textures/signs/${nm}_Face.png`, png, { desc: `Sign face texture ${SIGNS[id].w}x${SIGNS[id].h} (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap)`, kind: 'texture', dim: `${SIGNS[id].w}x${SIGNS[id].h} PNG` });
    signMat[id] = M(nm + '_FaceMat', '#ffffff', { rough: 0.6, tex: png });
  }
  ctx.signMat = signMat;
  const defs = []; const reg = (id, cat, desc, fn) => defs.push({ id, cat, desc, fn });
  require('../defs/models1.cjs')(reg, ctx); require('../defs/models2.cjs')(reg, ctx);
  const info = {}; const modules = {};
  for (const d of defs) {
    const b = new G.Builder(); d.fn(b); const parts = b.parts; const name = niceName(d.id); const bb = G.bounds(parts);
    const tris = parts.reduce((s, p) => s + p.idx.length / 3, 0);
    const dir = `models/${CAT_DIR[d.cat]}`;
    O.write(`${dir}/${name}.glb`, writeGLB(sceneFromParts(name, parts)), { desc: d.desc, kind: 'model-glb', dim: `${bb.size.map((x) => x.toFixed(1)).join(' x ')} studs`, tris, parts: parts.length });
    const { obj, mtl } = writeOBJ(name, parts);
    O.write(`models/obj-fallback/${name}.obj`, obj, { desc: `OBJ fallback of ${name} (no textures; flat colours in MTL)`, kind: 'model-obj' }); O.write(`models/obj-fallback/${name}.mtl`, mtl, { desc: `Material colours for ${name}.obj`, kind: 'model-obj' });
    const rparts = parts.map((p, i) => R.toRaster(p, null, i));
    rparts.push(R.shadowDisc(bb.center[0], bb.center[2], bb.size[0] * 0.62, bb.size[2] * 0.62, 0.02));
    const png = await renderPreview(rparts, 800, 600, name, `${bb.size.map((x) => x.toFixed(1)).join(' x ')} studs  |  ${tris} tris  |  ${parts.length} named parts  |  origin = floor contact centre`);
    O.write(`previews/models/${name}.png`, png, { desc: `Preview render of ${name}`, kind: 'preview', dim: '800x600 PNG' });
    info[d.id] = { name, cat: d.cat, bb, tris, parts: parts.length, desc: d.desc }; modules[d.id] = parts;
  }
  ctx.modelInfo = info; ctx.modelParts = modules; ctx.niceName = niceName;
  // Pre-check helper for layout
  const L = []; const inst = (m, x, z, ry = 0, y = 0, area = 'hub') => { if (!modules[m]) throw new Error('missing module ' + m); L.push({ m, x, y, z, ry, area }); };
  const H = 'hub';
  // ---- hub ----
  for (const x of [-32, -16, 0, 16, 32]) for (const z of [-32, -16, 0, 16, 32]) inst('RCL_Hub_FloorTile_16x16', x, z, 0, 0, H);
  for (const x of [-32, -16, 0, 16, 32]) inst('RCL_Hub_PaddedWall_16x10', x, 40, 0, 0, H);
  for (const z of [-32, -16, 16, 32]) { inst('RCL_Hub_PaddedWall_16x10', 40, z, 90, 0, H); inst('RCL_Hub_PaddedWall_16x10', -40, z, -90, 0, H); }
  for (const x of [-32, -16, 16]) inst('RCL_Hub_PaddedWall_16x10', x, -40, 180, 0, H);
  inst('RCL_Hub_Door_Workshop_12x12', -40, 0, -90, 0, H);
  for (const [x, z] of [[-40, -40], [40, -40], [-40, 40], [40, 40], [-8, -40], [24, -40], [40, 8]]) inst('RCL_Hub_PaddedWall_Post_2x10', x, z, 0, 0, H);
  for (const [x, z] of [[-24, -24], [24, -24], [-24, 24], [24, 24]]) inst('RCL_Hub_Pillar_Steel_12', x, z, 0, 0, H);
  for (const x of [-16, 0, 16]) for (const z of [-24, 24]) inst('RCL_Hub_Beam_16', x, z, 0, 9, H);
  inst('RCL_Hub_Platform_12x12', 24, 26, 0, 0, H);
  inst('RCL_Sign_Hub_Hatchery'.replace('RCL_Sign_Hub_Hatchery', 'sign-hub-hatchery'), -22, 34, 0, 0, H); inst('sign-hub-upgrades', 0, 34, 0, 0, H); inst('sign-hub-launch', -14, -33, 180, 0, H);
  inst('RCL_Hub_Decor_CrateStack', -34, 34, 0, 0, H); inst('RCL_Hub_Decor_CrateStack', -28, 35, 15, 0, H); inst('RCL_Hub_Decor_ToolBench', 34, 37, 0, 0, H); inst('RCL_Hub_Decor_PaddedBumper', 18, -36, 180, 0, H); inst('RCL_Hub_Decor_PaddedBumper', -20, -36, 180, 0, H);
  inst('RCL_Hub_Decor_HangLamp', -14, 6, 0, 5, H); inst('RCL_Hub_Decor_HangLamp', 14, 6, 0, 5, H); inst('RCL_Hub_Decor_GearPlaque', -10, 39.1, 0, 3.5, H); inst('RCL_Hub_Decor_CableReel', 36, -30, 20, 0, H);
  inst('RCL_Cannon_Station', 0, -26, 0, 0, 'cannon');
  // ---- hatchery ----
  for (const x of [-80, -64, -48]) for (const z of [-8, 8]) inst('RCL_Hub_FloorTile_16x16', x, z, 0, 0, 'hatchery');
  for (const x of [-80, -64, -48]) { inst('RCL_Hub_PaddedWall_16x10', x, 16, 0, 0, 'hatchery'); inst('RCL_Hub_PaddedWall_16x10', x, -16, 180, 0, 'hatchery'); }
  for (const z of [-8, 8]) inst('RCL_Hub_PaddedWall_16x10', -88, z, -90, 0, 'hatchery');
  for (const [x, z] of [[-88, -16], [-88, 16]]) inst('RCL_Hub_PaddedWall_Post_2x10', x, z, 0, 0, 'hatchery');
  inst('RCL_Hatchery_Incubator', -70, 0, 0, 0, 'hatchery'); inst('RCL_Hatchery_EggDisplayStand', -56, -9, 0, 0, 'hatchery'); inst('RCL_Hatchery_EggDisplayStand', -56, 9, 0, 0, 'hatchery'); inst('RCL_Hatchery_EggDisplayStand', -84, 0, 0, 0, 'hatchery');
  inst('RCL_Hatchery_Shelf_8x7', -80, 13.6, 0, 0, 'hatchery'); inst('RCL_Hatchery_Shelf_8x7', -66, 13.6, 0, 0, 'hatchery'); inst('RCL_Hatchery_Workbench_8x3', -66, -13.8, 180, 0, 'hatchery'); inst('RCL_Hatchery_HeatLampRack', -84, -10, 0, 0, 'hatchery'); inst('RCL_Hatchery_NestBox_Warmer', -50, 12, 0, 0, 'hatchery');
  // ---- lane ----
  for (let k = 0; k < 11; k++) { const z = -48 - 16 * k; inst('RCL_Lane_FloorSection_16x16', 0, z, 0, 0, 'lane'); inst('RCL_Lane_SideRail_16', -9.4, z, 0, 0, 'lane'); inst('RCL_Lane_SideRail_16', 9.4, z, 0, 0, 'lane'); if (k % 2 === 0) inst('RCL_Lane_Chevron_Floor', 0, z + 5, 0, 0, 'lane'); }
  [[25, -51], [50, -76], [100, -126], [150, -176]].forEach(([d, z]) => { inst('RCL_Lane_DistanceMarker_' + d, -12.4, z, 180, 0, 'lane'); inst('RCL_Lane_DistanceMarker_' + d, 12.4, z, 180, 0, 'lane'); });
  inst('RCL_Lane_LandingZone_Pad_32x32', 0, -232, 0, 0, 'lane');
  // ---- nest area ----
  const NC = [20, -290]; inst('RCL_Terrain_NestPlateau_80', NC[0], NC[1], 0, 0, 'nest');
  [['RCL_Nest_Twig_Ring', 0, -300, 0], ['RCL_Nest_Moss_Bowl', 30, -274, 0], ['RCL_Nest_Stone_Ring', 44, -300, 0], ['RCL_Nest_Log_Hollow', 12, -322, 0], ['RCL_Nest_Twig_Ring', 28, -314, 40]].forEach(([m, x, z, r]) => inst(m, x, z, r, 0, 'nest'));
  inst('sign-nest-near', 36, -266, 0, 0, 'nest'); inst('sign-nest-mid', 4, -290, 90, 0, 'nest'); inst('sign-nest-far', 18, -330, 0, 0, 'nest');
  inst('RCL_Cover_LogBarrier_8', 16, -284, 20, 0, 'nest'); inst('RCL_Cover_LogBarrier_8', 38, -288, 100, 0, 'nest'); inst('RCL_Cover_StoneWall_8', 24, -300, 0, 0, 'nest'); inst('RCL_Cover_StoneWall_8', -6, -314, 60, 0, 'nest');
  [[-6, -278], [42, -318], [52, -276], [-2, -332]].forEach(([x, z], i) => inst('RCL_Bush_Cover', x, z, i * 70, 0, 'nest'));
  [[-18, -300, 'Tree_Round'], [-10, -322, 'Tree_Pine'], [56, -322, 'Tree_Pine'], [58, -284, 'Tree_Round'], [30, -332, 'Tree_Pine'], [-14, -270, 'Tree_Round'], [4, -336, 'Tree_Round']].forEach(([x, z, t]) => inst('RCL_' + t, x, z, x * 7, 0, 'nest'));
  [[12, -300, 'Small'], [-4, -292, 'Medium'], [48, -282, 'Large'], [22, -274, 'Small'], [36, -326, 'Medium'], [58, -300, 'Small'], [-2, -276, 'Slab'], [20, -306, 'Slab']].forEach(([x, z, s], i) => inst('RCL_Rock_' + s, x, z, i * 47, 0, 'nest'));
  [[8, -310], [34, -292], [-8, -300], [50, -312]].forEach(([x, z], i) => inst('RCL_Decor_GlowMushrooms', x, z, i * 60, 0, 'nest'));
  for (let i = 0; i < 18; i++) inst('RCL_Grass_Patch_8x8', NC[0] + (G.hash(i * 5) - 0.5) * 66, NC[1] + (G.hash(i * 5 + 1) - 0.5) * 66, i * 33, 0, 'nest');
  [[-6, -254], [8, -252], [22, -250]].forEach(([x, z], i) => inst('RCL_Grass_Patch_8x8', x, z, i * 20, 0, 'nest'));
  [[2, -296], [14, -270], [46, -310], [24, -326]].forEach(([x, z], i) => inst('RCL_Fern_Plant', x, z, i * 80, 0, 'nest'));
  inst('RCL_Terrain_Mound_12', -24, -286, 0, 0, 'nest'); inst('RCL_Terrain_Mound_12', 62, -302, 90, 0, 'nest'); inst('RCL_Terrain_CliffEdge_16', 20, -340, 0, 0, 'nest');
  inst('RCL_Guardian_ZoneMarker_Ring', 40, -322, 0, 0, 'nest'); inst('RCL_Guardian_LanternPost', 30, -322, 0, 0, 'nest'); inst('RCL_Guardian_LanternPost', 50, -322, 0, 0, 'nest'); inst('sign-guardian-zone', 40, -310, 0, 0, 'nest'); inst('RCL_Guardian_PerchRock', 50, -334, 20, 0, 'nest');
  ['MintSpeckle', 'TealBanded', 'AmberTeardrop', 'MossyPatch', 'BrassStitched'].forEach((e, i) => { const nests = [[0, -300], [30, -274], [44, -300], [12, -322], [28, -314]]; inst('RCL_Egg_' + e, nests[i][0] + (i === 3 ? 3.6 : 0), nests[i][1], 0, 0.6, 'nest'); });
  // ---- routes + gate ----
  const GX = 32;
  inst('RCL_SafeGate_Arch', GX, -52, 0, 0, 'gate'); inst('RCL_SafeGate_BankPad_12x8', GX, -52, 0, 0, 'gate');
  inst('RCL_Route_GatePlaza_Tile_20x20', GX, -66, 0, 0, 'gate'); inst('RCL_Route_GatePlaza_Tile_20x20', GX + 20, -66, 0, 0, 'gate');
  inst('RCL_Guardian_LanternPost', GX - 12, -60, 0, 0, 'gate');
  for (let k = 0; k < 11; k++) { const z = -244 + 16 * k; if (k === 3) { inst('RCL_Route_Inner_SteppingStones_6x8', GX, z - 4, 0, 0, 'inner'); inst('RCL_Route_Inner_SteppingStones_6x8', GX, z + 4, 0, 0, 'inner'); } else inst('RCL_Route_Inner_Path_6x16', GX, z, 0, 0, 'inner'); }
  inst('RCL_Route_Inner_RockPiece_A', GX, -164, 0, 0, 'inner'); inst('RCL_Route_Inner_RockPiece_B', GX, -132, 0, 0, 'inner'); inst('RCL_Route_Inner_RockPiece_A', GX, -228, 180, 0, 'inner'); inst('RCL_Route_Inner_HazardBarrier_6', GX, -100, 0, 0, 'inner');
  for (let k = 0; k < 11; k += 2) { const z = -244 + 16 * k; inst('RCL_Route_Inner_HazardMarker_Triangle', GX - 4.6, z, 20, 0, 'inner'); inst('RCL_Route_Inner_HazardMarker_Triangle', GX + 4.6, z + 8, -20, 0, 'inner'); inst('RCL_Route_Inner_HazardMarker_Cone', GX + 4.4, z, 0, 0, 'inner'); inst('RCL_Route_Inner_HazardMarker_Cone', GX - 4.4, z + 8, 0, 0, 'inner'); }
  inst('sign-route-inner', GX - 9, -90, 180, 0, 'inner'); inst('sign-route-outer', 62 + 8, -86, 180, 0, 'outer'); inst('sign-route-inner', GX - 9, -246, 0, 0, 'inner'); inst('sign-route-outer', 60, -246, 0, 0, 'outer');
  const OX = 92; // outer route
  inst('RCL_Route_Outer_Boardwalk_12x24_Rails', 74, -66, 90, 0, 'outer'); inst('RCL_Route_Outer_Boardwalk_Corner_12x12', OX, -66, 180, 0, 'outer');
  for (let j = 0; j < 8; j++) inst('RCL_Route_Outer_Boardwalk_12x24_Rails', OX, -84 - 24 * j, 0, 0, 'outer');
  inst('RCL_Route_Outer_Boardwalk_Corner_12x12', OX, -270, -90, 0, 'outer'); inst('RCL_Route_Outer_Boardwalk_12x24_Rails', 74, -270, 90, 0, 'outer'); inst('RCL_Route_Outer_Boardwalk_12x24_Open', 50, -270, 90, 0, 'outer');
  for (let j = 0; j < 8; j += 2) { inst('RCL_Route_Outer_CoverPost', OX + 3.4, -84 - 24 * j - 6, 0, 0, 'outer'); inst('RCL_Route_Outer_CoverPlanter', OX - 3.3, -84 - 24 * j - 18, 90, 0, 'outer'); }
  for (let j = 0; j < 8; j++) { inst('RCL_Route_Outer_LanternMarker', OX - 6.9, -84 - 24 * j, 0, 0, 'outer'); inst('RCL_Route_Outer_LanternMarker', OX + 6.9, -96 - 24 * j, 180, 0, 'outer'); }
  inst('RCL_Route_Outer_LanternMarker', 74, -59, 270, 0, 'outer'); inst('RCL_Route_Outer_LanternMarker', 74, -277, 90, 0, 'outer');

  // ---- assemble ----
  const areaName = { hub: 'Hub', cannon: 'Hub', hatchery: 'Hub', lane: 'LaunchLane', nest: 'NestArea', inner: 'Routes', outer: 'Routes', gate: 'Routes' };
  const q = (ry) => qFromMat(G.Rm(0, ry, 0));
  const mkNode = (i, n) => ({ name: `${info[i.m].name}__${String(n).padStart(3, '0')}`, t: [i.x, i.y, i.z], q: q(i.ry), children: modules[i.m].map((p) => ({ name: p.name, mesh: p })) });
  const writeAssembly = async (label, list, desc, camAz = 35, camEl = 38, fileBase) => {
    const nodes = list.map((i, n) => mkNode(i, n));
    const glb = writeGLB({ name: label, nodes: [{ name: label, children: nodes }] });
    O.write(`map-modules/${fileBase}.glb`, glb, { desc, kind: 'assembly-glb', instances: list.length });
    const rparts = []; let id = 0;
    for (const i of list) { const Mx = G.mul(G.T(i.x, i.y, i.z), G.Rm(0, i.ry, 0)); modules[i.m].forEach((p) => rparts.push(R.toRaster(p, Mx, id++))); }
    const png = await renderPreview(rparts, 1600, 900, label, `${list.length} module instances (assembled map-module preview)`, camAz, camEl, 30, 1);
    O.write(`previews/map/${fileBase}.png`, png, { desc: `Preview render of ${label}`, kind: 'preview', dim: '1600x900 PNG' });
    return rparts;
  };
  const by = (areas) => L.filter((i) => areas.includes(i.area));
  await writeAssembly('RCL_Map_Hub_Cannon_Hatchery', by(['hub', 'cannon', 'hatchery']), 'Assembled hub + cannon + hatchery room (reference layout; origin = hub centre).', 35, 40, 'RCL_Map_Hub_Cannon_Hatchery');
  await writeAssembly('RCL_Map_LaunchLane', by(['lane']), 'Assembled launch lane with distance markers and landing zone (origin = hub centre).', 25, 38, 'RCL_Map_LaunchLane');
  await writeAssembly('RCL_Map_NestArea', by(['nest']), 'Assembled nest area: plateau, nests, eggs, rocks, trees, cover, guardian area.', 35, 42, 'RCL_Map_NestArea');
  await writeAssembly('RCL_Map_Routes_SafeGate', by(['inner', 'outer', 'gate']), 'Assembled inner + outer return routes meeting at the safe gate.', 40, 52, 'RCL_Map_Routes_SafeGate');
  await writeAssembly('RCL_Map_FullAssembled', L, 'EVERYTHING assembled: hub, cannon, lane, nests, both routes and the safe gate. Reference layout; heavy (hundreds of parts) - prefer assembling with the Luau script.', 30, 55, 'RCL_Map_FullAssembled');
  const rp = []; { let id = 0; for (const i of L) { const Mx = G.mul(G.T(i.x, i.y, i.z), G.Rm(0, i.ry, 0)); modules[i.m].forEach((p) => rp.push(R.toRaster(p, Mx, id++))); } }
  // top-down overview render
  { const cam = R.fitCamera(R.pointsOf(rp), 0, 89, 22, 1000 / 1500, 0.04); const fg = await R.renderPNG({ parts: rp, eye: [cam.eye[0], cam.eye[1], cam.eye[2] + 0.001], target: cam.target, up: [0, 0, -1], fov: 22, W: 1000, H: 1500, ss: 1, outline: 0.8 }); const bg = await previewBg(1000, 1554, 'RCL_Map_TopDown_Preview', 'Top-down preview render of the full reference layout (north = -Z = up)'); O.write('previews/map/RCL_Map_TopDown.png', await sharp(bg).composite([{ input: fg, top: 0, left: 0 }]).png().toBuffer(), { desc: 'Top-down preview render of the full layout', kind: 'preview', dim: '1000x1554 PNG' }); }

  // layout JSON + Luau assembler
  const layout = L.map((i, n) => ({ id: n + 1, module: info[i.m].name, area: i.area, position: [i.x, i.y, i.z], rotationY: i.ry }));
  const centers = Object.fromEntries([...new Set(L.map((i) => i.m))].map((m) => [info[m].name, info[m].bb.center.map((x) => +x.toFixed(3))]));
  O.write('map-modules/RCL_Map_Layout.json', JSON.stringify({ units: 'studs', origin: 'hub centre; walking surface y=0; front -Z; launch lane runs toward -Z', instances: layout, moduleBoundsCenter: centers, moduleSizes: Object.fromEntries(Object.values(info).map((v) => [v.name, v.bb.size.map((x) => +x.toFixed(2))])) }, null, 1), { desc: 'Machine-readable placement list for every module instance (position, rotationY degrees).', kind: 'layout' });
  const lua = `--!strict
-- Ragdoll Crash Lab - Egg Retrieval : MAP ASSEMBLER (generated). Run from the Studio command bar or as a ServerScript while editing.
-- Setup: import each .glb from models/ into Studio (3D Importer), put the resulting Models/MeshParts into ReplicatedStorage.RCL_Modules
-- and name each one EXACTLY like the .glb file without extension (e.g. RCL_Cannon_Station).
-- NOTE: This script has NOT been run in Studio by its author. Review PIVOT_MODE / STUD_SCALE after your first import.
local STUD_SCALE = 1            -- multiply layout positions by this if your importer scaled the meshes (e.g. 0.28 / 3.571)
local PIVOT_MODE = "BBOX_CENTER" -- "BBOX_CENTER": imported model pivots sit at the bounding-box centre (common default). "ORIGIN": pivot already at the module origin.
local Centers = {
${Object.entries(centers).map(([k, v]) => `\t${k} = Vector3.new(${v.join(', ')}),`).join('\n')}
}
local Layout = {
${layout.map((i) => `\t{"${i.module}", ${i.position[0]}, ${i.position[1]}, ${i.position[2]}, ${i.rotationY}, "${i.area}"},`).join('\n')}
}
local modules = game.ReplicatedStorage:WaitForChild("RCL_Modules")
local root = workspace:FindFirstChild("RCL_Map") or Instance.new("Folder")
root.Name = "RCL_Map"; root.Parent = workspace; root:ClearAllChildren()
local missing = {}
for _, e in ipairs(Layout) do
	local src = modules:FindFirstChild(e[1])
	if not src then missing[e[1]] = true; continue end
	local c = src:Clone()
	local world = CFrame.new(e[2] * STUD_SCALE, e[3] * STUD_SCALE, e[4] * STUD_SCALE) * CFrame.Angles(0, math.rad(e[5]), 0)
	if PIVOT_MODE == "BBOX_CENTER" then
		world = world * CFrame.new(Centers[e[1]] * STUD_SCALE)
	end
	c:PivotTo(world)
	c.Parent = root
end
for name in pairs(missing) do warn("RCL assembler: missing module", name) end
print("RCL map assembled:", #Layout, "instances")
`;
  O.write('map-modules/RCL_MapAssembler.lua', lua, { desc: 'Luau script that clones imported modules from ReplicatedStorage.RCL_Modules and places them per the layout (untested in Studio).', kind: 'script' });

  // plan diagram (SVG -> PNG)
  const SC = 3.2, ox = 330, oz = 667; const cols = { hub: '#1b7a83', cannon: '#ff7a1a', hatchery: '#2fb88a', lane: '#d8c79a', nest: '#62a04a', inner: '#ff7a1a', outer: '#3fd16d', gate: '#12646e' };
  let rects = '', labels = '';
  for (const i of L) {
    if (/Grass|Fern|Rock_|Egg_|Decor|Tree|Bush|Mushroom|Rail|Cone|Marker|Lantern|Post|Beam|Pillar|Cover_|Terrain_Mound|Cliff|Nest_|Sign|sign|Stand|Planter|Shelf|Workbench|HeatLamp|NestBox/.test(i.m) && !/DistanceMarker/.test(i.m)) continue;
    const bb = info[i.m].bb; const Mx = G.Rm(0, i.ry, 0); const pts = [[bb.min[0], bb.min[2]], [bb.max[0], bb.min[2]], [bb.max[0], bb.max[2]], [bb.min[0], bb.max[2]]].map(([x, z]) => G.xp(Mx, [x, 0, z]));
    const xs = pts.map((p) => p[0] + i.x), zs = pts.map((p) => p[2] + i.z); const x0 = Math.min(...xs), x1 = Math.max(...xs), z0 = Math.min(...zs), z1 = Math.max(...zs);
    if (i.m.includes('Plateau')) rects += `<circle cx="${(i.x * SC + ox).toFixed(1)}" cy="${(i.z * SC + oz + 560).toFixed(1)}" r="${40 * SC}" fill="#bfe3a8" stroke="#3f7a3c" stroke-width="2"/>`;
    else rects += `<rect x="${(x0 * SC + ox).toFixed(1)}" y="${(z0 * SC + oz + 560).toFixed(1)}" width="${((x1 - x0) * SC).toFixed(1)}" height="${((z1 - z0) * SC).toFixed(1)}" fill="${cols[i.area]}" fill-opacity="${i.area === 'lane' ? 0.9 : 0.75}" stroke="#0d3a44" stroke-width="0.8"/>`;
  }
  const P = (x, z) => `${(x * SC + ox).toFixed(1)},${(z * SC + oz + 560).toFixed(1)}`;
  const lab = (x, z, t, c = '#0d3a44', s = 15) => `<text x="${(x * SC + ox).toFixed(0)}" y="${(z * SC + oz + 560).toFixed(0)}" font-family="Fredoka" font-weight="700" font-size="${s}" fill="${c}" text-anchor="middle">${esc(t)}</text>`;
  labels += lab(-4, 0, 'HUB', '#fff6dc', 26) + lab(-64, -25, 'HATCHERY', '#0d3a44', 16) + lab(0, -26 + 20, 'CANNON', '#0d3a44', 14) + lab(-22, -140, 'LAUNCH LANE (-Z)', '#0d3a44', 15) + lab(0, -232, 'LANDING', '#fff6dc', 14) + lab(20, -290, 'NEST AREA', '#0d3a44', 24) + lab(GX, -44, 'SAFE GATE', '#0d3a44', 15) + lab(OX + 2, -170, 'OUTER BOARDWALK', '#0d3a44', 15) + lab(GX + 24, -196, 'INNER ROUTE', '#d95a00', 15);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="1500"><rect width="1000" height="1500" fill="#fbf1d6"/><text x="30" y="52" font-family="Fredoka" font-weight="700" font-size="36" fill="#0c3f4a">Layout plan (top-down, units = studs)</text><text x="30" y="82" font-family="Nunito" font-weight="600" font-size="18" fill="#12646e">North/up = -Z. Hub centre = (0,0,0). Grid every 50 studs. Diagram is a design reference generated from the layout JSON.</text>
  ${Array.from({ length: 12 }, (_, k) => `<line x1="${ox + (-100 + k * 50) * SC}" y1="110" x2="${ox + (-100 + k * 50) * SC}" y2="1480" stroke="#0d3a44" stroke-opacity=".1"/>`).join('')}${Array.from({ length: 8 }, (_, k) => `<line x1="30" y1="${oz + 560 - (k * 50 + 0) * SC + 0 - 0}" x2="980" y2="${oz + 560 - (k * 50) * SC}" stroke="#0d3a44" stroke-opacity="0"/>`).join('')}
  ${rects}
  <polyline points="${P(0, -26)} ${P(0, -230)}" stroke="#ff7a1a" stroke-width="5" stroke-dasharray="14 8" fill="none"/><text x="${0 * SC + ox + 12}" y="${-120 * SC + oz + 560}" font-family="Nunito" font-weight="800" font-size="14" fill="#d95a00">LAUNCH TRAJECTORY (-Z)</text>
  <polyline points="${P(GX, -252)} ${P(GX, -76)}" stroke="#d95a00" stroke-width="4" fill="none" marker-end="none" stroke-dasharray="6 6"/>
  <polyline points="${P(54, -270)} ${P(OX, -270)} ${P(OX, -66)} ${P(62, -66)}" stroke="#1f9a4c" stroke-width="4" fill="none" stroke-dasharray="6 6"/>
  ${labels}
  <g transform="translate(700,150)"><rect width="270" height="250" rx="16" fill="#fff6dc" stroke="#0d3a44" stroke-width="3"/><text x="18" y="34" font-family="Fredoka" font-weight="700" font-size="20" fill="#0d3a44">Legend</text>${[['Hub / safe gate', cols.hub], ['Cannon', cols.cannon], ['Hatchery', cols.hatchery], ['Launch lane', cols.lane], ['Inner route (6 wide, risky)', cols.inner], ['Outer boardwalk (12 wide)', cols.outer], ['Nest plateau', '#bfe3a8']].map(([t, c], k) => `<rect x="18" y="${52 + k * 26}" width="22" height="16" fill="${c}" stroke="#0d3a44"/><text x="52" y="${65 + k * 26}" font-family="Nunito" font-weight="700" font-size="15" fill="#0d3a44">${esc(t)}</text>`).join('')}<text x="18" y="238" font-family="Nunito" font-weight="600" font-size="12" fill="#12646e">Inner ~176 studs, Outer ~275 studs to gate</text></g></svg>`;
  O.write('previews/map/RCL_Map_LayoutPlan.png', svgPng(svg, 1000), { desc: 'Top-down layout plan diagram (design reference)', kind: 'preview', dim: '1000x1500 PNG' });
  O.write('map-modules/RCL_Map_LayoutPlan.svg', svg, { desc: 'Editable SVG source of the layout plan', kind: 'source' });
  ctx.layout = L;
};
