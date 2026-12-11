// Geometry kit: tiny mesh primitives + Builder. Units = Roblox studs. Y-up, front = -Z.
const D2R = Math.PI / 180;
const I4 = () => [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
function mul(a, b) {
  const o = new Array(16).fill(0);
  for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) { let s = 0; for (let k = 0; k < 4; k++) s += a[i * 4 + k] * b[k * 4 + j]; o[i * 4 + j] = s; }
  return o;
}
function T(x, y, z) { const m = I4(); m[3] = x; m[7] = y; m[11] = z; return m; }
function Rm(rx = 0, ry = 0, rz = 0) { // degrees, Rx*Ry*Rz (same as CFrame.Angles)
  const cx = Math.cos(rx * D2R), sx = Math.sin(rx * D2R), cy = Math.cos(ry * D2R), sy = Math.sin(ry * D2R), cz = Math.cos(rz * D2R), sz = Math.sin(rz * D2R);
  const X = [1, 0, 0, 0, 0, cx, -sx, 0, 0, sx, cx, 0, 0, 0, 0, 1];
  const Y = [cy, 0, sy, 0, 0, 1, 0, 0, -sy, 0, cy, 0, 0, 0, 0, 1];
  const Z = [cz, -sz, 0, 0, sz, cz, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
  return mul(mul(X, Y), Z);
}
const TR = (p = [0, 0, 0], r = [0, 0, 0]) => mul(T(p[0], p[1], p[2]), Rm(r[0], r[1], r[2]));
const xp = (m, p) => [m[0] * p[0] + m[1] * p[1] + m[2] * p[2] + m[3], m[4] * p[0] + m[5] * p[1] + m[6] * p[2] + m[7], m[8] * p[0] + m[9] * p[1] + m[10] * p[2] + m[11]];
const xd = (m, p) => [m[0] * p[0] + m[1] * p[1] + m[2] * p[2], m[4] * p[0] + m[5] * p[1] + m[6] * p[2], m[8] * p[0] + m[9] * p[1] + m[10] * p[2]];
const norm = (v) => { const l = Math.hypot(v[0], v[1], v[2]) || 1; return [v[0] / l, v[1] / l, v[2] / l]; };

function empty() { return { pos: [], nor: [], uv: [], idx: [] }; }
function paramMesh(nu, nv, fn) {
  const m = empty();
  for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) { const r = fn(i / nu, j / nv, i, j); m.pos.push(...r.p); m.nor.push(...r.n); m.uv.push(...r.uv); }
  for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const a = j * (nu + 1) + i, b = a + 1, c = a + nu + 1, d = c + 1; m.idx.push(a, c, b, b, c, d); }
  return m;
}
function append(a, b) {
  const o = a.pos.length / 3; a.pos.push(...b.pos); a.nor.push(...b.nor); a.uv.push(...b.uv); for (const i of b.idx) a.idx.push(i + o); return a;
}
function fixWinding(m) {
  for (let t = 0; t < m.idx.length; t += 3) {
    const i0 = m.idx[t], i1 = m.idx[t + 1], i2 = m.idx[t + 2];
    const p = (i) => [m.pos[i * 3], m.pos[i * 3 + 1], m.pos[i * 3 + 2]];
    const a = p(i0), b = p(i1), c = p(i2);
    const e1 = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], e2 = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
    const g = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]];
    let n = [0, 0, 0]; for (const i of [i0, i1, i2]) { n[0] += m.nor[i * 3]; n[1] += m.nor[i * 3 + 1]; n[2] += m.nor[i * 3 + 2]; }
    if (g[0] * n[0] + g[1] * n[1] + g[2] * n[2] < 0) { m.idx[t + 1] = i2; m.idx[t + 2] = i1; }
  }
  return m;
}
function flatShade(m) {
  const o = empty();
  for (let t = 0; t < m.idx.length; t += 3) {
    const ids = [m.idx[t], m.idx[t + 1], m.idx[t + 2]];
    const P = ids.map((i) => [m.pos[i * 3], m.pos[i * 3 + 1], m.pos[i * 3 + 2]]);
    const e1 = [P[1][0] - P[0][0], P[1][1] - P[0][1], P[1][2] - P[0][2]], e2 = [P[2][0] - P[0][0], P[2][1] - P[0][1], P[2][2] - P[0][2]];
    let n = norm([e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]);
    const base = o.pos.length / 3;
    ids.forEach((i, k) => { o.pos.push(...P[k]); o.nor.push(...n); o.uv.push(m.uv[i * 2], m.uv[i * 2 + 1]); });
    o.idx.push(base, base + 1, base + 2);
  }
  return o;
}
function hash(n) { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); }

