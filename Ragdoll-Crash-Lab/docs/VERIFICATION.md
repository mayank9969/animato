# VERIFICATION REPORT — what was actually tested

This file states precisely what was executed in this environment, what was only checked
by reading the code, and what has **not** been tested at all. Nothing here is claimed
that could not be re-run from this repository.

## Environment

* No Roblox Studio is available in this sandbox, and the game was **not** published.
* The Luau language toolchain (compiler `luau` and static analyzer `luau-analyze`,
  version 0.749, built from source at `github.com/luau-lang/luau`) **was** available, so
  every source file was compiled and the shared logic was executed for real.
* Nothing was downloaded from the Roblox asset library, no assets or audio IDs are
  referenced anywhere in the project, and no paid tools were installed.

## 1. Executed here (real runs, reproducible)

### 1.1 Headless Luau test suite — `luau tests/run.luau`

Result: **177 assertions passed, 0 failed.** The suite `require`s the exact same modules
the game ships (`Config`, `Scoring`, `Tuning`, `DataState`, `BalconySim`), so this is the
game's own scoring and economy code being executed, not a copy of it.

Verified, among others:

* `100 studs + 3 crates = 350 points = 35 coins` and
  `180 studs + 8 pins = 1160 points = 116 coins` — the two required examples, exact.
* The three journey examples (230/23, 280/28, 1160/116) and the full best-case run
  (4680/468).
* Landing bonuses are exclusive and correctly bounded; a point between pads pays 0.
* `ceil(score/10)` coin maths (351 → 36).
* Float-noise guard and genuine floor-down behaviour.
* Malformed client payloads are rejected by `Scoring.ValidateRunStats`
  (`NaN`, `∞`, negative, wrong type, 99 crates, unknown pad name).
* Upgrade costs (20/100/300, 70/175/400, 90/225/500), max-tier handling, refusal when
  unaffordable, +15 % speed per Heavy Spring tier.
* `DataState`: corruption sanitises, a brand-new player is *not* temporary, a failed
  load is temporary and `CanSave` is false, bests only increase.
* Rig geometry: 10 parts, 9 joints, one skeleton root, every joint pivot inside its
  parent part's volume, 5 ball + 4 hinge joints.
* Map truth: 15 crates, 10 pins (160–220), pads 258/284/308, sign face at 315.25.
* Spawn clearance: for pitches 10–60°, the whole body starts beyond the muzzle ring
  and above the deck (no part can begin inside the barrel).
* Tuning guardrails from the headless model: default pitch (22°) hits ≥1 crate and pays
  ≥20 coins; ±15° yaw loses >5 studs of range; fully upgraded tiers reach the sign.

### 1.2 Static analysis — `tools/lint.sh`

Result: **clean for all 17 Luau sources.** Every file was parsed by `luau-analyze` with a
prelude that declares Roblox globals as `any`. This proves: no syntax errors, no unknown
global (this found and fixed a real `Build_COLORS` bug during development), no unused
locals, no bad scoping. It does **not** type-check the Roblox API surface — that is the
job of Studio's own analysis once the scripts are pasted in.

The lint step also caught and fixed: a syntax error in a Luau `if`-expression, three
`Enum.*` annotations the standalone analyzer cannot resolve, and one duplicate global.

### 1.3 Place file generation — `python3 tools/make_place.py`

Result: wrote `RagdollCrashLab.rbxlx` (≈180 KB) and re-parsed it with an XML parser. The
generator also now compares every embedded script against its file in `src/` and fails if
a single byte differs — it reported **16/16 sources identical**:
1 `DataModel`, 1 `Workspace`, 1 `Lighting`, 1 `ReplicatedStorage` (+1 folder, 7
ModuleScripts, 8 RemoteEvents), 1 `ServerScriptService` (+1 Script, 5 ModuleScripts),
1 `StarterPlayer` (+1 StarterPlayerScripts, 1 LocalScript, 2 ModuleScripts). Every script
item has a non-empty `Source`; every instance has a `Name`. The property encoding follows
Roblox's XML place format (`<ProtectedString name="Source">`, `<string name="Name">`,
`<bool>`, `<float>`, `<token name="RunContext">`).

### 1.4 Headless tuning sweep — `luau tools/tune.luau`

Produced the numbers in `docs/TUNING.md` (default shot ≈190 studs with 4 crates ≈69
coins; Heavy Spring tier 1 ≈243; tier 2+ reaches the sign; maxed tiers cap at the
backstop). These are the model's numbers, not the engine's.

## 2. Checked statically only (read carefully, not executed by Roblox)

