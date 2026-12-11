// Materials registry + binary glTF (.glb) writer + OBJ/MTL writer
const hex = (h) => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255];
const M = (name, h, o = {}) => ({ name, hex: h, color: hex(h), rough: 0.7, metal: 0, emissive: null, emissiveHex: null, alpha: 1, tex: null, rbxMat: 272, ...o, ...(o.emissiveHex ? { emissive: hex(o.emissiveHex) } : {}) });
const MATS = {
  tealPad: M('RCL_TealPaddedFabric', '#1b7a83', { rough: 0.95, rbxMat: 1312 }),
  tealPaint: M('RCL_TealPaintedMetal', '#12646e', { rough: 0.5, metal: 0.2, rbxMat: 1088 }),
  tealDark: M('RCL_TealDark', '#0c3f4a', { rough: 0.6, rbxMat: 272 }),
  cream: M('RCL_CreamPaint', '#f4e7c5', { rough: 0.6, rbxMat: 272 }),
  creamDark: M('RCL_CreamShade', '#dcc89a', { rough: 0.7, rbxMat: 272 }),
  orange: M('RCL_SafetyOrangePaint', '#ff7a1a', { rough: 0.45, metal: 0.2, rbxMat: 1088 }),
  orangeDark: M('RCL_OrangeShade', '#d95a00', { rough: 0.5, metal: 0.2, rbxMat: 1088 }),
  brass: M('RCL_BrassWorkshop', '#c99a3f', { rough: 0.35, metal: 0.85, rbxMat: 1088 }),
  mint: M('RCL_MintGlow', '#8ef2c8', { rough: 0.4, emissiveHex: '#3fa883', rbxMat: 288 }),
  mintSoft: M('RCL_MintEgg', '#b8f7dc', { rough: 0.5, emissiveHex: '#2f8a6c', rbxMat: 272 }),
  amber: M('RCL_AmberGlow', '#ffb320', { rough: 0.3, emissiveHex: '#c97a00', rbxMat: 288 }),
  wood: M('RCL_WarmWood', '#a8723c', { rough: 0.85, rbxMat: 512 }),
  woodDark: M('RCL_DarkWood', '#7a4d28', { rough: 0.9, rbxMat: 512 }),
  straw: M('RCL_Straw', '#e2c77a', { rough: 0.95, rbxMat: 1312 }),
  stone: M('RCL_Stone', '#8f958d', { rough: 0.95, rbxMat: 800 }),
  stoneDark: M('RCL_StoneDark', '#6b726c', { rough: 0.95, rbxMat: 800 }),
  mossStone: M('RCL_MossStone', '#7e9a70', { rough: 0.95, rbxMat: 800 }),
  moss: M('RCL_Moss', '#62a04a', { rough: 1, rbxMat: 1312 }),
  mossDark: M('RCL_MossDark', '#3f7a3c', { rough: 1, rbxMat: 1312 }),
  grass: M('RCL_Grass', '#76b94d', { rough: 1, rbxMat: 1280 }),
  leaf: M('RCL_LeafGreen', '#4f9a4a', { rough: 1, rbxMat: 1280 }),
  lantern: M('RCL_LanternGreen', '#3fd16d', { rough: 0.3, emissiveHex: '#1d8a42', rbxMat: 288 }),
  dark: M('RCL_InkDark', '#243538', { rough: 0.7, rbxMat: 272 }),
  glass: M('RCL_GlassDome', '#bff5ee', { rough: 0.1, alpha: 0.32, rbxMat: 1568 }),
  dirt: M('RCL_Dirt', '#8a6a4a', { rough: 1, rbxMat: 1360 }),
  white: M('RCL_White', '#fffaf0', { rough: 0.6, rbxMat: 272 }),
  stitchCream: M('RCL_StitchThread', '#fff1c9', { rough: 0.9, rbxMat: 1312 }),
  mintDeep: M('RCL_MintDeep', '#2fb88a', { rough: 0.5, rbxMat: 272 }),
  petRose: M('RCL_PetRose', '#ff9f8a', { rough: 0.8, rbxMat: 1312 }),
};
const lin = (c) => (c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));

