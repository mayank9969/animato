# 3D character models

Buster and the Crash Launcher as real, watertight 3D models — `.glb` files you import straight
into Roblox Studio with **Insert → Import 3D**.

| File | Parts | What it is |
|---|---:|---|
| `buster.glb` | 13 | Buster as he first appears: neutral face, no upgrades. |
| `buster-shocked.glb` | 13 | Mid-flight expression: eyes wide, mouth an O. |
| `buster-happy.glb` | 15 | Good landing: squashed eyes, smile. |
| `buster-cringe.glb` | 15 | Impact: eyes shut, grimace. |
| `buster-golden.glb` | 15 | Base dummy wearing the Golden Hardhat. |
| `buster-fully-upgraded.glb` | 30 | Every tier-3 cosmetic + the hat (renders only). |
| `launcher.glb` | 21 | The pneumatic cannon, from `CourseBuilder.buildLauncher`. |

Full size + part list: [`out/manifest.json`](out/manifest.json).

## How they are made

Built with [Sculta](https://github.com/wrong-nebula/sculta) — a pure-Rust headless modelling
engine with a CLI. It is a **build-time tool only**: nothing from it is redistributed here, and
the `.sculta` scripts are original to this project.

```bash
node tools/build-models.mjs            # all seven models
node tools/build-models.mjs buster     # one target
```

Each build asserts `--strict` watertightness (every part `WT=ok`, `NM=0`) and then re-reads the
exported `.glb` to verify orientation and scale against the game's own numbers — head height
3.8 studs, arm outer edge at x −2.8, the face on −Z (Roblox forward), feet at the bottom. If a
model were exported mirrored or in the wrong unit, the build fails instead of shipping.

### Source layout

```
art/sculta/
├── 00-coordinates.md        axes, units, colour table
├── parts/
│   ├── body.sculta          torso + chest target + head + arms + legs + bands
│   ├── face-neutral.sculta  eyes + mouth (default)
│   ├── face-shocked.sculta
│   ├── face-happy.sculta
│   ├── face-cringe.sculta
│   ├── cosmetic-hat.sculta  Golden Hardhat
│   ├── upgrade-rubber.sculta    red bumpers/helmet
│   ├── upgrade-bearings.sculta  skate wheels
│   └── launcher.sculta      the cannon
└── out/                     generated .sculta + .glb + .png + manifest
```

A variant is just `body + one face + any layers`, so every expression is the same rig and lines
up stud-for-stud with `DummyBuilder.lua`.

> **Reading the preview PNGs.** Each `out/*.png` is Sculta's 4-view quad, and its **F** and **B**
> labels are the reverse of what you would guess: **F** looks at Sculta's −Y, which is Buster's
> **back**, and **B** looks at +Y, which is his **face** and chest target. (Proven by putting a
> sphere on +Y only and rendering every view: it appears in *back*.) The `.glb` itself is correct
> — the face is on glTF −Z, i.e. Roblox forward — and the build asserts it.

## Axis convention (the thing that goes wrong)

Sculta is Z-up, Roblox is Y-up, and Roblox forward is −Z.

| | Sculta | Roblox | glTF |
|---|---|---|---|
| sideways | `+X` | `+X` | `+X` |
| up | **`+Z`** | **`+Y`** | `+Y` |
| forward (face/chest) | **`+Y`** | **`−Z`** | `−Z` |

`sculta(x, y, z) = roblox(x, −z, y)`. No `units()` call is made, so **1 Sculta unit = 1 Roblox
stud**. Verified against `DummyBuilder.lua`: the eye spheres land on y 2.625…3.075 and the head
on y 1.4…3.8, matching the code to ~0.01 studs.

## How the models are used in game

**They do not replace the ragdoll rig, on purpose.** The ragdoll *is* the constraint rig — six
Parts joined by BallSocketConstraints with no Humanoid — and the scoring/physics is pinned by
`Config`. One imported mesh cannot be split across six joints.

So the models are a **visual layer**:

1. In Studio: **Insert → Import 3D** → pick `art/sculta/out/buster.glb`.
2. Studio creates MeshParts named after the `.glb` nodes: `torso`, `head`, `arm_l`, `arm_r`,
   `leg_l`, `leg_r`, plus the bands/eyes/mouth.
3. Register them (from a server script) and the mesh rides each rig part as a massless,
   non-colliding `WeldConstraint`:
   ```lua
   local ModelImport = require(game.ServerScriptService.CrashLabServer.ModelImport)
   ModelImport.setMesh("Torso", importedTorso)
   ModelImport.setMesh("Head",  importedHead)
   -- ...arms and legs; then DummyBuilder calls attachRig automatically
   ```

`Config.Visual.enabled` is **false by default**, so `ModelImport.attachRig()` returns 0 and the
game draws the Part-built Buster exactly as before. Physics, part counts and all 55 unit-test
assertions are unaffected.

## Honest status

* Geometry is generated and numerically verified against the game code — see the build asserts.
* The `.glb` files have **not** been imported into Roblox Studio: no Studio is available in the
  authoring environment, so the Import 3D round-trip, the material names, and how the meshes look
  in-engine are **untested**. Treat the first import as a check, not a formality.
* `MuzzleHole` and the eye spheres are separate solid pieces sitting inside other solids rather
  than true booleans, matching how `DummyBuilder.lua` builds them from overlapping Parts.
