# TEST CHECKLIST — RAGDOLL CRASH LAB

Run these in Studio (Home → Test → *Start* with 2 players for section 5). Tick each box.

**Status: the first real Studio Play session happened and FAILED to boot.** It reported two
startup errors, both now fixed and covered by regression tests (see section 0):

| Studio Output | Cause | Status |
|---|---|---|
| `CourseBuilder:62: invalid argument #1 to 'lookAt' (Vector3 expected, got CFrame)` in `buildZoneBoard` -> `buildStatic` -> `LaneService.assign` -> `Main.onPlayerAdded` | `at()` returns a **CFrame** and it was passed straight into `CFrame.lookAt`, which needs positions. The whole lane build aborted, so no lane, spawn, launcher, Buster or target was ever created | **FIXED** - world position extracted with `.Position`; facing recomputed and asserted |
| `UI:787: attempt to call a nil value` in `layoutStats` -> `applyLayout` -> `UI.create` | `px(...)` was only ever defined as `ui.px` (a table field); the layout functions called it as a bare local, and `rect.font` was fine. `layoutStats` ran first, so it died there | **FIXED** - a real local `px` exists now; every layout function uses `rect.font`/`rect.px` consistently |
| **Not yet reported by Studio, found while writing the regression tests:** `ui.setShopHint(...)` was called from `setSnapshot()` but never defined | would have raised `attempt to call a nil value` the instant the first state snapshot reached the client - i.e. immediately after the two fixes above, so the HUD would still have died | **FIXED** - `ui.setShopHint` now sets/clears the shop footer line |

All three fixes were verified the same way: by reintroducing the original code and confirming the new
tests reproduce the exact Studio messages (`invalid argument #1 to 'lookAt' (Vector3 expected, got
CFrame)`, `attempt to call a nil value` from `UI.create`, and the same from `setSnapshot`).

**Studio verification history.** The place boots, and one full session was played and recorded before
this pass: run 1 = 86.8 studs / 5 crates / 423 pts / 43 coins, the result card stayed up for 30 s with
no second payout, Try Again reset the course and kept the coins, Heavy Spring took 43 -> 23 coins and
showed tier 1, run 2 = 131.7 studs / 263 pts / 27 coins, a mid-flight reset returned to Ready, and
repeated resets awarded nothing. **Those numbers are the baseline this pass must not change.**

**Studio session at 4cfdc9e (real play, reported by the owner):** walking and jumping work; the shop
cards fit inside the modal and its X is visible; Direction, Angle and Power are all visible; no
startup crashes. **Two failures:** pressing E near the launcher did not enter aiming (and Launch
stayed unavailable), and the aiming controls stayed on screen while exploring. Both are fixed in
this pass and both are now covered by tests that reproduce the exact symptom. Movement, shop layout,
physics, scoring, upgrades and manual retry were confirmed working and were not touched.

The movement / shop-layout / angle-button / truncation pass has **NOT been played in Studio yet.**
Everything ticked as automated below is headless; the items in sections 1-2d and 6-6c are what still
needs eyes on it. Do not mark them done from the test output alone.

**This polish pass (three scoped fixes) has NOT been played in Studio at all** -- Studio is not
available in the authoring sandbox. The three fixes are: the aiming camera pointing downrange
instead of back at the launcher (2b), two launch buttons shown at once while aiming (2c), and the
exploring instruction drawn on top of the save badge (2d). Each one has a regression test that fails
if the fix is reverted, and each one still needs a real pair of eyes. Nothing that was confirmed
working in the `4cfdc9e` and `ca04aad` sessions was modified: walking, jumping, launcher entry,
scoring, upgrades, retry, and the flight camera are untouched.

Audio note: every sound effect now exists as a real, project-owned `.ogg` in `assets/audio/`,
synthesised from code by `tools/gen-audio.mjs`. A published place still cannot read those files,
so the place ships **silent** until they are uploaded and their ids are pasted into
`Config.Audio.sfx` (see section 9). No asset id has been invented anywhere. The voice tracks
described in `README.md` belong to the HyperFrames animatic, not to the place.

## 0a. THIS PASS - the startup regression (read this first)

The owner ran a real Studio Play session on `19b738e` and the game **failed to start properly**.
Two errors in the client took it down. Both are fixed here, and both now have regression tests that
reproduce the exact Studio message when the fix is reverted.

| Studio Output | Cause | Status |
|---|---|---|
| `TouchCancelled is not a valid member of UserInputService` at `init.client.lua:921` | `UserInputService.TouchCancelled:Connect(...)` - there is **no such event** in Roblox, and no deprecated alias for it. Indexing it throws at load time. That line sat ~170 lines before the end of the script, so everything after it never ran: the launcher-zone watcher (hence **no "Use Launcher" prompt**), the E key handler (hence **E did nothing**), and `remotes.ClientReady:FireServer()` on the final line | **FIXED** - replaced with documented APIs only; cancellation is detected via `UserInputState.Cancel` inside `InputEnded`, plus `WindowFocusReleased` and `GuiService.MenuOpened`. Verified against the official Roblox API dump |
| `Attempt to connect failed: Passed value is not a function` at `UI.lua:2416` | `GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyLayout)` - `applyLayout` is not a local in that scope (it was renamed to `applyLayoutNow` during a refactor), so it resolved to a nil **global**. The call was also wrapped in a `pcall`, which is how it failed silently for a whole release | **FIXED** - connects `applyLayoutNow`; the `pcall` now warns instead of swallowing |

A **third bug was found by the new boot test while fixing the first two**, and it would have
crashed the client just as hard: the gesture-cleanup code I added called `GuiService.MenuOpened`, but
`GuiService` was never fetched with `game:GetService` in the client script -- Roblox does not expose it
as a bare global. It is now declared alongside the other services. This is exactly the value of a
harness that validates member access instead of one that accepts everything.

**Why the 1106-assertion suite did not catch either one.** The unit suites stubbed `Enum` as
`setmetatable({}, {__index = ...})`, which answers **every** key with a plausible string. A missed or
invented member is invisible to a stub that accepts everything. Two new checks close that hole:

* `tools/check-roblox-api.mjs` validates every service event, property and Enum item in `src/`
  against `tools/roblox-api-index.json`, which is generated from the **official Roblox API dump** and
  pinned in the repo. It also flags `:Connect(name)` where `name` is never defined in the file.
* The new **BOOT ORDER** suite runs the **real** `init.client.lua` and the **real** client modules
  against an environment whose service members come from that same index, so an invented API raises
  exactly as in Studio. It asserts the script reaches launcher setup and fires `ClientReady`.

Both are verified by reverting each fix and watching the suites reproduce the Studio errors.

### What is VERIFIED (headless, this pass)

| Check | Result |
|---|---|
| The real client script loads and runs to completion | **verified** - and the original bug reproduces the exact Studio error when reintroduced |
| `ClientReady` fires exactly once | **verified** |
| Launcher-zone watcher binds, resolving `Lane -> Static -> ControlDeck -> LauncherZone` | **verified** |
| State and RunEvent subscriptions are reached | **verified** |
| Keyboard and touch/pointer input are bound | **verified** |
| An interrupted touch (`UserInputState.Cancel`) is handled without error | **verified** by driving the real handler |
| A missing launcher zone, unconfigured music and a throwing cosmetic do not stop startup | **verified** |
| No invalid Roblox API anywhere in `src/` | **verified** - 26 files against the API dump |
| Layout hook connects a real function | **verified** |

