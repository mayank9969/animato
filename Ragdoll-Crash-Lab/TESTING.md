# TEST CHECKLIST — RAGDOLL CRASH LAB

Run these in Studio (Home → Test → *Start* with 2 players for section 5). Tick each box.

**Status: Studio playtesting has NOT been performed.** No Roblox Studio is available in the
authoring environment, so every box below is still unticked *on purpose* — leave one unticked
until you have seen it with your own eyes. What *was* verified outside Studio is in the last
section of this file, kept strictly separate so the two are never confused.

Not-audio note: the shipped place runs with `Config.Audio.enabled = false`, so it is **silent by
design** (no invented asset IDs). The voice tracks described in `README.md` belong to the
HyperFrames animatic, not to the place.

## -1. 3D models (needs Studio, do this first)
The meshes in `art/sculta/out/` are generated and numerically checked, but have **never been
imported into Studio**. Do this before judging how anything looks:
- [ ] Insert → Import 3D → `art/sculta/out/buster.glb` imports without warnings; the Model contains
      MeshParts named `torso`, `head`, `arm_l`, `arm_r`, `leg_l`, `leg_r`, `eye_l`, `eye_r`, `mouth`.
- [ ] The imported model stands upright, faces **away from** the camera at spawn (Roblox forward is −Z),
      and is about 8 studs tall / 5.6 studs wide — matching the Part rig.
- [ ] Materials import as the expected colours (yellow body, black bands, red bumper variant).
- [ ] `ModelImport.setMesh(...)` for Torso/Head/arms/legs, then launch: the mesh rides each rig part,
      the ragdoll still flops normally, and no part gains mass or collision (run the lane check in
      section 1: still 26 props, 1 Dummy, ≤24 debris).
- [ ] `buster-shocked` / `-happy` / `-cringe` differ visibly in the face at gameplay distance.

## 0. Boot
- [ ] Output shows no red errors from `CrashLabServer` or `CrashLabClient` after pressing Play.
- [ ] Workspace gets `CrashLabLanes/Lane1` (Static, Props, Dummy, Debris). You spawn on the yellow pad on the Control Deck, facing the course.
- [ ] Within ~10 s: the HUD shows LAUNCH! (green). (Without API access it first says LOADING… for ≈3 s, then the red TEMPORARY SESSION banner.)
- [ ] The blue launcher, Buster in front of the muzzle, yellow trajectory arc, crates (Crate Alley), pins, three pads, and the sign are visible from the spawn.

## 1. Ten repeated launches
For each of 10 runs (mix yaw −15/0/+15 and pitch 10–60, press RESET or wait for auto-reset):
- [ ] Buster leaves the barrel without catching on it; camera follows smoothly and stays on the result.
- [ ] Run ends 1.5–3 s after Buster stops (never mid-air); the result panel appears and `Coins` increases once.
- [ ] After reset: all 15 crates and 10 pins are back in their original places, sign intact, debris gone, a fresh Buster loaded, camera/controls back to normal (you can walk).
- [ ] In `Workspace.CrashLabLanes.Lane1`: `Debris` has ≤ 24 children, `Dummy` has exactly 1 model (`Buster`), `Props` has 26 children (15 crates, 10 pins, Sign) — after every reset.
- [ ] Default shot (yaw 0, pitch 25) hits crate stack A in at least 8 of 10 tries. First hit gives ≥ 20 coins (if not: adjust `Config.Launch.baseSpeed`, not the scoring).

## 2. Reset during flight
- [ ] Press RESET (or R) while Buster is in the air: toast "Run ended: N pts, +M coins" once, lane resets, camera/controls restored, **no second payout** (coins up by M only).
- [ ] Spam RESET and LAUNCH quickly: no errors, no duplicate dummies, no double coins.
- [ ] Die during a run (`Humanoid.Health = 0` in the command bar): after respawn you are back on the deck, the camera works, and the run still resolves once.

