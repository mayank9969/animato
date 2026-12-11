// Static module definitions, part 1: hub, cannon, launch lane. Units = studs. Origin = footprint centre at floor/contact level (y=0). Front = -Z.
const G = require('../lib/geom.cjs');
const { empty } = G;
const ARROW = [[0, 2], [2, 0], [0.8, 0], [0.8, -2], [-0.8, -2], [-0.8, 0], [-2, 0]];
const CHEV = [[0, 1.6], [2.4, -0.6], [2.4, -1.8], [0, 0.2], [-2.4, -1.8], [-2.4, -0.6]];
const gearPoly = (ro, ri, n) => { const p = []; for (let i = 0; i < n * 4; i++) { const a = (i / (n * 4)) * 2 * Math.PI; const k = i % 4; p.push([(k === 1 || k === 2 ? ro : ri) * Math.cos(a), (k === 1 || k === 2 ? ro : ri) * Math.sin(a)]); } return p; };
function plate(w, h) { // textured quad facing -Z, uv 0..1 (u runs along screen-right when seen from the front)
  const m = empty(); const c = [[w / 2, h / 2], [-w / 2, h / 2], [-w / 2, -h / 2], [w / 2, -h / 2]];
  c.forEach(([x, y]) => { m.pos.push(x, y, 0); m.nor.push(0, 0, -1); m.uv.push(0.5 - x / w, 0.5 - y / h); }); m.idx.push(0, 1, 2, 0, 2, 3); m.prim = { kind: 'box', size: [w, h, 0.05], c: [0, 0, 0] }; return G.fixWinding(m);
}
const ringPts = (n, R, a0 = 0) => Array.from({ length: n }, (_, i) => { const a = a0 + (i / n) * 2 * Math.PI; return { x: R * Math.cos(a), z: R * Math.sin(a), deg: -a * 180 / Math.PI }; });

