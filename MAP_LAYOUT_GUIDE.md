# Map layout + assembly guide

Units are **studs** (1 glTF unit = 1 stud). Y is up. **Front of every module = -Z** (matches Roblox LookVector). The walking surface is **y = 0**.

## Pivot / origin rule
Origin of every module = centre of its footprint at floor-contact level. Floor tiles, lane sections, boardwalks and plazas have their **top surface at y=0** (thickness goes below). Everything else stands with its lowest point at y=0. Overhead items (beams, hanging lamp) are placed at the Y listed in the layout JSON.

Roblox sets a Model's pivot to the **bounding-box centre** by default after a 3D import, so `RCL_MapAssembler.lua` adds the module's bounding-box centre (from the table below) before `PivotTo`. If your import keeps the original origin instead, set `PIVOT_MODE = "ORIGIN"` in the script.

## World plan (north / up = -Z)
- Hub 80x80 centred (0,0,0): floor x,z in [-40,40]; padded walls on the perimeter; opening in the front wall for the launch lane and for the safe gate side.
- Hatchery room: x -88..-40, z -16..16, entered through the workshop door at (-40,0,0).
- Cannon station: (0,0,-26), barrel points -Z.
- Launch lane: 11 floor sections (16x16) centres z = -48 ... -208, x=0. Distance markers (25/50/100/150) at x=+-12.4. Landing zone pad 32x32 at (0,0,-232).
- Nest area: plateau (80 dia.) centred (20,0,-290). Five nests, five egg models, rocks, trees, cover, guardian area at about (40,0,-322).
- Safe gate arch at (32,0,-52), bank pad under it, two 20x20 plaza tiles at z=-66.
- INNER route (short, narrow, risky): 6-wide path along x=32 from z=-252 to z=-76 (about 176 studs). Rock pieces, stepping stones, hazard markers (triangle signs + cones), hazard barrier.
- OUTER route (long, wide, safer): 12-wide boardwalk from the plateau east side (x~54,z=-270) east to x=92, south along x=92 to z=-66, west to the plaza (x=62). About 275 studs. Rails, cover posts/planters, green lantern markers.
- Both routes end at the same plaza + gate.