### What is still PENDING (needs Studio - NOT claimed)

Every item in the required Studio sequence below is **unverified**. The place builds and its embedded
scripts are byte-identical to `src/`, but that is not a playtest:

- [ ] **PENDING** Fresh Play with no startup script errors in Output
- [ ] **PENDING** Walk / jump
- [ ] **PENDING** Approach the launcher: "Use Launcher" appears
- [ ] **PENDING** Enter aiming via E **and** via the on-screen button
- [ ] **PENDING** Adjust Direction, Angle and Power
- [ ] **PENDING** Launch, and verify the score/coin payout
- [ ] **PENDING** Leave the results card open 30 s with no input
- [ ] **PENDING** Retry
- [ ] **PENDING** Exit and walk again
- [ ] **PENDING** Open/close shop, then launch
- [ ] **PENDING** Reset during flight
- [ ] **PENDING** Inspect client + server Output for the whole session

### Audio: still silently unconfigured, and that is stated rather than hidden

`Config.Audio.music.id` is `""` and every `Config.Audio.sfx` id is empty. The repo contains the
generated `.ogg` files, but **a file in the repository is not a usable Roblox asset**. Until each
file is uploaded and its id pasted in, the place ships silent. The boot suite asserts that an
unconfigured id produces an explicit warning and starts **no** music tick, so "no music" can never
be mistaken for "music is working".

The exact mapping to fill in. Note the two different shapes: `sfx` entries are **plain strings**, and
music is a table with an `id` field, and `Config.Audio.enabled` is a **master switch that is currently
`false`**. Turning the switch on without ids just runs the code down its "missing" path, so set the
ids first, then the switch.

| Config field | File to upload (`assets/audio/`) | Set it to |
|---|---|---|
| `Config.Audio.enabled` | - | `true` once the ids below are filled in |
| `Config.Audio.music.id` | `music.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.launch` | `blast.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.hiss` | `hiss.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.crateHit` | `crate.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.pinHit` | `pin.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.signBreak` | `sign.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.bodyFall` | `thud.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.landing` | `thud.ogg` | `"rbxassetid://<id>"` (same file, different mix) |
| `Config.Audio.sfx.streamerFly` | `whistle.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.coinTally` | `coins.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.missThud` | `thud.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.uiClick` | `click.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.goodShot` | `good.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.upgrade` | `upgrade.ogg` | `"rbxassetid://<id>"` |
| `Config.Audio.sfx.newBest` | `best.ogg` | `"rbxassetid://<id>"` |

`audition-all.ogg` is a review aid for listening to every effect back to back; it is not used by the
game. Upload via Roblox **Creator Dashboard -> Development Items -> Audio**, using an account that owns
the experience (audio permissions follow ownership). **No id has been invented anywhere in this
repository**, and none will be. If upload tooling is unavailable, all of B, C and D stay pending --
which is the current state.

| Stage | Status |
|---|---|
| A. Original audio exists in the repo, generated from code | **done** |
| B. Uploaded to Roblox as assets | **PENDING** - needs an owner account with upload rights |
| C. Ids pasted into `Config.Audio` | **PENDING** |
| D. Heard in a real session | **PENDING** |

### Remaining issues (concise)

1. **Nothing has been played in Studio since these fixes.** The two startup errors are fixed and
   proven fixed headlessly, but "the script now reaches the launcher watcher" is not the same as "the
   prompt appeared and E worked". The whole Studio sequence above is pending.
2. **No audio is configured.** All `Config.Audio` ids are `""` and `enabled = false`. The place is
   silent by design until an owner uploads the `.ogg` files and pastes the ids. B/C/D pending.
3. **Multiplayer is unproven.** Lane isolation is unit-tested, but no two real clients have run this
   build. Do not treat the scoreboard or lane churn as verified.
4. **Mobile is unproven on hardware.** Gesture ownership and the Power slider are tested against the
   arbiter; no phone or emulator has run it.
5. **Cosmetics are unproven in-engine.** The variants build and satisfy their contract headlessly
   (massless, non-colliding, welded, rig untouched, scoring never sees them), but Sculta sources and
   unit tests do not prove they look right on a real Buster.
6. **`applyLayoutNow` is still only reachable through a `pcall`.** If `TopbarInset` ever stops
   existing the relayout silently degrades to viewport-only. It now warns instead of dying, which is
   the right trade, but the warning is worth watching for in Output.

### Feature checks requested, and what could actually be done

| Feature | Headless | Real Studio |
|---|---|---|
| Reward tiers use server-owned values (50/75/100), mixed tiers sum correctly, each target pays once | **verified** in the suite | **PENDING** |
| Actual awarded points shown in hit feedback and results | asserted structurally | **PENDING** by eye |
| Mobile drag aim + Power slider; UI touches do not rotate camera | asserted against the arbiter | **PENDING** - no phone, no emulator |
| Touch ownership, interruption, focus-loss cleanup | **verified** headless (incl. the new cancel path) | **PENDING** |
| Portrait / landscape layouts | layout maths at six viewports | **PENDING** |
| Multiplayer: separate lanes/targets/dummies/wallets, reset one while another flies, cleanup on leave, scoreboard | lane allocator tested headless | **PENDING** - needs 2 real clients |
| Cosmetics: selection works, variants appear, massless/non-colliding, no physics or reward change | **verified** per variant | **PENDING** in-engine |

**Multiclient is not a mocked-player test.** Mocked player tables do not prove lane isolation; only
two real clients do. That remains pending.

## 0. Boot (run this FIRST, it is what failed last time)

- [ ] Press Play. The Output window must contain **no red error lines**. Both startup failures were
      reported there as ordinary errors, not crashes, so check Output rather than looking for a
      crash.
- [ ] `CrashLabLanes/Lane1` exists with `Static`, `Props`, `Dummy` and `Debris` children.
- [ ] The road, side walls, launcher with its barrel, and the player spawn are all visible.
- [ ] The HUD is fully drawn: coins / score / distance card at the top, both menu buttons,
      Launch Buster + Reset Run, and the aim panel.
- [ ] Nothing says "infinite yield" or "attempt to index nil".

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

- [ ] You spawn on the yellow pad on the Control Deck, facing the course.
- [ ] Within ~10 s the HUD shows Launch Buster (green). (Without API access it first says
      LOADING... for ~3 s, then the amber temporary-session banner.)
- [ ] The blue launcher, Buster in front of the muzzle, yellow trajectory beads with the separate
      red PREDICTED LANDING marker, crates, pins, three pads and the final sign are all visible
      from the spawn, and no roadside sign covers a target.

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

## 2a. Movement and camera state flow (REWRITTEN in this pass - read this first)

The previous build was not "movement disabled". Movement was enabled the whole time and never
touched; `CameraRig.ready()` forced `CameraType = Scriptable` and re-bound the camera **every frame**,
so there was no mouse-look and no third-person camera. You could walk, you just could not see. The
camera is now owned by an explicit state:

| State | Camera | Movement | UI |
|---|---|---|---|
| **READY / EXPLORING** | Roblox `Custom` (normal third-person) | normal WASD + jump | "Use Launcher" prompt when standing on the deck |
| **READY / AIMING** | elevated three-quarter (`Scriptable`) | **free - you can walk** | Direction, Angle, **Power**, Launch, Exit |
| **FLYING** | chase (`Scriptable`) | held | live score + distance |
| **RESOLVED** | chase held until you act | held | result card + its own Try Again |

