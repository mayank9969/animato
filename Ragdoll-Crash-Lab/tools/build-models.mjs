#!/usr/bin/env node
/**
 * Builds the 3D character models for RAGDOLL CRASH LAB with Sculta.
 *
 * Sculta (https://github.com/wrong-nebula/sculta, GPL-3.0) is a pure-Rust headless B-rep/mesh
 * modelling engine with a CLI. We use it because it exports watertight .glb, which Roblox Studio
 * imports directly via Insert > Import 3D. It is only a build-time tool: nothing from it is
 * redistributed with the place, and the model scripts are original to this project.
 *
 *     node tools/build-models.mjs            # build everything
 *     node tools/build-models.mjs buster     # build one target
 *
 * Requires `npx sculta-3d` to be reachable (it downloads ~1 MB of WASM on first use).
 *
 * Axis convention: Sculta is Z-up, Roblox is Y-up, and Roblox's forward is -Z.
 * Buster's chest faces Sculta +Y. See art/sculta/00-coordinates.md.
 * No `units()` call is made, so one Sculta unit is one Roblox stud in the exported .glb.
 */
import { execFile } from 'node:child_process';
import { readFile, writeFile, mkdir, readdir } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';

const run = promisify(execFile);
const ROOT = fileURLToPath(new URL('../art/sculta/', import.meta.url));
const PARTS = join(ROOT, 'parts');
const OUT = join(ROOT, 'out');

/**
 * Character variants. A variant = body + one face + any number of cosmetic/upgrade layers.
 * Every variant is the same rig, so they line up stud-for-stud with DummyBuilder.lua.
 */
const CHARACTERS = {
  // Buster as he first appears: neutral face, no upgrades, no hat.
  buster: { face: 'neutral', layers: [], note: 'Base dummy, as DummyBuilder.lua builds it.' },

  // The same rig wearing every tier-3 cosmetic plus the Golden Hardhat: renders only.
  'buster-fully-upgraded': {
    face: 'happy',
    layers: ['upgrade-rubber.sculta', 'upgrade-bearings.sculta', 'cosmetic-hat.sculta'],
    note: 'Tier-3 cosmetics + Golden Hardhat (renders only).',
  },

  'buster-golden': {
    face: 'neutral',
    layers: ['cosmetic-hat.sculta'],
    note: 'Base dummy wearing the Golden Hardhat.',
  },

  // ---- Stage 5: three ORIGINAL cosmetic variants on the same rig ----
  // Each is the shared body plus a cosmetic layer, so they line up stud-for-stud with the normal
  // Buster and change nothing but the silhouette. Original designs; no meme characters, no
  // celebrity likenesses.
  'buster-toaster': {
    face: 'shocked',
    layers: ['cosmetic-toaster.sculta'],
    note: 'TOAST-1: toaster head. Cosmetic only.',
  },
  'buster-banana': {
    face: 'happy',
    layers: ['cosmetic-banana.sculta'],
    note: 'Inspector Banana: full banana suit + clipboard. Cosmetic only.',
  },
  'buster-cardboard': {
    face: 'cringe',
    layers: ['cosmetic-cardboard.sculta'],
    note: 'Premium Technology: cardboard exo-suit. Cosmetic only.',
  },

  // ---- expression set: one model per face, for the cutscene poses ----
  'buster-shocked': { face: 'shocked', layers: [], note: 'Mid-flight: eyes wide, mouth an O.' },
  'buster-happy': { face: 'happy', layers: [], note: 'Good landing: squashed eyes, big smile.' },
  'buster-cringe': { face: 'cringe', layers: [], note: 'Impact: eyes shut, grimace.' },
};

/** Standalone models (not assembled from body.sculta). */
const SINGLES = {
  launcher: { src: 'launcher.sculta', note: 'Crash launcher, from CourseBuilder.buildLauncher.' },
};

const target = process.argv[2];

/**
 * Reads a .glb and returns { nodeName: {min, max, size} } in world space.
 *
 * Sculta bakes each part's geometry into its own accessor, then de-duplicates identical
 * meshes: the second part that shares a mesh carries a node `translation` offset instead.
 * So the bounding box of a node is accessor bounds + node translation. (Nodes never carry a
 * rotation or scale here, so a translation is the whole transform.)
 */
async function glbBounds(path) {
  const buf = await readFile(path);
  const total = buf.readUInt32LE(8);
  let off = 12;
  let json = null;
  while (off < total) {
    const len = buf.readUInt32LE(off);
    const tag = buf.toString('ascii', off + 4, off + 8);
    if (tag === 'JSON') json = JSON.parse(buf.toString('utf8', off + 8, off + 8 + len));
    off += 8 + len + ((4 - (len % 4)) % 4);
  }
  const out = {};
  for (const node of json.nodes) {
    const mesh = json.meshes[node.mesh];
    const prim = mesh.primitives[0];
    const acc = json.accessors[prim.attributes.POSITION];
    if (!acc.min || !acc.max) continue;
    const t = node.translation ?? [0, 0, 0];
    const round = (v) => Math.round(v * 1000) / 1000;
    const min = acc.min.map((v, i) => round(v + t[i]));
    const max = acc.max.map((v, i) => round(v + t[i]));
    // key on the node: two nodes can share one mesh under different names
    out[node.name ?? `${mesh.name}@${Object.keys(out).length}`] = {
      min,
      max,
      size: max.map((v, i) => round(v - min[i])),
    };
  }
  return out;
}

/** Asserts a value is within a tolerance, with a readable message. */
function near(label, got, want, tol = 0.02) {
  if (Math.abs(got - want) > tol) {
    throw new Error(`${label}: expected ~${want} (+-${tol}), got ${got}`);
  }
}

