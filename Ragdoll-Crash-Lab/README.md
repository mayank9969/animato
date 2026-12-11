# Egg Retrieval — Roblox Studio project

This project is the native Roblox Studio implementation for an egg-retrieval expedition loop. Players aim the cannon using the shared wind and bounded spread preview, launch toward individual nests, retrieve eggs while avoiding guardians, and return safely to bank them. Training, Cannon Power, Luck, carry capacity, incubation, hatcheries and pet perks support progression.

The server builds one shared hub and course for the server. Players have private run and expedition state and personal saved progression, while the three nest eggs and guardians are shared world objects that can be contested. Cannon stations and their queues are also shared and managed server-side. The starter, bramble, and skyline nests lead back to the safe gate; a confirmed return banks each egg and pays its configured one-time value. The Skyline fork has a narrow, near-direct red shortcut and a connected, wider green outer detour that is about 17 studs longer on the authored path. Choosing the red footprint increases the guardian's pursuit speed; choosing the green footprint slows it. The Bramble Fox now adds a server-timed, telegraphed pounce: it locks its direction during a 0.65-second tell, then commits to a short leap, so a sideways dodge can beat it; it cancels if the carrier opens enough distance and has a recovery cooldown. The nest gives a 1.8-second visual warning before movement. These route footprints, route choice, and movement speeds are configured once and shared by the world builder, server pursuit code, and headless simulation. Incubation and passive hatchling income are additional progression, not a replacement for the return bonus.

The pet dispenser keeps the existing Runner, Aim, and Hatch roles (speed, landing-spread, and hatch-speed support), odds, saved IDs, and perk values. The supplied rigs replace the former silhouettes: Wicklow is the Runner, Bounder is the Aim pet, Peg is the Hatch pet, and Tuckle replaces the legacy tier-unlocked Safety Duck follower. The supplied `.rbxmx` models include Motor6D rigs and authored Idle, FollowWalk, Happy, and PerkReaction clips; a client-side pose player drives those clips without uploaded animation IDs. The current `.rbxmx` rigs have empty MeshIds, so the client removes those placeholders and displays the colored blockout Parts. The final pet GLBs are now present in the asset pack, but the game still uses blockout pet meshes until those models are imported and wired in Studio; the imported map/egg visuals are handled separately as described in `ASSET_INTEGRATION.md`. The Peg rest-pose GLB in the pack was derived from the animated rig's authored default transforms with its animation clips removed. Animation playback is configured but remains unverified in Roblox Studio. Pet rigs and animation data are embedded by `tools/build-rbxlx.mjs`; `node tools/generate-pet-animation-data.mjs` refreshes the checked-in Luau animation module from the supplied JSON sources. Roblox Studio import, animation, and device rendering are not verified here.

The upgrade shop shows the next tier's exact coin cost, effect, and trade-off. The HUD separately counts carried eggs at risk and safely banked eggs; bank results continue to show the actual amount paid.

## Open and play

Open `RagdollCrashLab.rbxlx` in Roblox Studio and press **Play**. The world is generated at runtime, so a sparse Edit-mode viewport is normal. Use the on-screen guide and controls to aim, launch, collect and return. The `public/RagdollCrashLab.rbxlx` file in the repository root is a copy for the preview/download app.

For importing the supplied map, egg, and scenery GLBs into the game without changing the gameplay geometry, follow [`ASSET_INTEGRATION.md`](ASSET_INTEGRATION.md). Roblox Studio import is a manual step; the generated place contains the optional visual bridge but not the imported mesh instances.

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

### Two-client race and chase checks (Studio required)

Use **Test → Start** with two local clients and a server. To check shared egg ownership, have both players trigger the same egg prompt at nearly the same time: exactly one should collect it, the other should be told it is unavailable, and the egg must not appear in both carry lists. For capture cleanup, let one player collect an egg and get caught while the other stays in the hub: the carrier must lose only the carried egg, the nest should reset, and no bank payout should occur. For gate arrival, arrange two valid carried trips and have each player enter the safe gate together: each trip should pay once, duplicate gate callbacks must not duplicate either payout, and neither player's state should affect the other's trip. These are manual Studio acceptance steps; headless claim/bank tests are not a substitute for a live two-client run.

## Data compatibility and test boundaries

The existing `RagdollCrashLab_v1` DataStore is retained for non-Studio play. Migration preserves earned balances, old progression power and upgrade records, and owned/equipped pets including Safety Duck. Studio Play uses disposable, non-persisting profiles; published DataStore save/rejoin behavior has not been validated by the headless suite.

Headless checks do not emulate Roblox physics or real client/server scheduling. The route assertion uses configured 2D footprints, authored waypoints, and the configured pursuit speeds; it is a deterministic movement model, not a Humanoid or Studio traversal test. Bank-claim tests exercise the server's synchronous per-player state gate, not a live multi-client race. Studio playtests remain required for guardian behavior, death/reset/fall/disconnect cleanup, simultaneous expeditions, hatchery interactions, UI layout and touch controls, published DataStore save/rejoin, and overall progression balance. QA grants only arrange test conditions; they do not verify feature behavior. Do not describe those checks as passed unless run in Studio.