## Module table (size in studs, bounding-box centre in module space)
| module | size X x Y x Z | bbox centre |
|---|---|---|
| `RCL_Bush_Cover` | 7.71 x 4.28 x 5.32 | 0.099, 1.82, -0.433 |
| `RCL_Cannon_Station` | 11.48 x 9.28 x 11.77 | 0, 4.64, -0.143 |
| `RCL_Cover_LogBarrier_8` | 8.1 x 2.61 x 2.75 | 0, 1.043, 0.273 |
| `RCL_Cover_StoneWall_8` | 7.9 x 3.4 x 1.8 | -0.5, 1.7, 0 |
| `RCL_Decor_GlowMushrooms` | 4.23 x 2.2 x 2.66 | 0.052, 1.1, 0.105 |
| `RCL_Egg_AmberTeardrop` | 2.43 x 3.5 x 2.41 | 0.009, 1.75, 0 |
| `RCL_Egg_BrassStitched` | 3.04 x 3.02 x 3.04 | 0, 1.51, 0 |
| `RCL_Egg_GlowRibbed` | 2.51 x 3.2 x 2.51 |  |
| `RCL_Egg_MintSpeckle` | 2.49 x 3 x 2.49 | 0, 1.5, 0 |
| `RCL_Egg_MossyPatch` | 3.2 x 3.05 x 3.2 | 0, 1.525, 0 |
| `RCL_Egg_TealBanded` | 2.31 x 3.7 x 2.31 | 0, 1.85, 0 |
| `RCL_Fern_Plant` | 5.04 x 2.51 x 4.38 | 0.078, 1.156, 0 |
| `RCL_Grass_Patch_8x8` | 8.4 x 2.61 x 8.19 | 0, 1.007, 0 |
| `RCL_Grass_Tuft` | 1.12 x 2.56 x 1.11 |  |
| `RCL_Guardian_LanternPost` | 2.72 x 7.5 x 2.41 | 0.063, 3.489, 0.023 |
| `RCL_Guardian_PerchRock` | 10.37 x 6.25 x 9.39 | -0.063, 2.266, -0.424 |
| `RCL_Guardian_ZoneMarker_Ring` | 14 x 1.88 x 14 | 0, 0.86, 0 |
| `RCL_Hatchery_EggDisplayStand` | 4 x 5.1 x 3.9 | 0, 2.55, 0 |
| `RCL_Hatchery_HeatLampRack` | 4.8 x 6.75 x 3 | 0, 3.375, 0 |
| `RCL_Hatchery_Incubator` | 8.01 x 6.7 x 8.05 | -0.017, 3.35, -0.374 |
| `RCL_Hatchery_NestBox_Warmer` | 4.1 x 2.95 x 3.3 | 0, 1.475, 0 |
| `RCL_Hatchery_Shelf_8x7` | 8.2 x 7.1 x 2 | 0, 3.55, 0 |
| `RCL_Hatchery_Workbench_8x3` | 8 x 6.3 x 3.2 | 0, 3.15, 0 |
| `RCL_Hub_Beam_16` | 16 x 3.48 x 2.5 | 0, 1.74, 0 |
| `RCL_Hub_Decor_CableReel` | 4 x 4 x 2.6 | 0, 2, 0 |
| `RCL_Hub_Decor_CrateStack` | 6.5 x 6 x 3.75 | 0.1, 3, 0.178 |
| `RCL_Hub_Decor_GearPlaque` | 5 x 5 x 1.15 | 0, 2.5, -0.275 |
| `RCL_Hub_Decor_HangLamp` | 3.64 x 5.75 x 3.55 | 0, 3.325, 0 |
| `RCL_Hub_Decor_PaddedBumper` | 7.1 x 3.2 x 2.5 | 0, 1.6, 0 |
| `RCL_Hub_Decor_ToolBench` | 7 x 8.1 x 2.9 | 0, 4.05, 0.15 |
| `RCL_Hub_Door_Workshop_12x12` | 12 x 12 x 1.92 | 0, 6, 0 |
| `RCL_Hub_FloorTile_16x16` | 16 x 1.08 x 16 | 0, -0.46, 0 |
| `RCL_Hub_PaddedWall_16x10` | 16 x 10 x 2.17 | 0, 5, -0.385 |
| `RCL_Hub_PaddedWall_Post_2x10` | 2.78 x 10 x 2.78 | 0, 5, 0 |
| `RCL_Hub_Pillar_Steel_12` | 3 x 12 x 3 | 0, 6, 0 |
| `RCL_Hub_Platform_12x12` | 12.4 x 5.65 x 16.4 | 0, 2.825, -2 |
| `RCL_Lane_Arrow_Floor` | 5.4 x 0.19 x 5.4 |  |
| `RCL_Lane_Chevron_Floor` | 6.72 x 0.18 x 4.76 | 0, 0.09, 0.14 |
| `RCL_Lane_DistanceMarker_100` | 4.4 x 8.92 x 2.2 | 0, 4.46, 0 |
| `RCL_Lane_DistanceMarker_150` | 4.4 x 8.92 x 2.2 | 0, 4.46, 0 |
| `RCL_Lane_DistanceMarker_25` | 4.4 x 8.92 x 2.2 | 0, 4.46, 0 |
| `RCL_Lane_DistanceMarker_50` | 4.4 x 8.92 x 2.2 | 0, 4.46, 0 |
| `RCL_Lane_FloorSection_16x16` | 16 x 1.85 x 16 | 0, -0.075, 0 |
| `RCL_Lane_LandingZone_Edge_16` | 16 x 1.32 x 4 |  |
| `RCL_Lane_LandingZone_Pad_32x32` | 32 x 2.3 x 32 | 0, 0.15, 0 |
| `RCL_Lane_SideRail_16` | 0.95 x 3.05 x 16 | 0, 1.525, 0 |
| `RCL_Nest_Log_Hollow` | 7.5 x 4.2 x 3.7 | 1.15, 2.1, 0 |
| `RCL_Nest_Moss_Bowl` | 6.19 x 2 x 5.97 | 0.026, 1, 0 |
| `RCL_Nest_Stone_Ring` | 7.85 x 2.01 x 7.93 | 0.144, 0.681, -0.016 |
| `RCL_Nest_Twig_Ring` | 7.2 x 1.28 x 7.13 | 0, 0.639, 0 |
| `RCL_Rock_Large` | 10.17 x 8.89 x 9.37 | 0.126, 3.377, 0.59 |
| `RCL_Rock_Medium` | 5.64 x 4.9 x 5.08 | -0.028, 1.807, -0.231 |
| `RCL_Rock_Slab` | 6.65 x 1.49 x 5.36 | 0.327, 0.678, -0.064 |
| `RCL_Rock_Small` | 2.9 x 2.02 x 2.86 | 0.035, 0.858, -0.03 |
| `RCL_Route_GatePlaza_Tile_20x20` | 20 x 1.16 x 20 | 0, -0.42, 0 |
| `RCL_Route_Inner_HazardBarrier_6` | 6.5 x 3 x 0.5 | 0, 1.5, 0 |
| `RCL_Route_Inner_HazardMarker_Cone` | 2.4 x 2.9 x 2.4 | 0, 1.45, 0 |
| `RCL_Route_Inner_HazardMarker_Triangle` | 2.9 x 6.52 x 2.2 | 0, 3.258, 0 |
| `RCL_Route_Inner_Path_6x16` | 7.63 x 1.54 x 16.72 | 0.003, 0.27, 0.051 |
| `RCL_Route_Inner_RockPiece_A` | 6.82 x 4.3 x 5.14 | -0.42, 1.483, -0.013 |
| `RCL_Route_Inner_RockPiece_B` | 8.04 x 2.44 x 5.06 | 0.188, 0.723, 0.104 |
| `RCL_Route_Inner_SteppingStones_6x8` | 7.76 x 2.03 x 8.28 | -0.09, 0.216, 0.024 |
| `RCL_Route_Outer_Boardwalk_12x24_Open` | 12 x 3.6 x 24 | 0, -1.8, 0 |
| `RCL_Route_Outer_Boardwalk_12x24_Rails` | 12.3 x 6.55 x 24 | 0, -0.325, 0 |
| `RCL_Route_Outer_Boardwalk_Corner_12x12` | 12.3 x 6.55 x 12.3 | 0, -0.325, 0 |
| `RCL_Route_Outer_CoverPlanter` | 5.1 x 2.9 x 2.5 | 0, 1.45, 0 |
| `RCL_Route_Outer_CoverPost` | 2.6 x 7.5 x 2.74 | 0, 3.75, -0.07 |
| `RCL_Route_Outer_LanternMarker` | 3.39 x 6.4 x 1.74 | 0.895, 3.2, 0 |
| `RCL_SafeGate_Arch` | 17.6 x 17.7 x 5 | 0, 8.85, -0.9 |
| `RCL_SafeGate_BankPad_12x8` | 12 x 0.74 x 8 | 0, -0.23, 0 |
| `RCL_Sign_Guardian_Zone` | 7.2 x 10 x 1.6 | 0, 5, 0 |
| `RCL_Sign_Hub_Hatchery` | 10 x 12.3 x 1.61 | 0, 6.15, -0.1 |
| `RCL_Sign_Hub_Launch` | 10 x 12.4 x 1.21 | 0, 6.2, -0.055 |
| `RCL_Sign_Hub_Upgrades` | 10 x 12.47 x 1.21 | 0, 6.236, -0.055 |
| `RCL_Sign_Nest_Far` | 7.4 x 8 x 1.3 | 0, 4, 0 |
| `RCL_Sign_Nest_Mid` | 7.4 x 8 x 1.3 | 0, 4, 0 |
| `RCL_Sign_Nest_Near` | 7.4 x 8 x 1.3 | 0, 4, 0 |
| `RCL_Sign_Route_Inner` | 10.4 x 11.8 x 1.21 | 0, 5.9, -0.007 |
| `RCL_Sign_Route_Outer` | 10.4 x 11.6 x 1.21 | 0, 5.8, -0.007 |
| `RCL_Terrain_CliffEdge_16` | 18.62 x 10.26 x 5.5 | -0.124, 2.872, -0.142 |
| `RCL_Terrain_Mound_12` | 12 x 7 x 10.71 | 0, 0, -0.357 |
| `RCL_Terrain_NestPlateau_80` | 90.99 x 7.05 x 87.65 | 0.054, -0.475, 0.468 |
| `RCL_Tree_Pine` | 6.98 x 12.9 x 7.09 | 0.109, 6.45, 0 |
| `RCL_Tree_Round` | 9.47 x 12.44 x 6.68 | 0.099, 6.22, 0 |

