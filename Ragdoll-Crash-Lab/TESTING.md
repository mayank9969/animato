# Egg Retrieval test plan and status

## Automated checks available in this checkout

From this directory:

```sh
LUAU=/path/to/luau node tools/run-scoring-tests.mjs
node tools/check-roblox-api.mjs
node tools/build-rbxlx.mjs
cp RagdollCrashLab.rbxlx ../public/RagdollCrashLab.rbxlx
```

The historical `run-scoring-tests.mjs` command delegates to the egg-retrieval suite and actual client boot harness. Headless coverage includes Luau compilation, launch reach/crosswind/spread, migration, tutorial selection/render replacement, save-status transitions using a fake in-memory DataStore, Studio session isolation assertions, integration contracts, and client startup. The separate Roblox API check validates used engine members against the checked-in API index. These checks do not simulate Roblox physics, Roblox Studio, or a live DataStore.

Latest validation in this branch:

- Egg retrieval assertions: **33 passed**.
- Save-status assertions: **11 passed**, including `new → unsaved → saving → saved`, failed write, and fake Studio session with zero DataStore reads/writes.
- Tutorial assertions: **14 passed**, including launcher entry, landing, caught with/without an egg, prior banked inventory, safe return/bank, incubation/hatch, reset, retry, and one instruction per selector result.
- Safe-return reward assertions: **10 passed**, covering all three values, combined return payouts, unknown IDs, empty return, and cap clipping/normalization.
- Integration assertions: **55 passed**, including safe-gate proximity/state contracts, payout-on-bank ordering, UI/sign contracts, carry slowdown, and route-label/path-spec contracts.
- Actual `init.client.lua` boot + rendered tutorial/save-label checks: **passed**; six responsive layout cases passed (automated layout coverage, not visual Studio inspection).
- Luau syntax: **30 source files compiled**.
- Roblox API member check: **30 source files passed**.
- The active `.rbxlx` is generated from the current `src/` and mirrored to `public/`; Studio Play verification remains pending.

## Starter escape source audit (not a Studio measurement)

The lane-local geometry places Mossy Nest at `d=95`, its guardian 9 studs farther downrange at approximately `d=104` (away from the gate), and the safe gate at `d=-30`. The gate prompt's 11-stud activation radius leaves about 114 studs from the pickup point to its trigger range on a direct, continuous trail. Base walk speed is 16; the starter guardian remains at 13 studs/s with a 5.5-stud capture radius. This source geometry does not put the guardian between the egg and gate or start it inside capture range. The old 0.8-second alert left little time to finish the pickup/turn-around; it is now 2.5 seconds. A simple timing model with a 1.5-second pickup/turn reaction predicts a base-speed carrier clears the gate trigger outside capture range, while a stationary carrier is caught in roughly 2.8 seconds. This is a simplified 1D estimate, not a measured Roblox chase or proof of a live escape.

## Studio checklist — still pending

Roblox Studio is not available in the headless authoring environment. Do not mark the following as passed until tested in Studio:

- [ ] Open this branch's rebuilt `Ragdoll-Crash-Lab/RagdollCrashLab.rbxlx` (not `artifacts/RagdollCrashLab-visual-pass.rbxlx`), press Play, and check client/server Output for startup errors and warnings.
- [ ] Verify tutorial order in Play: launch, reach nest, pick up egg, evade guardian, safe-gate return/bank, incubate; confirm each old instruction disappears.
- [ ] Verify caught with no egg and caught while carrying an egg both clear carry guidance and show retry; check tutorial after reset/respawn and successful banking.
- [ ] Confirm Studio shows a persistent `STUDIO TEST` status and performs no production DataStore reads/writes; disposable profiles are not persistence evidence.
- [ ] Keep live DataStore tests separate. Production save transitions were exercised only against the suite's fake in-memory store; do not risk real player data.
- [ ] Confirm silent audio configuration produces no invalid asset-type Output warning. Music is unverified while no authorized uploaded audio ID is configured.
- [ ] Confirm walking, jumping, launcher interaction, aiming, wind arrow, predicted landing marker and spread ring.
- [ ] Check fresh-player default shot reaches the starter nest; test Cannon Power reach to the farther nest.
- [ ] Check aim labels and physical nest signs at laptop and phone sizes: predicted shot/nest distance, center hit versus spread edge, safe-bank value, hatchery coins/min, and danger.
- [ ] In the disposable Studio QA profile, launch/land near Mossy Nest, pick up one egg, and confirm `carriedEggs`/`expeditionState` in server QA status.
- [ ] Reach the safe gate and confirm exact +40/+75/+110 configured values, banked egg/discovery, actual paid coins in the return HUD, and server state cleared; return two eggs and confirm their values sum.
- [ ] Confirm empty return, capture, fall, reset and disconnect award zero egg-value coins; verify retry/repeated prompt cannot pay twice.
- [ ] Exercise the max-coin cap; the headless reward suite covers clipping, but live cap behavior still needs Studio confirmation.
- [ ] At starter speed, try both marked farther-nest return routes: the short red path must pass closer to the guardian; the longer green detour must remain traversable and avoid a guaranteed catch.
- [ ] Confirm Egg Satchel text matches the 18% movement slowdown only while carrying 2+ eggs.
- [ ] Confirm Luck and pet Luck tighten spread without changing reach.
- [ ] Collect an egg; verify guardian chase/capture behavior, carrying state, and safe-return gate banking.
- [ ] Reset, die, fall out of bounds, and disconnect during an expedition; check cleanup and that unsafe returns do not bank carried eggs.
- [ ] Run simultaneous expeditions with at least two test clients: confirm the course/eggs/guardians are shared and contestable, while each player's carried eggs, payout, and progression remain private.
- [ ] Use treadmill training, buy each upgrade, hatch/incubate/collect pets and verify effective perks and equipped followers.
- [ ] Verify hatchery interactions, controls and HUD layouts on desktop and touch/mobile aspect ratios.
- [ ] Test saved data migration, autosave, leave/rejoin, inventory/equipment preservation and Safety Duck behavior with a correctly configured DataStore.
- [ ] Check balances and progression pacing over multiple full expeditions.

## Compatibility contract

The existing `RagdollCrashLab_v1` data store remains in place. Headless migration assertions cover earned balance, legacy progression power and upgrade records, and pet ownership/equipment (including Safety Duck tier). No Studio save/rejoin test has been performed; do not infer persistence success from schema tests.
