# RAGDOLL CRASH LAB — README

A small, complete, playable Roblox game. You stand at the controls of a chunky blue
pneumatic launcher and fire an articulated crash-test dummy called **Buster** down one
continuous 320-stud Crashyard course: crates, oversized bowling pins, three landing
pads, and a giant **CERTIFIED UNBREAKABLE*** sign. Score points, earn coins, buy
upgrades, try again.

Loop: **AIM → LAUNCH → SMASH / LAND → SCORE + COINS → RESET → UPGRADE → TRY AGAIN.**

Everything in the world — course, launcher, crates, pins, pads, sign, Buster — is built
by code at runtime. There are **no meshes, no asset IDs, no paid assets, and no audio**
in this version. The only files are plain `.luau` sources plus a generated `.rbxlx`.

---

## Quick start (two ways)

### A. Open the included place file (fastest)

1. Open Roblox Studio → **File → Open from File…**
2. Choose `RagdollCrashLab.rbxlx` (in this folder).
3. Press **Play**. You spawn on the control deck of your own lane with Buster loaded.

The place contains the three script trees described below and nothing else — the
Crashyard itself is generated at runtime, so the Explorer looks "empty" until you press
Play. That is intentional.

### B. Build it from the individual source files

Create this exact hierarchy in Studio and paste each file in (see
`docs/EXPLORER.md` for the full tree and per-file mapping):

```
ReplicatedStorage
├── CrashLabShared           (Folder)  ← 7 ModuleScripts
│   ├── Config, Scoring, Tuning, DataState, BusterRig, Preview, BalconySim
└── CrashLabRemotes          (Folder, optional: created by the server if absent)

ServerScriptService
└── CrashLabServer           (Script)  ← init.server.luau
    ├── Build, Course, Remotes, RunController, Store   (ModuleScripts)

StarterPlayer
└── StarterPlayerScripts
    └── CrashLabClient       (LocalScript) ← init.client.luau
        ├── UiKit, CameraRig  (ModuleScripts)
```

Then **Play**. Nothing is parented manually into Workspace.

### C. Rojo (optional)

`default.project.json` mirrors the same tree:

```
rojo serve        # then connect from the Rojo Studio plugin
# or: rojo build default.project.json -o RagdollCrashLab.rbxlx
```

---

## Controls

| Action | Desktop | Touch |
|---|---|---|
| Aim yaw (−15°…+15°) | Drag mouse, `A`/`D`, `←`/`→`, or ◀ ▶ buttons | Drag, or hold ◀ ▶ |
| Aim pitch (10°…60°) | Drag, `W`/`S`, `↑`/`↓`, or PITCH buttons | Drag, or hold PITCH ▲▼ |
| Launch | `LAUNCH` button or `Space` | big green `LAUNCH` |
| Reset / retry | `RESET` or `R` | `RESET` |
| Upgrade shop | `UPGRADES` or `E` | `UPGRADES` |
| Personal bests | `B` | `PERSONAL BESTS` inside the upgrade shop |
| Leave controls / walk the deck | `Q` or `WALK AROUND` | `WALK AROUND` |

The avatar stays at the launcher while you aim (walk speed 0, jumping disabled); the
camera stays Roblox's normal player camera so mouse-look and touch feel native, and the
cannon plus the yellow trajectory dots show where the shot goes. `WALK AROUND` hands
movement back; `BACK TO CONTROLS` returns. The HUD auto-scales (clamped at 0.6) so the
LAUNCH button stays large on phones; the aim pad is a 2×2 grid of 86×86 px buttons.

---

## What is in the box