- [ ] Spawn on the control deck. Walk with WASD / left stick. Move the mouse (or right stick) and the
      camera orbits normally. Jump with Space / A. **This is the headline fix - confirm it first.**
- [ ] Walk into the launcher: the "Use Launcher" prompt appears and disappears as you move in and out.
      Press **E** or click/tap **Use Launcher**. You enter the aiming view and cannot walk away.
- [ ] While aiming, the on-screen **Direction -/+, Angle -/+ and Power -/+** buttons all move their
      value. Q/E (direction), Z/X (angle) and [ ] (power) work on a keyboard.
- [ ] **Drag to aim**: with the launcher open, drag the mouse (or your finger) across the screen. The
      barrel follows - horizontal drag changes DIRECTION, vertical drag changes ANGLE. This is the
      main aiming method; the buttons are the alternative.
- [ ] **Drag past the angle limit**: keep dragging up or down once the angle is at 10 or 60 degrees.
      The leftover drag turns into POWER, so a longer drag is a stronger shot.
- [ ] **Free movement while aiming**: you can walk around while the launcher panel is open. Walk far
      enough away (about 1.2 s clear of the deck) and it drops back to normal walking on its own -
      the framed camera is pinned to the launcher, so it never follows you to the far end of the map.
- [ ] **Power changes reach, not points**: fire the same direction/angle at low power and high power.
      The shot lands noticeably shorter/longer (about 35 studs apart at the default angle) but a crate
      is worth the same either way. Best scores stay comparable.
- [ ] Press **Exit Launcher** (or Escape): you are back to normal walking with the normal camera.
      **Exiting must never launch Buster**, and entering must not either.
- [ ] Re-enter, press **Launch Buster**. Buster leaves the barrel, the chase camera follows his torso,
      and you cannot wander into the lane while he flies.
- [ ] Let it resolve. The result card stays up. Press **Try Again**: you return to the **aiming** view
      with the **same direction and angle** you had, not to walking.
- [ ] Press **Exit Launcher** after a retry: you can walk again, and nothing is paid twice.
- [ ] Walk at the lane. A waist-high railing stops you a few studs downrange of the muzzle; the
      invisible wall behind it holds even if you jump. You cannot enter an active projectile lane.
- [ ] Die while exploring (command bar: `game.Players.LocalPlayer.Character.Humanoid.Health = 0`):
      after respawn you are walking with a working camera. **Never stuck in a Scriptable camera.**
- [ ] Die while aiming: same result - you come back walking, not frozen.
- [ ] Reset Run while aiming and while flying: both return to a usable state with the camera restored.
- [ ] Check Output for new red errors during all of the above.

## 2a-ii. Launcher entry and exploring/aiming visibility (FIXED in this pass - test FIRST)

Two things were wrong and both are now covered by tests that fail if the fix is reverted.

**Why E did nothing.** The client looked for the trigger at `lane.ControlDeck`, but CourseBuilder
creates it at `lane.Static.ControlDeck`. The lookup never matched, so the proximity flag was
permanently false, the "Use Launcher" prompt never appeared, and the E key was gated shut.
Compounding it, the retry loop treated "nil == nil" as "unchanged" and returned early, so the very
first check (before the lane replicated) skipped setup. Fixed: resolve `Static` first, re-resolve on
a real part rather than nil, retry with backoff while the zone is absent, disconnect and rebind when
the zone is destroyed or replaced, and clear proximity state when there is no valid zone.

**Why the aim controls leaked.** `applyLayout()` decided `aim.Visible` from "are we flying?" only,
ignoring `launcherMode`. So every relayout -- a resize, a snapshot, opening a modal -- turned the
panel back on while walking. Fixed: both `setState()` and `applyLayout()` now call one shared
predicate, `ui.aimVisible(state)`, so a layout refresh can never disagree with the state machine.

Verify with the REAL player-facing path (do not call remotes or set launcherMode by hand):
- [ ] Fresh Play. Walk and jump normally.
- [ ] Walk up to the launcher. **"Use Launcher" appears** and disappears as you step away.
- [ ] While walking, the **aim panel is NOT on screen** -- and it stays hidden after resizing the
      window, opening/closing the shop, and letting a run resolve.
- [ ] Press **E** near the launcher: you enter aiming. (Also test the on-screen Use Launcher button.)
- [ ] Aiming shows Direction, Angle, Power, Launch and Exit Launcher. Launch is enabled.
- [ ] Adjust all three axes, launch, complete a run.
- [ ] Exit Launcher restores walking immediately, and the aim panel hides at once.
- [ ] Re-enter using the on-screen button (not E).
- [ ] Walk off the deck while aiming: after ~1.2 s it exits to walking on its own.
- [ ] Check Output: there must be **no** "[CrashLab] LauncherZone not found" warning.

## 2b. Aiming framing (FIXED in this pass - test FIRST)

**Why aiming showed the road and targets but never the cannon or Buster.** A sign error, not a
framing preference. The lane CFrame is built with no rotation (`LaneService`), so `LookVector` is
`-Z` and travel is `-Z`. But `laneAxes()` returns `forward = -LookVector`, which is therefore `+Z` --
**up-course, away from the crates** -- despite the comment calling it "the direction of travel".
`readyPose()` then did `eye = deck ... - forward * READY_BEHIND`, and because `forward` already
pointed up-course, the eye landed **downrange, in front of the cannon**, looking back at the deck.
The cannon and the loaded Buster were behind the camera. Projecting the key points confirmed it: at
the old pose the breech, muzzle and Buster all had *negative depth* (behind the near plane) while
only the crates were in front.

Fixed by rebuilding the ready camera as an orbit around a focus point just above the breech, in
lane-local space where `+Z` is unambiguously up-course. The distance is now solved per frame for the
current viewport instead of hard-coded: Roblox keeps a fixed **vertical** FOV, so a tall phone
viewport has a very narrow horizontal field (a 390x844 screen needs ~52 studs of pull-back where a
16:9 desktop needs ~40, or the cannon falls off the side). A single fixed offset could never satisfy
both. The whole subject -- breech, muzzle and loaded Buster at every legal pitch from 10 to 60, plus
the first crate group -- must fit inside a 0.88 frame margin, or the fit solver pulls back further.
Roll stays zero because the pose still uses `CFrame.lookAt`.

The old test could not catch this: it hand-built `eye = (26, 17, +31)` and asserted `-eye.Z < 0`,
which passed against its own arithmetic while the shipped code computed `-31`. It never called the
real function. It has been replaced by a mirror of the new algorithm whose assertions are anchored to
real lane coordinates (the eye must be up-course, and the cannon must lie *between* the eye and the
crates). Reverting the sign now fails 16 assertions.

**Not verified in Studio** -- this sandbox has no Studio, so the composition has been checked by
projection maths only. Please judge it by eye:
- [ ] Entering the launcher gives an elevated three-quarter view **behind** the launcher: the cannon
      barrel, the loaded Buster and the first crate stack are all clearly visible together, horizon
      level, and the player's avatar is not sitting over the barrel.
- [ ] The camera sits close enough that the cannon is a readable subject, not a speck down the road.
- [ ] Aim the barrel from 10 to 60 degrees: the Buster stays in frame at both extremes.
- [ ] The framing survives opening/closing the shop and letting an upgrade rebuild Buster.
- [ ] Try a phone viewport (390x844): the cannon is still on screen (the solver pulls back for it).
- [ ] Launch at direction -15, 0 and +15: Buster stays framed for the whole flight and the camera
      never enters the road, a wall or a sign.
