# Egg Retrieval test plan and status

## Automated checks available in this checkout

From this directory:

```sh
LUAU=/path/to/luau node tools/run-scoring-tests.mjs
node tools/check-roblox-api.mjs
node tools/build-rbxlx.mjs
cp RagdollCrashLab.rbxlx ../public/RagdollCrashLab.rbxlx
```

The historical `run-scoring-tests.mjs` command now delegates to the redesign suite and actual client boot harness. Current headless coverage includes Luau compilation, launch reach and crosswind direction, Luck spread bounds, legacy v1 record migration, world/remote integration contracts, server reward retirement, and client startup. The separate Roblox API check validates used engine members against the checked-in API index. These checks do not simulate Roblox physics or a live DataStore.

Latest validation in this branch:

- Egg retrieval unit assertions: **19 passed**.
- Integration assertions: **8 passed**.
- Actual `init.client.lua` boot harness: **passed**.
- Luau syntax: **26 source files compiled**.
- Roblox API member check: **26 source files passed**.
- `.rbxlx` build and copy: generated from current `src/` and copied to `public/`.

## Studio checklist — still pending

Roblox Studio is not available in the headless authoring environment. Do not mark the following as passed until tested in Studio:

- [ ] Open the rebuilt `RagdollCrashLab.rbxlx`, press Play, and check client/server Output for startup errors.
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
