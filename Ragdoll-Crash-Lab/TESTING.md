# TEST CHECKLIST — RAGDOLL CRASH LAB

Run these in Studio (Home → Test → *Start* with 2 players for section 5). Tick each box.

**Status: Studio playtesting has NOT been performed.** No Roblox Studio is available in the
authoring environment, so every box below is still unticked *on purpose* — leave one unticked
until you have seen it with your own eyes. What *was* verified outside Studio is in the last
section of this file, kept strictly separate so the two are never confused.

Audio note: every sound effect now exists as a real, project-owned `.ogg` in `assets/audio/`,
synthesised from code by `tools/gen-audio.mjs`. A published place still cannot read those files,
so the place ships **silent** until they are uploaded and their ids are pasted into
`Config.Audio.sfx` (see section 9). No asset id has been invented anywhere. The voice tracks
described in `README.md` belong to the HyperFrames animatic, not to the place.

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
For each of 10 runs (mix direction −15/0/+15 and angle 10–60; each run now ends on YOUR Try Again or Reset Run):
- [ ] Buster leaves the barrel without catching on it; camera follows smoothly and stays on the result.
- [ ] Run ends 1.5–3 s after Buster stops (never mid-air); the result panel appears and `Coins` increases once.
- [ ] **Leave the result panel open for 30 s: it must NOT disappear.** Nothing resets until you press Try Again / Reset Run.
- [ ] After reset: all 15 crates and 10 pins are back in their original places, sign intact, debris gone, a fresh Buster loaded, camera/controls back to normal (you can walk).
- [ ] In `Workspace.CrashLabLanes.Lane1`: `Debris` has ≤ 24 children, `Dummy` has exactly 1 model (`Buster`), `Props` has 26 children (15 crates, 10 pins, Sign) — after every reset.
- [ ] Default shot (yaw 0, pitch 25) hits crate stack A in at least 8 of 10 tries. First hit gives ≥ 20 coins (if not: adjust `Config.Launch.baseSpeed`, not the scoring).

## 2. Reset during flight
- [ ] Press RESET (or R) while Buster is in the air: toast "Run ended: N pts, +M coins" once, lane resets, camera/controls restored, **no second payout** (coins up by M only).
- [ ] Spam RESET and LAUNCH quickly: no errors, no duplicate dummies, no double coins.
- [ ] Die during a run (`Humanoid.Health = 0` in the command bar): after respawn you are back on the deck, the camera works, and the run still resolves once.

## 2b. Camera (new in this pass)
- [ ] On Ready the camera is an elevated three-quarter view **behind** the launcher: you can see the barrel, the loaded Buster and the first crate stack, with the horizon level and the road running away from you.
- [ ] The view persists: wait, open/close the shop, press Reset Run, respawn (reset character in the command bar), and let an upgrade rebuild Buster. It must not fall back to the default camera or drop to the floor.
- [ ] `Workspace.CurrentCamera.CameraType` is `Scriptable` while ready/flying. No second camera fights it (no jitter).
- [ ] Launch at direction -15, 0 and +15: Buster stays framed for the whole flight and the camera never enters the road, a wall or a sign.
- [ ] After landing, the chase view HOLDS while the result card is up (it does not snap back before you press Try Again).
- [ ] Turn on Reduced Motion in Records & Help: impacts must not shake the camera at all.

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
- [ ] All buttons ≥ ~44 px effective, readable text, no overlap with the thumbstick or jump button.
- [ ] Tap and hold - / + on DIRECTION and ANGLE; limits stay -15...+15 deg and 10...60 deg. Launch Buster and Reset Run work by tap.
- [ ] Shop and Records & Help fit the screen **including their contents** (every upgrade row and the BUY button are reachable); the ASCII "X" closes them.
- [ ] Controls are re-enabled after the run resolves.

## 6b. HUD at the four required viewports (Studio: Test > Device Emulator, or resize the window)
- [ ] **1920x1080, 1366x768, 1024x768, 390x844**: nothing is clipped at the right or bottom edge.
- [ ] Left/right margins look even; no panel overlaps another (stats vs menu, aim panel vs action cluster, result card vs header).
- [ ] Coins, live score and distance stay on screen **during flight**.
- [ ] Aim rows read DIRECTION / ANGLE (not YAW / PITCH) and values read e.g. "25 deg".
- [ ] Buttons read Launch Buster / Reset Run / Try Again / Upgrades / Records & Help.

## 7. Save failure
- [ ] Studio with API access **disabled** (or an unpublished place): the temporary-session explanation appears **once**, then collapses to a small "Not saving" badge after ~10 s. It must not reopen on later updates. Tapping the badge re-opens it by choice.
- [ ] The text never claims progress was saved while in temporary mode.
- [ ] You can still play and buy; Output has the warning; nothing is written.
- [ ] With API access enabled but `Config.Data.storeName` temporarily set to a name containing a DataStore error (or simulate `GetAsync` failure): same banner, and on leaving no save is attempted (no `UpdateAsync` in logs) — saved progress stays intact.
- [ ] Normal mode: play, leave, rejoin → progress restored; `BindToClose` saves when stopping the server.