| Path | What it is |
|---|---|
| `RagdollCrashLab.rbxlx` | Generated place file containing every script (see `docs/PLACE_FILE.md`) |
| `default.project.json` | Rojo mapping of the same hierarchy |
| `src/ReplicatedStorage/CrashLabShared/Config.luau` | **All tunable values**: physics, scoring, layout, upgrades, economy, rig |
| `src/ReplicatedStorage/CrashLabShared/Scoring.luau` | The single source of truth for score/coins |
| `src/ReplicatedStorage/CrashLabShared/Tuning.luau` | Upgrade tier → speed/bounce/friction, aim maths |
| `src/ReplicatedStorage/CrashLabShared/DataState.luau` | Pure wallet / bests / cosmetic / temporary-session rules |
| `src/ReplicatedStorage/CrashLabShared/BusterRig.luau` | Buster geometry + Motor6D/BallSocket/Hinge articulation |
| `src/ReplicatedStorage/CrashLabShared/Preview.luau` | Trajectory preview that matches the real launch |
| `src/ReplicatedStorage/CrashLabShared/BalconySim.luau` | Headless approximation used only for tuning checks |
| `src/ServerScriptService/CrashLabServer/*.luau` | Bootstrap, lane/course builder, Buster physics, run controller, DataStore |
| `src/StarterPlayer/StarterPlayerScripts/CrashLabClient/*.luau` | HUD, input, shop, summary, follow camera |
| `tests/run.luau` | Headless Luau test suite (scoring, tuning, rig, data, map) |
| `tools/lint.sh` | Static analysis of every source with `luau-analyze` |
| `tools/make_place.py` | Regenerates `RagdollCrashLab.rbxlx` from `src/` |
| `tools/tune.luau` | Prints the tuning sweep used to choose the default shot |
| `tools/check.sh` | Runs tests + static check + place regeneration in one command |
| `tools/dump_trajectories.luau` | Headless dump (layout, arcs, scoring) to JSON; feeds the renderer |
| `tools/render_preview.py` | Renders `preview/*.png` (top-down course, arc profile, HUD layout) from that JSON |
| `docs/` | Explorer tree, place-file notes, scoring reference, tuning notes, test checklist, verification report |

---

## Scoring (one source of truth)

Everything below is computed **once**, on the server, in `Scoring.Breakdown`. The UI
only renders the numbers the server sends.

```
distance        = maximum forward horizontal progress reached, in studs, from that lane's
                  launch origin (NOT total path length, NOT height)
base score      = floor(distance × 2)
crate (×15)     = 50 points each, first direct contact only
pin (×10)       = 100 points each, first direct contact only
landing bonus   = at most ONE: Bronze 200 / Silver 400 / Gold 800
final sign      = 1 500 points, once per run, if broken
run score       = base + crates + pins + landing + sign
coins           = ceil(run score / 10)
```

Worked examples (asserted in `tests/run.luau`):

| Run | Calculation | Score | Coins |
|---|---|---|---|
| 100 studs + 3 crates | `floor(100×2) + 3×50` | **350** | **35** |
| 180 studs + 8 pins | `floor(180×2) + 8×100` | **1 160** | **116** |
| 90 studs + 1 crate | `180 + 50` | 230 | 23 |
| 140 studs, nothing hit | `280` | 280 | 28 |
| 315 studs + 15 crates + 10 pins + Gold + sign | `630 + 750 + 1000 + 800 + 1500` | 4 680 | 468 |

Landing pads are concentric rings: Bronze r=9 studs at z=258, Silver r=8 at z=284,
Gold r=7 at z=308. The bonus is paid only for where Buster finally comes to rest.

## Upgrades (provisional costs, all in coins)

| Upgrade | Tiers | Costs | Effect | Visible change |
|---|---|---|---|---|
| Heavy Spring | 3 | 20 / 100 / 300 | +15 % launch speed per tier (additive) | Bigger spring becomes neon-orange; extra air cylinders appear at tiers 2 and 3 |
| Superball Rubber | 3 | 70 / 175 / 400 | +0.11 cartoon bounciness per tier, ceiling 0.86, max 9 assists per run | Coloured neon bands on Buster's arms and legs; tank band colour |
| Greased Bearings | 3 | 90 / 225 / 500 | Lower sliding friction per tier (0.85 → 0.66 → 0.48 → 0.32) | Grease hopper appears on the deck |

The first normal hit on a crate stack pays enough for the 20-coin Heavy Spring
(the headless model gives 57–76 coins for that shot even at the least efficient aim).

## Saving

`DataStoreService` key `CrashLab_PlayerData_v1 / player_<UserId>` stores coins, the
three upgrade tiers, personal bests (distance, props, score), the Golden Hardhat flag
and whether the sign was ever broken. If a load fails (Studio without API access, a
DataStore outage, corrupt data) the session becomes **TEMPORARY**: a red HUD banner
appears, the player can still play, and **nothing is written**, so real progress is
never overwritten with defaults. Purchases are priced and debited on the server; run
rewards are paid once per run id.

## Golden Hardhat

Breaking the final sign unlocks a wearable golden hardhat that appears on Buster's head
in the cradle (and on the launched ragdoll). It is granted once per player and saved.

## Limits of this build (honest list)

* No audio: no permitted sound assets were supplied, and inventing asset IDs is not
  acceptable, so the game is silent.
* No localised text UI, no mobile-specific HUD scaling beyond scale-based sizes.
* Maximum 4 lanes; a 5th player is asked to wait (no queue system).
* The headless tuning model is an approximation; the real numbers came from it and
  must be confirmed in Studio (see `docs/VERIFICATION.md`).
* No paid purchases, trading, PvP, pets or rebirths, by design.
