# THE PLACE FILE — what it is and how it was made

`RagdollCrashLab.rbxlx` is a Roblox **XML place file** generated from the Luau sources in
`src/` by `tools/make_place.py`. It is not a hand-written mock and it does not contain
binary content: every line is the real XML Studio uses for a place.

## Contents

| Tree | Instances |
|---|---|
| `ReplicatedStorage.CrashLabShared` | ModuleScripts: Config, Scoring, Tuning, DataState, BusterRig, Preview, BalconySim |
| `ReplicatedStorage.CrashLabRemotes` | RemoteEvents: SetAim, RequestLaunch, RequestReset, RequestBuy, RequestState, RunEvent, StateEvent, Notice |
| `ServerScriptService.CrashLabServer` | Script (`RunContext = Legacy`) + ModuleScripts: Build, Course, Remotes, RunController, Store |
| `StarterPlayer.StarterPlayerScripts.CrashLabClient` | LocalScript + ModuleScripts: UiKit, CameraRig |
| Workspace / Lighting / StarterPlayer | the few properties the game expects (gravity, brightness, camera limits) |

The Course, launcher, Buster, crates, pins, pads and sign are **not** in the file: they
are generated at runtime by `CrashLabServer`, which keeps the place tiny and means there
is nothing to assemble by hand.

## Regenerating

```bash
python3 tools/make_place.py
```

The script:

1. reads every `.luau` file in the three source trees,
2. maps filenames to instance names (`init.server.luau` → the `CrashLabServer` Script,
   `init.client.luau` → the `CrashLabClient` LocalScript, everything else → a
   ModuleScript of the same name),
3. writes Roblox's property syntax (`<ProtectedString name="Source">`,
   `<string name="Name">`, `<bool>`, `<float>`, `<Color3>`, `<token name="RunContext">`),
4. re-parses its own output and fails loudly if a script has no source or an instance has
   no name.

Edit a source, run the script again, and the place file matches the repository exactly.

## If your Studio refuses the file

Roblox occasionally tightens its deserializer. In that case:

1. Create a new empty Baseplate place.
2. Follow `docs/EXPLORER.md` and paste the 17 sources into the three trees (about five
   minutes: one Script, one LocalScript, fifteen ModuleScripts).
3. Press Play. The result is identical — the `src/` tree is the source of truth and the
   place file is only a convenience wrapper.

## Why there is no `.rbxl` (binary) version

A binary place file needs Studio's serializer. Producing one here would mean writing an
opaque binary blob that could not be verified, so this project ships the XML place file
(which Studio opens natively) and the plain sources.