- [ ] After landing the chase view HOLDS while the result card is up.
- [ ] Turn on Reduced Motion in Records & Help: impacts must not shake the camera at all.

## 2c. Shop and aim controls (the reported layout bugs)
- [ ] Open SHOP. The modal is centred, and **all three upgrade cards sit inside it**, left-aligned
      with the modal - not pushed off to the right.
- [ ] The **X close button is visible** in the top-right corner of the shop, inside the modal, and
      closes it. Same for RECORDS & HELP.
- [ ] Clicking the dark backdrop does NOT buy anything or launch Buster.
- [ ] Buy an affordable upgrade: coins deduct once, the tier label increments, Buster rebuilds.
      An unaffordable upgrade is visibly disabled and does nothing.
- [ ] Close the shop: you are back in whatever you were doing (walking stays walking, aiming stays
      aiming).
- [ ] In the aim panel: **"DIRECTION" and "ANGLE" are both fully spelled out**, no "DIREC...".
      Both rows show a value ("0 deg", "25 deg") and both -/+ pairs are on screen and tappable.

**One primary launch control (fixed in this pass).** Aiming used to show two launch buttons at once:
a small "Launch" inside the aim panel and the large "Launch Buster" on the right, so it was never
obvious which one mattered. There is now exactly one per layout, chosen by `ui.primaryLaunch()` --
a wide window keeps the large right-side **Launch Buster**, and a compact/phone layout keeps the
in-panel one (on touch the action cluster sits under the movement thumb-stick, so it is a poor
primary target). The other copy is made **invisible**, so it cannot intercept input, and **Exit
Launcher** stays in the aim panel either way. No second launch connection was added: both buttons
keep the single `onLaunch` handler they always had. `F` and `Enter` still launch.

While fixing this, a real ordering bug surfaced: `compact` is only updated by `applyLayout`, so a
state change arriving *before* a resize left the previous layout's button visible. Both `setState`
and `applyLayout` now apply the identical rule, so the result no longer depends on which came first.

- [ ] While aiming on a desktop window, **exactly one** "Launch Buster" is visible, on the right, and
      "Exit Launcher" is present in the aim panel. No second launch button anywhere.
- [ ] Shrink the window to phone size while aiming: still exactly one launch control (now in the
      panel), and pressing it launches.
- [ ] Press **F** and **Enter** while aiming: both still launch.
- [ ] Resize the window repeatedly while aiming, then exit: no stray launch button is left on screen.
- [ ] The result card shows the reward breakdown, the total, and the full instruction line
      ("Press Try Again when ready."), with no ellipsis.

## 2d. Overlapping status messages (FIXED in this pass)

The exploring instruction and the "Not saving" badge were both positioned at `rect.notice.y`, i.e.
exactly on top of each other, and the exploring banner was also placed at that same y. Every item now
owns a distinct vertical slot down the left edge, stacked in this order and unable to overlap:

| Slot | Content | Notes |
|---|---|---|
| 1. status | temporary-session explanation **or** the compact "Not saving" badge | never both at once |
| 2. exploring | "Walk to the launcher and press E ..." | hidden while aiming, flying or on results |
| 3. objective | "Next: ..." | wraps to a second line rather than being ellipsised |
| 4. tutorial | "1/3 Aim at the crates." etc. | only while a step applies |

The badge is centred *inside* the status slot, so the slot is sized for its tallest occupant and
collapsing the explanation does not shift anything below it. The explanation still appears once and
then auto-collapses to the badge; tapping the badge re-opens it. The whole stack reserves its height
so the aim panel starts below it, and `ui.syncStatusStack()` re-applies the state-driven visibility
after every relayout, so a resize cannot resurrect a strip the state machine turned off.

**Not verified in Studio.** Checked by layout maths at 1920x1080, 1366x768, 1024x768 and 390x844:
- [ ] At each of those four sizes, the instruction, the badge, the objective and the tutorial step
      are all readable and **none overlaps another** or Roblox's top bar / chat button.
- [ ] Trigger the temporary-session explanation: it appears once, then collapses to the badge, and
      opening it again does not cover the Launch or Exit controls.
- [ ] Long objective text wraps to a second line instead of being cut off with "...".
- [ ] Enter aiming, launch, and open the results card: the exploring instruction is gone in all three.
- [ ] Exit aiming: the instruction comes back on its own, in its own slot.
- [ ] Resize the window while exploring and while aiming: the strips keep their correct state.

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

## 5a. Stage 2 - session scoreboard (needs 2+ real clients)
- [ ] Two clients score: the panel appears at top right showing name + best score, ordered high to
      low, and it only appears once there is **more than one** row (a solo session must not show one).
- [ ] Each player's own row is highlighted in yellow so they can find themselves.
- [ ] A player scoring WORSE than their earlier run keeps their earlier (best) score on the board.
- [ ] One client leaves: their row disappears from the other client's board. Nobody sees a ghost.
- [ ] The board never covers the action cluster: it is capped three rows tall on a 844x390 window and
      eight rows elsewhere.
- [ ] Nothing about the board persists: set the place to Private, run, stop, run again - empty board.
- [ ] **Names:** confirm the row shows a plain username. The server strips anything outside
      `[A-Za-z0-9_ .-]` and truncates to 20 characters, so no player-written text can reach another
      client's HUD.

## 5b. Stage 2 - lane isolation and churn (needs 2+ real clients)
- [ ] Set **Server Size to 4** (Game Settings > Players). If it is higher, the server output prints
      "Server Size is N but only 4 lanes exist" at startup - that warning is the intended behaviour.
- [ ] Four clients join: each gets a distinct lane (Lane1..Lane4 at X=1000/1150/1300/1450), and each
      `LaneN` folder has its own Props / Dummy / Debris.
- [ ] Two clients launch at once: both fly, both score, neither camera is disturbed.
- [ ] Client A resets mid-flight while B flies: A's lane rebuilds, **B's lane, dummy and score are
      untouched**.
- [ ] Client A buys an upgrade while B is flying: only A's Buster changes.
- [ ] Client A leaves mid-flight: `LaneN` disappears from Workspace, the other lanes are untouched,
      and A's row drops off the scoreboard.
- [ ] Rejoin immediately: the leaver gets a lane back (the same index is fine) and can launch.
- [ ] Churn test: connect/disconnect one client 10 times in a row. The free lane count returns to 4
      every time - no lane is ever lost.
- [ ] Full server: with 4 clients in and Server Size at 4, a 5th cannot join at all. If you force
      Server Size to 5, the 5th is kicked with "CRASHYARD is full (4 lanes)." rather than spawning
      into nothing.
- [ ] **Inspect BOTH outputs.** Client Output must have no red errors; Server Output must show no
      lane assignment warnings and no "run monitor error".

## 6. Mobile / touch (Device Emulator: a phone, then a tablet)
- [ ] Tap the **Use Launcher** prompt on the deck: you enter the aiming view. Tap **Exit Launcher**:
      you are walking again.
- [ ] Tap and hold - / + on DIRECTION and ANGLE; limits stay -15...+15 deg and 10...60 deg.
      **Every one of the four buttons is big enough to hit with a thumb** - the previous build
      rendered them at ~20 px on a phone, which is the bug this pass fixes.
- [ ] Launch Buster and Reset Run work by tap, with no keyboard.
- [ ] **Drag pad** (Stage 1): drag inside the labelled pad to aim. Horizontal = direction (bounded to
      -15...+15 deg), vertical = angle (10...60 deg). The drag must not rotate the default camera.
