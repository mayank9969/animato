# Exact Roblox Explorer hierarchy

There are **three script trees** and no hand-placed map. The Crashyard, launcher,
Buster, crates, pins, pads and sign are all generated at runtime by
`ServerScriptService.CrashLabServer` into `Workspace.CrashLabYard`.

`ClassName` below is the Studio class to insert. File names map 1:1 to the sources in
`src/`.

## 1. The hierarchy to create in Studio

```
Workspace
└── (nothing manual — CrashLabYard is created at runtime)

ReplicatedStorage
├── CrashLabShared                      Folder
│   ├── Config                          ModuleScript   src/ReplicatedStorage/CrashLabShared/Config.luau
│   ├── Scoring                         ModuleScript   .../Scoring.luau
│   ├── Tuning                          ModuleScript   .../Tuning.luau
│   ├── DataState                       ModuleScript   .../DataState.luau
│   ├── BusterRig                       ModuleScript   .../BusterRig.luau
│   ├── Preview                         ModuleScript   .../Preview.luau
│   └── BalconySim                      ModuleScript   .../BalconySim.luau
└── CrashLabRemotes                     Folder         (optional: the server creates it at runtime)
    ├── SetAim                          RemoteEvent
    ├── RequestLaunch                   RemoteEvent
    ├── RequestReset                    RemoteEvent
    ├── RequestBuy                      RemoteEvent
    ├── RequestState                    RemoteEvent
    ├── RunEvent                        RemoteEvent
    ├── StateEvent                      RemoteEvent
    └── Notice                          RemoteEvent

ServerScriptService
└── CrashLabServer                      Script         src/ServerScriptService/CrashLabServer/init.server.luau
    ├── Build                           ModuleScript   .../Build.luau
    ├── Course                          ModuleScript   .../Course.luau
    ├── Remotes                         ModuleScript   .../Remotes.luau
    ├── RunController                   ModuleScript   .../RunController.luau
    └── Store                           ModuleScript   .../Store.luau

StarterPlayer
└── StarterPlayerScripts
    └── CrashLabClient                  LocalScript    src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.luau
        ├── UiKit                       ModuleScript   .../UiKit.luau
        └── CameraRig                   ModuleScript   .../CameraRig.luau
```

Notes that matter when pasting:

* `CrashLabServer` must be a **Script** (RunContext `Legacy`), it is the only server
  entry point. Its five child modules are `ModuleScript`s.
* `CrashLabClient` must be a **LocalScript** in `StarterPlayerScripts`; its two child
  modules are `ModuleScript`s.
* Module names are part of the public API: `require(script.Parent.Build)`,
  `require(ReplicatedStorage.CrashLabShared.Config)` etc. Keep the names.
* Do **not** put `CrashLabClient` inside `StarterCharacterScripts`; it controls the
  camera and the HUD, not the character.
* The eight RemoteEvents are created automatically if missing
  (`CrashLabServer/Remotes.luau`); creating them by hand is optional and matches the
  generated place file.

## 2. What the runtime creates

After pressing Play, `Workspace.CrashLabYard` contains one model per player:

```
Workspace
└── CrashLabYard                         Model
    ├── LaneTemplate                     Model   (cloned once per player, parked here)
    └── Lane_1 … Lane_4                  Model   (one per player, X = (n-1) × 80 studs)
        ├── LaneOrigin                   Part    (lane-local (0,0,0): distance is measured here)
        ├── BusterMarker                 Part    (invisible body-centre marker for the camera)
        ├── OperatorSpawn                Part    (invisible pad the server drops the avatar on)
        ├── OperatorPad                  Part    yellow deck marking
        ├── ControlDeck                  Part    raised deck
        ├── CourseFloor                  Part    320 studs of course, x=-15…340
        ├── AsphaltStrip, Turf, HazardStripe, SideWall, Backstop, BackstopSign,
        │   DistanceMarker, Cone, ConeTip, ConeStripe, BannerPost, Banner
        ├── Launcher                     Model   (turntable, barrel, muzzle ring, spring, tank, upgradable extras)
        ├── UpgradeBoard                 Part    (SurfaceGui text, no assets)
        ├── PersonalBestBoard            Part    (SurfaceGui text rewritten with live bests)
        ├── SafetySign                   Part    "DON'T WORRY, WE HAVE MORE BUSTERS."
        ├── Crate_01 … Crate_15          Part    PropKind=crate, PropId=crate_01…, 50 points
        ├── Pin_01 … Pin_10              Part    PropKind=pin, PropId=pin_01…, 100 points
        ├── Basin                        Model   (Bronze/Silver/Gold pads + FinalSign)
        │   └── FinalSign                Model   12 plank parts PropKind=sign + face plate
        ├── Props                        Folder  (crates + pins live here)
        ├── Dummies                      Folder  (the live articulated Buster)
        ├── Debris                       Folder  (transient smashed parts, capped + cleaned)
        └── Effects                      Folder  (transient comic stars, capped + cleaned)

`ReplicatedStorage` gains `CrashLabRemotes` (the eight RemoteEvents) if it did not
already exist. There is no duplicate "ghost" Buster: the body you see in the cradle is
the real server dummy, and the client only draws the yellow trajectory dots.
```

Every scoring prop carries the attributes `PropKind` (`crate` / `pin` / `sign`),
`PropId`, `LaneIndex`, `Points`, `HomeCFrame` and `Busted`. The server only accepts a
hit when `LaneIndex` equals the player's own lane, which is how one lane can never score
for another.

## 3. Studio settings the scripts set for you

| Setting | Value | Set by |
|---|---|---|
| `Workspace.Gravity` | 196.2 | `Config.Physics.Gravity` via the bootstrap |
| `Lighting.ClockTime` / `Brightness` | 14.5 / 2.2 | bootstrap |
| Collision groups | `CrashLabBuster`, `CrashLabLauncher`, `CrashLabProps` | `Build.SetupCollisionGroups()` |
| Buster ↔ launcher collisions | disabled (plus 7.5 studs of muzzle clearance) | same |
| Studio `Baseplate` / `SpawnLocation` | removed on start | bootstrap (so nobody spawns in the void) |

If you build by hand and your place still has a Baseplate, the bootstrap removes it; the
lane spawn pad is a plain invisible part and the server teleports characters onto it.

## 4. Setup checklist

1. Insert the trees above (or open `RagdollCrashLab.rbxlx`).
2. `ServerScriptService.CrashLabServer` properties: `Disabled = false`.
3. `StarterPlayer.StarterPlayerScripts.CrashLabClient` properties: `Disabled = false`.
4. **Game Settings → Security → Enable Studio Access to API Services** if you want
   saving to work in Studio. Without it the game still runs, but every session reports
   `TEMPORARY SESSION — SAVES DISABLED` in the top-right of the HUD (by design).
5. Press Play. Within a second you should see the deck, the blue cannon with Buster
   loaded, yellow trajectory dots and the far sign; the HUD shows `COINS 0`.
6. Click LAUNCH (or press Space). First shot at the default 22° pitch lands in the first
   crate stack.