module.exports = function register(reg, ctx) {
  const S = ctx.signMat;
  // ---------- HUB ----------
  reg('RCL_Hub_FloorTile_16x16', 'hub', 'Modular floor tile 16x16 (top surface at y=0). Checker inlay of cream paint and teal padded fabric.', (b) => {
    b.box('Tile_Base', 'tealPaint', [16, 1, 16], { p: [0, -0.5, 0] });
    for (const [x, z] of [[-4, -4], [4, 4]]) b.rbox('Tile_Inlay_Cream', 'cream', [7.4, 0.14, 7.4], 0.06, { p: [x, -0.02, z] });
    for (const [x, z] of [[4, -4], [-4, 4]]) b.rbox('Tile_Inlay_TealPad', 'tealPad', [7.4, 0.14, 7.4], 0.06, { p: [x, -0.02, z] });
    for (const [x, z] of [[-7.6, -7.6], [7.6, -7.6], [-7.6, 7.6], [7.6, 7.6]]) b.cyl('Tile_BrassStud', 'brass', 0.32, 0.32, 0.16, { p: [x, 0.0, z] }, 10);
  });
  reg('RCL_Hub_PaddedWall_16x10', 'hub', 'Padded workshop wall panel 16 wide x 10 tall. Padded teal face points to -Z (interior).', (b) => {
    b.box('Wall_Core', 'tealDark', [16, 9.2, 1], { p: [0, 4.6, 0] });
    b.box('Wall_Baseboard', 'cream', [16, 1, 1.6], { p: [0, 0.5, -0.3] });
    b.rbox('Wall_TopCap', 'cream', [16, 0.8, 1.8], 0.25, { p: [0, 9.6, -0.2] });
    for (const x of [-6, -2, 2, 6]) for (const y of [3.2, 7.1]) {
      b.rbox('Wall_PaddedPanel', 'tealPad', [3.7, 3.7, 1.2], 0.55, { p: [x, y, -0.7] });
      b.box('Wall_Stitch_H', 'stitchCream', [3.0, 0.09, 0.05], { p: [x, y, -1.31] });
      b.box('Wall_Stitch_V', 'stitchCream', [0.09, 3.0, 0.05], { p: [x, y, -1.31] });
      for (const [dx, dy] of [[-1.35, -1.35], [1.35, -1.35], [-1.35, 1.35], [1.35, 1.35]]) b.sph('Wall_BrassStud', 'brass', 0.2, { p: [x + dx, y + dy, -1.28] }, [8, 5]);
    }
  });
  reg('RCL_Hub_PaddedWall_Post_2x10', 'hub', 'Corner/joint post for padded walls.', (b) => {
    b.rbox('Post_Padding', 'tealPad', [2, 9.4, 2], 0.5, { p: [0, 4.7, 0] });
    b.rbox('Post_BrassCap', 'brass', [2.3, 0.6, 2.3], 0.2, { p: [0, 9.7, 0] }); b.rbox('Post_BrassBase', 'brass', [2.3, 0.6, 2.3], 0.2, { p: [0, 0.3, 0] });
    for (const y of [3, 6.4]) b.tor('Post_OrangeBand', 'orange', 1.25, 0.14, { p: [0, y, 0] }, 4, 6);
  });
  reg('RCL_Hub_Beam_16', 'hub', 'Overhead I-beam with orange hazard end blocks (length along X). Place at y=10-12.', (b) => {
    b.rbox('Beam_TopFlange', 'cream', [16, 0.7, 2.4], 0.2, { p: [0, 2.95, 0] }); b.rbox('Beam_BottomFlange', 'cream', [16, 0.7, 2.4], 0.2, { p: [0, 0.35, 0] }); b.box('Beam_Web', 'creamDark', [16, 1.9, 0.7], { p: [0, 1.65, 0] });
    for (const x of [-7.3, 7.3]) { b.box('Beam_HazardBlock', 'orange', [1.1, 3.3, 2.5], { p: [x, 1.65, 0] }); }
    for (let i = -3; i <= 3; i++) b.cyl('Beam_BrassBolt', 'brass', 0.2, 0.2, 0.2, { p: [i * 2, 3.38, 0] }, 8);
  });
  reg('RCL_Hub_Pillar_Steel_12', 'hub', 'Round steel support pillar, 12 tall, teal paint with cream bands.', (b) => {
    b.cyl('Pillar_Shaft', 'tealPaint', 1.1, 1.1, 12, { p: [0, 6, 0] }, 14); for (const y of [2, 6, 10]) b.cyl('Pillar_CreamBand', 'cream', 1.2, 1.2, 0.8, { p: [0, y, 0] }, 14);
    b.rbox('Pillar_BrassBase', 'brass', [3, 0.8, 3], 0.25, { p: [0, 0.4, 0] }); b.rbox('Pillar_BrassCap', 'brass', [2.6, 0.6, 2.6], 0.25, { p: [0, 11.7, 0] });
  });
  reg('RCL_Hub_Platform_12x12', 'hub', 'Raised wooden workshop platform (deck top y=4) with front steps (-Z), padded rails, brass posts.', (b) => {
    b.rbox('Platform_Deck', 'wood', [12, 1, 12], 0.15, { p: [0, 3.5, 0] }); b.rbox('Platform_DeckTrim', 'cream', [12.4, 0.5, 12.4], 0.15, { p: [0, 2.85, 0] });
    for (const [x, z] of [[-5.2, -5.2], [5.2, -5.2], [-5.2, 5.2], [5.2, 5.2]]) b.box('Platform_Leg', 'woodDark', [1, 2.6, 1], { p: [x, 1.3, z] });
    for (let i = 0; i < 3; i++) { const h = 1.33 * (i + 1); b.rbox('Platform_Step', 'wood', [6, h, 1.4], 0.1, { p: [0, h / 2, -6.7 - 1.4 * (2 - i)] }); }
    for (const x of [-5.7, 5.7]) { b.rbox('Platform_PaddedRail', 'tealPad', [0.7, 0.7, 11], 0.3, { p: [x, 5.3, 0.5] }); b.cyl('Platform_BrassPost', 'brass', 0.25, 0.25, 1.4, { p: [x, 4.7, -4.5] }, 8); b.cyl('Platform_BrassPost', 'brass', 0.25, 0.25, 1.4, { p: [x, 4.7, 5.5] }, 8); }
    b.rbox('Platform_PaddedRail', 'tealPad', [11, 0.7, 0.7], 0.3, { p: [0, 5.3, 5.7] }); b.cyl('Platform_BrassPost', 'brass', 0.25, 0.25, 1.4, { p: [0, 4.7, 5.7] }, 8);
  });
  reg('RCL_Hub_Door_Workshop_12x12', 'hub', 'Double workshop door with hazard header, round porthole windows and brass handles. Closed state. Panels named Door_Left/Door_Right for sliding.', (b) => {
    for (const x of [-5.4, 5.4]) b.rbox('Door_FramePost', 'tealPaint', [1.2, 12, 1.8], 0.3, { p: [x, 6, 0] });
    b.rbox('Door_FrameLintel', 'tealPaint', [12, 1.6, 1.8], 0.3, { p: [0, 11.2, 0] }); b.box('Door_HazardHeader', 'orange', [9.6, 0.8, 1.9], { p: [0, 10.0, 0] });
    for (let i = -4; i <= 4; i++) b.box('Door_HeaderStripe', 'cream', [0.4, 0.82, 1.92], { p: [i * 1.1, 10.0, 0] , r: [0, 0, 0] });
    for (const s of [-1, 1]) {
      const nm = s < 0 ? 'Door_Left' : 'Door_Right';
      b.rbox(nm + '_Panel', 'cream', [4.7, 9.0, 0.8], 0.25, { p: [s * 2.4, 4.6, 0] }); b.rbox(nm + '_Kickplate', 'orange', [4.5, 1.2, 0.9], 0.2, { p: [s * 2.4, 1.1, 0] });
      b.cyl(nm + '_PortholeGlass', 'glass', 0.95, 0.95, 0.2, { p: [s * 2.4, 6.4, -0.38], r: [90, 0, 0] }, 16); b.tor(nm + '_PortholeRing', 'brass', 1.0, 0.17, { p: [s * 2.4, 6.4, -0.42], r: [90, 0, 0] }, 16, 6);
      b.cyl(nm + '_Handle', 'brass', 0.14, 0.14, 1.8, { p: [s * 0.65, 4.4, -0.6] }, 8);
    }
  });
  const board = (id, desc, topper) => reg(id, 'hub', desc, (b) => {
    for (const x of [-4.2, 4.2]) { b.rbox('Sign_Post', 'woodDark', [0.7, 8, 0.7], 0.15, { p: [x, 4, 0.2] }); b.cyl('Sign_BrassCap', 'brass', 0.3, 0.3, 0.3, { p: [x, 8.1, 0.2] }, 8); }
    b.rbox('Sign_BoardFrame', 'cream', [10, 5, 0.8], 0.3, { p: [0, 7.4, 0] });
    b.add('Sign_Face', S[id], plate(9.2, 4.2), { p: [0, 7.4, -0.43] });
    for (const [x, y] of [[-4.6, 9.4], [4.6, 9.4], [-4.6, 5.4], [4.6, 5.4]]) b.sph('Sign_BrassBolt', 'brass', 0.22, { p: [x, y, -0.45] }, [8, 5]);
    topper(b);
  });
  board('sign-hub-hatchery', 'Workshop sign: HATCHERY (textured face + mint egg topper). Face texture embedded and in textures/signs.', (b) => { b.lat('Sign_Topper_Egg', 'mintSoft', G.eggProfile(2.4, 0.85, 0.5).map(([r, y]) => [r, y]), { p: [0, 9.9, -0.1] }, 14); b.rbox('Sign_Topper_Cradle', 'brass', [1.8, 0.35, 1.0], 0.12, { p: [0, 9.8, -0.1] }); });
  board('sign-hub-upgrades', 'Workshop sign: UPGRADES (textured face + brass gear topper).', (b) => { b.ext('Sign_Topper_Gear', 'brass', gearPoly(1.5, 1.1, 8), 0.6, { p: [0, 11.0, 0] }); b.cyl('Sign_Topper_GearHub', 'tealDark', 0.4, 0.4, 0.7, { p: [0, 11.0, 0], r: [90, 0, 0] }, 10); });
  board('sign-hub-launch', 'Workshop sign: LAUNCH (textured face + orange chevron topper).', (b) => { b.ext('Sign_Topper_Chevron', 'orange', ARROW.map(([x, y]) => [x * 0.7, y * 0.7]), 0.6, { p: [0, 11, 0] }); });
  reg('RCL_Hub_Decor_CrateStack', 'hub', 'Three stitched wooden crates (decor / low cover).', (b) => {
    const c = (x, y, z, ry) => { b.rbox('Crate_Wood', 'wood', [3, 3, 3], 0.3, { p: [x, y + 1.5, z], r: [0, ry, 0] }); b.box('Crate_CreamStrap', 'cream', [3.1, 0.35, 3.1], { p: [x, y + 1.5, z], r: [0, ry, 0] }); };
    c(-1.6, 0, 0, 0); c(1.6, 0, 0.3, 8); c(0, 3, 0.1, -10); b.box('Crate_OrangeLabel', 'orange', [1.2, 0.8, 0.05], { p: [0, 4.4, -1.55], r: [0, -10, 0] });
  });
  reg('RCL_Hub_Decor_ToolBench', 'hub', 'Workbench with pegboard of toy tools.', (b) => {
    b.rbox('Bench_Top', 'wood', [7, 0.6, 2.6], 0.15, { p: [0, 3.5, 0] }); for (const x of [-3, 3]) b.rbox('Bench_Leg', 'tealPaint', [0.7, 3.3, 2.2], 0.15, { p: [x, 1.65, 0] }); b.rbox('Bench_Shelf', 'tealPad', [6.2, 0.4, 2.2], 0.15, { p: [0, 1.2, 0] });
    b.box('Bench_Pegboard', 'cream', [7, 4, 0.4], { p: [0, 6.1, 1.4] });
    b.cyl('Tool_WrenchShaft', 'brass', 0.2, 0.2, 2.4, { p: [-2, 6.3, 1.1], r: [0, 0, 20] }, 8); b.tor('Tool_WrenchHead', 'brass', 0.4, 0.15, { p: [-2.4, 7.4, 1.1], r: [90, 0, 0] }, 10, 6);
    b.cyl('Tool_Mallet_Handle', 'woodDark', 0.18, 0.18, 2.2, { p: [0, 6.2, 1.1] }, 8); b.rbox('Tool_Mallet_Head', 'orange', [1.6, 0.9, 0.9], 0.25, { p: [0, 7.5, 1.1] });
    b.rbox('Tool_Oilcan', 'orangeDark', [0.9, 1.1, 0.9], 0.25, { p: [2.2, 4.4, 0] }); b.cone('Tool_OilcanSpout', 'brass', 0.2, 0.8, { p: [2.5, 5.2, 0], r: [0, 0, -50] }, 8);
  });
  reg('RCL_Hub_Decor_PaddedBumper', 'hub', 'Big padded bumper cushion on feet (lane/room edge decor).', (b) => {
    b.rbox('Bumper_Cushion', 'tealPad', [7, 2.6, 2.4], 1, { p: [0, 1.9, 0] }); b.rbox('Bumper_OrangeStripe', 'orange', [7.1, 0.5, 2.5], 0.25, { p: [0, 1.9, 0] });
    for (const x of [-2.6, 2.6]) b.rbox('Bumper_Foot', 'brass', [0.9, 0.6, 1.6], 0.2, { p: [x, 0.3, 0] }); b.box('Bumper_Stitch', 'stitchCream', [6.4, 0.07, 0.05], { p: [0, 2.7, -1.22] });
  });
  reg('RCL_Hub_Decor_HangLamp', 'hub', 'Hanging brass lamp with amber bulb (origin at lamp bottom; hang ~y=9).', (b) => {
    b.cyl('Lamp_Chain', 'brass', 0.07, 0.07, 4, { p: [0, 4.2, 0] }, 6); b.cone('Lamp_Shade', 'brass', 1.7, 1.4, { p: [0, 2.4, 0] }, 14); b.sph('Lamp_Bulb', 'amber', 0.75, { p: [0, 1.2, 0] }); b.tor('Lamp_Rim', 'brass', 1.7, 0.12, { p: [0, 1.7, 0] }, 14, 6);
  });
  reg('RCL_Hub_Decor_GearPlaque', 'hub', 'Wall plaque: brass gear on teal board (mounts to a wall facing -Z).', (b) => {
    b.rbox('Plaque_Board', 'tealPad', [5, 5, 0.6], 0.5, { p: [0, 2.5, 0] }); b.ext('Plaque_Gear', 'brass', gearPoly(2, 1.5, 10), 0.5, { p: [0, 2.5, -0.5] }); b.cyl('Plaque_GearHub', 'tealDark', 0.6, 0.6, 0.6, { p: [0, 2.5, -0.55], r: [90, 0, 0] }, 12);
  });
  reg('RCL_Hub_Decor_CableReel', 'hub', 'Cable reel prop: wooden spool with orange cable.', (b) => {
    for (const z of [-0.9, 0.9]) b.cyl('Reel_Flange', 'wood', 2, 2, 0.35, { p: [0, 2, z], r: [90, 0, 0] }, 16); b.cyl('Reel_Core', 'woodDark', 0.8, 0.8, 1.6, { p: [0, 2, 0], r: [90, 0, 0] }, 10); b.cyl('Reel_Cable', 'orange', 1.25, 1.25, 1.3, { p: [0, 2, 0], r: [90, 0, 0] }, 14); b.box('Reel_Foot', 'woodDark', [2.4, 0.3, 2.6], { p: [0, 0.15, 0] });
  });

  // ---------- CANNON ----------
  reg('RCL_Cannon_Station', 'cannon', 'Cannon station: teal padded base, orange barrel (pitch 35deg, muzzle toward -Z), brass control panel, separate launch lever. Lever pivot at (4.4, 2.7, -1.0).', (b) => {
    b.cyl('Cannon_Base_Pad', 'tealPad', 5, 5.6, 1.6, { p: [0, 0.8, 0] }, 16); b.tor('Cannon_Base_Rim', 'tealPad', 5.2, 0.45, { p: [0, 1.5, 0] }, 24, 8); b.tor('Cannon_Base_BrassTrim', 'brass', 5.6, 0.14, { p: [0, 0.4, 0] }, 24, 6);
    ringPts(30, 5.2).forEach((q) => b.box('Cannon_Base_Stitching', 'stitchCream', [0.5, 0.08, 0.13], { p: [q.x, 1.93, q.z], r: [0, q.deg + 90, 0] }));
    b.cyl('Cannon_Base_TopPlate', 'cream', 4.3, 4.5, 0.3, { p: [0, 1.75, 0] }, 16); b.ext('Cannon_Base_LaunchArrow', 'orange', ARROW.map(([x, y]) => [x * 0.8, y * 0.8]), 0.15, { p: [0, 1.95, -3.3], r: [-90, 0, 0] });
    for (const s of [-1, 1]) b.rbox('Cannon_Carriage_Side', 'tealPaint', [0.9, 3.2, 4.2], 0.3, { p: [s * 2.3, 3.5, 0] });
    b.cyl('Cannon_Axle', 'brass', 0.45, 0.45, 6.6, { p: [0, 4.2, 0], r: [0, 0, 90] }, 12); for (const s of [-1, 1]) b.sph('Cannon_AxleCap', 'brass', 0.6, { p: [s * 3.3, 4.2, 0] }, [10, 6]);
    const d = [0, Math.sin(35 * G.D2R), -Math.cos(35 * G.D2R)], A = [0, 4.2, 0], at = (s) => [A[0] + d[0] * s, A[1] + d[1] * s, A[2] + d[2] * s], rr = [-55, 0, 0];
    b.cyl('Cannon_Barrel', 'orange', 1.85, 1.55, 8, { p: at(1.8), r: rr }, 20);
    for (const s of [0.2, 3.1]) b.tor('Cannon_Barrel_BrassBand', 'brass', 1.62 + (s + 2.2) / 8 * 0.3, 0.2, { p: at(s), r: rr }, 20, 6);
    b.cyl('Cannon_Barrel_CreamStripe', 'cream', 1.8, 1.8, 0.6, { p: at(4.1), r: rr }, 20); b.tor('Cannon_MuzzleRing', 'brass', 1.85, 0.3, { p: at(5.7), r: rr }, 20, 8);
    b.cyl('Cannon_MuzzleHole', 'dark', 1.55, 1.55, 0.1, { p: at(5.78), r: rr }, 20); b.sph('Cannon_BreechCap', 'orangeDark', [1.6, 1.4, 1.6], { p: at(-2.1), r: rr });
    const pc = [3.4, 4.5, 2.6], pr = [-30, 0, 0], on = (lx, lz, o = 0.3) => G.xp(G.TR(pc, pr), [lx, o, lz]);
    b.rbox('Cannon_Panel_Pedestal', 'tealPaint', [2.2, 2.4, 1.6], 0.3, { p: [3.4, 3.1, 2.6] }); b.rbox('Cannon_Panel_Face', 'cream', [2.6, 0.5, 1.8], 0.15, { p: pc, r: pr });
    for (const lx of [-0.75, 0.75]) { b.cyl('Cannon_Panel_DialBody', 'brass', 0.45, 0.45, 0.2, { p: on(lx, -0.3, 0.3), r: pr }, 14); b.cyl('Cannon_Panel_DialFace', 'white', 0.34, 0.34, 0.05, { p: on(lx, -0.3, 0.42), r: pr }, 14); b.box('Cannon_Panel_DialNeedle', 'dark', [0.06, 0.04, 0.3], { p: on(lx, -0.3, 0.46), r: [pr[0], lx > 0 ? 35 : -35, 0] }); }
    [['orange', -0.8], ['mint', 0], ['amber', 0.8]].forEach(([m, lx]) => b.cyl('Cannon_Panel_Button_' + m, m, 0.24, 0.24, 0.22, { p: on(lx, 0.55, 0.36), r: pr }, 10));
    b.rbox('Cannon_LeverSlot', 'tealPaint', [0.7, 0.9, 2.8], 0.2, { p: [4.4, 2.35, -1.0] }); b.cyl('Cannon_LeverPivot', 'brass', 0.5, 0.5, 1.2, { p: [4.4, 2.7, -1.0], r: [0, 0, 90] }, 12);
    const ld = [0, Math.cos(25 * G.D2R), Math.sin(25 * G.D2R)], LP = [4.4, 2.7, -1.0], lat = (s) => [LP[0], LP[1] + ld[1] * s, LP[2] + ld[2] * s];
    b.cyl('Cannon_LaunchLever_Arm', 'brass', 0.2, 0.2, 3.4, { p: lat(1.7), r: [25, 0, 0] }, 10); b.cyl('Cannon_LaunchLever_Grip', 'cream', 0.32, 0.32, 1.1, { p: lat(2.9), r: [25, 0, 0] }, 10); b.sph('Cannon_LaunchLever_Knob', 'orange', 0.62, { p: lat(3.6) });
  });

  // ---------- LAUNCH LANE ----------
  reg('RCL_Lane_FloorSection_16x16', 'lane', 'Repeatable launch lane floor section (16 wide along X, 16 long along Z). Orange centre dashes, padded teal curbs.', (b) => {
    b.box('Lane_Slab', 'cream', [16, 1, 16], { p: [0, -0.5, 0] });
    for (const z of [-4, 4]) b.rbox('Lane_CenterDash', 'orange', [1.1, 0.12, 5.4], 0.05, { p: [0, 0.0, z] });
    for (const s of [-1, 1]) { b.rbox('Lane_PaddedCurb', 'tealPad', [0.9, 0.9, 16], 0.35, { p: [s * 7.55, 0.4, 0] }); b.box('Lane_EdgeLine', 'tealPaint', [0.5, 0.1, 16], { p: [s * 6.6, 0, 0] }); }
    for (const [x, z] of [[-5.5, -7.5], [5.5, -7.5], [-5.5, 7.5], [5.5, 7.5]]) b.cyl('Lane_BrassBolt', 'brass', 0.28, 0.28, 0.14, { p: [x, 0, z] }, 8);
  });
  reg('RCL_Lane_Arrow_Floor', 'lane', 'Raised orange guide arrow for lane floor (tip toward -Z, 4x4).', (b) => { b.ext('Lane_ArrowDecal', 'orange', ARROW.map(([x, y]) => [x * 1.2, y * 1.2]), 0.18, { p: [0, 0.09, 0], r: [-90, 0, 0] }); b.ext('Lane_ArrowOutline', 'cream', ARROW.map(([x, y]) => [x * 1.35, y * 1.35]), 0.12, { p: [0, 0.05, 0], r: [-90, 0, 0] }); });
  reg('RCL_Lane_Chevron_Floor', 'lane', 'Raised orange chevron (direction cue) for lane floor, point toward -Z.', (b) => { b.ext('Lane_ChevronDecal', 'orange', CHEV.map(([x, y]) => [x * 1.4, y * 1.4]), 0.18, { p: [0, 0.09, 0], r: [-90, 0, 0] }); });
  [25, 50, 100, 150].forEach((d) => reg('RCL_Lane_DistanceMarker_' + d, 'lane', `Distance marker post showing ${d} studs from cannon (textured face + chevron topper).`, (b) => {
    b.rbox('Marker_Base', 'tealPad', [2.2, 1.2, 2.2], 0.4, { p: [0, 0.6, 0] }); b.rbox('Marker_Post', 'tealPaint', [0.9, 4.6, 0.9], 0.2, { p: [0, 3.2, 0] }); b.rbox('Marker_Frame', 'cream', [4.4, 3.4, 0.5], 0.2, { p: [0, 6.0, 0] });
    b.add('Marker_Face', S['sign-lane-distance-' + d], plate(4, 3), { p: [0, 6.0, -0.27] }); b.ext('Marker_Chevron', 'orange', CHEV.map(([x, y]) => [x * 0.45, y * 0.45]), 0.35, { p: [0, 8.2, 0] });
  }));
  reg('RCL_Lane_LandingZone_Pad_32x32', 'lane', 'Padded landing-zone mat 32x32 with cream rings and a mint bullseye (shape-coded target).', (b) => {
    b.rbox('Landing_Slab', 'tealPaint', [32, 1, 32], 0.2, { p: [0, -0.5, 0] }); b.rbox('Landing_Cushion', 'tealPad', [30, 1.2, 30], 0.9, { p: [0, 0.05, 0] });
    b.cyl('Landing_Ring_Outer', 'cream', 12.6, 12.6, 0.1, { p: [0, 0.68, 0] }, 40); b.cyl('Landing_Fill_A', 'tealPad', 11.8, 11.8, 0.14, { p: [0, 0.7, 0] }, 40);
    b.cyl('Landing_Ring_Mid', 'cream', 7.2, 7.2, 0.18, { p: [0, 0.72, 0] }, 32); b.cyl('Landing_Fill_B', 'tealPad', 6.4, 6.4, 0.22, { p: [0, 0.74, 0] }, 32);
    b.cyl('Landing_Bullseye', 'mint', 2.8, 2.8, 0.28, { p: [0, 0.76, 0] }, 24); b.ext('Landing_BullseyeArrow', 'tealDark', ARROW.map(([x, y]) => [x * 0.6, y * 0.6]), 0.1, { p: [0, 0.93, 0], r: [-90, 0, 0] });
    for (const [x, z] of [[-14.2, -14.2], [14.2, -14.2], [-14.2, 14.2], [14.2, 14.2]]) b.sph('Landing_BrassCorner', 'brass', 0.8, { p: [x, 0.5, z] }, [8, 5]);
  });
  reg('RCL_Lane_LandingZone_Edge_16', 'lane', 'Sloped padded edge (ramp up from y=0 to y=1.2 along -Z), 16 wide, 4 deep.', (b) => {
    b.ext('Edge_Ramp', 'tealPad', [[0, 0], [4, 0], [4, 1.3]], 16, { p: [0, 0, 0], r: [0, 90, 0] }); b.box('Edge_BrassStrip', 'brass', [16, 0.1, 0.35], { p: [0, 0.03, -0.3] });
  });
  reg('RCL_Lane_SideRail_16', 'lane', 'Padded lane side rail 16 long (along Z) on cream posts.', (b) => {
    b.rbox('Rail_Padded', 'tealPad', [0.9, 0.9, 16], 0.38, { p: [0, 2.6, 0] }); for (const z of [-7, 0, 7]) b.rbox('Rail_Post', 'cream', [0.7, 2.4, 0.7], 0.2, { p: [0, 1.2, z] }); b.box('Rail_OrangeStripe', 'orange', [0.95, 0.18, 6], { p: [0, 2.6, 0] });
  });
};