## 8. Edge cases
- [ ] Launch at yaw ±15 / pitch 60 → Buster may bounce off walls or leave the arena: run still ends (bounds or timeout ≤ 22 s) and resets cleanly.
- [ ] Sign: with tier-3 upgrades, at least one setup reaches and breaks it (if never: raise `Physics.ground` bounce / lower friction or `Props.signBreakSpeed`).
- [ ] Nothing stays Scriptable: after every state `Workspace.CurrentCamera.CameraType` is `Custom` in Ready.

---

## 9. Sound (new in this pass)

The place is silent until step 1-3 below are done. That is deliberate and the HUD says so.

- [ ] `node tools/gen-audio.mjs` writes 12 `.ogg` files into `assets/audio/` (plus
      `audition-all.ogg`, one file with every cue in a row — listen to that first).
- [ ] Upload the `.ogg` files (Studio: **Asset Manager → Audio**, or your own upload tool).
      Each upload returns an asset id.
- [ ] Paste each id into `Config.Audio.sfx` in `src/ReplicatedStorage/CrashLab/Config.lua`
      (the key comments name the file each one expects), then set `Config.Audio.enabled = true`.
      Both `"rbxassetid://1234"` and a bare `"1234"` are accepted.
- [ ] Run `node tools/build-rbxlx.mjs` and re-open the place.
- [ ] **Cannon blast** fires on Launch, from the muzzle, not from the camera.
- [ ] A short pressure **hiss** precedes the blast.
- [ ] **Crate** hit / **pin** hit / **sign** shatter each sound different (they are deliberately
      far apart spectrally; `node tools/gen-audio.mjs --verify` proves it).
- [ ] The dummy **whistles** while airborne and goes quiet once he is slow; the whistle stops on
      the result and on Try Again — it must never be left running.
- [ ] **Body thud** on landing, then the reward cues: **coin tick** (any scoring run),
      **good shot** (first scoring impact), **new best** (record), **upgrade** (purchase).
- [ ] A run that scores nothing gets the soft miss thud and **no** triumphant cue.
- [ ] Every button clicks. Mashing Launch does not stack the blast.
- [ ] Records & Help → the sound line reports the truth ("Sound: off (12/12 effects need
      upload)" before step 3) and **SOUND: MUTED** silences everything already playing.
- [ ] Reduced motion trims the loudest transients the same way it trims camera shake.
- [ ] With two players, one player's hits are audible to both but positioned at the impact.

**If a cue is silent after step 3:** the id is wrong, the asset is not shared/permitted, or the
key does not match a cue name in `Sfx.lua` (`Sfx.status()` lists exactly which cues have no id).
Silence is always the fallback — a missing id never falls back to a guessed asset.

## What was checked in the authoring sandbox (no Studio)
| Check | Result |
|---|---|
| `luau-analyze --mode=nonstrict` on all 21 Lua files | 0 syntax errors |
| Scoring + presentation + retry + camera + layout + audio tests (Luau runtime, stubs) | **231 assertions pass, 0 fail** (`node tools/run-scoring-tests.mjs`) |
| Audio engine (55 assertions against the real `Sfx.lua` + `Config.lua`) | silent when unconfigured, normalises both id spellings, rejects malformed ids, drops a repeat inside 45 ms, caps live sounds at 12, a loud cue evicts a quiet one at the cap, survives a throwing `Instance.new`, mute works on already-playing sound |
| Sound files are real and distinct | 12 generated `.ogg`, peak -1.5 dBFS, no duplicates; the closest spectral pair is 0.234 apart against a 0.20 floor (`node tools/gen-audio.mjs --verify`) - this caught a genuine bug where the cannon and the body-fall measured 0.045 apart |
| Whistle loop point | seam step 0.212 vs 0.226 largest internal step -> seamless, no click |
| Retry/single-payout tests against the real `RunController` | 13 assertions: no auto-reset, aim preserved, repeated reset safe, failed reset recovers |
| Layout maths at 1920x1080 / 1366x768 / 1024x768 / 390x844 / 844x390 / 320x568 | every panel inside the usable rect, no overlaps, text >= 12 px |
| Camera placement maths (lane-space, forward = -Z) | camera trails behind Buster, clamps the right way, never under the road |
| Playtest example 199 studs + 3 pins | 698 pts / 70 coins still reproduces |
| API member names vs Roblox API dump | all found (Part.Shape is on `Part`, used correctly) |
| Default-shot ballistics (Node arithmetic) | torso height ≈5.6 at d=70, first ground contact ≈76 |
| `.rbxlx` well-formed XML + hierarchy | yes |
| `.rbxlx` embedded `Source` vs `src/` | 21/21 byte-identical; `public/` copy identical |
| **Sound actually audible in-game** | **NOT VERIFIED - needs upload + a Studio playtest** |
| Animatic (HyperFrames) render | `hyperframes check` passes; 528 frames @24fps encoded to MP4 |
| 3D models (Sculta) | 7 models, every part watertight; `.glb` orientation + scale re-verified against `DummyBuilder.lua` |
| **Studio play-testing of any kind** | **NOT DONE** |
