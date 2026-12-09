# Coordinates, units and colours

All models are authored in **Sculta space** and exported to `.glb`, which Roblox Studio imports
with the standard Insert > Import 3D dialog.

| | Sculta (authoring) | Roblox (game code) | glTF (.glb) |
|---|---|---|---|
| sideways | `+X` | `+X` | `+X` |
| **up** | **`+Z`** | **`+Y`** | `+Y` |
| **forward (the face/chest side)** | **`+Y`** | **`−Z`** | `−Z` |

So the mapping is `sculta(x, y, z) = roblox(x, −z, y)`.

* **1 Sculta unit = 1 Roblox stud** (Roblox imports glTF as studs at 1:1). Instead of `units("m")`
  the scripts use `units("cm")` and multiply every Roblox stud by 100 — the `.glb` stays in
  metres for any other consumer, and the numbers in the scripts are readable next to
  `DummyBuilder.lua`.

Colours are the game's `Build.Colors`, converted sRGB -> 0..1:

| Name | RGB | Sculta |
|---|---|---|
| Yellow (Buster) | 255, 205, 0 | `(1.0, 0.803, 0.0)` |
| Blue (launcher) | 0, 110, 255 | `(0.0, 0.431, 1.0)` |
| DarkBlue | 12, 48, 130 | `(0.047, 0.188, 0.510)` |
| Black | 25, 25, 28 | `(0.098, 0.098, 0.110)` |
| White | 245, 245, 245 | `(0.961, 0.961, 0.961)` |
| Concrete | 165, 165, 170 | `(0.647, 0.647, 0.667)` |
| Red | 230, 55, 50 | `(0.902, 0.216, 0.196)` |
| Gold (hat) | 255, 205, 45 | `(1.0, 0.803, 0.176)` |

## Sculta's render view labels are reversed (verified 2026-12-08)

`sculta-3d eval --view front` looks at the **−Y** side; `--view back` looks at **+Y**. Checked by
placing a single sphere at +Y and rendering all four views: it only appears in `back`. So in the
4-view quad previews, the panel labelled **B** is Buster's face/chest side and **F** is his back.
This affects the PNG previews only — the exported `.glb` is correct, with the face on glTF −Z
(Roblox forward), and `tools/build-models.mjs` asserts that on every build.
