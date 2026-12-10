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
- Integration assertions: **49 passed**.
- Actual `init.client.lua` boot + rendered tutorial/save-label checks: **passed**; six responsive layout cases passed.
- Luau syntax: **30 source files compiled**.
- Roblox API member check: **30 source files passed**.
- `.rbxlx` was rebuilt from current `src/`; root and `public/` copies match. Studio play-testing remains pending.

## Starter escape source audit (not a Studio measurement)

The lane-local geometry places Mossy Nest at `d=95`, its guardian 9 studs farther downrange at approximately `d=104` (away from the gate), and the safe gate at `d=-30`. The gate prompt's 11-stud activation radius leaves about 114 studs from the pickup point to its trigger range on a direct, continuous trail. Base walk speed is 16; the starter guardian remains at 13 studs/s with a 5.5-stud capture radius. This source geometry does not put the guardian between the egg and gate or start it inside capture range. The old 0.8-second alert left little time to finish the pickup/turn-around; it is now 2.5 seconds. A simple timing model with a 1.5-second pickup/turn reaction predicts a base-speed carrier clears the gate trigger outside capture range, while a stationary carrier is caught in roughly 2.8 seconds. This is a simplified 1D estimate, not a measured Roblox chase or proof of a live escape.

## Studio checklist — still pending

Roblox Studio is not available in the headless authoring environment. Do not mark the following as passed until tested in Studio:

- [ ] Open this branch's rebuilt `Ragdoll-CrashLab/RagdollCrashLab.rbxlx` (not an older `Test-*.rbxlx` copy), press Play, and check client/server Output for startup errors.
- [ ] Verify tutorial order in Play: launch, reach nest, pick up egg, evade guardian, safe-gate return/bank, incubate; confirm each old instruction disappears.
- [ ] Verify caught with no egg and caught while carrying an egg both clear carry guidance and show retry; check tutorial after reset/respawn and successful banking.
- [ ] Confirm Studio shows a persistent `STUDIO TEST` status and performs no production DataStore reads/writes; disposable profiles are not persistence evidence.
- [ ] Keep live DataStore tests separate. Production save transitions were exercised only against the suite's fake in-memory store; do not risk real player data.
- [ ] Confirm silent audio configuration produces no invalid asset-type Output warning. Music is unverified while no authorized uploaded audio ID is configured.
- [ ] Confirm walking, jumping, launcher interaction, aiming, wind arrow, predicted landing marker and spread ring.
- [ ] Check fresh-player default shot reaches the starter nest; test Cannon Power reach to the farther nest.
- [ ] Confirm Luck and pet Luck tighten spread without changing reach.
- [ ] Collect an egg; verify guardian chase/capture behavior, carrying state, and safe-return gate banking.
- [ ] Reset, die, fall out of bounds, and disconnect during an expedition; check cleanup and that unsafe returns do not bank carried eggs.
- [ ] Run simultaneous expeditions with at least two test clients and verify private state/world isolation.
- [ ] Use treadmill training, buy each upgrade, hatch/incubate/collect pets and verify effective perks and equipped followers.
- [ ] Verify hatchery interactions, controls and HUD layouts on desktop and touch/mobile aspect ratios.
- [ ] Test saved data migration, autosave, leave/rejoin, inventory/equipment preservation and Safety Duck behavior with a correctly configured DataStore.
- [ ] Check balances and progression pacing over multiple full expeditions.

## Compatibility contract

The existing `RagdollCrashLab_v1` data store remains in place. Headless migration assertions cover earned balance, legacy progression power and upgrade records, and pet ownership/equipment (including Safety Duck tier). No Studio save/rejoin test has been performed; do not infer persistence success from schema tests.
