// Stage: rigs + animations -> GLB (node animation), .rbxmx rigs with KeyframeSequences, JSON, Luau data/runtime, preview frames + sheets.
const sharp = require('sharp');
const G = require('../lib/geom.cjs');
const { writeGLB } = require('../lib/glb.cjs');
const R = require('../lib/raster.cjs');
const RG = require('../lib/rig.cjs');
const O = require('../lib/out.cjs');
const { svgPng, dataUri, esc } = require('../lib/svg.cjs');
const makeRigs = require('../defs/rigs.cjs');
const { buildEgg, EGGS } = require('../defs/models2.cjs');

const FW = 256, SS = 3;
const pad = (n) => String(n).padStart(2, '0');
const subs = (arr, k) => arr.filter((_, i) => i % k === 0);
function framesOf(clip, N = 8) { const out = []; for (let i = 0; i < N; i++) out.push(clip.loop ? (i * clip.dur) / N : (i * clip.dur) / (N - 1)); return out; }
function camFor(rig, poses, az, el, aspect = 1, margin = 0.1) { let pts = []; for (const p of poses) pts = pts.concat(subs(R.pointsOf(RG.rasterParts(rig, p)), 6)); return R.fitCamera(pts, az, el, 24, aspect, margin); }
const mkShadow = (sh) => R.shadowDisc(0, 0, sh[0], sh[1], 0.02, 0.2);
async function renderPose(rig, pose, cam, size, sh, ss = SS) { const parts = RG.rasterParts(rig, pose); if (sh) parts.push(mkShadow(sh)); return R.renderPNG({ parts, eye: cam.eye, target: cam.target, fov: cam.fov, W: size, H: size, ss, outline: 1.3 }); }
async function grid(imgs, cols, cell, rows) { const rr = rows || Math.ceil(imgs.length / cols); return sharp({ create: { width: cols * cell, height: rr * cell, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(await Promise.all(imgs.map(async (b, i) => ({ input: await sharp(b).resize(cell, cell).png().toBuffer(), left: (i % cols) * cell, top: Math.floor(i / cols) * cell })))).png().toBuffer(); }

const RUNTIME = `--!strict
-- Ragdoll Crash Lab - ProceduralAnimator (generated, UNTESTED in Studio).
-- Plays the pose data in RCL_AnimationData by writing Motor6D.Transform every frame. No asset upload needed.
-- Usage (LocalScript or Script):
--   local Data = require(path.to.RCL_AnimationData)
--   local Animator = require(path.to.RCL_ProceduralAnimator)
--   local a = Animator.new(workspace.RCL_Guardian_Rig, Data.Guardian)
--   a:Play("Searching")
-- The rig must have Motor6Ds whose Part1.Name equals the bone name (the supplied .rbxmx rigs do).
local RunService = game:GetService("RunService")
local ZERO = {0, 0, 0, 0, 0, 0}
local Animator = {}
Animator.__index = Animator

function Animator.new(rig: Model, clips: {[string]: any})
	local self = setmetatable({}, Animator)
	self.motors = {} :: {[string]: Motor6D}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 then self.motors[d.Part1.Name] = d end
	end
	self.clips = clips; self.current = nil; self.time = 0; self.speed = 1; self.finished = false; self.conn = nil
	return self
end

function Animator:Play(name: string, speed: number?)
	local clip = self.clips[name]
	assert(clip, "RCL: unknown clip " .. name)
	self.current = clip; self.time = 0; self.speed = speed or 1; self.finished = false
	if not self.conn then self.conn = RunService.Heartbeat:Connect(function(dt) self:_step(dt) end) end
end

function Animator:Stop()
	if self.conn then self.conn:Disconnect(); self.conn = nil end
	self.current = nil
	for _, m in pairs(self.motors) do m.Transform = CFrame.identity end
end

function Animator:_step(dt: number)
	local clip = self.current
	if not clip then return end
	self.time += dt * self.speed
	local t = self.time
	if t >= clip.duration then
		if clip.loop then t = t % clip.duration else t = clip.duration; self.finished = true end
	end
	local keys = clip.keys
	local a, b = keys[1], keys[#keys]
	for i = 1, #keys - 1 do
		if t >= keys[i].t and t <= keys[i + 1].t then a = keys[i]; b = keys[i + 1]; break end
	end
	local span = b.t - a.t
	local u = if span > 0 then (t - a.t) / span else 0
	for bone, motor in pairs(self.motors) do
		local pa, pb = a.p[bone], b.p[bone]
		if not pa and not pb then
			motor.Transform = CFrame.identity
		else
			pa = pa or ZERO; pb = pb or ZERO
			local function L(i: number) return pa[i] + (pb[i] - pa[i]) * u end
			motor.Transform = CFrame.new(L(4), L(5), L(6)) * CFrame.Angles(math.rad(L(1)), math.rad(L(2)), math.rad(L(3)))
		end
	end
end
return Animator
`;

module.exports = async function run(ctx) {
  const rigs = makeRigs(); ctx.rigs = rigs; const luaRigs = [];
  const clipInfo = [];
  for (const R0 of rigs) {
    const { key, rig } = R0; const dir = `rigs-and-animations/${key}`; const nm = `RCL_${key}`;
    const tris = rig.local.reduce((s, p) => s + p.idx.length / 3, 0);
    O.write(`${dir}/${nm}_Rig_Animated.glb`, writeGLB(RG.glbScene(rig, true)), { desc: `${R0.title}: rig hierarchy + named parts + ${rig.clips.length} node-animation clips (glTF animations: ${rig.clips.map((c) => c.name).join(', ')}). For Blender/glTF viewers; Roblox importer may ignore animation.`, kind: 'rig-glb', tris });
    O.write(`${dir}/${nm}_Rig_RestPose.glb`, writeGLB(RG.glbScene(rig, false)), { desc: `${R0.title}: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts).`, kind: 'rig-glb', tris });
    O.write(`${dir}/${nm}_Rig.rbxmx`, RG.rbxmx(rig), { desc: `${R0.title}: Roblox model (blockout Parts + Motor6D joints + AnimationController) with ${rig.clips.length} KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File.`, kind: 'rig-rbxmx' });
    O.write(`${dir}/${nm}_animations.json`, JSON.stringify(RG.jsonData(rig)), { desc: `${R0.title}: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest).`, kind: 'anim-json' });
    luaRigs.push(rig);
    rig.clips.forEach((c) => clipInfo.push({ rig: key, clip: c.name, dur: c.dur, loop: !!c.loop }));
  }
  O.write('rigs-and-animations/lua/RCL_AnimationData.lua', RG.luaData(luaRigs), { desc: 'Luau ModuleScript table of every clip for every rig (pose data for ProceduralAnimator).', kind: 'script' });
  O.write('rigs-and-animations/lua/RCL_ProceduralAnimator.lua', RUNTIME, { desc: 'Luau ModuleScript that plays the pose data by driving Motor6D.Transform (no upload needed; untested in Studio).', kind: 'script' });

  // ---------- preview frames ----------
  const overview = {}; const heroPng = {}; const heroPose = {};
  for (const R0 of rigs) {
    const { key, rig } = R0; const rows = [];
    // rig-wide camera for hero/pose images
    const allPoses = rig.clips.flatMap((c) => framesOf(c).map((t) => c.fn(t)));
    const camAll = camFor(rig, allPoses, R0.az, R0.el, 1, 0.08);
    for (const clip of rig.clips) {
      const times = framesOf(clip); const poses = times.map((t) => clip.fn(t)); const cam = camFor(rig, poses, R0.az, R0.el, 1, 0.08);
      const files = []; const imgs = [];
      for (let i = 0; i < times.length; i++) {
        const png = await renderPose(rig, poses[i], cam, FW, R0.shadow); imgs.push(png);
        const f = `animation-sheets/${key}/${clip.name}/RCL_${key}_${clip.name}_f${pad(i)}.png`; O.write(f, png, { desc: `Frame ${i} of ${clip.name} at t=${times[i].toFixed(3)}s`, kind: 'frame', dim: `${FW}x${FW} PNG (transparent)`, group: `animation-sheets/${key}/${clip.name}` }); files.push(f.split('/').pop());
      }
      const sheet = await grid(imgs, 4, FW, 2);
      const fps = clip.loop ? times.length / clip.dur : (times.length - 1) / clip.dur;
      O.write(`animation-sheets/${key}/RCL_${key}_${clip.name}_spritesheet.png`, sheet, { desc: `Sprite sheet (4x2, ${FW}px cells, row-major order f00..f07, transparent) for ${key}/${clip.name}`, kind: 'spritesheet', dim: `${FW * 4}x${FW * 2} PNG` });
      O.write(`animation-sheets/${key}/RCL_${key}_${clip.name}_spritesheet.json`, JSON.stringify({ rig: key, clip: clip.name, cell: [FW, FW], cols: 4, rows: 2, frameOrder: 'row-major, left to right then top to bottom', frames: times.map((t, i) => ({ index: i, timeSeconds: +t.toFixed(3), file: files[i] })), clipDurationSeconds: clip.dur, clipFps: 12, loop: !!clip.loop, loopPoint: clip.loop ? 'after frame 7 return to frame 0 (clip repeats every ' + clip.dur + 's)' : 'none - plays once and holds the last frame', suggestedSpriteFps: +fps.toFixed(2), priority: clip.priority }, null, 1), { desc: `Frame layout, timing, loop info for ${key}/${clip.name}`, kind: 'sheet-meta' });
      heroPose[key + '/' + clip.name] = clip.fn(clip.hero); heroPng[key + '/' + clip.name] = await renderPose(rig, clip.fn(clip.hero), camAll, 512, R0.shadow, 3);
      rows.push({ clip, times, imgs, fps });
    }
    overview[key] = rows;
    // labeled overview
    const cell = 170, lw = 250, rh = cell + 50, W = lw + cell * 8 + 20, H = 90 + rows.length * rh;
    let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="${W}" height="${H}" fill="#fbf1d6"/><text x="20" y="42" font-family="Fredoka" font-weight="700" font-size="32" fill="#0c3f4a">${esc(R0.title)} - animation preview frames (REFERENCE ONLY)</text><text x="20" y="70" font-family="Nunito" font-weight="700" font-size="16" fill="#12646e">Rendered from the rig data. 8 frames per clip, evenly spaced. Loop clips: frame 7 returns to frame 0. Keyframe data is 12 fps.</text>`;
    for (const [ri, r] of rows.entries()) {
      const y = 90 + ri * rh; svg += `<rect x="10" y="${y}" width="${W - 20}" height="${rh - 8}" rx="14" fill="#fff6dc" stroke="#0d3a44" stroke-width="2"/><text x="24" y="${y + 38}" font-family="Fredoka" font-weight="700" font-size="24" fill="#0c3f4a">${esc(r.clip.name)}</text><text x="24" y="${y + 64}" font-family="Nunito" font-weight="700" font-size="14" fill="#12646e">${r.clip.dur}s ${r.clip.loop ? 'LOOP' : 'ONE-SHOT'}</text><text x="24" y="${y + 84}" font-family="Nunito" font-weight="600" font-size="14" fill="#12646e">sheet fps ${r.fps.toFixed(1)}</text><text x="24" y="${y + 104}" font-family="Nunito" font-weight="600" font-size="14" fill="#12646e">priority ${r.clip.priority}</text>`;
      for (let i = 0; i < 8; i++) { const png = await sharp(r.imgs[i]).resize(cell, cell).png().toBuffer(); svg += `<image x="${lw + i * cell}" y="${y + 6}" width="${cell}" height="${cell}" href="${dataUri(png)}"/><text x="${lw + i * cell + cell / 2}" y="${y + cell + 26}" text-anchor="middle" font-family="Nunito" font-weight="800" font-size="14" fill="#0c3f4a">f${i}  ${r.times[i].toFixed(2)}s</text>`; }

    }
    O.write(`previews/animation/RCL_${key}_AnimationOverview.png`, svgPng(svg + '</svg>', W), { desc: `Labeled frame overview for all ${key} clips (reference image)`, kind: 'preview' });
  }
  // ---------- guardian extras ----------
  const gr = rigs[0]; const rest = {}; const baseCam = camFor(gr.rig, [rest], 0, 8, 1, 0.1); const dist = Math.hypot(...baseCam.eye.map((v, k) => v - baseCam.target[k]));
  const camAt = (az, el) => { const a = az * G.D2R, e = el * G.D2R; const d = [Math.sin(a) * Math.cos(e), Math.sin(e), -Math.cos(a) * Math.cos(e)]; return { eye: baseCam.target.map((v, k) => v + d[k] * dist), target: baseCam.target, fov: baseCam.fov }; };
  const views = [['Front', 0], ['Side', 90], ['Back', 180]]; const vp = [];
  for (const [n, az] of views) { const png = await renderPose(gr.rig, rest, camAt(az, 8), 640, gr.shadow, 3); vp.push(png); O.write(`animation-sheets/Guardian/model-views/RCL_Guardian_${n}.png`, png, { desc: `Mossback Lantern-Warden ${n.toLowerCase()} view (transparent)`, kind: 'model-view', dim: '640x640 PNG' }); }
  let ms = `<svg xmlns="http://www.w3.org/2000/svg" width="1980" height="860"><defs><pattern id="d" width="40" height="40" patternUnits="userSpaceOnUse"><path d="M40 0H0V40" fill="none" stroke="#0d3a44" stroke-opacity=".06"/></pattern></defs><rect width="1980" height="860" fill="#fbf1d6"/><rect width="1980" height="860" fill="url(#d)"/><text x="40" y="62" font-family="Fredoka" font-weight="700" font-size="44" fill="#0c3f4a">Mossback Lantern-Warden - model sheet</text><text x="40" y="96" font-family="Nunito" font-weight="700" font-size="20" fill="#12646e">Friendly-but-threatening reserve guardian. Rounded mossy stone body, fern-like antlers, ONE amber lantern eye. Original design. Reference render from the model data.</text>`;
  for (let i = 0; i < 3; i++) ms += `<rect x="${40 + i * 640}" y="130" width="620" height="680" rx="24" fill="#fff6dc" stroke="#0d3a44" stroke-width="3"/><image x="${50 + i * 640}" y="150" width="600" height="600" href="${dataUri(vp[i])}"/><text x="${350 + i * 640}" y="790" text-anchor="middle" font-family="Fredoka" font-weight="700" font-size="30" fill="#0c3f4a">${views[i][0].toUpperCase()}</text>`;
  O.write('previews/characters/RCL_Guardian_ModelSheet.png', svgPng(ms + '</svg>', 1980), { desc: 'Guardian model sheet: front, side, back (reference image)', kind: 'preview', dim: '1980x860 PNG' });
  // guardian pose PNGs + sprite sheet
  const gp = ['Searching', 'Detected', 'Chasing', 'NearCapture', 'Captured', 'CalmEscaped']; const gimgs = [];
  for (const n of gp) { const png = heroPng['Guardian/' + n]; gimgs.push(png); O.write(`animation-sheets/Guardian/poses/RCL_Guardian_Pose_${n}.png`, png, { desc: `Guardian key pose "${n}" (transparent, 512px)`, kind: 'pose', dim: '512x512 PNG (transparent)' }); }
  O.write('animation-sheets/Guardian/RCL_Guardian_PoseSheet_6poses.png', await grid(gimgs, 6, 512, 1), { desc: 'Guardian 6-pose sprite sheet (1 row, 512px cells, order: Searching, Detected, Chasing, NearCapture, Captured, CalmEscaped)', kind: 'spritesheet', dim: '3072x512 PNG' });
  O.write('animation-sheets/Guardian/RCL_Guardian_PoseSheet_6poses.json', JSON.stringify({ cell: [512, 512], cols: 6, rows: 1, order: gp, note: 'Key poses sampled from each clip (see rig clip hero times). Not an animation by itself.' }, null, 1), { desc: 'Layout of the guardian pose sheet', kind: 'sheet-meta' });
  let ps = `<svg xmlns="http://www.w3.org/2000/svg" width="2400" height="560"><rect width="2400" height="560" fill="#fbf1d6"/><text x="30" y="50" font-family="Fredoka" font-weight="700" font-size="36" fill="#0c3f4a">Guardian key poses (reference)</text>`;
  gp.forEach((n, i) => { ps += `<image x="${20 + i * 395}" y="70" width="380" height="380" href="${dataUri(gimgs[i])}"/><text x="${210 + i * 395}" y="480" text-anchor="middle" font-family="Fredoka" font-weight="700" font-size="26" fill="#0c3f4a">${i + 1}. ${n.replace(/([A-Z])/g, ' $1').trim()}</text><text x="${210 + i * 395}" y="512" text-anchor="middle" font-family="Nunito" font-weight="700" font-size="16" fill="#12646e">${['sweeping look', '"!" pops up', 'leaning run', 'arms reach', 'gentle scoop', 'relaxed wave'][i]}</text>`; });
  O.write('previews/characters/RCL_Guardian_PoseSheet_Labeled.png', svgPng(ps + '</svg>', 2400), { desc: 'Labeled guardian pose sheet (reference image)', kind: 'preview' });
  // pets idle
  const petNames = { Pet_Wicklow: 'Wicklow', Pet_Peg: 'Peg', Pet_Tuckle: 'Tuckle', Pet_Bounder: 'Bounder' };
  for (const [k, n] of Object.entries(petNames)) O.write(`animation-sheets/Pets/RCL_Pet_${n}_IdlePose.png`, heroPng[k + '/Idle'], { desc: `${n} idle pose (transparent 512px)`, kind: 'pose', dim: '512x512 PNG' });
  // egg designs (static)
  const eggRows = [];
  for (const kd of Object.keys(EGGS)) {
    const b = new G.Builder(); buildEgg(b, kd); const parts = b.parts.map((p, i) => R.toRaster(p, null, i)); parts.push(R.shadowDisc(0, 0, 1.6, 1.6, 0.02, 0.2));
    const cam = R.fitCamera(R.pointsOf(parts.slice(0, -1)), 20, 10, 24, 1, 0.12); const png = await R.renderPNG({ parts, eye: cam.eye, target: cam.target, fov: 24, W: 384, H: 384, ss: 3, outline: 1.3 });
    O.write(`animation-sheets/Eggs/designs/RCL_EggDesign_${kd}.png`, png, { desc: `Egg design ${kd} (transparent 384px)`, kind: 'pose', dim: '384x384 PNG' }); eggRows.push([kd, png]);
  }
  const er = rigs[2]; const eggCam = camFor(er.rig, ['PickupHop', 'CarriedGlow', 'BankToGate', 'Reveal', 'Open'].map((n) => { const c = er.rig.clips.find((x) => x.name === n); return c.fn(c.hero); }), 22, 12, 1, 0.1);
  const seq = [['1_Pickup', 'PickupHop', 0.38], ['2_CarriedNotBanked', 'CarriedGlow', 0.3], ['3_Banked', 'BankToGate', 1.8], ['4_HatchReveal', 'Reveal', 1.3]];
  for (const [n, cn, t] of seq) { const c = er.rig.clips.find((x) => x.name === cn); const png = await renderPose(er.rig, c.fn(t), eggCam, 384, er.shadow, 3); O.write(`animation-sheets/Eggs/sequence/RCL_EggSequence_${n}.png`, png, { desc: `Egg state "${n}" from clip ${cn} at t=${t}s (transparent 384px)`, kind: 'pose', dim: '384x384 PNG' }); }
  ctx.clipInfo = clipInfo;
};