// ---------- primitives (each returns mesh with .prim for blockout export) ----------
function box(w, h, d, ts = 8) {
  const m = empty(); const S = [w / 2, h / 2, d / 2];
  for (let a = 0; a < 3; a++) for (const s of [-1, 1]) {
    const u = (a + 1) % 3, v = (a + 2) % 3; const base = m.pos.length / 3;
    for (const [du, dv] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
      const p = [0, 0, 0]; p[a] = s * S[a]; p[u] = du * S[u]; p[v] = dv * S[v];
      m.pos.push(...p); const n = [0, 0, 0]; n[a] = s; m.nor.push(...n); m.uv.push((p[u] + S[u]) / ts, (p[v] + S[v]) / ts);
    }
    m.idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  m.prim = { kind: 'box', size: [w, h, d], c: [0, 0, 0] };
  return fixWinding(m);
}
function roundBox(w, h, d, r = 0.4, seg = 2, ts = 8) {
  const S = [w / 2, h / 2, d / 2]; r = Math.min(r, S[0], S[1], S[2]);
  const m = empty();
  const list = (s) => { const L = []; for (let k = seg; k >= 0; k--) L.push(-(s - r) - r * Math.tan((k / seg) * Math.PI / 4)); for (let k = 0; k <= seg; k++) L.push((s - r) + r * Math.tan((k / seg) * Math.PI / 4)); return L; };
  for (let a = 0; a < 3; a++) for (const s of [-1, 1]) {
    const u = (a + 1) % 3, v = (a + 2) % 3; const LU = list(S[u]), LV = list(S[v]);
    const f = paramMesh(LU.length - 1, LV.length - 1, (fu, fv, i, j) => {
      const q = [0, 0, 0]; q[a] = s * S[a]; q[u] = LU[i]; q[v] = LV[j];
      const inner = q.map((x, k) => Math.max(-(S[k] - r), Math.min(S[k] - r, x)));
      const dir = norm(q.map((x, k) => x - inner[k]));
      const p = inner.map((x, k) => x + dir[k] * r);
      return { p, n: dir, uv: [(p[u] + S[u]) / ts, (p[v] + S[v]) / ts] };
    });
    append(m, f);
  }
  m.prim = { kind: 'box', size: [w, h, d], c: [0, 0, 0] };
  return fixWinding(m);
}
function sphere(rx, ry = rx, rz = rx, nu = 16, nv = 10) {
  const m = paramMesh(nu, nv, (u, v) => {
    const ph = u * 2 * Math.PI, th = v * Math.PI; const x = Math.sin(th) * Math.cos(ph), y = Math.cos(th), z = Math.sin(th) * Math.sin(ph);
    return { p: [rx * x, ry * y, rz * z], n: norm([x / rx, y / ry, z / rz]), uv: [u, v] };
  });
  m.prim = { kind: 'sphere', size: [2 * rx, 2 * ry, 2 * rz], c: [0, 0, 0] };
  return fixWinding(m);
}
function cyl(rt, rb, h, seg = 16, ts = 8) {
  const m = paramMesh(seg, 1, (u, v) => {
    const ph = u * 2 * Math.PI, r = rt + (rb - rt) * v; const c = Math.cos(ph), s = Math.sin(ph);
    return { p: [r * c, h / 2 - v * h, r * s], n: norm([h * c, rb - rt, h * s]), uv: [u * Math.max(rt, rb) * 6.283 / ts, v * h / ts] };
  });
  const cap = (r, y, ny) => {
    if (r <= 0) return; const base = m.pos.length / 3; m.pos.push(0, y, 0); m.nor.push(0, ny, 0); m.uv.push(0.5, 0.5);
    for (let i = 0; i <= seg; i++) { const ph = i / seg * 2 * Math.PI; m.pos.push(r * Math.cos(ph), y, r * Math.sin(ph)); m.nor.push(0, ny, 0); m.uv.push(0.5 + 0.5 * Math.cos(ph), 0.5 + 0.5 * Math.sin(ph)); }
    for (let i = 0; i < seg; i++) m.idx.push(base, base + 1 + i, base + 2 + i);
  };
  cap(rt, h / 2, 1); cap(rb, -h / 2, -1);
  const R = Math.max(rt, rb);
  m.prim = { kind: 'cyl', size: [2 * R, h, 2 * R], c: [0, 0, 0] };
  return fixWinding(m);
}
const cone = (r, h, seg = 12) => cyl(0, r, h, seg);
function torus(R, r, nu = 20, nv = 8) {
  const m = paramMesh(nu, nv, (u, v) => {
    const ph = u * 2 * Math.PI, ps = v * 2 * Math.PI;
    return { p: [(R + r * Math.cos(ps)) * Math.cos(ph), r * Math.sin(ps), (R + r * Math.cos(ps)) * Math.sin(ph)], n: [Math.cos(ps) * Math.cos(ph), Math.sin(ps), Math.cos(ps) * Math.sin(ph)], uv: [u * 4, v] };
  });
  m.prim = { kind: 'cyl', size: [2 * (R + r), 2 * r, 2 * (R + r)], c: [0, 0, 0], thin: true };
  return fixWinding(m);
}
function lathe(profile, seg = 16) { // profile [[r,y]...] bottom -> top
  let len = [0]; for (let i = 1; i < profile.length; i++) len.push(len[i - 1] + Math.hypot(profile[i][0] - profile[i - 1][0], profile[i][1] - profile[i - 1][1]));
  const m = paramMesh(seg, profile.length - 1, (u, v, i, j) => {
    const a = profile[Math.max(0, j - 1)], b = profile[Math.min(profile.length - 1, j + 1)];
    const dr = b[0] - a[0], dy = b[1] - a[1]; const ph = u * 2 * Math.PI;
    let nr = dy, ny = -dr; const l = Math.hypot(nr, ny) || 1; nr /= l; ny /= l;
    return { p: [profile[j][0] * Math.cos(ph), profile[j][1], profile[j][0] * Math.sin(ph)], n: [nr * Math.cos(ph), ny, nr * Math.sin(ph)], uv: [u, len[j] / (len[len.length - 1] || 1)] };
  });
  const R = Math.max(...profile.map((p) => p[0])), y0 = Math.min(...profile.map((p) => p[1])), y1 = Math.max(...profile.map((p) => p[1]));
  m.prim = { kind: 'sphere', size: [2 * R, y1 - y0, 2 * R], c: [0, (y0 + y1) / 2, 0] };
  return fixWinding(m);
}
function earclip(poly) {
  let area = 0; for (let i = 0; i < poly.length; i++) { const a = poly[i], b = poly[(i + 1) % poly.length]; area += a[0] * b[1] - b[0] * a[1]; }
  const idx = poly.map((_, i) => i); if (area < 0) idx.reverse();
  const tris = []; let guard = 0;
  const cross = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
  const inside = (p, a, b, c) => cross(a, b, p) >= 0 && cross(b, c, p) >= 0 && cross(c, a, p) >= 0;
  while (idx.length > 3 && guard++ < 5000) {
    let cut = false;
    for (let i = 0; i < idx.length; i++) {
      const i0 = idx[(i + idx.length - 1) % idx.length], i1 = idx[i], i2 = idx[(i + 1) % idx.length];
      const a = poly[i0], b = poly[i1], c = poly[i2]; if (cross(a, b, c) <= 1e-9) continue;
      let ok = true; for (const j of idx) { if (j === i0 || j === i1 || j === i2) continue; if (inside(poly[j], a, b, c)) { ok = false; break; } }
      if (ok) { tris.push([i0, i1, i2]); idx.splice(i, 1); cut = true; break; }
    }
    if (!cut) break;
  }
  if (idx.length === 3) tris.push([idx[0], idx[1], idx[2]]);
  return tris;
}
function extrude(poly, depth) { // polygon in XY, thickness along Z (centered)
  const m = empty(); const z0 = -depth / 2, z1 = depth / 2; const tris = earclip(poly);
  for (const [zz, nz] of [[z0, -1], [z1, 1]]) { const base = m.pos.length / 3; poly.forEach((p) => { m.pos.push(p[0], p[1], zz); m.nor.push(0, 0, nz); m.uv.push(p[0] / 8, p[1] / 8); }); for (const t of tris) m.idx.push(base + t[0], base + t[1], base + t[2]); }
  for (let i = 0; i < poly.length; i++) {
    const a = poly[i], b = poly[(i + 1) % poly.length]; const n = norm([b[1] - a[1], -(b[0] - a[0]), 0]); const base = m.pos.length / 3;
    m.pos.push(a[0], a[1], z0, b[0], b[1], z0, b[0], b[1], z1, a[0], a[1], z1); for (let k = 0; k < 4; k++) m.nor.push(...n);
    m.uv.push(0, 0, 1, 0, 1, 1, 0, 1); m.idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  const xs = poly.map((p) => p[0]), ys = poly.map((p) => p[1]);
  m.prim = { kind: 'box', size: [Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys), depth], c: [(Math.max(...xs) + Math.min(...xs)) / 2, (Math.max(...ys) + Math.min(...ys)) / 2, 0] };
  return fixWinding(m);
}
function rock(r, seed = 1, sq = [1, 0.8, 1], bump = 0.28) {
  const nu = 7, nv = 5;
  let m = paramMesh(nu, nv, (u, v, i, j) => {
    const ph = u * 2 * Math.PI, th = v * Math.PI; const k = (j === 0 || j === nv) ? j * 100 : (i % nu) + j * 10;
    const rr = r * (1 + (hash(seed * 31 + k) - 0.5) * 2 * bump);
    const x = Math.sin(th) * Math.cos(ph), y = Math.cos(th), z = Math.sin(th) * Math.sin(ph);
    return { p: [rr * x * sq[0], rr * y * sq[1], rr * z * sq[2]], n: [x, y, z], uv: [u, v] };
  });
  m = flatShade(m);
  for (let t = 0; t < m.idx.length; t += 3) {
    const a = m.idx[t], b = m.idx[t + 1], c = m.idx[t + 2];
    const cx = (m.pos[a * 3] + m.pos[b * 3] + m.pos[c * 3]), cy = (m.pos[a * 3 + 1] + m.pos[b * 3 + 1] + m.pos[c * 3 + 1]), cz = (m.pos[a * 3 + 2] + m.pos[b * 3 + 2] + m.pos[c * 3 + 2]);
    if (cx * m.nor[a * 3] + cy * m.nor[a * 3 + 1] + cz * m.nor[a * 3 + 2] < 0) { for (const i of [a, b, c]) { m.nor[i * 3] *= -1; m.nor[i * 3 + 1] *= -1; m.nor[i * 3 + 2] *= -1; } m.idx[t + 1] = c; m.idx[t + 2] = b; }
  }
  m.prim = { kind: 'sphere', size: [2 * r * sq[0], 2 * r * sq[1], 2 * r * sq[2]], c: [0, 0, 0] };
  return m;
}
function ellipsoidDisc(r, h, seg = 24) { return cyl(r, r, h, seg); }

function transformMesh(m, M) {
  const o = { pos: [], nor: [], uv: m.uv.slice(), idx: m.idx.slice(), prim: m.prim };
  for (let i = 0; i < m.pos.length; i += 3) { o.pos.push(...xp(M, [m.pos[i], m.pos[i + 1], m.pos[i + 2]])); o.nor.push(...norm(xd(M, [m.nor[i], m.nor[i + 1], m.nor[i + 2]]))); }
  return o;
}

// ---------- Builder ----------
class Builder {
  constructor() { this.parts = []; this.bone = null; this.ts = 8; }
  add(name, mat, mesh, o = {}) {
    if (typeof mat === 'string') { const k = mat; mat = require('./glb.cjs').MATS[k]; if (!mat) throw new Error('unknown material ' + k + ' in ' + name); }
    const M = TR(o.p || [0, 0, 0], o.r || [0, 0, 0]);
    const tm = transformMesh(mesh, M);
    let part = this.parts.find((q) => q.name === name && q.mat === mat && q.bone === this.bone);
    if (!part) { part = { name, mat, bone: this.bone, pos: [], nor: [], uv: [], idx: [], prims: [] }; this.parts.push(part); }
    append(part, tm);
    if (mesh.prim) part.prims.push({ kind: mesh.prim.kind, size: mesh.prim.size, M: mul(M, T(...mesh.prim.c)), thin: mesh.prim.thin, mat });
    return part;
  }
  box(n, m, s, o) { return this.add(n, m, box(s[0], s[1], s[2]), o); }
  rbox(n, m, s, r, o) { return this.add(n, m, roundBox(s[0], s[1], s[2], r), o); }
  sph(n, m, s, o, seg) { const a = Array.isArray(s) ? s : [s, s, s]; return this.add(n, m, sphere(a[0], a[1], a[2], seg ? seg[0] : 14, seg ? seg[1] : 9), o); }
  cyl(n, m, rt, rb, h, o, seg = 16) { return this.add(n, m, cyl(rt, rb, h, seg), o); }
  cone(n, m, r, h, o, seg = 10) { return this.add(n, m, cone(r, h, seg), o); }
  tor(n, m, R, r, o, nu = 20, nv = 8) { return this.add(n, m, torus(R, r, nu, nv), o); }
  lat(n, m, prof, o, seg = 16) { return this.add(n, m, lathe(prof, seg), o); }
  ext(n, m, poly, d, o) { return this.add(n, m, extrude(poly, d), o); }
  rock(n, m, r, seed, o, sq, bump) { return this.add(n, m, rock(r, seed, sq, bump), o); }
}
function bounds(parts, M) {
  let mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
  for (const p of parts) for (let i = 0; i < p.pos.length; i += 3) { const v = M ? xp(M, [p.pos[i], p.pos[i + 1], p.pos[i + 2]]) : [p.pos[i], p.pos[i + 1], p.pos[i + 2]]; for (let k = 0; k < 3; k++) { mn[k] = Math.min(mn[k], v[k]); mx[k] = Math.max(mx[k], v[k]); } }
  return { min: mn, max: mx, size: mx.map((x, k) => x - mn[k]), center: mx.map((x, k) => (x + mn[k]) / 2) };
}
function eggProfile(h, wMax, pointy = 0.5, n = 14) { // egg lathe profile bottom->top, base at y=0
  const pts = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n; const y = t * h; const th = t * Math.PI;
    let r = wMax * Math.sin(th) * (1 - pointy * 0.35 * (t - 0.35)) ; if (i === 0 || i === n) r = 0;
    pts.push([Math.max(0, r), y]);
  }
  return pts;
}
module.exports = { D2R, I4, mul, T, Rm, TR, xp, xd, norm, box, roundBox, sphere, cyl, cone, torus, lathe, extrude, rock, ellipsoidDisc, Builder, bounds, transformMesh, hash, eggProfile, flatShade, paramMesh, append, fixWinding, empty };
