// Small software rasterizer used to make PREVIEW renders from the real model data.
const sharp = require('sharp');
const G = require('./geom.cjs');
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const crs = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const nz = G.norm;

function camBasis(eye, target, up = [0, 1, 0]) { const f = nz(sub(target, eye)); const r = nz(crs(f, up)); const u = crs(r, f); return { f, r, u }; }
function toRaster(part, M, id, extra = {}) {
  const pos = M ? [] : part.pos, nor = M ? [] : part.nor;
  if (M) for (let i = 0; i < part.pos.length; i += 3) { pos.push(...G.xp(M, [part.pos[i], part.pos[i + 1], part.pos[i + 2]])); nor.push(...G.xd(M, [part.nor[i], part.nor[i + 1], part.nor[i + 2]])); }
  const m = part.mat;
  return { pos, nor, idx: part.idx, color: m.color, emissive: m.emissive, alpha: m.alpha, metal: m.metal, id, ...extra };
}
function fitCamera(points, az, el, fov, aspect, margin = 0.08) {
  const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9]; for (const p of points) for (let k = 0; k < 3; k++) { mn[k] = Math.min(mn[k], p[k]); mx[k] = Math.max(mx[k], p[k]); }
  const c = mx.map((x, k) => (x + mn[k]) / 2); const R = Math.hypot(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]) / 2 || 1;
  const a = az * G.D2R, e = el * G.D2R; const dir = [Math.sin(a) * Math.cos(e), Math.sin(e), -Math.cos(a) * Math.cos(e)]; // az 0 = camera at -Z (front view)
  let target = c.slice(), dist = R / Math.sin(fov * G.D2R / 2) * 1.1; const th = Math.tan(fov * G.D2R / 2);
  // subsample points
  const step = Math.max(1, Math.floor(points.length / 4000)); const pts = points.filter((_, i) => i % step === 0);
  for (let it = 0; it < 8; it++) {
    const eye = [target[0] + dir[0] * dist, target[1] + dir[1] * dist, target[2] + dir[2] * dist]; const { f, r, u } = camBasis(eye, target);
    let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
    for (const p of pts) { const d = sub(p, eye); const z = dot(d, f); if (z < 0.1) continue; const nx = dot(d, r) / (z * th * aspect), ny = dot(d, u) / (z * th); x0 = Math.min(x0, nx); x1 = Math.max(x1, nx); y0 = Math.min(y0, ny); y1 = Math.max(y1, ny); }
    const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2; target = [target[0] + r[0] * cx * dist * th * aspect + u[0] * cy * dist * th, target[1] + r[1] * cx * dist * th * aspect + u[1] * cy * dist * th, target[2] + r[2] * cx * dist * th * aspect + u[2] * cy * dist * th];
    const ext = Math.max((x1 - x0) / 2, (y1 - y0) / 2); dist *= Math.max(0.5, ext / (1 - margin)) ** 0.9;
  }
  const eye = [target[0] + dir[0] * dist, target[1] + dir[1] * dist, target[2] + dir[2] * dist];
  return { eye, target, fov };
}