function qFromMat(m) { // rotation part row-major 4x4 -> [x,y,z,w]
  const r00 = m[0], r01 = m[1], r02 = m[2], r10 = m[4], r11 = m[5], r12 = m[6], r20 = m[8], r21 = m[9], r22 = m[10];
  const tr = r00 + r11 + r22; let x, y, z, w;
  if (tr > 0) { const s = Math.sqrt(tr + 1) * 2; w = 0.25 * s; x = (r21 - r12) / s; y = (r02 - r20) / s; z = (r10 - r01) / s; }
  else if (r00 > r11 && r00 > r22) { const s = Math.sqrt(1 + r00 - r11 - r22) * 2; w = (r21 - r12) / s; x = 0.25 * s; y = (r01 + r10) / s; z = (r02 + r20) / s; }
  else if (r11 > r22) { const s = Math.sqrt(1 + r11 - r00 - r22) * 2; w = (r02 - r20) / s; x = (r01 + r10) / s; y = 0.25 * s; z = (r12 + r21) / s; }
  else { const s = Math.sqrt(1 + r22 - r00 - r11) * 2; w = (r10 - r01) / s; x = (r02 + r20) / s; y = (r12 + r21) / s; z = 0.25 * s; }
  const l = Math.hypot(x, y, z, w); return [x / l, y / l, z / l, w / l];
}
const pad4 = (n) => (4 - (n % 4)) % 4;