## 3. Scoring examples (cross-check HUD vs formula)
- [ ] Open BESTS / HELP: both examples read 350 pts = 35 coins and 1,160 pts = 116 coins.
- [ ] Do a run, then verify result panel: `floor(distance×2) + crates×50 + pins×100 + landing + sign` = SCORE, coins = ceil(SCORE/10).
- [ ] Optional unit test (Command bar, server context): `print(require(game.ReplicatedStorage.CrashLab.Scoring).compute(100,3,0,nil,false).total)` → 350; `compute(180,0,8,nil,false).total` → 1160.
- [ ] Same crate/pin never scores twice in one run (watch the "+50" popups).
- [ ] Landing bonus: only one of Bronze/Silver/Gold, only when resting on that pad. Breaking the sign adds 1,500 once and unlocks the Golden Hardhat (hat on avatar and on the next Buster).
- [ ] Upgrades: buy Heavy Spring tier 1 (20 coins) → launcher shows 3 coils, preview arc lengthens, speed text in the shop updates. Buy Rubber and Bearings tier 1 → Buster visibly gets red hands / skate wheels.

## 4. Upgrade purchases
- [ ] Not enough coins → grey button, server toast, nothing deducted. Double-click BUY with exact coins → bought once.
- [ ] Maxed upgrades show MAXED. Leaving and rejoining (published place, API enabled) restores coins/tiers/bests/hat.

## 5. Two independent lanes (Test → Clients and Servers → 2 players)
- [ ] Each player spawns at their own launcher (Lane1 at X=1000, Lane2 at X=1150).
- [ ] Player A launching/resetting does not move, break or reset anything in Player B's lane or camera.
- [ ] Both launching simultaneously: no cross-lane collisions, each gets their own coins and result.
- [ ] Player B leaves: `Lane2` disappears from Workspace; a new player gets Lane2 again.
- [ ] A 5th player (set Maximum Players above 4 to test) is kicked with the "CRASHYARD is full" message.

## 6. Mobile / touch (Device Emulator: a phone, then a tablet)
- [ ] All buttons ≥ ~48 px effective, readable text, no overlap with the thumbstick or jump button.
- [ ] Tap and hold ◀ ▶ ▼ ▲ adjusts yaw/pitch with the limits −15…+15° and 10…60°; LAUNCH! and RESET work by tap.
- [ ] Shop and bests panels fit the screen; close buttons work.
- [ ] Controls are re-enabled after the run resets.

## 7. Save failure
- [ ] Studio with API access **disabled** (or an unpublished place): after ≈3 s the red TEMPORARY SESSION banner appears; you can still play and buy; Output has the warning; nothing is written.
- [ ] With API access enabled but `Config.Data.storeName` temporarily set to a name containing a DataStore error (or simulate `GetAsync` failure): same banner, and on leaving no save is attempted (no `UpdateAsync` in logs) — saved progress stays intact.
- [ ] Normal mode: play, leave, rejoin → progress restored; `BindToClose` saves when stopping the server.

## 8. Edge cases
- [ ] Launch at yaw ±15 / pitch 60 → Buster may bounce off walls or leave the arena: run still ends (bounds or timeout ≤ 22 s) and resets cleanly.
- [ ] Sign: with tier-3 upgrades, at least one setup reaches and breaks it (if never: raise `Physics.ground` bounce / lower friction or `Props.signBreakSpeed`).
- [ ] Nothing stays Scriptable: after every state `Workspace.CurrentCamera.CameraType` is `Custom` in Ready.

---

## What was checked in the authoring sandbox (no Studio)
| Check | Result |
|---|---|
| `luau-analyze --mode=nonstrict` on all 19 Lua files | 0 syntax errors |
| `Scoring.lua` + presentation unit tests (Luau runtime, stubs) | **55 assertions pass, 0 fail** (`node tools/run-scoring-tests.mjs`) |
| API member names vs Roblox API dump | all found (Part.Shape is on `Part`, used correctly) |
| Default-shot ballistics (Node arithmetic) | torso height ≈5.6 at d=70, first ground contact ≈76 |
| `.rbxlx` well-formed XML + hierarchy | yes |
| `.rbxlx` embedded `Source` vs `src/` | 19/19 byte-identical |
| Animatic (HyperFrames) render | `hyperframes check` passes; 528 frames @24fps encoded to MP4 |
| 3D models (Sculta) | 7 models, every part watertight; `.glb` orientation + scale re-verified against `DummyBuilder.lua` |
| **Studio play-testing of any kind** | **NOT DONE** |