- [ ] **Power slider** (Stage 1): drag the slider thumb; the % label follows and stays within
      10...100. A tap on the track jumps straight to that value, and the value does NOT leap to the
      finger's absolute position on the first move.
- [ ] **Ownership:** start a drag in the pad and, with a second finger, tap a button - the first drag
      keeps owning the aim. Now drag a finger OUT of the pad and off a button: the camera must not
      move and the barrel must not follow. This is the bug TouchInput exists to fix.
- [ ] **Cancel:** start an aim drag, then open Upgrades (or press a thumbstick-cancel). Release
      everything: aiming must not continue drifting afterwards.
- [ ] Both orientations. Landscape (844x390) gets a pad in the corridor between the thumbstick and
      the jump button, with the Power slider beneath it; portrait gets a wider full-width pad.
- [ ] Touch targets are ~48-56 logical px: check the nine patch by eye on a real phone if you can -
      **the emulator is not a real device**.
- [ ] The aim panel does not sit under the thumbstick or the jump button. On a narrow phone it is
      stacked **above** the action cluster rather than squeezed beside it.
- [ ] Shop and Records & Help fit the screen **including their contents** (every upgrade row and the
      BUY button are reachable, cards left-aligned inside the modal); the ASCII "X" is visible in the
      top-right and closes them.
- [ ] Controls are re-enabled after the run resolves and after you leave the launcher.

## 6b. HUD at the four required viewports (Studio: Test > Device Emulator, or resize the window)
- [ ] **1920x1080, 1366x768, 1024x768, 390x844**: nothing is clipped at the right or bottom edge.
- [ ] Left/right margins look even; no panel overlaps another (stats vs menu, aim panel vs action cluster, result card vs header).
- [ ] Coins, live score and distance stay on screen **during flight**.
- [ ] Aim rows read DIRECTION / ANGLE / POWER **in full** (not "DIREC...") and values read e.g.
      "25 deg" and "50%".
- [ ] On a **short landscape window** (844x390) with a MOUSE the panel switches to the two-up
      arrangement (DIRECTION and ANGLE side by side, POWER below). On the same window with TOUCH,
      POWER moves onto the labelled slider and the panel keeps a single aim row, which is what buys
      the drag pad its height.
- [ ] The next-objective strip wraps onto two lines rather than ellipsising.
- [ ] The result card's instruction line is complete, not clipped.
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

### Audio states, stated precisely

Do not read one of these as one of the others:

| State | Meaning | True right now? |
|---|---|---|
| **A. Files generated** | `assets/audio/*.ogg` exist, are real, and are spectrally distinct | **YES - done and verified** |
| **B. Assets uploaded and permitted for the experience** | Each `.ogg` is an asset on the creator's account, shared so this place may play it | **NO - not done** |
| **C. Asset ids configured** | `Config.Audio.sfx` holds a valid `rbxassetid://` per cue and `Config.Audio.enabled = true` | **NO - all 14 keys are `""`, `enabled = false`** |
| **D. Audio actually played in Studio** | A human heard the cues during Play | **NO - never heard, no Studio audio check has been done** |

Only A is complete. The place is **silent by design** and the HUD says so.

### Exact cue -> file -> event mapping

`Config.Audio.sfx` key | file in `assets/audio/` | fired from | event
---|---|---|---
`launch` | `blast.ogg` | `init.client.lua` `launch()` | the cannon blast itself, at the muzzle
`hiss` | `hiss.ogg` | same | pressure release, immediately before the blast
`crateHit` | `crate.ogg` | `RunEvent` `t = "hit"`, `kind = "Crate"` | a crate takes the hit
`pinHit` | `pin.ogg` | `kind = "Pin"` | the pin deck is struck
`signBreak` | `sign.ogg` | `kind = "Sign"` | the final sign shatters
`bodyFall` | `thud.ogg` | `RunEvent` `t = "result"`, no landing pad, run scored | the dummy hits the ground
`landing` | `thud.ogg` | `t = "result"` with `result.landing ~= nil` | landing bonus confirmed (same file, louder mix)
`missThud` | `thud.ogg` | `t = "result"` with `result.total == 0` | a run that scored nothing (softer mix)
`streamerFly` | `whistle.ogg` | `launch()` / `Sfx.loop` | loops while airborne, pitch follows speed, stopped on resolve and on retry
`goodShot` | `good.ogg` | first scoring hit of a run, and any scoring result | the "that connected" confirmation
`coinTally` | `coins.ogg` | `t = "result"` when coins were paid | reward
`newBest` | `best.ogg` | `t = "result"` with `newBest`, or `hatUnlocked` | a personal record
`upgrade` | `upgrade.ogg` | `RunEvent` `t = "upgraded"` | an upgrade was installed
`uiClick` | `click.ogg` | `UI.create` `onClick` -> `cb.onClick` | every button press

`audition-all.ogg` is **not** a game cue - it is the same 12 files in a row for listening.

### Remaining setup steps

1. `node tools/gen-audio.mjs` (already run; regenerates the 12 files deterministically).
2. Upload each `.ogg` from `assets/audio/` to your own account (Studio **Asset Manager -> Audio**,
   or your own upload tool). Note the id each upload returns.
3. Paste each id into the matching key above in `src/ReplicatedStorage/CrashLab/Config.lua`, then
   set `Config.Audio.enabled = true`. Both `"rbxassetid://1234"` and a bare `"1234"` are accepted.
4. `node tools/build-rbxlx.mjs`, reopen the place, run `studio-audio-check.luau` in the command bar.
   It prints OK/MISSING per cue and will not claim audibility.
5. Only then can state D be ticked - by ear, in Play.

`Sfx.lua` bounds itself so bad or missing audio cannot hurt gameplay: every call is pcall-guarded, a
missing id is silent (never a substituted sound), a cue repeating inside 45 ms is dropped, and at
most 12 sounds are live at once with a loud cue evicting a quiet one. A run resolves and rewards
correctly even if every id is blank.

**If a cue is silent after step 3:** the id is wrong, the asset is not shared/permitted, or the
key does not match a cue name in `Sfx.lua` (`Sfx.status()` lists exactly which cues have no id).
Silence is always the fallback — a missing id never falls back to a guessed asset.

## Stage 3 - reward balance table (ESTIMATES)

**These are arithmetic on the real `Scoring.compute`, not recorded play sessions.** They assume the
player hits a whole stack (3 crates) or a clean 5-crate line, which a first-time player often will
not. Treat them as a model of the reward curve, not a prediction of any individual run.

### Tier map (distance from the launch origin, in studs)

| Tier | Crate | Stack at | Points each | Colour | Crate band count |
|---|---|---|---:|---|---:|
| Near | `Crate_1_*` | d = 72 | 50 | red | 1 |
| Mid | `Crate_2_*` | d = 126 | 75 | orange | 2 |
| Far | `Crate_3_*` | d = 168 | 100 | purple | 3 |

The previous layout had stacks at 72 / 100 / 126. The far stack moved from 126 to **168**, which is
the only placement change: it clears the pin triangle (front row d = 172) and sits well inside the
existing course, so no new map and no other landmark moved. Pins, pads (260/285/310), the sign (315)
and the end wall (335) are untouched.

### Representative runs, new vs old