* Roblox API usage: `Motor6D`, `BallSocketConstraint`, `HingeConstraint`, `Attachment`,
  `WeldConstraint`, `PhysicsService:RegisterCollisionGroup`,
  `CustomPhysicalProperties`, `SetNetworkOwner`, `SurfaceGui`/`BillboardGui`,
  `ScreenGui`/`UIListLayout`/`UIScale`, `RaycastParams`/`Workspace:Raycast`,
  `DataStoreService:GetAsync/SetAsync`, `BindToClose`, `PivotTo`, attributes.
  These are all long-standing, supported APIs, and version-dependent details were kept
  conservative (no beta features, no typed-instance APIs, no deprecated calls).
* The rig maths that converts `Config.Rig` pivots into `Motor6D.C0/C1` and attachment
  CFrames (the numbers are unit-tested, the instance wiring is not).
* The per-lane isolation argument: every scoring prop carries `LaneIndex`, and every
  server hit check requires `prop.LaneIndex == controller.laneIndex`. Unit-testable
  logic around it (validation, scoring) is tested; the Instance path is not.
* The lifecycle state machine: `ready → launched → settling → result → ready` with a
  `finished` flag and a `runId`, plus a 0.25 s duplicate-reset guard. Read end to end
  during development; there is no engine in which to run it here.

## 3. NOT tested (needs Studio, listed in docs/TEST_CHECKLIST.md §B)

* Actual ragdoll behaviour and joint limits under Roblox physics.
* Real launch distance/settle timing versus the headless model (numbers may need a small
  `Config.Launcher.BaseSpeed` / `SettleSpeed` adjustment).
* Camera behaviour on real devices, touch drag, thumb reach, device emulation.
* Two simultaneous players, lane release on leaving.
* DataStore success **and** failure paths against a live datastore.
* Anything visual: no screenshots of the running game exist, because it has not been
  run in an engine.
* Audio: none (see below).

## 4. Known limitations / honest caveats

1. **No audio at all.** No permitted sound assets were supplied and inventing asset IDs
   is not acceptable, so the game ships silent. Adding `Sound` instances later requires
   real, licensed IDs.
2. **The tuning is model-derived.** The default shot is designed to hit the first crate
   stack and pay for the 20-coin upgrade, and the headless model says it does, but only a
   Studio playtest can confirm engine behaviour. `docs/TUNING.md` lists the exact values
   to adjust if it lands short or long.
3. **The `.rbxlx` was generated, not saved by Studio.** It is format-correct per the
   published Roblox XML schema and contains every script, but it has not been opened in
   Studio in this environment. If your Studio version refuses it, paste the nine script
   trees by hand (`docs/EXPLORER.md`) — the sources are identical.
4. **DataStore in Studio** needs "Enable Studio Access to API Services"; without it the
   game runs in clearly reported temporary-session mode by design.
5. **No meshes, textures or images.** Everything is native parts and text, so the look is
   deliberately blocky/cartoon. There are no paid assets to install.
6. **Four lanes maximum.** A fifth player waits for a free lane; there is no queue UI
   beyond a notice.
7. **The trajectory preview predicts the first arc only** (ground contact or backstop),
   not bounces, prop impacts or ragdoll limb motion — as specified.
8. **Score integrity relies on the server**, not on physics-verified collisions: the
   server measures Buster's own positions and only counts props it observes him touching
   while the run is live. A player cannot send a score; they can, at most, exploit physics
   (e.g. wall-side shots), which is part of the game.

## 8. Preview diagrams (added for the "show me the preview" request)

`preview/01_crashyard_topdown.png`, `02_trajectory_profile.png` and
`03_hud_layout.png` are **diagrams generated from the game's own code and maths**,
not in-engine screenshots:

- `tools/dump_trajectories.luau` runs headlessly in the Luau CLI. It calls
  `Preview.SimulateArc` (the same integration the client uses for its aim dots),
  `Scoring.Breakdown` and the `Config` layout tables, and writes one JSON object.
- `tools/render_preview.py` (matplotlib) draws the props at their configured
  coordinates and plots the sampled arcs. HUD positions/sizes are transcribed
  from `CrashLabClient/init.client.luau`.

So the numbers and placements in the images are data-accurate, but lighting,
materials, camera framing and the look of the Roblox avatar are **not** verified:
no Roblox Studio exists in this environment. The world behind the HUD panel in
`03` is a schematic.

Rendering these diagrams also caught a real HUD bug: the desktop hint line was
positioned at the bottom centre, where it overlapped the AIM and action panels at
1280×720. It now sits under the top bar and hides below 1100 px width; the AIM
panel was shortened to 184×268 to match its four buttons.
