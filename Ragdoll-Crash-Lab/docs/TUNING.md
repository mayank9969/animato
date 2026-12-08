# TUNING NOTES

All numbers live in `src/ReplicatedStorage/CrashLabShared/Config.luau`. Nothing else in
the project hard-codes a physics, scoring, layout or economy value.

## 1. The headless balcony model

`src/ReplicatedStorage/CrashLabShared/BalconySim.luau` is a deliberately small 60 Hz
projectile model used to choose numbers *before* opening Studio:

* Buster is treated as one 2.1-stud sphere with the game's gravity, muzzle offset and
  `Tuning` values for speed, bounce and friction.
* Ground contact applies the same cartoon bounce assist as the game (impulse =
  `BounceBase + 0.11 × rubberTier`, capped at 0.86, max 9 assists).
* Sliding uses Coulomb friction (`deceleration ≈ µ × g`), which is how Roblox's engine
  decelerates a sliding part, not a per-bounce multiplier.
* Crate/pin/sign boxes and landing-pad circles are the real course coordinates.
* Lane side walls and backstop are modelled so wall bounces cannot inflate distance.

It is an **approximation**: Roblox solves the real articulated body with collisions,
self-contacts, prop impacts and part-level friction. Expect a few studs of difference
per shot. Every claim below is therefore labelled "model" until confirmed in Studio.

## 2. How the defaults were chosen

Run `luau tests/run.luau` to reproduce the sweep. Key results at the shipped values
(base speed 150 studs/s, gravity 196.2, default pitch 22°, default yaw 0°):

```
default aim (pitch 22):     187 studs, 4 crates, 574 points = 58 coins
pitch 15:                   166 studs, 5 crates, 582 points
pitch 30:                   202 studs, 1 crate,  3 pins, 753 points
yaw ±15 at pitch 30:        194 studs (vs 202 at yaw 0) -> aim matters
tier 0 maximum range:       204 studs
Heavy Spring tier 1:        262 studs, reaches Bronze pad
Heavy Spring tier 2 + tiers:333 studs, breaks the sign (needs ~315)
maxed tiers:                334 studs, sign broken, 2 467+ points
```

Why 150 studs/s: the brief requires (a) the normal default shot to reach the first
crate stack at ~80 studs, and (b) the first successful crate hit to afford the 20-coin
Heavy Spring. At 132 studs/s the model gave 160 studs but only 76 coins; at 150 the
default shot gives 58 coins and at least one crate every time in the sweep, and tier 1
reaches the Bronze pad. The scoring formula was **not** changed to make this work.

Why pitch 22°: the maximum-range pitch at 150 studs/s is ~37°; 22° is a flatter
"normal" first shot that lands in the first stack, leaving 30–60° for players who want
to trade power for height.

## 3. Upgrade ceiling check (model)

| Tiers (spring/rubber/bearing) | Speed | Max distance | Sign reachable |
|---|---|---|---|
| 0/0/0 | 150 | 204 | no |
| 1/0/0 | 172.5 | 262 | no |
| 2/1/1 | 195 | 334 | **yes** |
| 3/2/2 | 217.5 | 334 (backstop) | yes |
| 3/3/3 | 217.5 | 334 (backstop) | yes |

The sign at z≈315 is reachable by design after two Heavy Spring tiers plus bounce/friction
help, and the backstop at z=338 stops everything, so distance cannot run away. In the
real engine the backstop and the 25 s timeout both bound a run.

## 4. Values most worth re-checking in Studio

| Value | Config key | Why |
|---|---|---|
| `BaseSpeed = 150` | `Launcher.BaseSpeed` | real ragdoll drag/limb losses differ from the sphere model |
| `DefaultPitch = 22` | `Launcher.DefaultPitch` | first-shot feel |
| `BounceBase = 0.26`, `BouncePerTier = 0.11` | `Physics` / `Upgrades.rubber` | bounce assist is scripted; the engine's own elasticity is `Elasticity[]` |
| `Friction = {0.85, 0.66, 0.48, 0.32}` | `Physics.Friction` | Roblox friction values, not coefficients |
| `SettleSpeed = 2.6`, `SettleSeconds = 0.9` | `Run` | limb jitter after impact |
| `SignBreakSpeed = 34` | `Physics.SignBreakSpeed` | makes the sign a real target, not a touch |
| `MuzzleClearance = 7.5` | `Launcher.MuzzleClearance` | keeps the whole body out of the barrel |

## 5. Re-running the checks

```bash
# unit + tuning checks, no Roblox needed (luau on PATH)
luau tests/run.luau

# static analysis of every source
tools/lint.sh

# regenerate the place file
python3 tools/make_place.py
```
