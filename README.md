# Ragdoll Crash Lab — Egg Retrieval

A Roblox expedition game: tune a cannon shot around changing crosswinds, land near wild nests, recover eggs, evade guardians, and bring eggs home safely. Back at the hub, train, upgrade your cannon and incubators, hatch pets, and equip pet perks.

The native Roblox place and readable Luau sources are in [`Ragdoll-Crash-Lab/`](Ragdoll-Crash-Lab/). The `public/RagdollCrashLab.rbxlx` copy is used by the repository's preview/download app.

## Play in Roblox Studio

1. Open `Ragdoll-Crash-Lab/RagdollCrashLab.rbxlx` in Roblox Studio.
2. Press **Play** and wait for the generated hub and HUD to load.
3. Aim and launch toward a nest. Use the wind/spread preview; Luck tightens the landing spread but does not increase launch range.
4. Collect eggs, avoid or escape guardians, then use the return gate to bank them. Lost expeditions do not bank carried eggs.
5. Train at the treadmill, buy upgrades, and use your personal hatchery/incubator.

The map is assembled by server scripts at runtime. The empty edit viewport before Play is expected. Do not publish the place or change account/API access settings as part of local testing.

## Controls and features

The on-screen controls support aiming, launch/reset, upgrades, pets and hatchery actions. Keyboard and touch inputs are also supported where available. The game has per-player lanes and expedition state; verify with multiple Studio test clients for concurrency and isolation.

Player data uses the existing `RagdollCrashLab_v1` store. Legacy balances, progression investments, upgrade records, pet ownership/equipment, and Safety Duck data are migrated rather than discarded. Persistence behavior still requires a published place with the appropriate Roblox Studio/API configuration; migration logic is covered by headless tests but live DataStore save/rejoin has not been verified in this environment.

## Development checks

From `Ragdoll-Crash-Lab/`:

```sh
LUAU=/path/to/luau node tools/run-scoring-tests.mjs
node tools/check-roblox-api.mjs
node tools/build-rbxlx.mjs
cp RagdollCrashLab.rbxlx ../public/RagdollCrashLab.rbxlx
```

The legacy `run-scoring-tests.mjs` filename is retained for compatibility; its assertions now cover egg-retrieval mechanics, integration contracts, and actual client boot. Studio gameplay, Roblox physics, touch devices, persistence/rejoin, and multiplayer remain separate manual checks.

See [`Ragdoll-Crash-Lab/README.md`](Ragdoll-Crash-Lab/README.md) and [`Ragdoll-Crash-Lab/TESTING.md`](Ragdoll-Crash-Lab/TESTING.md) for development and test details.