function writeGLB(scene) {
  const meshes = [], mats = [], nodes = [], accessors = [], views = [], images = [], textures = [], samplers = [];
  const bins = []; let binLen = 0;
  const addView = (buf, target) => { const pad = pad4(binLen); if (pad) { bins.push(Buffer.alloc(pad)); binLen += pad; } views.push({ buffer: 0, byteOffset: binLen, byteLength: buf.length, ...(target ? { target } : {}) }); bins.push(buf); binLen += buf.length; return views.length - 1; };
  const addAcc = (buf, target, ctype, count, type, minmax) => { const v = addView(buf, target); accessors.push({ bufferView: v, componentType: ctype, count, type, ...(minmax || {}) }); return accessors.length - 1; };
  const meshIdx = new Map(), matIdx = new Map();
  const getMat = (m) => {
    if (matIdx.has(m)) return matIdx.get(m);
    const def = { name: m.name, pbrMetallicRoughness: { baseColorFactor: [...m.color.map(lin), m.alpha], metallicFactor: m.metal, roughnessFactor: m.rough } };
    if (m.emissive) def.emissiveFactor = m.emissive.map(lin);
    if (m.alpha < 1) { def.alphaMode = 'BLEND'; def.doubleSided = true; }
    if (m.tex) {
      const v = addView(m.tex); images.push({ bufferView: v, mimeType: 'image/png', name: m.name + '_tex' }); if (!samplers.length) samplers.push({ magFilter: 9729, minFilter: 9987, wrapS: 10497, wrapT: 10497 });
      textures.push({ sampler: 0, source: images.length - 1 }); def.pbrMetallicRoughness.baseColorTexture = { index: textures.length - 1 }; def.pbrMetallicRoughness.baseColorFactor = [1, 1, 1, 1];
    }
    mats.push(def); matIdx.set(m, mats.length - 1); return mats.length - 1;
  };
  const getMesh = (p) => {
    if (meshIdx.has(p)) return meshIdx.get(p);
    const n = p.pos.length / 3; let mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
    for (let i = 0; i < p.pos.length; i += 3) for (let k = 0; k < 3; k++) { mn[k] = Math.min(mn[k], p.pos[i + k]); mx[k] = Math.max(mx[k], p.pos[i + k]); }
    const aP = addAcc(Buffer.from(new Float32Array(p.pos).buffer), 34962, 5126, n, 'VEC3', { min: mn, max: mx });
    const nn = p.nor.slice(); for (let i = 0; i < nn.length; i += 3) { const l = Math.hypot(nn[i], nn[i + 1], nn[i + 2]); if (l < 1e-6) { nn[i] = 0; nn[i + 1] = 1; nn[i + 2] = 0; } else { nn[i] /= l; nn[i + 1] /= l; nn[i + 2] /= l; } }
    const aN = addAcc(Buffer.from(new Float32Array(nn).buffer), 34962, 5126, n, 'VEC3');
    const aU = addAcc(Buffer.from(new Float32Array(p.uv).buffer), 34962, 5126, n, 'VEC2');
    const big = n > 65535; const aI = addAcc(Buffer.from((big ? new Uint32Array(p.idx) : new Uint16Array(p.idx)).buffer), 34963, big ? 5125 : 5123, p.idx.length, 'SCALAR');
    meshes.push({ name: p.name, primitives: [{ attributes: { POSITION: aP, NORMAL: aN, TEXCOORD_0: aU }, indices: aI, material: getMat(p.mat) }] });
    meshIdx.set(p, meshes.length - 1); return meshes.length - 1;
  };
  const nodeIndex = new Map();
  const walk = (nd) => {
    const out = { name: nd.name }; const i = nodes.length; nodes.push(out); nodeIndex.set(nd, i);
    if (nd.t && (nd.t[0] || nd.t[1] || nd.t[2])) out.translation = nd.t.map((x) => +x.toFixed(5));
    if (nd.q && !(nd.q[0] === 0 && nd.q[1] === 0 && nd.q[2] === 0 && nd.q[3] === 1)) out.rotation = nd.q.map((x) => +x.toFixed(6));
    if (nd.mesh) out.mesh = getMesh(nd.mesh);
    if (nd.children && nd.children.length) out.children = nd.children.map(walk);
    return i;
  };
  const roots = scene.nodes.map(walk);
  const anims = [];
  for (const a of scene.animations || []) {
    const samplersA = [], channels = [];
    for (const ch of a.channels) {
      const times = Buffer.from(new Float32Array(ch.times).buffer);
      const tAcc = addAcc(times, null, 5126, ch.times.length, 'SCALAR', { min: [Math.min(...ch.times)], max: [Math.max(...ch.times)] });
      const comp = ch.path === 'rotation' ? 'VEC4' : 'VEC3';
      const vAcc = addAcc(Buffer.from(new Float32Array(ch.values).buffer), null, 5126, ch.times.length, comp);
      samplersA.push({ input: tAcc, output: vAcc, interpolation: 'LINEAR' });
      channels.push({ sampler: samplersA.length - 1, target: { node: nodeIndex.get(ch.node), path: ch.path } });
    }
    anims.push({ name: a.name, samplers: samplersA, channels });
  }
  const gltf = { asset: { version: '2.0', generator: 'Ragdoll Crash Lab asset-pack generator (original assets)', extras: { units: 'studs (1 unit = 1 Roblox stud)', front: '-Z', up: '+Y' } }, scene: 0, scenes: [{ name: scene.name, nodes: roots }], nodes, meshes, materials: mats, accessors, bufferViews: views, buffers: [] };
  if (images.length) { gltf.images = images; gltf.textures = textures; gltf.samplers = samplers; }
  if (anims.length) gltf.animations = anims;
  const bin = Buffer.concat([...bins, Buffer.alloc(pad4(binLen))]);
  gltf.buffers.push({ byteLength: bin.length });
  let json = Buffer.from(JSON.stringify(gltf)); json = Buffer.concat([json, Buffer.alloc(pad4(json.length), 0x20)]);
  const head = Buffer.alloc(12); head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(12 + 8 + json.length + 8 + bin.length, 8);
  const jh = Buffer.alloc(8); jh.writeUInt32LE(json.length, 0); jh.writeUInt32LE(0x4e4f534a, 4);
  const bh = Buffer.alloc(8); bh.writeUInt32LE(bin.length, 0); bh.writeUInt32LE(0x004e4942, 4);
  return Buffer.concat([head, jh, json, bh, bin]);
}
function sceneFromParts(name, parts) {
  return { name, nodes: [{ name, children: parts.map((p) => ({ name: p.name, mesh: p })) }] };
}
function writeOBJ(name, parts) { // flat baked parts only
  let obj = `# ${name} - Ragdoll Crash Lab asset pack (units: studs, front -Z, Y up)\nmtllib ${name}.mtl\n`; let off = 1; const used = new Map();
  for (const p of parts) {
    used.set(p.mat.name, p.mat); obj += `o ${p.name}\nusemtl ${p.mat.name}\n`;
    for (let i = 0; i < p.pos.length; i += 3) obj += `v ${p.pos[i].toFixed(4)} ${p.pos[i + 1].toFixed(4)} ${p.pos[i + 2].toFixed(4)}\n`;
    for (let i = 0; i < p.uv.length; i += 2) obj += `vt ${p.uv[i].toFixed(4)} ${p.uv[i + 1].toFixed(4)}\n`;
    for (let i = 0; i < p.nor.length; i += 3) obj += `vn ${p.nor[i].toFixed(4)} ${p.nor[i + 1].toFixed(4)} ${p.nor[i + 2].toFixed(4)}\n`;
    for (let i = 0; i < p.idx.length; i += 3) { const a = p.idx[i] + off, b = p.idx[i + 1] + off, c = p.idx[i + 2] + off; obj += `f ${a}/${a}/${a} ${b}/${b}/${b} ${c}/${c}/${c}\n`; }
    off += p.pos.length / 3;
  }
  let mtl = ''; for (const m of used.values()) mtl += `newmtl ${m.name}\nKd ${m.color.map((c) => c.toFixed(3)).join(' ')}\nKa 0 0 0\n${m.emissive ? `Ke ${m.emissive.map((c) => c.toFixed(3)).join(' ')}\n` : ''}${m.alpha < 1 ? `d ${m.alpha}\n` : ''}\n`;
  return { obj, mtl };
}
module.exports = { MATS, M, writeGLB, sceneFromParts, writeOBJ, qFromMat, hex };
