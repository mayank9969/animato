# Egg Retrieval — Roblox Studio project

This project is the native Roblox Studio implementation for an egg-retrieval expedition loop. Players aim the cannon using the shared wind and bounded spread preview, launch toward individual nests, retrieve eggs while avoiding guardians, and return safely to bank them. Training, Cannon Power, Luck, carry capacity, incubation, hatcheries and pet perks support progression.

The server builds a personal hub/lane for each player. It includes the launcher, starter and farther nests with guardians, return gate, treadmill and personal hatchery/incubator. Expeditions and carried eggs are server-authoritative and independent per player.

## Open and play

Open `RagdollCrashLab.rbxlx` in Roblox Studio and press **Play**. The world is generated at runtime, so a sparse Edit-mode viewport is normal. Use the on-screen guide and controls to aim, launch, collect and return. The `public/RagdollCrashLab.rbxlx` file in the repository root is a copy for the preview/download app.

## Source layout

- `src/ReplicatedStorage/CrashLab/`: shared configuration, launch/spread math, and remotes.
- `src/ServerScriptService/CrashLabServer/`: world construction, persistence/migration, authoritative launches, expeditions, pets and upgrades.
- `src/StarterPlayer/StarterPlayerScripts/CrashLabClient/`: controls, preview effects and HUD.
- `tests/`: headless migration, math and integration assertions.
- `tools/`: Luau test runner, Roblox API check, and `.rbxlx` generator.

## Validate and build

A Luau CLI is needed by the headless test runner (set `LUAU` to its executable if it is not on `PATH`). From this directory run:

```sh
LUAU=/path/to/luau node tools/run-scoring-tests.mjs
node tools/check-roblox-api.mjs
node tools/build-rbxlx.mjs
cp RagdollCrashLab.rbxlx ../public/RagdollCrashLab.rbxlx
```

`run-scoring-tests.mjs` is a historical filename; the suite validates egg retrieval, legacy data migration, launch math, integration contracts, and client boot. Run the focused suite with `node tools/run-egg-retrieval-tests.mjs` as well.

## Studio-only QA panel

During **Studio Play** (including local multi-client tests), use the **QA TOOLS** button at the top-right of the game view (or press **F8**) to open the isolated test panel. It offers a fresh disposable-profile reset, separate coin grants, bounded upgrade values, Calm/left/right crosswinds, repeatable spread seeds, named trip-skipping teleports, expedition reset, labeled QA egg/pet grants, incubation time advance, and server-confirmed expedition/hatchery/payout/pet status. Use the normal game HUD, prompts, PETS panel, incubator, and collector to verify the actual gameplay paths after arranging a test state.

Every server QA handler rechecks `RunService:IsStudio()`, requires the caller's session-only profile and owned lane, and accepts only bounded named inputs. The panel and its remote are not created outside Studio. Studio profiles bypass the production DataStore entirely and never persist; **Reset Test Profile** restores disposable fresh-player values, and leaving the Studio session discards them. Coin grants are separate from pet grants so the normal Hatch 1/3, Auto Hatch, Equip and Unequip controls can still be tested.

## Data compatibility and test boundaries

The existing `RagdollCrashLab_v1` DataStore is retained for non-Studio play. Migration preserves earned balances, old progression power and upgrade records, and owned/equipped pets including Safety Duck. Studio Play uses disposable, non-persisting profiles; published DataStore save/rejoin behavior has not been validated by the headless suite.

Headless checks do not emulate Roblox physics or real client/server scheduling. Studio playtests remain required for guardian behavior, death/reset/fall/disconnect cleanup, simultaneous expeditions, hatchery interactions, UI layout and touch controls, published DataStore save/rejoin, and overall progression balance. QA grants only arrange test conditions; they do not verify feature behavior. Do not describe those checks as passed unless run in Studio.