function renderRaw({ parts, eye, target, fov = 30, W, H, ss = 2, outline = 1.2, up = [0, 1, 0], sky = null }) {
  const w = W * ss, h = H * ss; const { f, r, u } = camBasis(eye, target, up);
  const th = Math.tan(fov * G.D2R / 2), aspect = W / H;
  const col = new Float32Array(w * h * 3), alp = new Float32Array(w * h), dep = new Float32Array(w * h).fill(1e9), ids = new Int32Array(w * h).fill(-1);
  const key = nz([u[0] * 0.8 - r[0] * 0.5 - f[0] * 0.55, u[1] * 0.8 - r[1] * 0.5 - f[1] * 0.55, u[2] * 0.8 - r[2] * 0.5 - f[2] * 0.55]);
  const fill = nz([r[0] * 0.6 - f[0] * 0.3, r[1] * 0.6 - f[1] * 0.3, r[2] * 0.6 - f[2] * 0.3]);
  const hv = nz([key[0] - f[0], key[1] - f[1], key[2] - f[2]]);
  const pass = (list, blend) => {
    for (const P of list) {
      const n = P.pos.length / 3; const sx = new Float32Array(n), sy = new Float32Array(n), sz = new Float32Array(n);
      for (let i = 0; i < n; i++) {
        const d = [P.pos[i * 3] - eye[0], P.pos[i * 3 + 1] - eye[1], P.pos[i * 3 + 2] - eye[2]]; const z = dot(d, f); sz[i] = z;
        sx[i] = (dot(d, r) / (z * th * aspect) * 0.5 + 0.5) * w; sy[i] = (0.5 - dot(d, u) / (z * th) * 0.5) * h;
      }
      for (let t = 0; t < P.idx.length; t += 3) {
        const a = P.idx[t], b = P.idx[t + 1], c = P.idx[t + 2];
        if (sz[a] < 0.2 || sz[b] < 0.2 || sz[c] < 0.2) continue;
        const minx = Math.max(0, Math.floor(Math.min(sx[a], sx[b], sx[c]))), maxx = Math.min(w - 1, Math.ceil(Math.max(sx[a], sx[b], sx[c])));
        const miny = Math.max(0, Math.floor(Math.min(sy[a], sy[b], sy[c]))), maxy = Math.min(h - 1, Math.ceil(Math.max(sy[a], sy[b], sy[c])));
        if (minx > maxx || miny > maxy) continue;
        const area = (sx[b] - sx[a]) * (sy[c] - sy[a]) - (sx[c] - sx[a]) * (sy[b] - sy[a]); if (Math.abs(area) < 1e-6) continue;
        const inv = 1 / area;
        for (let y = miny; y <= maxy; y++) for (let x = minx; x <= maxx; x++) {
          const px = x + 0.5, py = y + 0.5;
          const w0 = ((sx[b] - px) * (sy[c] - py) - (sx[c] - px) * (sy[b] - py)) * inv, w1 = ((sx[c] - px) * (sy[a] - py) - (sx[a] - px) * (sy[c] - py)) * inv, w2 = 1 - w0 - w1;
          if (w0 < -1e-4 || w1 < -1e-4 || w2 < -1e-4) continue;
          const z = w0 * sz[a] + w1 * sz[b] + w2 * sz[c]; const o = y * w + x; if (z >= dep[o]) continue;
          let nx = w0 * P.nor[a * 3] + w1 * P.nor[b * 3] + w2 * P.nor[c * 3], ny = w0 * P.nor[a * 3 + 1] + w1 * P.nor[b * 3 + 1] + w2 * P.nor[c * 3 + 1], nzv = w0 * P.nor[a * 3 + 2] + w1 * P.nor[b * 3 + 2] + w2 * P.nor[c * 3 + 2];
          const l = Math.hypot(nx, ny, nzv) || 1; nx /= l; ny /= l; nzv /= l;
          if (nx * f[0] + ny * f[1] + nzv * f[2] > 0) { nx = -nx; ny = -ny; nzv = -nzv; }
          const nn = [nx, ny, nzv]; let l1 = Math.max(0, dot(nn, key)); l1 = l1 * l1 * (3 - 2 * Math.min(1, l1 * 1.15)) * 0.4 + l1 * 0.6; const l2 = Math.max(0, dot(nn, fill));
          let I = 0.5 + 0.62 * l1 + 0.16 * l2 + 0.08 * ny;
          const spec = P.metal > 0 ? Math.pow(Math.max(0, dot(nn, hv)), 22) * P.metal * 0.4 : 0;
          let cr = P.color[0] * I + spec, cg = P.color[1] * I + spec, cb = P.color[2] * I + spec;
          if (P.emissive) { cr += P.emissive[0] * 0.9; cg += P.emissive[1] * 0.9; cb += P.emissive[2] * 0.9; }
          cr = Math.min(1, cr); cg = Math.min(1, cg); cb = Math.min(1, cb);
          if (blend) { const al = P.alpha; col[o * 3] = cr * al + col[o * 3] * (1 - al); col[o * 3 + 1] = cg * al + col[o * 3 + 1] * (1 - al); col[o * 3 + 2] = cb * al + col[o * 3 + 2] * (1 - al); alp[o] = al + alp[o] * (1 - al); }
          else { col[o * 3] = cr; col[o * 3 + 1] = cg; col[o * 3 + 2] = cb; alp[o] = 1; dep[o] = z; ids[o] = P.noOutline ? -2 : P.id; }
        }
      }
    }
  };
  const opaque = parts.filter((p) => p.alpha >= 1), trans = parts.filter((p) => p.alpha < 1);
  // transparent shadow discs (noOutline + alpha) are drawn first so solids cover them
  const shadows = trans.filter((p) => p.noOutline), glass = trans.filter((p) => !p.noOutline);
  pass(shadows.map((p) => p), true); pass(opaque, false); pass(glass, true);
  // outline
  if (outline > 0) {
    const o = Math.max(1, Math.round(outline * ss / 2 * 1.0)); const out = new Uint8Array(w * h);
    for (let y = o; y < h - o; y++) for (let x = o; x < w - o; x++) {
      const i = y * w + x; const id = ids[i]; if (id < 0) continue; const z = dep[i];
      for (const j of [i - o, i + o, i - o * w, i + o * w]) { const idn = ids[j]; if (idn === -1 || (idn >= 0 && idn !== id && dep[j] < z * 0.985 - 0.02)) { out[i] = 1; break; } }
    }
    for (let i = 0; i < w * h; i++) if (out[i]) { col[i * 3] = col[i * 3] * 0.25 + 0.035; col[i * 3 + 1] = col[i * 3 + 1] * 0.25 + 0.14; col[i * 3 + 2] = col[i * 3 + 2] * 0.25 + 0.16; }
  }
  const buf = Buffer.alloc(w * h * 4);
  for (let i = 0; i < w * h; i++) {
    const a = alp[i]; if (a <= 0.002) { if (sky) { buf[i * 4] = sky[0]; buf[i * 4 + 1] = sky[1]; buf[i * 4 + 2] = sky[2]; buf[i * 4 + 3] = 255; } continue; }
    let cr = col[i * 3] / a, cg = col[i * 3 + 1] / a, cb = col[i * 3 + 2] / a;
    if (sky) { cr = col[i * 3] + (sky[0] / 255) * (1 - a); cg = col[i * 3 + 1] + (sky[1] / 255) * (1 - a); cb = col[i * 3 + 2] + (sky[2] / 255) * (1 - a); buf[i * 4 + 3] = 255; } else buf[i * 4 + 3] = Math.round(a * 255);
    buf[i * 4] = Math.round(Math.min(1, cr) * 255); buf[i * 4 + 1] = Math.round(Math.min(1, cg) * 255); buf[i * 4 + 2] = Math.round(Math.min(1, cb) * 255);
  }
  return { buf, w, h };
}
async function renderPNG(opts) {
  const { buf, w, h } = renderRaw(opts); const { W, H } = opts;
  let img = sharp(buf, { raw: { width: w, height: h, channels: 4 } });
  if (opts.ss !== 1) img = img.resize(W, H, { kernel: 'lanczos3' });
  return img.png().toBuffer();
}
function shadowDisc(cx, cz, rx, rz, y = 0.03, a = 0.22) {
  const m = G.empty(); m.pos.push(cx, y, cz); m.nor.push(0, 1, 0); m.uv.push(0, 0);
  for (let i = 0; i <= 28; i++) { const ph = i / 28 * 2 * Math.PI; m.pos.push(cx + rx * Math.cos(ph), y, cz + rz * Math.sin(ph)); m.nor.push(0, 1, 0); m.uv.push(0, 0); }
  for (let i = 0; i < 28; i++) m.idx.push(0, 1 + i, 2 + i);
  return { ...m, color: [0.06, 0.2, 0.22], emissive: null, alpha: a, metal: 0, id: -2, noOutline: true };
}
function pointsOf(rparts) { const pts = []; for (const p of rparts) { if (p.noOutline) continue; for (let i = 0; i < p.pos.length; i += 3) pts.push([p.pos[i], p.pos[i + 1], p.pos[i + 2]]); } return pts; }
module.exports = { renderRaw, renderPNG, toRaster, fitCamera, shadowDisc, pointsOf, camBasis };
