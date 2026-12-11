const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '../../out/RagdollCrashLab_EggRetrieval_AssetPack');
const MF = path.join(__dirname, '../../out/_manifest.json');
let manifest = {};
function load() { try { manifest = JSON.parse(fs.readFileSync(MF, 'utf8')); } catch (e) { manifest = {}; } }
function save() { fs.mkdirSync(path.dirname(MF), { recursive: true }); fs.writeFileSync(MF, JSON.stringify(manifest, null, 1)); }
function write(rel, data, meta = {}) {
  const p = path.join(ROOT, rel); fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, data);
  manifest[rel] = { bytes: Buffer.byteLength(data), ...meta };
}
function readManifest() { return manifest; }
module.exports = { ROOT, write, load, save, readManifest };