| Run (estimate) | Studs | Crates | Pins | New pts | New coins | Old pts | Old coins | Change |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| weak: near stack only | 80 | 3 | 0 | 310 | 31 | 310 | 31 | 0% |
| good: mid stack | 130 | 3 | 0 | 485 | 49 | 410 | 41 | +20% |
| great: far stack | 172 | 3 | 0 | 644 | 65 | 494 | 50 | +30% |
| far stack + 3 pins | 172 | 3 | 3 | 944 | 95 | 794 | 80 | +19% |
| strong all-round | 200 | 5 | 6 | 1900 | 190 | 1650 | 165 | +15% |
| gold pad + sign | 260 | 5 | 8 | 4120 | 412 | 3870 | 387 | +6% |

Reading of this: **reaching further now pays, and grinding the near stack does not.** A player who
only ever hits the near stack is exactly where they were before; a player who reaches the far stack
gains 30%. The strong/gold runs barely move because their points are dominated by pins, landing
bonuses and the 1500-point sign, which were deliberately left alone.

One consequence worth stating plainly: the far stack's three crates are worth 300, which is more
than the mid stack's 225, but a full 15-crate sweep of all three stacks is worth 1125 - so a player
who learns to take the whole yard is still rewarded over one who only takes the far stack.

### Effect on time to upgrades (runs, at the coins-per-run above)

| Upgrade (tier) | Cost | weak (31/run) | good (49/run) | great (65/run) | strong (190/run) |
|---|---:|---:|---:|---:|---:|
| Heavy Spring 1 | 20 | 1 | 1 | 1 | 1 |
| Heavy Spring 2 | 100 | 4 | 3 | 2 | 1 |
| Heavy Spring 3 | 300 | 10 | 7 | 5 | 2 |
| Superball Rubber 1 | 70 | 3 | 2 | 2 | 1 |
| Superball Rubber 2 | 175 | 6 | 4 | 3 | 1 |
| Superball Rubber 3 | 400 | 13 | 9 | 7 | 3 |
| Greased Bearings 1 | 90 | 3 | 2 | 2 | 1 |
| Greased Bearings 2 | 225 | 8 | 5 | 4 | 2 |
| Greased Bearings 3 | 500 | 17 | 11 | 8 | 3 |

**Balance conclusion: the coin conversion (coins = ceil(score / 10)) is UNCHANGED.** The tier change
moves the reward curve by at most 30% on representative runs and does not collapse or inflate the
upgrade ladder: the first upgrade is still one good run, and the full set still takes roughly 40-90
runs at an unskilled 31 coins/run or 20-40 at a good 49-65. No documented need to change the
conversion, so it was left alone.

### Bounds

The theoretical maximum is bounded and asserted: 15 far crates + 10 pins + Gold + sign at the end of
the course = `670 + 1500 + 1000 + 800 + 1500` = **5470 points / 547 coins**. A crate list is capped
at 15 entries, so a hostile or malformed list cannot inflate a payout.

## Stage 4 - music and sound

**Provenance and the four states are in [`assets/audio/PROVENANCE.md`](assets/audio/PROVENANCE.md).**
Short version: the loop is original, generated by `tools/gen-audio.mjs`, and exists in the repository
(**state A done**). It is **not uploaded, no id is configured, and it has been heard by nobody**
(**B, C, D all pending**) - there is no upload tooling or Studio here, and no id was invented.

What is implemented and automated:

| Item | Status |
|---|---|
| One seamless 16 s loop, first and last sample both zero | **automated** - decoded and asserted in the test suite |
| Exactly one music instance per client | **automated** - `musicStart()` is idempotent and returns the SAME handle; a second call creates no second Sound |
| Separate music and effects mutes | **automated** - each mute is asserted not to affect the other |
| Fade in over 1.2 s, release after ducking | **automated** - volume reaches the target and never exceeds it |
| Ducking under reward cues only, fixed depth | **automated** - `duck("crateHit")` is refused; `duck("newBest")` lowers the volume; a non-duck cue cannot pump it |
| Music failure never blocks gameplay | **automated** - no id, a disabled master switch and a stopped layer all leave the game running |
| Modest default volume (0.22) so impacts stay clear | configured, **NOT judged by ear** |
| **Heard in Studio** | **PENDING - not verified. Not claimed.** |

### Retry / respawn / menu duplicate check

This one is worth stating precisely. The start path is guarded in two places: `Sfx.musicStart` returns
the existing handle before it touches anything, and the client's `startMusic` has its own `musicTicked`
latch so it cannot even connect a second heartbeat. Those are the two places a duplicate could appear
and both are asserted. What is **not** proven is the behaviour across a real respawn or a real menu
open in Studio, because that needs Studio.

## Stage 5 - the brainrot set (three dummy outfits, absurd props, short impact lines)

**Scope actually shipped:** three original cosmetic variants that dress the *existing* Buster rig, six
absurd static props in the course, tiered impact lines, and result reactions. Nothing here changes
physics or scoring, nothing is saved, nothing is random and nothing is paid.

| Cosmetic | Id | Display name | Face | Parts |
|---|---|---|---|---|
| Toaster | `toaster` | `TOAST-1` | Shocked | 25 |
| Banana | `banana` | `INSP. BANANA` | Happy | 32 |
| Cardboard | `cardboard` | `PREMIUM TECH` | Cringe | 33 |

All three are built by `art/sculta/parts/cosmetic-*.sculta` and generated with the same Sculta pipeline
as the seven original models; `node tools/build-models.mjs` reports **10 models, every part watertight**.
They are abstract objects - a toaster, a banana peel and a cardboard robot. There is no copyrighted
meme, no celebrity likeness, no brand mark and no traced sprite.

### How to test in Studio

1. Join, walk to the launcher deck, and open the Info/Targets modal. Press **OUTFIT** (the full-width
   row above the close button). It cycles Toaster -> Banana -> Cardboard -> Toaster and the row shows
   the current name and the next name.
2. The Buster is rebuilt on the pad while the lane is `Ready`, so the outfit change is visible
   immediately. Changing it mid-flight is expected to be ignored - the next build picks it up.
3. Press Launch. Score and coins must be **identical** to a run in a different outfit. The clothes are
   decoration: the rig's six physical parts and the whole scoring path are untouched.
4. Watch the impact line under the HUD. It varies by tier: near crates get one line, mid another, far
   another. Breaking a personal best, reaching the Golden Hardhat or scoring zero each get their own
   result reaction.
5. In a 2-player `Test > Clients and Servers` session, give the two players different outfits. Each
   client must see its own dummy dressed differently and the scoreboard unaffected.

### What is automated

| Item | Status |
|---|---|
| Cosmetic set shape (three variants, ids, order, faces) | **automated** |
| Originality / content ban list (no copyrighted or likeness terms in names or blurbs) | **automated** |
| Cycling is pure and wraps at three, in `Config.Cosmetics.order` | **automated** |
| Selection is session-only - feature code never saves it | **automated** - source scan for `DataStore` / save calls |
| Unknown or nil id is refused and dresses the rig in nothing | **automated** |
| Every cosmetic part is `Massless`, non-colliding and welded | **automated**, per variant |
| The six rig parts are byte-for-byte untouched after dressing | **automated**, per variant |
| A broken cosmetic cannot stop a Buster being built | **automated** - `apply` is pcall-guarded |
| Server rate-limits outfit changes to 0.4 s | **automated** - source-scanned: per-lane `lastCosmetic` + 0.4 s floor |
| The handler never trusts the client | **automated** - it does not write `lane.cosmetic`; validation lives in the single `setCosmetic` write path, and is asserted to run *before* the write |
| Outfit is never read by scoring | **automated** - `Scoring.compute` is never handed a cosmetic |
| Static props build without raising, and are actually called | **automated** - `buildStatic()` completes; forward declaration precedes the call |
| **Outfits seen on a real screen, in motion** | **PENDING - Studio unavailable. Not claimed.** |
| **Two clients actually seeing different outfits** | **PENDING - not verified. Not claimed.** |
| **Reaction cues by ear** | **PENDING** - only fires for cues that already have audio; not heard |