async function sculta(scriptPath, name) {
  const glb = join(OUT, `${name}.glb`);
  const png = join(OUT, `${name}.png`);
  const { stdout } = await run(
    'npx',
    ['-y', 'sculta-3d', 'eval', '--scene', '--strict', '--out', glb, '--render', png, scriptPath],
    { maxBuffer: 32 * 1024 * 1024 },
  );
  const ok = stdout.match(/^OK \[[^\]]+\] parts=(\d+)/m);
  if (!ok) throw new Error(`${name}: sculta did not report OK\n${stdout}`);
  const notWatertight = stdout.split('\n').filter((l) => l.includes('WT=OPEN') || l.includes('NM=') && !l.includes('NM=0'));
  if (notWatertight.length > 0) {
    throw new Error(`${name}: not watertight\n${notWatertight.join('\n')}`);
  }
  return { glb, png, parts: Number(ok[1]), log: stdout };
}

async function main() {
  await mkdir(OUT, { recursive: true });
  const built = [];

  for (const [name, spec] of Object.entries(CHARACTERS)) {
    if (target && target !== name) continue;
    const body = await readFile(join(PARTS, 'body.sculta'), 'utf8');
    const faceFile = `face-${spec.face}.sculta`;
    const face = await readFile(join(PARTS, faceFile), 'utf8');
    const layerSrc = await Promise.all(spec.layers.map((f) => readFile(join(PARTS, f), 'utf8')));
    const script = [
      `# GENERATED by tools/build-models.mjs -- do not edit.`,
      `# variant: ${name} (${spec.note})`,
      body,
      `# ---- layer: ${faceFile} ----\n${face}`,
      ...layerSrc.map((l, i) => `# ---- layer: ${spec.layers[i]} ----\n${l}`),
    ].join('\n');
    const scriptPath = join(OUT, `${name}.sculta`);
    await writeFile(scriptPath, script);
    const res = await sculta(scriptPath, name);
    built.push({ name, kind: 'character', face: spec.face, layers: spec.layers, ...res, note: spec.note });
    console.log(`${name}: ${res.parts} parts, watertight -> ${res.glb}`);
  }

  for (const [name, spec] of Object.entries(SINGLES)) {
    if (target && target !== name) continue;
    const res = await sculta(join(PARTS, spec.src), name);
    built.push({ name, kind: 'prop', ...res, note: spec.note });
    console.log(`${name}: ${res.parts} parts, watertight -> ${res.glb}`);
  }

  // ---- verify the exported .glb actually matches the game's numbers ----
  //
  // Axis check: Sculta is Z-up and Buster's chest faces Sculta +Y. The glTF exporter converts
  // to Y-up with [x, z, -y], so the face must end up at NEGATIVE Z -- that is Roblox's forward
  // (-LookVector), i.e. the direction of travel. If this ever flips, Buster would fly backwards.
  const checks = [];
  for (const name of ['buster', 'buster-shocked', 'buster-happy', 'buster-cringe', 'buster-golden']) {
    if (target && target !== name) continue;
    const b = await glbBounds(built.find((x) => x.name === name).glb);
    if (!b.head || !b.torso) continue;

    // head: ball r 1.2 centred at Roblox y = 2.6  ->  y 1.4 .. 3.8
    near(`${name}: head height`, b.head.max[1], 3.8);
    near(`${name}: head low`, b.head.min[1], 1.4);
    // torso: 2.8 wide x 2.8 tall x 1.4 deep
    near(`${name}: torso width`, b.torso.size[0], 2.8);
    near(`${name}: torso height`, b.torso.size[1], 2.8);
    // arms sit at Roblox x = +-2.1 with size 1.4, so the left arm spans -2.8 .. -1.4
    if (b.arm_l) {
      near(`${name}: left arm outer`, b.arm_l.min[0], -2.8);
      near(`${name}: left arm inner`, b.arm_l.max[0], -1.4);
    }
    // the face must be on -Z
    const facePart = b.eye_l ?? b.mouth ?? b.mouth_m ?? b.mouth_l;
    if (facePart) {
      if (facePart.max[2] > -0.5) {
        throw new Error(`${name}: face is at glTF z ${facePart.max[2]}, expected < -0.5 (Roblox forward)`);
      }
    }
    // feet must be the lowest thing, and the model must stand on ~ -4.2 (leg bottom)
    const lowest = Math.min(...Object.values(b).map((p) => p.min[1]));
    near(`${name}: lowest point`, lowest, -4.2, 0.5);

    checks.push(name);
  }
  if (checks.length > 0) console.log(`verified GLB orientation + scale: ${checks.join(', ')}`);

  // one manifest per build so the README can state exactly what exists
  const files = (await readdir(OUT)).filter((f) => f.endsWith('.glb')).sort();
  const manifest = {
    tool: 'sculta (https://github.com/wrong-nebula/sculta), npx sculta-3d',
    units: '1 Sculta unit = 1 Roblox stud (no units() call; glTF is metres for other consumers)',
    axes: 'sculta(x, y, z) = roblox(x, -z, y); Buster faces Sculta +Y',
    built: built.map(({ name, kind, face, layers, parts, note }) => ({
      name, kind, ...(face ? { face, layers } : {}), parts, note,
    })),
    glb: files,
  };
  await writeFile(join(OUT, 'manifest.json'), `${JSON.stringify(manifest, null, 2)}\n`);
  console.log(`\n${built.length} model(s) built. manifest -> out/manifest.json`);
}

if (!existsSync(PARTS)) {
  console.error(`missing parts directory: ${PARTS}`);
  process.exit(1);
}

await main().catch((err) => {
  console.error(String(err?.message ?? err));
  process.exit(1);
});
