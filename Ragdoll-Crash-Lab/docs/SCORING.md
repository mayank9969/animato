# SCORING & MECHANICS REFERENCE (implementation truth)

This document describes what the code actually does. The code is the authority:
`src/ReplicatedStorage/CrashLabShared/Scoring.luau` is the only place a score is
computed, and `Config.luau` is the only place a tunable value lives.

---

## 1. Formula

```
baseScore   = floor(distance × 2)
cratePoints = (unique crates directly hit this run) × 50
pinPoints   = (unique pins directly hit this run) × 100
landing     = 0 | 200 (Bronze) | 400 (Silver) | 800 (Gold)      -- at most one
signPoints  = 0 | 1500                                          -- at most once
total       = baseScore + cratePoints + pinPoints + landing + signPoints
coins       = ceil(total / 10)                                  -- as an integer
```

* **distance** is the *maximum forward horizontal progress* of Buster's body centre,
  measured in lane-local space from `LaneOrigin` (the launch origin). It is not the
  path length, not the final resting spot if Buster rolled backwards, and not height.
  It is recomputed from server-measured positions every Heartbeat and only ever grows.
* **Unique props**: `run.crates[propId]` / `run.pins[propId]` are sets. Limb thrash,
  rolling debris and lingering contact can not pay twice.
* **Landing**: evaluated once, on the final resting body centre, against concentric
  pad circles (Bronze r=9 at z=258, Silver r=8 at z=284, Gold r=7 at z=308, all on the
  lane centre line). If Buster rests between pads there is no bonus. Only the nearest
  containing pad pays.
* **Sign**: the twelve plank parts share the sign id. To pay, Buster must touch them
  while still moving at ≥ `Config.Physics.SignBreakSpeed` (34 studs/s), so a slow roll
  into the sign does not count. Paid once per run.
* **Float guard**: `floor()` gets a 1e-6-stud epsilon so a CFrame readback of
  99.99999999 still counts as 99 studs. Nothing else is rounded upward.

Asserted in `tests/run.luau` (177 assertions, all passing):

| Case | Expected |
|---|---|
| 100 studs + 3 crates | 350 points, 35 coins |
| 180 studs + 8 pins | 1 160 points, 116 coins |
| 90 studs + 1 crate | 230 points, 23 coins |
| 140 studs, 0 props | 280 points, 28 coins |
| 0 studs, Gold landing | 800 points, 80 coins |
| 315 studs + 15 crates + 10 pins + Gold + sign | 4 680 points, 468 coins |
| 351 points | 36 coins (ceil, not round) |

## 2. Run lifecycle and reset

```
ready ──Launch──► launched ──settled/timeout/oob──► result ──reset/6 s──► ready
                     └──────────── manual RESET ──────────┘
```

* One live run per lane, keyed by a unique `runId` plus a `finished` flag.
* **Finish** requires *all* of: a body part within 3.6 studs of the ground, every body
  part slower than `SettleSpeed` (2.6 studs/s), at least `MinRunSeconds` (2 s) elapsed,
  continuously for `SettleSeconds` (0.9 s). Slow flight never finishes a run because it
  is not grounded. `MaxRunSeconds` (25 s) is a hard bound.
* **Manual reset during flight** finalises the live run exactly once (paying whatever
  it earned), then clears the dummy, restores every prop to its home CFrame, deletes
  debris and effects, rebuilds the cradle Buster and re-enables the aim controls.
  A duplicate reset within 0.25 s of the same run id is ignored, so a double-click
  cannot pay twice.
* **Death / interruption**: the camera returns through the server `Reset` event or the
  client's own reset handler; the lane is independent of the character's Humanoid.
* **Auto reset**: after `ResultCameraHold` (6 s) the result view is cleaned up and the
  lane returns to `ready`.

## 3. Launch physics

* Speed = `Config.Launcher.BaseSpeed` (150 studs/s) × (1 + 0.15 × Heavy Spring tier).
* Velocity = `AimDirection(yaw, pitch) × speed`: standard projectile physics at
  `Workspace.Gravity = 196.2`, no fake forces, no scripted outcome.
* Spawn height at the default 22° pitch is 7.5 studs above the deck, so a body span of
  ±2.7 studs still starts clear of the floor; the launcher parts are in their own
  collision group and cannot collide with Buster anyway.
* Buster spawns 7.5 studs past the muzzle, so all ten body parts start outside the
  barrel before the first simulation step.
* Upgrades change *physics*, not outcomes: spring adds speed, rubber adds a bounded
  bounce assist (max 9 per run, ceiling 0.86), bearings reduce sliding friction. Aim
  still matters: ±15° yaw costs real distance (see the sweep in `docs/TUNING.md`).

## 4. Articulated ragdoll (not a Humanoid state change)

Buster has **no Humanoid**. He is ten blocky parts plus two boots and a welded face,
held in one rigid pose while loaded, then physically articulated at launch:

| Joint | Constraint | Limit |
|---|---|---|
| Neck | BallSocketConstraint | 45° cone, ±45° twist |
| Left/Right Shoulder | BallSocketConstraint | 80° cone |
| Left/Right Elbow | HingeConstraint | −120°…0° |
| Left/Right Hip | BallSocketConstraint | 70° cone |
| Left/Right Knee | HingeConstraint | −90°…0° |

Each joint owns a `Motor6D` (enabled while loaded, disabled at launch) and a pair of
`Attachment`s shared by the physics constraint (disabled while loaded, enabled at
launch). `BusterRig.SetRigid` flips both sets together, which is the whole ragdoll switch. Joint pivots are chosen at the *roomiest* point inside the overlap of the two
parts, so limbs cannot visually separate when a limit is reached (asserted by the
"pivot inside parent volume" tests).

## 5. Trajectory preview

`Preview.Compute` integrates the same `Tuning.LaunchState` at 60 Hz with the same
gravity and the same spawn offset the server uses, and stops at first ground contact or
the backstop. It draws at most 36 neon dots (one every 3 studs), refreshed at most every 50 ms.
It intentionally does not predict bounces, prop hits or ragdoll limb motion.

## 6. Multiplayer isolation

* Every player gets a cloned lane at `X = (laneIndex − 1) × 80` studs; lane half-width
  is 28 studs, so a ±15° shot with side scatter stays inside its own walls.
* All server logic is per-controller (per player) and reads `LaneIndex` attributes, so
  launch, hits, rewards, reset, debris and cleanup are lane-scoped.
* A lane is destroyed and its controller released when the player leaves; the ghost
  replica folder is removed with it.
* Maximum 4 lanes. A 5th player stays inactive until a lane frees up.

## 7. Economy

| Item | Values |
|---|---|
| Heavy Spring | 3 tiers, 20 / 100 / 300 coins, +15 % speed each |
| Superball Rubber | 3 tiers, 70 / 175 / 400 coins, +0.11 bounce each |
| Greased Bearings | 3 tiers, 90 / 225 / 500 coins, friction 0.85 → 0.32 |
| Golden Hardhat | free, unlocked by breaking the sign once |

Purchases are validated and debited on the server from `Config.Upgrades`; the client
never sends a price. No real-money purchase exists in this build.