### The face bug, and why a test now guards it

The dummy's own eyes and mouth are on its **head**. An outfit that hides the head (the toaster) has
to redraw the face *on the head*; an outfit that leaves the head showing (the banana, the cardboard)
must not draw a second pair of eyes anywhere else. The first version of the banana got this wrong: it
mounted its white eyes and pupils on the **Torso** at chest height while the bare head kept its own
eyes and mouth above them, so Buster appeared to have two faces - one on the belly, one on the head.
The Sculta version had the same mistake, with the eye cylinders at z=0.85 (chest) and the mouth up on
the head at z~2.2.

Both are fixed, and there is now a structural assertion per variant: every part whose name contains
Eye/Pupil/Mouth must be welded to the **same single body part**, the head. It is a structural check
rather than a visual one because "is the face in one place" is exactly the thing a screenshot hides -
both faces looked plausible on their own. Reverting the fix reproduces the failure
(`banana: the whole face is on ONE body part (head)`), so the guard is real.

### Notes for whoever plays it next

- The cosmetic layer is *added to* the shared body, not substituted for it. That is why the toaster
  box is deeper than the head sphere (3.0 studs) and the banana peel is smaller than the outer
  silhouette: a layer that does not enclose or stay inside the part it is decorating shows up as a
  coloured circle poking through. If a future outfit looks wrong, check depth before checking X.
- `Cosmetics.apply` identifies its own parts by taking a snapshot of the rig *before* building, rather
  than by matching part names. A renamed part can therefore never escape the physics guarantee.

## Stage 1-2 verification status (honest)

Studio and a physical phone are **not available in the authoring sandbox**, so nothing below is
claimed from a real session. Everything in the "automated" column is a headless assertion against
the real source.

| Item | Status |
|---|---|
| Touch arbiter (one owner per gesture, no leak from a button into aim) | **automated** - `TouchInput` unit tests + the source is asserted to route InputChanged through the arbiter |
| Power slider maths (quantum snap, tap-to-value, grab-relative drag) | **automated** - 40+ assertions on `PowerSlider` |
| Touch layout at 390x844 / 360x800 / 844x390 / 1024x768 / 1920x1080 | **automated geometry only** - a pad >= 72 px tall and >= 120 px wide, a slider >= 48 px, both clear of the aim panel, the action cluster and the two reserved bottom corners |
| 844x390 landscape actually has a drag pad | **automated** - 364x101 pad in the corner corridor. This was NOT true until the corner reserve was made position-dependent |
| Touch input on a real phone / real thumbs | **PENDING - not verified.** The emulator is not a real device and Studio is unavailable |
| Desktop keyboard/mouse unchanged | **automated** - the mouse path is still `dragBegin`/`dragMove`/`dragEnd` with the same DRAG_SENS |
| Lane allocation, release, churn, full server | **automated** - 4 lanes, 40 rounds of join/leave with no leaked slot, duplicate release does not evict a new owner, release clears the spawn |
| Cross-lane scoring is impossible | **automated by construction** - `onTouched` rejects anything whose `Parent ~= lane.dummy`, and every lane builds its own Dummy folder |
| Session scoreboard (best-only, ordering, leave, hostile names) | **automated** - `SessionBoard` unit tests |
| Two real clients, simultaneous launch, reset-while-flying | **PENDING - not verified.** See 5a/5b: needs Studio with 2-4 real clients |
| Crate tiers 50/75/100, summed per crate (never count x one value) | **automated** - the mixed 3+3+3 case asserts 675 and explicitly checks it is NOT 4x50, 4x75 or 4x100; a lopsided 3 far + 1 near asserts 350 |
| Server assigns and reads the crate value | **automated + by construction** - `CourseBuilder` stamps `Tier`/`Points` on the model, `RunController` reads `entry.points`; no remote carries a reward value, so nothing client-supplied can reach the total |
| Tier is readable before impact | **automated only** - one floating "NN PTS" label per stack + colour + band count. **NOT eyeballed** |
| Balance table | **estimates from the real formula**, not play data - see the Stage 3 section |
| Tiered crates played in Studio | **PENDING - not verified.** Whether the far stack is actually reachable and how it feels is a play question |