## Instance counts in the reference layout (308 total)
| module | count |
|---|---|
| `RCL_Bush_Cover` | 4 |
| `RCL_Cannon_Station` | 1 |
| `RCL_Cover_LogBarrier_8` | 2 |
| `RCL_Cover_StoneWall_8` | 2 |
| `RCL_Decor_GlowMushrooms` | 4 |
| `RCL_Egg_AmberTeardrop` | 1 |
| `RCL_Egg_BrassStitched` | 1 |
| `RCL_Egg_MintSpeckle` | 1 |
| `RCL_Egg_MossyPatch` | 1 |
| `RCL_Egg_TealBanded` | 1 |
| `RCL_Fern_Plant` | 4 |
| `RCL_Grass_Patch_8x8` | 21 |
| `RCL_Guardian_LanternPost` | 3 |
| `RCL_Guardian_PerchRock` | 1 |
| `RCL_Guardian_ZoneMarker_Ring` | 1 |
| `RCL_Hatchery_EggDisplayStand` | 3 |
| `RCL_Hatchery_HeatLampRack` | 1 |
| `RCL_Hatchery_Incubator` | 1 |
| `RCL_Hatchery_NestBox_Warmer` | 1 |
| `RCL_Hatchery_Shelf_8x7` | 2 |
| `RCL_Hatchery_Workbench_8x3` | 1 |
| `RCL_Hub_Beam_16` | 6 |
| `RCL_Hub_Decor_CableReel` | 1 |
| `RCL_Hub_Decor_CrateStack` | 2 |
| `RCL_Hub_Decor_GearPlaque` | 1 |
| `RCL_Hub_Decor_HangLamp` | 2 |
| `RCL_Hub_Decor_PaddedBumper` | 2 |
| `RCL_Hub_Decor_ToolBench` | 1 |
| `RCL_Hub_Door_Workshop_12x12` | 1 |
| `RCL_Hub_FloorTile_16x16` | 31 |
| `RCL_Hub_PaddedWall_16x10` | 24 |
| `RCL_Hub_PaddedWall_Post_2x10` | 9 |
| `RCL_Hub_Pillar_Steel_12` | 4 |
| `RCL_Hub_Platform_12x12` | 1 |
| `RCL_Lane_Chevron_Floor` | 6 |
| `RCL_Lane_DistanceMarker_100` | 2 |
| `RCL_Lane_DistanceMarker_150` | 2 |
| `RCL_Lane_DistanceMarker_25` | 2 |
| `RCL_Lane_DistanceMarker_50` | 2 |
| `RCL_Lane_FloorSection_16x16` | 11 |
| `RCL_Lane_LandingZone_Pad_32x32` | 1 |
| `RCL_Lane_SideRail_16` | 22 |
| `RCL_Nest_Log_Hollow` | 1 |
| `RCL_Nest_Moss_Bowl` | 1 |
| `RCL_Nest_Stone_Ring` | 1 |
| `RCL_Nest_Twig_Ring` | 2 |
| `RCL_Rock_Large` | 1 |
| `RCL_Rock_Medium` | 2 |
| `RCL_Rock_Slab` | 2 |
| `RCL_Rock_Small` | 3 |
| `RCL_Route_GatePlaza_Tile_20x20` | 2 |
| `RCL_Route_Inner_HazardBarrier_6` | 1 |
| `RCL_Route_Inner_HazardMarker_Cone` | 12 |
| `RCL_Route_Inner_HazardMarker_Triangle` | 12 |
| `RCL_Route_Inner_Path_6x16` | 10 |
| `RCL_Route_Inner_RockPiece_A` | 2 |
| `RCL_Route_Inner_RockPiece_B` | 1 |
| `RCL_Route_Inner_SteppingStones_6x8` | 2 |
| `RCL_Route_Outer_Boardwalk_12x24_Open` | 1 |
| `RCL_Route_Outer_Boardwalk_12x24_Rails` | 10 |
| `RCL_Route_Outer_Boardwalk_Corner_12x12` | 2 |
| `RCL_Route_Outer_CoverPlanter` | 4 |
| `RCL_Route_Outer_CoverPost` | 4 |
| `RCL_Route_Outer_LanternMarker` | 18 |
| `RCL_SafeGate_Arch` | 1 |
| `RCL_SafeGate_BankPad_12x8` | 1 |
| `RCL_Sign_Guardian_Zone` | 1 |
| `RCL_Sign_Hub_Hatchery` | 1 |
| `RCL_Sign_Hub_Launch` | 1 |
| `RCL_Sign_Hub_Upgrades` | 1 |
| `RCL_Sign_Nest_Far` | 1 |
| `RCL_Sign_Nest_Mid` | 1 |
| `RCL_Sign_Nest_Near` | 1 |
| `RCL_Sign_Route_Inner` | 2 |
| `RCL_Sign_Route_Outer` | 2 |
| `RCL_Terrain_CliffEdge_16` | 1 |
| `RCL_Terrain_Mound_12` | 2 |
| `RCL_Terrain_NestPlateau_80` | 1 |
| `RCL_Tree_Pine` | 3 |
| `RCL_Tree_Round` | 4 |

Full per-instance positions: `map-modules/RCL_Map_Layout.json` (position = studs, rotationY = degrees about +Y).

## Assembly options
**A. Script (recommended, ~90 Studio imports instead of ~300 copies):** import each module .glb, drop the results in `ReplicatedStorage.RCL_Modules`, name each exactly as the file, then run `map-modules/RCL_MapAssembler.lua` (command bar or Script). It clones and places every instance under `Workspace.RCL_Map`.

**B. Pre-assembled GLBs:** `map-modules/RCL_Map_*.glb` contain the same layout as one file (Hub+Cannon+Hatchery, LaunchLane, NestArea, Routes+SafeGate, Full). Quick to try, but every instance is a separate copy of the meshes (full map ~ hundreds of parts / many thousand triangles - check mobile budget).

**C. By hand:** use the module table and plan above; grid is 16 studs for hub/lane, 24 for the boardwalk, 16 for the inner path.

## Joining rules
- Floor/lane/inner path: butt together on their edges (no overlap).
- Boardwalk straights are 24 long along Z (rotate 90 for X legs); corner is 12x12 with openings at +Z and +X (rotate 180 / -90 as in the layout).
- The gap between the landing pad (z=-248) and the plateau edge is meant to be filled with terrain/grass in Studio.