## What was checked in the authoring sandbox (no Studio)
| Check | Result |
|---|---|
| `luau-analyze --mode=nonstrict` on all 21 Lua files | 0 syntax errors |
| Full suite (Luau runtime, stubs) | **648 assertions pass, 0 fail** (`node tools/run-scoring-tests.mjs`) - 373 before the polish pass, 469, 504, 558, 641, now 648 |
| **Aiming camera direction** (mirrors `readyPose`/`readyFit`, anchored to real lane coords) | the eye is up-course of the launcher at all four required viewports, the cannon lies between the eye and the crates, the whole subject (breech + muzzle + loaded Buster at pitch 10/25/40/60 + first crates) fits inside a 0.88 margin, roll is zero, and the phone viewport pulls back further than desktop. **Restoring the original sign inversion - the reported bug - fails 16 assertions** |
| **One primary launch control** (real `UI.create` + `applyLayout`) | exactly one launch button is rendered while aiming at both a wide and a compact viewport, the correct one for each layout, Exit Launcher stays visible, and no launch button is left behind while exploring. **Making the in-panel copy unconditionally visible - the reported bug - fails 3 assertions** |
| **Status-slot layout** (`computeLayout` at 1920x1080 / 1366x768 / 1024x768 / 390x844) | status, exploring, objective and tutorial each own a distinct slot with no overlap, share a left edge, start below the top bar, stay on screen, the badge fits inside the status slot, and the aim panel clears the whole stack. **Putting the exploring banner back on the badge line - the reported bug - fails 6+ assertions** |
| **Touch tap targets after the status-stack change** | still 42 px aim buttons and a 40 px Launch button at 390x844 AND 320x568. The taller status reserve initially squeezed 320x568 to 28 px; the fit now reserves only what is actually visible while aiming, and the two-up row derives its button width from available space instead of a fixed 22% share |
| **HUD CONSTRUCTION** - runs the REAL `UI.create` and the REAL `applyLayout` against a stub instance tree, then resizes the viewport 7 times in an awkward order | HUD builds, every text element has a size >= the 13 px floor at every size, panels stay on screen, live score/distance render, `showResult` renders all 6 result reasons from real `Scoring.compute` payloads, every button has a click handler. **Reintroducing the original `px` bug reproduces "attempt to call a nil value" exactly** |
| **COURSE BUILD** - runs the REAL `CourseBuilder.buildStatic` with a strict CFrame/Vector3 library that rejects the same wrong types Roblox does | buildStatic completes; **20/20 assertions**; floor, walls, EndWall, launcher, barrel + muzzle, ControlSpawn and zone boards all created; every zone board sits outside the road, above the wall, facing the player (LookVector.Z > 0.99), with a usable CFrame. **Reintroducing the original `lookAt` bug reproduces "invalid argument #1 to 'lookAt' (Vector3 expected, got CFrame)" exactly** |
| **PAYOUT through the real monitor loop** - `RunController.step` -> `updateRun` -> `resolve` with a real wallet | a settled 199-stud + 3-pin run pays exactly 70 coins and increments `runs`; **40 s of further stepping on the open result card pays 0 more**; a zero-distance run pays the formula with no phantom bonus; reset from Resolved pays 0 |
| Font legibility floor | found and fixed a real regression: `layoutMenu`/`layoutActions` clamped text to 12/11 px, below the 13 px floor, so UPGRADES / RECORDS & HELP / Reset Run shrank below the documented minimum at 390-wide |
| Undefined-member sweep across every module | no module calls a member it never defines (this is the class of bug that produced `setShopHint` and the `px` crash) |
| Next-objective wording | driven through the real `setSnapshot`: un-bought spring -> names the purchase and price; mid-progress -> "hit 5 props in one run (best 4)"; props high -> "break the final sign for the Golden Hardhat". No state falls back to a bare "beat your best" |
| Audio engine (55 assertions against the real `Sfx.lua` + `Config.lua`) | silent when unconfigured, normalises both id spellings, rejects malformed ids, drops a repeat inside 45 ms, caps live sounds at 12, a loud cue evicts a quiet one at the cap, survives a throwing `Instance.new`, mute works on already-playing sound |
| Sound files are real and distinct | 12 generated `.ogg`, peak -1.5 dBFS, no duplicates; the closest spectral pair is 0.234 apart against a 0.20 floor (`node tools/gen-audio.mjs --verify`) - this caught a genuine bug where the cannon and the body-fall measured 0.045 apart |
| Whistle loop point | seam step 0.212 vs 0.226 largest internal step -> seamless, no click |
| Retry tests against the real `RunController` | no auto-reset, aim preserved (yaw 7.5 / pitch 40 survive Try Again), repeated reset safe, failed reset recovers |
| **Camera movement contract** (structural, against `CameraRig.lua` source) | `explore()` exists and restores `CameraType.Custom` + `setControlsEnabled(true)` + unbind; `restore()` re-enables controls unconditionally; `ready()` holds movement; the rig starts in `explore`; the dead `respawnHandled` helper is gone. **Removing the movement hold from `ready()` fails 2 checks; deleting `explore()` fails the build outright** |
| **Aim-button parenting and placement** (real `UI.create` + `applyLayout`) | all four -/+ buttons are parented into an aim row (not the panel), the two rows sit inside the panel, the rendered button measures 38 px desktop / **42 px touch**. **Re-parenting the buttons to the panel - the original bug - fails 3 checks** |
| **Shop modal containment** (real `UI.create` at 1920x1080) | every child of Shop and Info resolves inside the modal's own rect, and the X close button is inside the modal and on screen. **Restoring the `m.x` double-offset - the original bug - fails with the three cards landing at x=1191 in a modal that ends at x=1331** |
| **Touch tap targets** (`computeLayout` with touch+no-keyboard, then rendered geometry) | 42 px aim buttons and a 40 px Launch button at 390x844 and 320x568, measured after a real relayout. **Restoring the scaled floors fails 4 assertions** |
| **Launcher trigger hierarchy** (against the REAL `CourseBuilder.buildStatic`) | resolves lane -> Static -> ControlDeck -> LauncherZone, asserts the part is a BasePart, non-colliding, invisible, and that `lane:FindFirstChild("ControlDeck")` is nil - i.e. the old lookup is asserted to be wrong. **Moving the deck back to the lane root fails 3 assertions** |
| **Proximity + binding lifecycle** (26 assertions) | standing on the deck is near, far/high is not, no character is not, a destroyed zone is not; nil-vs-nil is NOT "unchanged" (the original bug); a zone appearing late binds exactly once; replacing a zone rebinds and drops the old connection; losing the zone leaves no dangling binding |
| **Exploring/aiming visibility** (real `UI.create`, checked AFTER a relayout) | exploring hides the aim panel and it STAYS hidden through a relayout; aiming shows it and it survives a relayout; exiting hides it immediately; Flying/Resolved hide it even with a stale aiming flag. **Restoring the "not flying" logic reproduces the exact Studio symptom ("aim panel STILL hidden after a relayout" fails)** |
| **The "Use Launcher" button actually fires** | the button's real Activated handler is invoked and `onEnterLauncher` is observed to run, so "the control exists but does nothing" cannot pass |
| **Power maths** (19 assertions against the real `LaunchMath` + `Scoring`) | default power is EXACTLY x1.0 so the pre-power speed is unchanged at every tier; the range is symmetric, monotonic and clamped; NaN/infinity fall back to the default; `sanitizePower` rejects non-numbers. **Making the default non-neutral (x1.05) fails 8+ assertions**, so the "defaults are untouched" guarantee is enforced, not just claimed |
| **Power does not touch scoring** | `Scoring.compute` takes no power argument, and the reference run still scores 698 pts / 70 coins. Power is a reach control only |
| **Power reach spread** (ballistics, same maths as the game) | at pitch 25 tier 0: power 0 lands at 61.1 studs, power 50 at 77.1, power 100 at 95.5 - a ~34 stud spread, so power is a real control and not a no-op |
| **Three-axis aim panel** (real `UI.create`) | six -/+ buttons across three axis rows, all parented to their row and positioned inside the panel |
| **Short-landscape fallback** | 844x390 selects the two-up layout (two slots) and the panel widens to ~374 px so its buttons stay 38 px instead of collapsing to 23 px |
| **Text fit** (per-viewport width simulation) | "DIRECTION" fits its label line at all six sizes (75-87 px of text in 133-281 px of row); the result hint wraps to two lines on the small cards and is given two lines of height |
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
| **Launcher entry re-tested in Studio after the fix** | **NOT VERIFIED YET** - the path is now proven headlessly (hierarchy, proximity, binding lifecycle, button handler), but the fixed place has not been played. Walking/jumping/shop/power visibility WERE confirmed working in the 4cfdc9e session and were not modified |
| **Aiming camera composition played in Studio** | **NOT VERIFIED - Studio unavailable this pass.** The direction bug is fixed and proven by projection maths plus 16 anchored assertions, but "does it LOOK right" is judged by eye. See 2b |
| **Exactly one launch button, by eye** | **NOT VERIFIED - Studio unavailable this pass.** Proven headlessly at both layouts; see 2c |
| **Status strips not overlapping, by eye** | **NOT VERIFIED - Studio unavailable this pass.** Proven by layout maths at all four required sizes; see 2d |
| **Full regression playtest (walk, enter, aim, launch, retry, exit, shop, reset)** | **NOT VERIFIED - Studio unavailable this pass.** All of sections 1, 2, 2a-ii, 2b, 2c and 2d still need a real session |
| **Movement / camera state flow played in Studio** | **NOT VERIFIED** for this pass (walking and jumping were confirmed at 4cfdc9e) |
| **Drag-to-aim felt right on a real pointer / touchscreen** | **NOT VERIFIED** - the gesture maths and quantisation are tested, but drag sensitivity is a feel judgement that needs a real screen |
| **Power feels useful rather than punishing** | **NOT VERIFIED** - the ±18% spread is measured, not played |
| **Shop layout / aim buttons / truncation seen on a real display** | **NOT VERIFIED** - geometry is measured headlessly at six viewports, but this is not the same as looking at it |
| **Movement changes did not disturb the recorded baseline** | partially: the scoring, payout, retry and aim-preservation assertions all still pass, but the 86.8-stud / 423-pt run has not been replayed |
| Studio play-testing of camera feel, HUD appearance, audio, touch | **NOT DONE** |
