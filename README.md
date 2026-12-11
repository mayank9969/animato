# Ragdoll Crash Lab - Egg Retrieval: standalone asset pack

Original assets generated procedurally (code in `source/generator`). **No game repository, Roblox Studio or the attached reference ZIP (`enhance-ragdoll-crash-lab.zip`) was available to the author.** Nothing here was imported into, tested in, or applied to the game or Studio. The four pet names (Wicklow, Peg, Tuckle, Bounder) were taken from the brief; their looks and "perk labels" are invented placeholders. All designs are original; no third-party characters, logos or assets are used.

## Start here
1. `previews/RCL_ContactSheet.png` - whole pack at a glance.
2. `README/ROBLOX_IMPORT_GUIDE.md` (also summarised below), `README/MAP_LAYOUT_GUIDE.md`, `README/ANIMATION_SETUP.md`, `README/DESIGN_GUIDE.md`.

## What is real and what is reference
| category | files | status |
|---|---|---|
| **Real importable 3D models** | `models/**/*.glb` (84 modules), `map-modules/*.glb` (5 assembled layouts), `rigs-and-animations/*/*_Rig_*.glb` (7 rigs) | glTF 2.0 binary, original geometry, named parts, 1 unit = 1 stud. Not FBX (not produced). OBJ+MTL fallbacks in `models/obj-fallback/`. Studio import not verified by author. |
| **Animation assets** | `rigs-and-animations/*/*.rbxmx` (Roblox rigs with KeyframeSequences), `*_animations.json`, `lua/RCL_AnimationData.lua` + `RCL_ProceduralAnimator.lua`, glTF clips inside the animated GLBs | Real animation data for 7 rigs / 36 clips. The rbxmx/Lua were not run in Studio. The uploaded-asset step (publishing animations) must be done by you. |
| **Game-ready images** | `icons/*.png` (12 icons x2 sizes, transparent), `textures/*.png` (13 tileable 512px + sign faces) | PNG |
| **Editable sources** | SVG next to icons/textures/mockups/design sheets; generator code | No PSD/Blender files exist (SVG are the layered/editable sources). |
| **Reference only (NOT assets)** | `previews/**`, `mockups/**`, `animation-sheets/**` | Preview renders, frame sheets, HUD/results/card mockups, contact sheet. Renders come from the model data via a small custom rasterizer. Mockups are design references, **not screenshots of the game**. Frame sheets are **not animations**. |

## Conventions
- **Units:** studs. glTF 1 unit = 1 stud. Roblox's importer may apply its own scale - compare the imported bounding box with the size table; if it differs, scale the whole import by (expected/actual).
- **Orientation:** Y up, **front = -Z**. If something imports facing backwards, rotate the import 180 degrees about Y.
- **Pivots:** footprint centre at floor-contact level (floor-like modules: top surface at y=0). Rigs: root bone `HumanoidRootPart` at the feet; each bone's pivot is its joint.
- **Colours/materials:** each part uses one flat material colour (glTF baseColorFactor). Signs/markers/banners have their face texture embedded. For richer look apply the textures in `textures/` via SurfaceAppearance ColorMap (UV 0..1 = 8 studs repeat); mapping suggestions in `previews/design/RCL_DesignSystem_2_Materials_Lighting.png`.
- **Budget:** modules are low-poly; triangle counts are in the table. Full assembled map is heavy - merge or stream for mobile.

## Importing into Roblox Studio
1. Open a place. **View > Asset Manager > Bulk Import** (or **File > Import 3D** / Avatar tab > Import 3D). Select the .glb files (e.g. everything in `models/`).
2. In the 3D importer: import as **Model**, keep `Scale` 1 and check the reported size against the table. Leave "Use Mesh Origin/Pivot" defaults unless you use the assembler (see MAP_LAYOUT_GUIDE).
3. Put imported models in `ReplicatedStorage > RCL_Modules`, named exactly as the file.
4. If your Studio build cannot read GLB: open the .obj in Blender (File > Import > Wavefront; or glTF), export FBX (Forward -Z, Up Y, Apply Transform), import that FBX.
5. Optional: apply textures from `textures/` (upload images in Asset Manager > Bulk Import > Image first; uploads need your account and moderation).
6. Icons/HUD: upload `icons/*_512.png`, use as ImageLabel `Image` ids. Rebuild the HUD from the mockups with real UI objects (UIStroke ink 4-6px, UICorner radius 24-30, Fredoka One).

## Assembling the map
- Quick: run `map-modules/RCL_MapAssembler.lua` after step 3 (details + coordinates in `README/MAP_LAYOUT_GUIDE.md`). Or import `map-modules/RCL_Map_*.glb`.
- The layout JSON lists every instance's position/rotation.

## Setting up animations
See `README/ANIMATION_SETUP.md`. Short version: insert the .rbxmx rig; either run clips immediately with the Luau ProceduralAnimator, or open the Animation Editor > Load (AnimSaves) > Publish to get real animation asset ids.

## Manual steps you still must do in Studio
Import models; check scale/orientation; (optionally) add textures; place modules or run assembler; set CollisionFidelity/Anchored/CanCollide on your geometry; add lights per the lighting guide; publish animations; upload icons; wire HUD to game logic; add sound; test on a phone.

## Known limits
- No FBX output; GLB loading in Studio untested. No collision data, sounds, particle emitters, or gameplay scripts are included.
- The .rbxmx rigs use blockout Parts (spheres via SpecialMesh) because meshes cannot be referenced without uploading; import the RestPose GLB for the final meshes and rebuild the joints if you prefer.
- Property names/enums written in the rbxmx (e.g. Material tokens) are from memory of the Roblox file format and may need correcting if Studio complains.
- HUD numbers (62 studs, 48/96 route lengths, coin amounts) are illustrative.

## Model table (84 modules)
| file | format | size (studs) | complexity | notes |
|---|---|---|---|---|
| `models/cannon/RCL_Cannon_Station.glb` | GLB | 11.5 x 9.3 x 11.8 studs | 5012 tris, 28 parts | Cannon station: teal padded base, orange barrel (pitch 35deg, muzzle toward -Z), brass control panel, separate launch lever. Lever pivot at (4.4, 2.7, -1.0). |
| `models/eggs/RCL_Egg_AmberTeardrop.glb` | GLB | 2.4 x 3.5 x 2.4 studs | 1408 tris, 2 parts | Egg design: Pointed teardrop amber egg with cream dots. Height 3.5 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_BrassStitched.glb` | GLB | 3.0 x 3.0 x 3.0 studs | 1156 tris, 4 parts | Egg design: Cream egg with a brass band, stitched seam and brass knob. Height 2.8 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_GlowRibbed.glb` | GLB | 2.5 x 3.2 x 2.5 studs | 1296 tris, 2 parts | Egg design: Scalloped mint egg with ribs and a soft glow core. Height 3.2 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_MintSpeckle.glb` | GLB | 2.5 x 3.0 x 2.5 studs | 1728 tris, 2 parts | Egg design: Round cream egg with mint speckles. Height 3 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_MossyPatch.glb` | GLB | 3.2 x 3.0 x 3.2 studs | 1152 tris, 3 parts | Egg design: Squat moss-green egg with stone patches and a leaf tuft. Height 2.4 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_TealBanded.glb` | GLB | 2.3 x 3.7 x 2.3 studs | 928 tris, 2 parts | Egg design: Tall oval teal egg with two cream bands. Height 3.7 studs. Pivot = bottom centre. |
| `models/guardian-props/RCL_Guardian_LanternPost.glb` | GLB | 2.7 x 7.5 x 2.4 studs | 986 tris, 6 parts | Stone post with amber lantern (marks where the Lantern-Warden patrols). |
| `models/guardian-props/RCL_Guardian_PerchRock.glb` | GLB | 10.4 x 6.3 x 9.4 studs | 390 tris, 3 parts | Flat-topped mossy perch rock (guardian resting spot) with ferns. |
| `models/guardian-props/RCL_Guardian_ZoneMarker_Ring.glb` | GLB | 14.0 x 1.9 x 14.0 studs | 3032 tris, 5 parts | Guardian patrol-area marker: low stone ring with amber rune stones (diameter 14). |
| `models/guardian-props/RCL_Sign_Guardian_Zone.glb` | GLB | 7.2 x 10.0 x 1.6 studs | 614 tris, 4 parts | Guardian-area warning sign: amber diamond board (textured face) on a stone post. |
| `models/hatchery/RCL_Hatchery_EggDisplayStand.glb` | GLB | 4.0 x 5.1 x 3.9 studs | 1104 tris, 5 parts | Egg display stand with cushion, brass plaque and a display egg. |
| `models/hatchery/RCL_Hatchery_HeatLampRack.glb` | GLB | 4.8 x 6.8 x 3.0 studs | 612 tris, 5 parts | Standing heat-lamp rack with two amber lamps. |
| `models/hatchery/RCL_Hatchery_Incubator.glb` | GLB | 8.0 x 6.7 x 8.0 studs | 3132 tris, 20 parts | Incubator: teal padded base, brass frame, glass dome with mint egg, thermometer, control panel and lever (front = -Z). |
| `models/hatchery/RCL_Hatchery_NestBox_Warmer.glb` | GLB | 4.1 x 3.0 x 3.3 studs | 884 tris, 5 parts | Small warming box with straw and two eggs. |
| `models/hatchery/RCL_Hatchery_Shelf_8x7.glb` | GLB | 8.2 x 7.1 x 2.0 studs | 4240 tris, 13 parts | Wooden shelf unit 8x7x2 with eggs, jars and boxes. |
| `models/hatchery/RCL_Hatchery_Workbench_8x3.glb` | GLB | 8.0 x 6.3 x 3.2 studs | 2240 tris, 8 parts | Hatchery workbench with clipboard, mallet and warm lamp. |
| `models/hub/RCL_Hub_Beam_16.glb` | GLB | 16.0 x 3.5 x 2.5 studs | 860 tris, 5 parts | Overhead I-beam with orange hazard end blocks (length along X). Place at y=10-12. |
| `models/hub/RCL_Hub_Decor_CableReel.glb` | GLB | 4.0 x 4.0 x 2.6 studs | 236 tris, 4 parts | Cable reel prop: wooden spool with orange cable. |
| `models/hub/RCL_Hub_Decor_CrateStack.glb` | GLB | 6.5 x 6.0 x 3.7 studs | 948 tris, 3 parts | Three stitched wooden crates (decor / low cover). |
| `models/hub/RCL_Hub_Decor_GearPlaque.glb` | GLB | 5.0 x 5.0 x 1.2 studs | 504 tris, 3 parts | Wall plaque: brass gear on teal board (mounts to a wall facing -Z). |
| `models/hub/RCL_Hub_Decor_HangLamp.glb` | GLB | 3.6 x 5.8 x 3.5 studs | 486 tris, 4 parts | Hanging brass lamp with amber bulb (origin at lamp bottom; hang ~y=9). |
| `models/hub/RCL_Hub_Decor_PaddedBumper.glb` | GLB | 7.1 x 3.2 x 2.5 studs | 1212 tris, 4 parts | Big padded bumper cushion on feet (lane/room edge decor). |
| `models/hub/RCL_Hub_Decor_ToolBench.glb` | GLB | 7.0 x 8.1 x 2.9 studs | 2020 tris, 10 parts | Workbench with pegboard of toy tools. |
| `models/hub/RCL_Hub_Door_Workshop_12x12.glb` | GLB | 12.0 x 12.0 x 1.9 studs | 2796 tris, 14 parts | Double workshop door with hazard header, round porthole windows and brass handles. Closed state. Panels named Door_Left/Door_Right for sliding. |
| `models/hub/RCL_Hub_FloorTile_16x16.glb` | GLB | 16.0 x 1.1 x 16.0 studs | 1372 tris, 4 parts | Modular floor tile 16x16 (top surface at y=0). Checker inlay of cream paint and teal padded fabric. |
| `models/hub/RCL_Hub_PaddedWall_16x10.glb` | GLB | 16.0 x 10.0 x 2.2 studs | 5476 tris, 7 parts | Padded workshop wall panel 16 wide x 10 tall. Padded teal face points to -Z (interior). |
| `models/hub/RCL_Hub_PaddedWall_Post_2x10.glb` | GLB | 2.8 x 10.0 x 2.8 studs | 996 tris, 4 parts | Corner/joint post for padded walls. |
| `models/hub/RCL_Hub_Pillar_Steel_12.glb` | GLB | 3.0 x 12.0 x 3.0 studs | 824 tris, 4 parts | Round steel support pillar, 12 tall, teal paint with cream bands. |
| `models/hub/RCL_Hub_Platform_12x12.glb` | GLB | 12.4 x 5.6 x 16.4 studs | 2608 tris, 6 parts | Raised wooden workshop platform (deck top y=4) with front steps (-Z), padded rails, brass posts. |
| `models/hub/RCL_Sign_Hub_Hatchery.glb` | GLB | 10.0 x 12.3 x 1.6 studs | 1978 tris, 7 parts | Workshop sign: HATCHERY (textured face + mint egg topper). Face texture embedded and in textures/signs. |
| `models/hub/RCL_Sign_Hub_Launch.glb` | GLB | 10.0 x 12.4 x 1.2 studs | 1310 tris, 6 parts | Workshop sign: LAUNCH (textured face + orange chevron topper). |
| `models/hub/RCL_Sign_Hub_Upgrades.glb` | GLB | 10.0 x 12.5 x 1.2 studs | 1450 tris, 7 parts | Workshop sign: UPGRADES (textured face + brass gear topper). |
| `models/launch-lane/RCL_Lane_Arrow_Floor.glb` | GLB | 5.4 x 0.2 x 5.4 studs | 48 tris, 2 parts | Raised orange guide arrow for lane floor (tip toward -Z, 4x4). |
| `models/launch-lane/RCL_Lane_Chevron_Floor.glb` | GLB | 6.7 x 0.2 x 4.8 studs | 20 tris, 1 parts | Raised orange chevron (direction cue) for lane floor, point toward -Z. |
| `models/launch-lane/RCL_Lane_DistanceMarker_100.glb` | GLB | 4.4 x 8.9 x 2.2 studs | 922 tris, 5 parts | Distance marker post showing 100 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_150.glb` | GLB | 4.4 x 8.9 x 2.2 studs | 922 tris, 5 parts | Distance marker post showing 150 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_25.glb` | GLB | 4.4 x 8.9 x 2.2 studs | 922 tris, 5 parts | Distance marker post showing 25 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_50.glb` | GLB | 4.4 x 8.9 x 2.2 studs | 922 tris, 5 parts | Distance marker post showing 50 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_FloorSection_16x16.glb` | GLB | 16.0 x 1.9 x 16.0 studs | 1364 tris, 5 parts | Repeatable launch lane floor section (16 wide along X, 16 long along Z). Orange centre dashes, padded teal curbs. |
| `models/launch-lane/RCL_Lane_LandingZone_Edge_16.glb` | GLB | 16.0 x 1.3 x 4.0 studs | 20 tris, 2 parts | Sloped padded edge (ramp up from y=0 to y=1.2 along -Z), 16 wide, 4 deep. |
| `models/launch-lane/RCL_Lane_LandingZone_Pad_32x32.glb` | GLB | 32.0 x 2.3 x 32.0 studs | 1616 tris, 9 parts | Padded landing-zone mat 32x32 with cream rings and a mint bullseye (shape-coded target). |
| `models/launch-lane/RCL_Lane_SideRail_16.glb` | GLB | 0.9 x 3.1 x 16.0 studs | 1212 tris, 3 parts | Padded lane side rail 16 long (along Z) on cream posts. |
| `models/nest-area/RCL_Bush_Cover.glb` | GLB | 7.7 x 4.3 x 5.3 studs | 988 tris, 3 parts | Leafy bush: soft cover (6x4x5) with mint glow berries. |
| `models/nest-area/RCL_Cover_LogBarrier_8.glb` | GLB | 8.1 x 2.6 x 2.7 studs | 348 tris, 4 parts | Log barrier / low cover, 8 long along X. |
| `models/nest-area/RCL_Cover_StoneWall_8.glb` | GLB | 7.9 x 3.4 x 1.8 studs | 3364 tris, 3 parts | Low stone wall cover, 8x3x1.8. |
| `models/nest-area/RCL_Decor_GlowMushrooms.glb` | GLB | 4.2 x 2.2 x 2.7 studs | 516 tris, 3 parts | Cluster of glowing mint mushrooms (reserve glow accent). |
| `models/nest-area/RCL_Fern_Plant.glb` | GLB | 5.0 x 2.5 x 4.4 studs | 624 tris, 3 parts | Fern clump (decor / light cover). |
| `models/nest-area/RCL_Grass_Patch_8x8.glb` | GLB | 8.4 x 2.6 x 8.2 studs | 344 tris, 3 parts | Grass ground patch with blades (8x8). |
| `models/nest-area/RCL_Grass_Tuft.glb` | GLB | 1.1 x 2.6 x 1.1 studs | 84 tris, 2 parts | Grass tuft (7 blades). |
| `models/nest-area/RCL_Nest_Log_Hollow.glb` | GLB | 7.5 x 4.2 x 3.7 studs | 456 tris, 6 parts | Nest D: hollow log nest with straw; egg spot in front of the opening (+X). |
| `models/nest-area/RCL_Nest_Moss_Bowl.glb` | GLB | 6.2 x 2.0 x 6.0 studs | 1208 tris, 5 parts | Nest B: mossy bowl with straw bed. |
| `models/nest-area/RCL_Nest_Stone_Ring.glb` | GLB | 7.8 x 2.0 x 7.9 studs | 1318 tris, 4 parts | Nest C: ring of stones with moss dabs. |
| `models/nest-area/RCL_Nest_Twig_Ring.glb` | GLB | 7.2 x 1.3 x 7.1 studs | 1032 tris, 6 parts | Nest A: woven twig ring with straw bed and mint egg-spot ring. |
| `models/nest-area/RCL_Rock_Large.glb` | GLB | 10.2 x 8.9 x 9.4 studs | 134 tris, 2 parts | Faceted large rock (9.6 studs). |
| `models/nest-area/RCL_Rock_Medium.glb` | GLB | 5.6 x 4.9 x 5.1 studs | 134 tris, 2 parts | Faceted medium rock (5.2 studs). |
| `models/nest-area/RCL_Rock_Slab.glb` | GLB | 6.6 x 1.5 x 5.4 studs | 70 tris, 1 parts | Flat stepping/standing slab 6x1.4x5. |
| `models/nest-area/RCL_Rock_Small.glb` | GLB | 2.9 x 2.0 x 2.9 studs | 134 tris, 2 parts | Faceted small rock (2.6 studs). |
| `models/nest-area/RCL_Sign_Nest_Far.glb` | GLB | 7.4 x 8.0 x 1.3 studs | 1298 tris, 5 parts | Nest sign (far): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Sign_Nest_Mid.glb` | GLB | 7.4 x 8.0 x 1.3 studs | 1298 tris, 5 parts | Nest sign (mid): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Sign_Nest_Near.glb` | GLB | 7.4 x 8.0 x 1.3 studs | 1298 tris, 5 parts | Nest sign (near): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Terrain_CliffEdge_16.glb` | GLB | 18.6 x 10.3 x 5.5 studs | 640 tris, 4 parts | Rock wall / cliff edge 16x8x4. |
| `models/nest-area/RCL_Terrain_Mound_12.glb` | GLB | 12.0 x 7.0 x 10.7 studs | 466 tris, 2 parts | Grassy mound (12 wide, 3.5 tall) for hiding spots. |
| `models/nest-area/RCL_Terrain_NestPlateau_80.glb` | GLB | 91.0 x 7.1 x 87.7 studs | 2140 tris, 4 parts | Round grassy plateau, 80 diameter (top y=0), stone rim. Base for the nest area. |
| `models/nest-area/RCL_Tree_Pine.glb` | GLB | 7.0 x 12.9 x 7.1 studs | 140 tris, 3 parts | Layered pine tree, ~15 studs tall. |
| `models/nest-area/RCL_Tree_Round.glb` | GLB | 9.5 x 12.4 x 6.7 studs | 624 tris, 4 parts | Round-canopy tree, ~13 studs tall. |
| `models/routes/RCL_Route_GatePlaza_Tile_20x20.glb` | GLB | 20.0 x 1.2 x 20.0 studs | 600 tris, 5 parts | Plaza tile (20x20) joining both routes at the safe gate. |
| `models/routes/RCL_Route_Inner_HazardBarrier_6.glb` | GLB | 6.5 x 3.0 x 0.5 studs | 3600 tris, 3 parts | Striped hazard barrier bar across the inner route (6 wide). |
| `models/routes/RCL_Route_Inner_HazardMarker_Cone.glb` | GLB | 2.4 x 2.9 x 2.4 studs | 432 tris, 4 parts | Chunky orange hazard cone with cream bands. |
| `models/routes/RCL_Route_Inner_HazardMarker_Triangle.glb` | GLB | 2.9 x 6.5 x 2.2 studs | 504 tris, 7 parts | Orange triangular hazard sign on striped post (shape = triangle, not colour alone). |
| `models/routes/RCL_Route_Inner_Path_6x16.glb` | GLB | 7.6 x 1.5 x 16.7 studs | 992 tris, 3 parts | Inner route: narrow (6 wide) rocky path, 16 long along Z. Flagstones + edge rocks. |
| `models/routes/RCL_Route_Inner_RockPiece_A.glb` | GLB | 6.8 x 4.3 x 5.1 studs | 266 tris, 4 parts | Inner route obstacle: boulder cluster that half-blocks the path (6 wide). |
| `models/routes/RCL_Route_Inner_RockPiece_B.glb` | GLB | 8.0 x 2.4 x 5.1 studs | 292 tris, 3 parts | Inner route obstacle: low rock ridge with orange paint stripe (jump/hop). |
| `models/routes/RCL_Route_Inner_SteppingStones_6x8.glb` | GLB | 7.8 x 2.0 x 8.3 studs | 236 tris, 3 parts | Inner route: stepping-stone hop section over a dark pit (6x8). |
| `models/routes/RCL_Route_Outer_Boardwalk_12x24_Open.glb` | GLB | 12.0 x 3.6 x 24.0 studs | 3192 tris, 4 parts | Outer route: wide (12) boardwalk straight, 24 long along Z, no rails (use for plaza joints or breaks). |
| `models/routes/RCL_Route_Outer_Boardwalk_12x24_Rails.glb` | GLB | 12.3 x 6.5 x 24.0 studs | 8192 tris, 8 parts | Outer route: wide (12) boardwalk straight, 24 long along Z, with rails on both sides. |
| `models/routes/RCL_Route_Outer_Boardwalk_Corner_12x12.glb` | GLB | 12.3 x 6.5 x 12.3 studs | 4996 tris, 8 parts | Outer route 90-degree corner (12x12). Openings at +Z and +X; rails on the -X and -Z outer sides. |
| `models/routes/RCL_Route_Outer_CoverPlanter.glb` | GLB | 5.1 x 2.9 x 2.5 studs | 636 tris, 4 parts | Wooden planter with bush: wide soft cover (5x3.4x2.4). |
| `models/routes/RCL_Route_Outer_CoverPost.glb` | GLB | 2.6 x 7.5 x 2.7 studs | 948 tris, 4 parts | Chunky cover post (2.2x7x2.2) with teal band; blocks line of sight on the outer boardwalk. |
| `models/routes/RCL_Route_Outer_LanternMarker.glb` | GLB | 3.4 x 6.4 x 1.7 studs | 1514 tris, 8 parts | Outer route marker: round green lantern on a post (shape = round lantern, not colour alone). |
| `models/routes/RCL_Sign_Route_Inner.glb` | GLB | 10.4 x 11.8 x 1.2 studs | 714 tris, 4 parts | Route sign: INNER (pointed arrow-top board, orange; textured face). Shape = pointed arrow. |
| `models/routes/RCL_Sign_Route_Outer.glb` | GLB | 10.4 x 11.6 x 1.2 studs | 754 tris, 4 parts | Route sign: OUTER (round-top board, green; textured face). Shape = rounded arch. |
| `models/safe-gate/RCL_SafeGate_Arch.glb` | GLB | 17.6 x 17.7 x 5.0 studs | 4326 tris, 17 parts | Teal safe-gate arch (opening 12 wide x 14 tall at centre) with mint banking medallion (egg + closed lock) and hanging banner (textured). Players pass along Z. |
| `models/safe-gate/RCL_SafeGate_BankPad_12x8.glb` | GLB | 12.0 x 0.7 x 8.0 studs | 672 tris, 3 parts | Floor pad under the safe gate: mint glow inlay with arrows (pointing +Z, into the hub). |

# Complete file list
### models/
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `models/cannon/RCL_Cannon_Station.glb` | GLB | 11.5 x 9.3 x 11.8 studs | REAL 3D MODEL (GLB) | Cannon station: teal padded base, orange barrel (pitch 35deg, muzzle toward -Z), brass control panel, separate launch lever. Lever pivot at (4.4, 2.7, -1.0). |
| `models/eggs/RCL_Egg_AmberTeardrop.glb` | GLB | 2.4 x 3.5 x 2.4 studs | REAL 3D MODEL (GLB) | Egg design: Pointed teardrop amber egg with cream dots. Height 3.5 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_BrassStitched.glb` | GLB | 3.0 x 3.0 x 3.0 studs | REAL 3D MODEL (GLB) | Egg design: Cream egg with a brass band, stitched seam and brass knob. Height 2.8 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_GlowRibbed.glb` | GLB | 2.5 x 3.2 x 2.5 studs | REAL 3D MODEL (GLB) | Egg design: Scalloped mint egg with ribs and a soft glow core. Height 3.2 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_MintSpeckle.glb` | GLB | 2.5 x 3.0 x 2.5 studs | REAL 3D MODEL (GLB) | Egg design: Round cream egg with mint speckles. Height 3 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_MossyPatch.glb` | GLB | 3.2 x 3.0 x 3.2 studs | REAL 3D MODEL (GLB) | Egg design: Squat moss-green egg with stone patches and a leaf tuft. Height 2.4 studs. Pivot = bottom centre. |
| `models/eggs/RCL_Egg_TealBanded.glb` | GLB | 2.3 x 3.7 x 2.3 studs | REAL 3D MODEL (GLB) | Egg design: Tall oval teal egg with two cream bands. Height 3.7 studs. Pivot = bottom centre. |
| `models/guardian-props/RCL_Guardian_LanternPost.glb` | GLB | 2.7 x 7.5 x 2.4 studs | REAL 3D MODEL (GLB) | Stone post with amber lantern (marks where the Lantern-Warden patrols). |
| `models/guardian-props/RCL_Guardian_PerchRock.glb` | GLB | 10.4 x 6.3 x 9.4 studs | REAL 3D MODEL (GLB) | Flat-topped mossy perch rock (guardian resting spot) with ferns. |
| `models/guardian-props/RCL_Guardian_ZoneMarker_Ring.glb` | GLB | 14.0 x 1.9 x 14.0 studs | REAL 3D MODEL (GLB) | Guardian patrol-area marker: low stone ring with amber rune stones (diameter 14). |
| `models/guardian-props/RCL_Sign_Guardian_Zone.glb` | GLB | 7.2 x 10.0 x 1.6 studs | REAL 3D MODEL (GLB) | Guardian-area warning sign: amber diamond board (textured face) on a stone post. |
| `models/hatchery/RCL_Hatchery_EggDisplayStand.glb` | GLB | 4.0 x 5.1 x 3.9 studs | REAL 3D MODEL (GLB) | Egg display stand with cushion, brass plaque and a display egg. |
| `models/hatchery/RCL_Hatchery_HeatLampRack.glb` | GLB | 4.8 x 6.8 x 3.0 studs | REAL 3D MODEL (GLB) | Standing heat-lamp rack with two amber lamps. |
| `models/hatchery/RCL_Hatchery_Incubator.glb` | GLB | 8.0 x 6.7 x 8.0 studs | REAL 3D MODEL (GLB) | Incubator: teal padded base, brass frame, glass dome with mint egg, thermometer, control panel and lever (front = -Z). |
| `models/hatchery/RCL_Hatchery_NestBox_Warmer.glb` | GLB | 4.1 x 3.0 x 3.3 studs | REAL 3D MODEL (GLB) | Small warming box with straw and two eggs. |
| `models/hatchery/RCL_Hatchery_Shelf_8x7.glb` | GLB | 8.2 x 7.1 x 2.0 studs | REAL 3D MODEL (GLB) | Wooden shelf unit 8x7x2 with eggs, jars and boxes. |
| `models/hatchery/RCL_Hatchery_Workbench_8x3.glb` | GLB | 8.0 x 6.3 x 3.2 studs | REAL 3D MODEL (GLB) | Hatchery workbench with clipboard, mallet and warm lamp. |
| `models/hub/RCL_Hub_Beam_16.glb` | GLB | 16.0 x 3.5 x 2.5 studs | REAL 3D MODEL (GLB) | Overhead I-beam with orange hazard end blocks (length along X). Place at y=10-12. |
| `models/hub/RCL_Hub_Decor_CableReel.glb` | GLB | 4.0 x 4.0 x 2.6 studs | REAL 3D MODEL (GLB) | Cable reel prop: wooden spool with orange cable. |
| `models/hub/RCL_Hub_Decor_CrateStack.glb` | GLB | 6.5 x 6.0 x 3.7 studs | REAL 3D MODEL (GLB) | Three stitched wooden crates (decor / low cover). |
| `models/hub/RCL_Hub_Decor_GearPlaque.glb` | GLB | 5.0 x 5.0 x 1.2 studs | REAL 3D MODEL (GLB) | Wall plaque: brass gear on teal board (mounts to a wall facing -Z). |
| `models/hub/RCL_Hub_Decor_HangLamp.glb` | GLB | 3.6 x 5.8 x 3.5 studs | REAL 3D MODEL (GLB) | Hanging brass lamp with amber bulb (origin at lamp bottom; hang ~y=9). |
| `models/hub/RCL_Hub_Decor_PaddedBumper.glb` | GLB | 7.1 x 3.2 x 2.5 studs | REAL 3D MODEL (GLB) | Big padded bumper cushion on feet (lane/room edge decor). |
| `models/hub/RCL_Hub_Decor_ToolBench.glb` | GLB | 7.0 x 8.1 x 2.9 studs | REAL 3D MODEL (GLB) | Workbench with pegboard of toy tools. |
| `models/hub/RCL_Hub_Door_Workshop_12x12.glb` | GLB | 12.0 x 12.0 x 1.9 studs | REAL 3D MODEL (GLB) | Double workshop door with hazard header, round porthole windows and brass handles. Closed state. Panels named Door_Left/Door_Right for sliding. |
| `models/hub/RCL_Hub_FloorTile_16x16.glb` | GLB | 16.0 x 1.1 x 16.0 studs | REAL 3D MODEL (GLB) | Modular floor tile 16x16 (top surface at y=0). Checker inlay of cream paint and teal padded fabric. |
| `models/hub/RCL_Hub_PaddedWall_16x10.glb` | GLB | 16.0 x 10.0 x 2.2 studs | REAL 3D MODEL (GLB) | Padded workshop wall panel 16 wide x 10 tall. Padded teal face points to -Z (interior). |
| `models/hub/RCL_Hub_PaddedWall_Post_2x10.glb` | GLB | 2.8 x 10.0 x 2.8 studs | REAL 3D MODEL (GLB) | Corner/joint post for padded walls. |
| `models/hub/RCL_Hub_Pillar_Steel_12.glb` | GLB | 3.0 x 12.0 x 3.0 studs | REAL 3D MODEL (GLB) | Round steel support pillar, 12 tall, teal paint with cream bands. |
| `models/hub/RCL_Hub_Platform_12x12.glb` | GLB | 12.4 x 5.6 x 16.4 studs | REAL 3D MODEL (GLB) | Raised wooden workshop platform (deck top y=4) with front steps (-Z), padded rails, brass posts. |
| `models/hub/RCL_Sign_Hub_Hatchery.glb` | GLB | 10.0 x 12.3 x 1.6 studs | REAL 3D MODEL (GLB) | Workshop sign: HATCHERY (textured face + mint egg topper). Face texture embedded and in textures/signs. |
| `models/hub/RCL_Sign_Hub_Launch.glb` | GLB | 10.0 x 12.4 x 1.2 studs | REAL 3D MODEL (GLB) | Workshop sign: LAUNCH (textured face + orange chevron topper). |
| `models/hub/RCL_Sign_Hub_Upgrades.glb` | GLB | 10.0 x 12.5 x 1.2 studs | REAL 3D MODEL (GLB) | Workshop sign: UPGRADES (textured face + brass gear topper). |
| `models/launch-lane/RCL_Lane_Arrow_Floor.glb` | GLB | 5.4 x 0.2 x 5.4 studs | REAL 3D MODEL (GLB) | Raised orange guide arrow for lane floor (tip toward -Z, 4x4). |
| `models/launch-lane/RCL_Lane_Chevron_Floor.glb` | GLB | 6.7 x 0.2 x 4.8 studs | REAL 3D MODEL (GLB) | Raised orange chevron (direction cue) for lane floor, point toward -Z. |
| `models/launch-lane/RCL_Lane_DistanceMarker_100.glb` | GLB | 4.4 x 8.9 x 2.2 studs | REAL 3D MODEL (GLB) | Distance marker post showing 100 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_150.glb` | GLB | 4.4 x 8.9 x 2.2 studs | REAL 3D MODEL (GLB) | Distance marker post showing 150 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_25.glb` | GLB | 4.4 x 8.9 x 2.2 studs | REAL 3D MODEL (GLB) | Distance marker post showing 25 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_DistanceMarker_50.glb` | GLB | 4.4 x 8.9 x 2.2 studs | REAL 3D MODEL (GLB) | Distance marker post showing 50 studs from cannon (textured face + chevron topper). |
| `models/launch-lane/RCL_Lane_FloorSection_16x16.glb` | GLB | 16.0 x 1.9 x 16.0 studs | REAL 3D MODEL (GLB) | Repeatable launch lane floor section (16 wide along X, 16 long along Z). Orange centre dashes, padded teal curbs. |
| `models/launch-lane/RCL_Lane_LandingZone_Edge_16.glb` | GLB | 16.0 x 1.3 x 4.0 studs | REAL 3D MODEL (GLB) | Sloped padded edge (ramp up from y=0 to y=1.2 along -Z), 16 wide, 4 deep. |
| `models/launch-lane/RCL_Lane_LandingZone_Pad_32x32.glb` | GLB | 32.0 x 2.3 x 32.0 studs | REAL 3D MODEL (GLB) | Padded landing-zone mat 32x32 with cream rings and a mint bullseye (shape-coded target). |
| `models/launch-lane/RCL_Lane_SideRail_16.glb` | GLB | 0.9 x 3.1 x 16.0 studs | REAL 3D MODEL (GLB) | Padded lane side rail 16 long (along Z) on cream posts. |
| `models/nest-area/RCL_Bush_Cover.glb` | GLB | 7.7 x 4.3 x 5.3 studs | REAL 3D MODEL (GLB) | Leafy bush: soft cover (6x4x5) with mint glow berries. |
| `models/nest-area/RCL_Cover_LogBarrier_8.glb` | GLB | 8.1 x 2.6 x 2.7 studs | REAL 3D MODEL (GLB) | Log barrier / low cover, 8 long along X. |
| `models/nest-area/RCL_Cover_StoneWall_8.glb` | GLB | 7.9 x 3.4 x 1.8 studs | REAL 3D MODEL (GLB) | Low stone wall cover, 8x3x1.8. |
| `models/nest-area/RCL_Decor_GlowMushrooms.glb` | GLB | 4.2 x 2.2 x 2.7 studs | REAL 3D MODEL (GLB) | Cluster of glowing mint mushrooms (reserve glow accent). |
| `models/nest-area/RCL_Fern_Plant.glb` | GLB | 5.0 x 2.5 x 4.4 studs | REAL 3D MODEL (GLB) | Fern clump (decor / light cover). |
| `models/nest-area/RCL_Grass_Patch_8x8.glb` | GLB | 8.4 x 2.6 x 8.2 studs | REAL 3D MODEL (GLB) | Grass ground patch with blades (8x8). |
| `models/nest-area/RCL_Grass_Tuft.glb` | GLB | 1.1 x 2.6 x 1.1 studs | REAL 3D MODEL (GLB) | Grass tuft (7 blades). |
| `models/nest-area/RCL_Nest_Log_Hollow.glb` | GLB | 7.5 x 4.2 x 3.7 studs | REAL 3D MODEL (GLB) | Nest D: hollow log nest with straw; egg spot in front of the opening (+X). |
| `models/nest-area/RCL_Nest_Moss_Bowl.glb` | GLB | 6.2 x 2.0 x 6.0 studs | REAL 3D MODEL (GLB) | Nest B: mossy bowl with straw bed. |
| `models/nest-area/RCL_Nest_Stone_Ring.glb` | GLB | 7.8 x 2.0 x 7.9 studs | REAL 3D MODEL (GLB) | Nest C: ring of stones with moss dabs. |
| `models/nest-area/RCL_Nest_Twig_Ring.glb` | GLB | 7.2 x 1.3 x 7.1 studs | REAL 3D MODEL (GLB) | Nest A: woven twig ring with straw bed and mint egg-spot ring. |
| `models/nest-area/RCL_Rock_Large.glb` | GLB | 10.2 x 8.9 x 9.4 studs | REAL 3D MODEL (GLB) | Faceted large rock (9.6 studs). |
| `models/nest-area/RCL_Rock_Medium.glb` | GLB | 5.6 x 4.9 x 5.1 studs | REAL 3D MODEL (GLB) | Faceted medium rock (5.2 studs). |
| `models/nest-area/RCL_Rock_Slab.glb` | GLB | 6.6 x 1.5 x 5.4 studs | REAL 3D MODEL (GLB) | Flat stepping/standing slab 6x1.4x5. |
| `models/nest-area/RCL_Rock_Small.glb` | GLB | 2.9 x 2.0 x 2.9 studs | REAL 3D MODEL (GLB) | Faceted small rock (2.6 studs). |
| `models/nest-area/RCL_Sign_Nest_Far.glb` | GLB | 7.4 x 8.0 x 1.3 studs | REAL 3D MODEL (GLB) | Nest sign (far): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Sign_Nest_Mid.glb` | GLB | 7.4 x 8.0 x 1.3 studs | REAL 3D MODEL (GLB) | Nest sign (mid): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Sign_Nest_Near.glb` | GLB | 7.4 x 8.0 x 1.3 studs | REAL 3D MODEL (GLB) | Nest sign (near): distance, egg reward and risk (textured face, 3-tier system). |
| `models/nest-area/RCL_Terrain_CliffEdge_16.glb` | GLB | 18.6 x 10.3 x 5.5 studs | REAL 3D MODEL (GLB) | Rock wall / cliff edge 16x8x4. |
| `models/nest-area/RCL_Terrain_Mound_12.glb` | GLB | 12.0 x 7.0 x 10.7 studs | REAL 3D MODEL (GLB) | Grassy mound (12 wide, 3.5 tall) for hiding spots. |
| `models/nest-area/RCL_Terrain_NestPlateau_80.glb` | GLB | 91.0 x 7.1 x 87.7 studs | REAL 3D MODEL (GLB) | Round grassy plateau, 80 diameter (top y=0), stone rim. Base for the nest area. |
| `models/nest-area/RCL_Tree_Pine.glb` | GLB | 7.0 x 12.9 x 7.1 studs | REAL 3D MODEL (GLB) | Layered pine tree, ~15 studs tall. |
| `models/nest-area/RCL_Tree_Round.glb` | GLB | 9.5 x 12.4 x 6.7 studs | REAL 3D MODEL (GLB) | Round-canopy tree, ~13 studs tall. |
| `models/obj-fallback/RCL_Bush_Cover.mtl` | MTL | 171 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Bush_Cover.obj |
| `models/obj-fallback/RCL_Bush_Cover.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Bush_Cover (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Cannon_Station.mtl` | MTL | 639 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Cannon_Station.obj |
| `models/obj-fallback/RCL_Cannon_Station.obj` | OBJ | 493 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Cannon_Station (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Cover_LogBarrier_8.mtl` | MTL | 201 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Cover_LogBarrier_8.obj |
| `models/obj-fallback/RCL_Cover_LogBarrier_8.obj` | OBJ | 53 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Cover_LogBarrier_8 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Cover_StoneWall_8.mtl` | MTL | 147 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Cover_StoneWall_8.obj |
| `models/obj-fallback/RCL_Cover_StoneWall_8.obj` | OBJ | 298 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Cover_StoneWall_8 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Decor_GlowMushrooms.mtl` | MTL | 125 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Decor_GlowMushrooms.obj |
| `models/obj-fallback/RCL_Decor_GlowMushrooms.obj` | OBJ | 44 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Decor_GlowMushrooms (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_AmberTeardrop.mtl` | MTL | 126 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_AmberTeardrop.obj |
| `models/obj-fallback/RCL_Egg_AmberTeardrop.obj` | OBJ | 109 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_AmberTeardrop (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_BrassStitched.mtl` | MTL | 164 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_BrassStitched.obj |
| `models/obj-fallback/RCL_Egg_BrassStitched.obj` | OBJ | 105 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_BrassStitched (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_GlowRibbed.mtl` | MTL | 143 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_GlowRibbed.obj |
| `models/obj-fallback/RCL_Egg_GlowRibbed.obj` | OBJ | 93 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_GlowRibbed (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_MintSpeckle.mtl` | MTL | 125 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_MintSpeckle.obj |
| `models/obj-fallback/RCL_Egg_MintSpeckle.obj` | OBJ | 137 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_MintSpeckle (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_MossyPatch.mtl` | MTL | 151 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_MossyPatch.obj |
| `models/obj-fallback/RCL_Egg_MossyPatch.obj` | OBJ | 89 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_MossyPatch (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Egg_TealBanded.mtl` | MTL | 112 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Egg_TealBanded.obj |
| `models/obj-fallback/RCL_Egg_TealBanded.obj` | OBJ | 69 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Egg_TealBanded (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Fern_Plant.mtl` | MTL | 150 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Fern_Plant.obj |
| `models/obj-fallback/RCL_Fern_Plant.obj` | OBJ | 51 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Fern_Plant (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Grass_Patch_8x8.mtl` | MTL | 100 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Grass_Patch_8x8.obj |
| `models/obj-fallback/RCL_Grass_Patch_8x8.obj` | OBJ | 41 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Grass_Patch_8x8 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Grass_Tuft.mtl` | MTL | 100 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Grass_Tuft.obj |
| `models/obj-fallback/RCL_Grass_Tuft.obj` | OBJ | 10 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Grass_Tuft (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Guardian_LanternPost.mtl` | MTL | 276 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Guardian_LanternPost.obj |
| `models/obj-fallback/RCL_Guardian_LanternPost.obj` | OBJ | 90 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Guardian_LanternPost (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Guardian_PerchRock.mtl` | MTL | 151 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Guardian_PerchRock.obj |
| `models/obj-fallback/RCL_Guardian_PerchRock.obj` | OBJ | 43 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Guardian_PerchRock (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Guardian_ZoneMarker_Ring.mtl` | MTL | 173 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Guardian_ZoneMarker_Ring.obj |
| `models/obj-fallback/RCL_Guardian_ZoneMarker_Ring.obj` | OBJ | 275 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Guardian_ZoneMarker_Ring (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_EggDisplayStand.mtl` | MTL | 298 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_EggDisplayStand.obj |
| `models/obj-fallback/RCL_Hatchery_EggDisplayStand.obj` | OBJ | 91 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_EggDisplayStand (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_HeatLampRack.mtl` | MTL | 248 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_HeatLampRack.obj |
| `models/obj-fallback/RCL_Hatchery_HeatLampRack.obj` | OBJ | 54 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_HeatLampRack (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_Incubator.mtl` | MTL | 478 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_Incubator.obj |
| `models/obj-fallback/RCL_Hatchery_Incubator.obj` | OBJ | 274 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_Incubator (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_NestBox_Warmer.mtl` | MTL | 282 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_NestBox_Warmer.obj |
| `models/obj-fallback/RCL_Hatchery_NestBox_Warmer.obj` | OBJ | 70 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_NestBox_Warmer (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_Shelf_8x7.mtl` | MTL | 706 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_Shelf_8x7.obj |
| `models/obj-fallback/RCL_Hatchery_Shelf_8x7.obj` | OBJ | 375 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_Shelf_8x7 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hatchery_Workbench_8x3.mtl` | MTL | 411 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hatchery_Workbench_8x3.obj |
| `models/obj-fallback/RCL_Hatchery_Workbench_8x3.obj` | OBJ | 196 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hatchery_Workbench_8x3 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Beam_16.mtl` | MTL | 222 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Beam_16.obj |
| `models/obj-fallback/RCL_Hub_Beam_16.obj` | OBJ | 80 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Beam_16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_CableReel.mtl` | MTL | 162 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_CableReel.obj |
| `models/obj-fallback/RCL_Hub_Decor_CableReel.obj` | OBJ | 26 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_CableReel (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_CrateStack.mtl` | MTL | 164 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_CrateStack.obj |
| `models/obj-fallback/RCL_Hub_Decor_CrateStack.obj` | OBJ | 82 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_CrateStack (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_GearPlaque.mtl` | MTL | 166 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_GearPlaque.obj |
| `models/obj-fallback/RCL_Hub_Decor_GearPlaque.obj` | OBJ | 51 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_GearPlaque (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_HangLamp.mtl` | MTL | 129 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_HangLamp.obj |
| `models/obj-fallback/RCL_Hub_Decor_HangLamp.obj` | OBJ | 39 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_HangLamp (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_PaddedBumper.mtl` | MTL | 230 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_PaddedBumper.obj |
| `models/obj-fallback/RCL_Hub_Decor_PaddedBumper.obj` | OBJ | 101 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_PaddedBumper (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Decor_ToolBench.mtl` | MTL | 443 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Decor_ToolBench.obj |
| `models/obj-fallback/RCL_Hub_Decor_ToolBench.obj` | OBJ | 177 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Decor_ToolBench (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Door_Workshop_12x12.mtl` | MTL | 287 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Door_Workshop_12x12.obj |
| `models/obj-fallback/RCL_Hub_Door_Workshop_12x12.obj` | OBJ | 261 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Door_Workshop_12x12 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_FloorTile_16x16.mtl` | MTL | 227 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_FloorTile_16x16.obj |
| `models/obj-fallback/RCL_Hub_FloorTile_16x16.obj` | OBJ | 120 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_FloorTile_16x16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_PaddedWall_16x10.mtl` | MTL | 274 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_PaddedWall_16x10.obj |
| `models/obj-fallback/RCL_Hub_PaddedWall_16x10.obj` | OBJ | 506 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_PaddedWall_16x10 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_PaddedWall_Post_2x10.mtl` | MTL | 175 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_PaddedWall_Post_2x10.obj |
| `models/obj-fallback/RCL_Hub_PaddedWall_Post_2x10.obj` | OBJ | 82 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_PaddedWall_Post_2x10 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Pillar_Steel_12.mtl` | MTL | 168 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Pillar_Steel_12.obj |
| `models/obj-fallback/RCL_Hub_Pillar_Steel_12.obj` | OBJ | 74 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Pillar_Steel_12 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Hub_Platform_12x12.mtl` | MTL | 270 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Hub_Platform_12x12.obj |
| `models/obj-fallback/RCL_Hub_Platform_12x12.obj` | OBJ | 238 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Hub_Platform_12x12 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_Arrow_Floor.mtl` | MTL | 113 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_Arrow_Floor.obj |
| `models/obj-fallback/RCL_Lane_Arrow_Floor.obj` | OBJ | 7 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_Arrow_Floor (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_Chevron_Floor.mtl` | MTL | 60 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_Chevron_Floor.obj |
| `models/obj-fallback/RCL_Lane_Chevron_Floor.obj` | OBJ | 3 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_Chevron_Floor (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_DistanceMarker_100.mtl` | MTL | 304 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_DistanceMarker_100.obj |
| `models/obj-fallback/RCL_Lane_DistanceMarker_100.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_DistanceMarker_100 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_DistanceMarker_150.mtl` | MTL | 304 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_DistanceMarker_150.obj |
| `models/obj-fallback/RCL_Lane_DistanceMarker_150.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_DistanceMarker_150 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_DistanceMarker_25.mtl` | MTL | 303 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_DistanceMarker_25.obj |
| `models/obj-fallback/RCL_Lane_DistanceMarker_25.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_DistanceMarker_25 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_DistanceMarker_50.mtl` | MTL | 303 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_DistanceMarker_50.obj |
| `models/obj-fallback/RCL_Lane_DistanceMarker_50.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_DistanceMarker_50 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_FloorSection_16x16.mtl` | MTL | 287 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_FloorSection_16x16.obj |
| `models/obj-fallback/RCL_Lane_FloorSection_16x16.obj` | OBJ | 121 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_FloorSection_16x16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_LandingZone_Edge_16.mtl` | MTL | 115 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_LandingZone_Edge_16.obj |
| `models/obj-fallback/RCL_Lane_LandingZone_Edge_16.obj` | OBJ | 3 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_LandingZone_Edge_16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_LandingZone_Pad_32x32.mtl` | MTL | 350 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_LandingZone_Pad_32x32.obj |
| `models/obj-fallback/RCL_Lane_LandingZone_Pad_32x32.obj` | OBJ | 155 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_LandingZone_Pad_32x32 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Lane_SideRail_16.mtl` | MTL | 172 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Lane_SideRail_16.obj |
| `models/obj-fallback/RCL_Lane_SideRail_16.obj` | OBJ | 101 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Lane_SideRail_16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Nest_Log_Hollow.mtl` | MTL | 319 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Nest_Log_Hollow.obj |
| `models/obj-fallback/RCL_Nest_Log_Hollow.obj` | OBJ | 42 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Nest_Log_Hollow (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Nest_Moss_Bowl.mtl` | MTL | 218 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Nest_Moss_Bowl.obj |
| `models/obj-fallback/RCL_Nest_Moss_Bowl.obj` | OBJ | 97 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Nest_Moss_Bowl (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Nest_Stone_Ring.mtl` | MTL | 215 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Nest_Stone_Ring.obj |
| `models/obj-fallback/RCL_Nest_Stone_Ring.obj` | OBJ | 212 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Nest_Stone_Ring (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Nest_Twig_Ring.mtl` | MTL | 222 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Nest_Twig_Ring.obj |
| `models/obj-fallback/RCL_Nest_Twig_Ring.obj` | OBJ | 115 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Nest_Twig_Ring (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Rock_Large.mtl` | MTL | 95 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Rock_Large.obj |
| `models/obj-fallback/RCL_Rock_Large.obj` | OBJ | 21 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Rock_Large (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Rock_Medium.mtl` | MTL | 95 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Rock_Medium.obj |
| `models/obj-fallback/RCL_Rock_Medium.obj` | OBJ | 21 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Rock_Medium (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Rock_Slab.mtl` | MTL | 52 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Rock_Slab.obj |
| `models/obj-fallback/RCL_Rock_Slab.obj` | OBJ | 16 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Rock_Slab (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Rock_Small.mtl` | MTL | 95 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Rock_Small.obj |
| `models/obj-fallback/RCL_Rock_Small.obj` | OBJ | 21 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Rock_Small (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_GatePlaza_Tile_20x20.mtl` | MTL | 293 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_GatePlaza_Tile_20x20.obj |
| `models/obj-fallback/RCL_Route_GatePlaza_Tile_20x20.obj` | OBJ | 58 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_GatePlaza_Tile_20x20 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_HazardBarrier_6.mtl` | MTL | 163 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_HazardBarrier_6.obj |
| `models/obj-fallback/RCL_Route_Inner_HazardBarrier_6.obj` | OBJ | 319 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_HazardBarrier_6 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_HazardMarker_Cone.mtl` | MTL | 167 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_HazardMarker_Cone.obj |
| `models/obj-fallback/RCL_Route_Inner_HazardMarker_Cone.obj` | OBJ | 38 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_HazardMarker_Cone (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_HazardMarker_Triangle.mtl` | MTL | 215 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_HazardMarker_Triangle.obj |
| `models/obj-fallback/RCL_Route_Inner_HazardMarker_Triangle.obj` | OBJ | 48 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_HazardMarker_Triangle (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_Path_6x16.mtl` | MTL | 100 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_Path_6x16.obj |
| `models/obj-fallback/RCL_Route_Inner_Path_6x16.obj` | OBJ | 235 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_Path_6x16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_RockPiece_A.mtl` | MTL | 147 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_RockPiece_A.obj |
| `models/obj-fallback/RCL_Route_Inner_RockPiece_A.obj` | OBJ | 53 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_RockPiece_A (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_RockPiece_B.mtl` | MTL | 160 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_RockPiece_B.obj |
| `models/obj-fallback/RCL_Route_Inner_RockPiece_B.obj` | OBJ | 67 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_RockPiece_B (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Inner_SteppingStones_6x8.mtl` | MTL | 150 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Inner_SteppingStones_6x8.obj |
| `models/obj-fallback/RCL_Route_Inner_SteppingStones_6x8.obj` | OBJ | 44 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Inner_SteppingStones_6x8 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_12x24_Open.mtl` | MTL | 102 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_Boardwalk_12x24_Open.obj |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_12x24_Open.obj` | OBJ | 290 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_Boardwalk_12x24_Open (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_12x24_Rails.mtl` | MTL | 211 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_Boardwalk_12x24_Rails.obj |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_12x24_Rails.obj` | OBJ | 752 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_Boardwalk_12x24_Rails (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_Corner_12x12.mtl` | MTL | 211 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_Boardwalk_Corner_12x12.obj |
| `models/obj-fallback/RCL_Route_Outer_Boardwalk_Corner_12x12.obj` | OBJ | 453 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_Boardwalk_Corner_12x12 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_CoverPlanter.mtl` | MTL | 209 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_CoverPlanter.obj |
| `models/obj-fallback/RCL_Route_Outer_CoverPlanter.obj` | OBJ | 52 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_CoverPlanter (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_CoverPost.mtl` | MTL | 219 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_CoverPost.obj |
| `models/obj-fallback/RCL_Route_Outer_CoverPost.obj` | OBJ | 78 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_CoverPost (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Route_Outer_LanternMarker.mtl` | MTL | 235 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Route_Outer_LanternMarker.obj |
| `models/obj-fallback/RCL_Route_Outer_LanternMarker.obj` | OBJ | 125 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Route_Outer_LanternMarker (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_SafeGate_Arch.mtl` | MTL | 417 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_SafeGate_Arch.obj |
| `models/obj-fallback/RCL_SafeGate_Arch.obj` | OBJ | 421 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_SafeGate_Arch (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_SafeGate_BankPad_12x8.mtl` | MTL | 182 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_SafeGate_BankPad_12x8.obj |
| `models/obj-fallback/RCL_SafeGate_BankPad_12x8.obj` | OBJ | 60 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_SafeGate_BankPad_12x8 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Guardian_Zone.mtl` | MTL | 222 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Guardian_Zone.obj |
| `models/obj-fallback/RCL_Sign_Guardian_Zone.obj` | OBJ | 51 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Guardian_Zone (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Hub_Hatchery.mtl` | MTL | 299 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Hub_Hatchery.obj |
| `models/obj-fallback/RCL_Sign_Hub_Hatchery.obj` | OBJ | 168 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Hub_Hatchery (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Hub_Launch.mtl` | MTL | 286 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Hub_Launch.obj |
| `models/obj-fallback/RCL_Sign_Hub_Launch.obj` | OBJ | 111 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Hub_Launch (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Hub_Upgrades.mtl` | MTL | 279 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Hub_Upgrades.obj |
| `models/obj-fallback/RCL_Sign_Hub_Upgrades.obj` | OBJ | 131 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Hub_Upgrades (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Nest_Far.mtl` | MTL | 283 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Nest_Far.obj |
| `models/obj-fallback/RCL_Sign_Nest_Far.obj` | OBJ | 108 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Nest_Far (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Nest_Mid.mtl` | MTL | 283 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Nest_Mid.obj |
| `models/obj-fallback/RCL_Sign_Nest_Mid.obj` | OBJ | 108 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Nest_Mid (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Nest_Near.mtl` | MTL | 284 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Nest_Near.obj |
| `models/obj-fallback/RCL_Sign_Nest_Near.obj` | OBJ | 108 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Nest_Near (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Route_Inner.mtl` | MTL | 228 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Route_Inner.obj |
| `models/obj-fallback/RCL_Sign_Route_Inner.obj` | OBJ | 60 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Route_Inner (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Sign_Route_Outer.mtl` | MTL | 225 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Sign_Route_Outer.obj |
| `models/obj-fallback/RCL_Sign_Route_Outer.obj` | OBJ | 65 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Sign_Route_Outer (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Terrain_CliffEdge_16.mtl` | MTL | 199 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Terrain_CliffEdge_16.obj |
| `models/obj-fallback/RCL_Terrain_CliffEdge_16.obj` | OBJ | 139 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Terrain_CliffEdge_16 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Terrain_Mound_12.mtl` | MTL | 96 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Terrain_Mound_12.obj |
| `models/obj-fallback/RCL_Terrain_Mound_12.obj` | OBJ | 67 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Terrain_Mound_12 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Terrain_NestPlateau_80.mtl` | MTL | 195 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Terrain_NestPlateau_80.obj |
| `models/obj-fallback/RCL_Terrain_NestPlateau_80.obj` | OBJ | 480 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Terrain_NestPlateau_80 (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Tree_Pine.mtl` | MTL | 154 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Tree_Pine.obj |
| `models/obj-fallback/RCL_Tree_Pine.obj` | OBJ | 15 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Tree_Pine (no textures; flat colours in MTL) |
| `models/obj-fallback/RCL_Tree_Round.mtl` | MTL | 150 B | REAL 3D MODEL (OBJ fallback) | Material colours for RCL_Tree_Round.obj |
| `models/obj-fallback/RCL_Tree_Round.obj` | OBJ | 50 KB | REAL 3D MODEL (OBJ fallback) | OBJ fallback of RCL_Tree_Round (no textures; flat colours in MTL) |
| `models/routes/RCL_Route_GatePlaza_Tile_20x20.glb` | GLB | 20.0 x 1.2 x 20.0 studs | REAL 3D MODEL (GLB) | Plaza tile (20x20) joining both routes at the safe gate. |
| `models/routes/RCL_Route_Inner_HazardBarrier_6.glb` | GLB | 6.5 x 3.0 x 0.5 studs | REAL 3D MODEL (GLB) | Striped hazard barrier bar across the inner route (6 wide). |
| `models/routes/RCL_Route_Inner_HazardMarker_Cone.glb` | GLB | 2.4 x 2.9 x 2.4 studs | REAL 3D MODEL (GLB) | Chunky orange hazard cone with cream bands. |
| `models/routes/RCL_Route_Inner_HazardMarker_Triangle.glb` | GLB | 2.9 x 6.5 x 2.2 studs | REAL 3D MODEL (GLB) | Orange triangular hazard sign on striped post (shape = triangle, not colour alone). |
| `models/routes/RCL_Route_Inner_Path_6x16.glb` | GLB | 7.6 x 1.5 x 16.7 studs | REAL 3D MODEL (GLB) | Inner route: narrow (6 wide) rocky path, 16 long along Z. Flagstones + edge rocks. |
| `models/routes/RCL_Route_Inner_RockPiece_A.glb` | GLB | 6.8 x 4.3 x 5.1 studs | REAL 3D MODEL (GLB) | Inner route obstacle: boulder cluster that half-blocks the path (6 wide). |
| `models/routes/RCL_Route_Inner_RockPiece_B.glb` | GLB | 8.0 x 2.4 x 5.1 studs | REAL 3D MODEL (GLB) | Inner route obstacle: low rock ridge with orange paint stripe (jump/hop). |
| `models/routes/RCL_Route_Inner_SteppingStones_6x8.glb` | GLB | 7.8 x 2.0 x 8.3 studs | REAL 3D MODEL (GLB) | Inner route: stepping-stone hop section over a dark pit (6x8). |
| `models/routes/RCL_Route_Outer_Boardwalk_12x24_Open.glb` | GLB | 12.0 x 3.6 x 24.0 studs | REAL 3D MODEL (GLB) | Outer route: wide (12) boardwalk straight, 24 long along Z, no rails (use for plaza joints or breaks). |
| `models/routes/RCL_Route_Outer_Boardwalk_12x24_Rails.glb` | GLB | 12.3 x 6.5 x 24.0 studs | REAL 3D MODEL (GLB) | Outer route: wide (12) boardwalk straight, 24 long along Z, with rails on both sides. |
| `models/routes/RCL_Route_Outer_Boardwalk_Corner_12x12.glb` | GLB | 12.3 x 6.5 x 12.3 studs | REAL 3D MODEL (GLB) | Outer route 90-degree corner (12x12). Openings at +Z and +X; rails on the -X and -Z outer sides. |
| `models/routes/RCL_Route_Outer_CoverPlanter.glb` | GLB | 5.1 x 2.9 x 2.5 studs | REAL 3D MODEL (GLB) | Wooden planter with bush: wide soft cover (5x3.4x2.4). |
| `models/routes/RCL_Route_Outer_CoverPost.glb` | GLB | 2.6 x 7.5 x 2.7 studs | REAL 3D MODEL (GLB) | Chunky cover post (2.2x7x2.2) with teal band; blocks line of sight on the outer boardwalk. |
| `models/routes/RCL_Route_Outer_LanternMarker.glb` | GLB | 3.4 x 6.4 x 1.7 studs | REAL 3D MODEL (GLB) | Outer route marker: round green lantern on a post (shape = round lantern, not colour alone). |
| `models/routes/RCL_Sign_Route_Inner.glb` | GLB | 10.4 x 11.8 x 1.2 studs | REAL 3D MODEL (GLB) | Route sign: INNER (pointed arrow-top board, orange; textured face). Shape = pointed arrow. |
| `models/routes/RCL_Sign_Route_Outer.glb` | GLB | 10.4 x 11.6 x 1.2 studs | REAL 3D MODEL (GLB) | Route sign: OUTER (round-top board, green; textured face). Shape = rounded arch. |
| `models/safe-gate/RCL_SafeGate_Arch.glb` | GLB | 17.6 x 17.7 x 5.0 studs | REAL 3D MODEL (GLB) | Teal safe-gate arch (opening 12 wide x 14 tall at centre) with mint banking medallion (egg + closed lock) and hanging banner (textured). Players pass along Z. |
| `models/safe-gate/RCL_SafeGate_BankPad_12x8.glb` | GLB | 12.0 x 0.7 x 8.0 studs | REAL 3D MODEL (GLB) | Floor pad under the safe gate: mint glow inlay with arrows (pointing +Z, into the hub). |

### map-modules/
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `map-modules/RCL_Map_FullAssembled.glb` | GLB | 4633 KB | REAL 3D MODEL (assembled layout GLB) | EVERYTHING assembled: hub, cannon, lane, nests, both routes and the safe gate. Reference layout; heavy (hundreds of parts) - prefer assembling with the Luau script. |
| `map-modules/RCL_Map_Hub_Cannon_Hatchery.glb` | GLB | 1540 KB | REAL 3D MODEL (assembled layout GLB) | Assembled hub + cannon + hatchery room (reference layout; origin = hub centre). |
| `map-modules/RCL_Map_LaunchLane.glb` | GLB | 352 KB | REAL 3D MODEL (assembled layout GLB) | Assembled launch lane with distance markers and landing zone (origin = hub centre). |
| `map-modules/RCL_Map_Layout.json` | JSON | 55 KB | LAYOUT DATA (JSON) | Machine-readable placement list for every module instance (position, rotationY degrees). |
| `map-modules/RCL_Map_LayoutPlan.svg` | SVG | 19 KB | EDITABLE SOURCE (SVG) | Editable SVG source of the layout plan |
| `map-modules/RCL_Map_NestArea.glb` | GLB | 1413 KB | REAL 3D MODEL (assembled layout GLB) | Assembled nest area: plateau, nests, eggs, rocks, trees, cover, guardian area. |
| `map-modules/RCL_Map_Routes_SafeGate.glb` | GLB | 1367 KB | REAL 3D MODEL (assembled layout GLB) | Assembled inner + outer return routes meeting at the safe gate. |
| `map-modules/RCL_MapAssembler.lua` | LUA | 23 KB | LUAU SCRIPT (untested) | Luau script that clones imported modules from ReplicatedStorage.RCL_Modules and places them per the layout (untested in Studio). |

### rigs-and-animations/
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `rigs-and-animations/Egg/RCL_Egg_animations.json` | JSON | 24 KB | ANIMATION DATA (JSON) | Egg: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Egg/RCL_Egg_Rig_Animated.glb` | GLB | 180 KB | REAL 3D RIG (+ glTF animation clips) | Egg: rig hierarchy + named parts + 8 node-animation clips (glTF animations: IdleBob, PickupHop, CarriedGlow, BankToGate, HatchWobble, Crack, Open, Reveal). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Egg/RCL_Egg_Rig_RestPose.glb` | GLB | 148 KB | REAL 3D RIG (+ glTF animation clips) | Egg: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Egg/RCL_Egg_Rig.rbxmx` | RBXMX | 781 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Egg: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 8 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/Guardian/RCL_Guardian_animations.json` | JSON | 49 KB | ANIMATION DATA (JSON) | Mossback Lantern-Warden: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Guardian/RCL_Guardian_Rig_Animated.glb` | GLB | 312 KB | REAL 3D RIG (+ glTF animation clips) | Mossback Lantern-Warden: rig hierarchy + named parts + 6 node-animation clips (glTF animations: Searching, Detected, Chasing, NearCapture, Captured, CalmEscaped). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Guardian/RCL_Guardian_Rig_RestPose.glb` | GLB | 255 KB | REAL 3D RIG (+ glTF animation clips) | Mossback Lantern-Warden: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Guardian/RCL_Guardian_Rig.rbxmx` | RBXMX | 986 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Mossback Lantern-Warden: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 6 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/lua/RCL_AnimationData.lua` | LUA | 139 KB | LUAU SCRIPT (untested) | Luau ModuleScript table of every clip for every rig (pose data for ProceduralAnimator). |
| `rigs-and-animations/lua/RCL_ProceduralAnimator.lua` | LUA | 2 KB | LUAU SCRIPT (untested) | Luau ModuleScript that plays the pose data by driving Motor6D.Transform (no upload needed; untested in Studio). |
| `rigs-and-animations/Pet_Bounder/RCL_Pet_Bounder_animations.json` | JSON | 11 KB | ANIMATION DATA (JSON) | Bounder: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Pet_Bounder/RCL_Pet_Bounder_Rig_Animated.glb` | GLB | 112 KB | REAL 3D RIG (+ glTF animation clips) | Bounder: rig hierarchy + named parts + 4 node-animation clips (glTF animations: Idle, FollowWalk, Happy, PerkReaction). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Pet_Bounder/RCL_Pet_Bounder_Rig_RestPose.glb` | GLB | 96 KB | REAL 3D RIG (+ glTF animation clips) | Bounder: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Pet_Bounder/RCL_Pet_Bounder_Rig.rbxmx` | RBXMX | 288 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Bounder: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 4 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/Pet_Peg/RCL_Pet_Peg_animations.json` | JSON | 10 KB | ANIMATION DATA (JSON) | Peg: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Pet_Peg/RCL_Pet_Peg_Rig_Animated.glb` | GLB | 107 KB | REAL 3D RIG (+ glTF animation clips) | Peg: rig hierarchy + named parts + 4 node-animation clips (glTF animations: Idle, FollowWalk, Happy, PerkReaction). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Pet_Peg/RCL_Pet_Peg_Rig_RestPose.glb` | GLB | 90 KB | REAL 3D RIG (+ glTF animation clips) | Peg: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Pet_Peg/RCL_Pet_Peg_Rig.rbxmx` | RBXMX | 252 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Peg: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 4 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/Pet_Tuckle/RCL_Pet_Tuckle_animations.json` | JSON | 9 KB | ANIMATION DATA (JSON) | Tuckle: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Pet_Tuckle/RCL_Pet_Tuckle_Rig_Animated.glb` | GLB | 90 KB | REAL 3D RIG (+ glTF animation clips) | Tuckle: rig hierarchy + named parts + 4 node-animation clips (glTF animations: Idle, FollowWalk, Happy, PerkReaction). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Pet_Tuckle/RCL_Pet_Tuckle_Rig_RestPose.glb` | GLB | 77 KB | REAL 3D RIG (+ glTF animation clips) | Tuckle: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Pet_Tuckle/RCL_Pet_Tuckle_Rig.rbxmx` | RBXMX | 219 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Tuckle: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 4 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/Pet_Wicklow/RCL_Pet_Wicklow_animations.json` | JSON | 14 KB | ANIMATION DATA (JSON) | Wicklow: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/Pet_Wicklow/RCL_Pet_Wicklow_Rig_Animated.glb` | GLB | 108 KB | REAL 3D RIG (+ glTF animation clips) | Wicklow: rig hierarchy + named parts + 4 node-animation clips (glTF animations: Idle, FollowWalk, Happy, PerkReaction). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/Pet_Wicklow/RCL_Pet_Wicklow_Rig_RestPose.glb` | GLB | 86 KB | REAL 3D RIG (+ glTF animation clips) | Wicklow: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/Pet_Wicklow/RCL_Pet_Wicklow_Rig.rbxmx` | RBXMX | 317 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Wicklow: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 4 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |
| `rigs-and-animations/PlayerRagdoll/RCL_PlayerRagdoll_animations.json` | JSON | 39 KB | ANIMATION DATA (JSON) | Crash-test ragdoll: all clips as plain JSON keyframes (12 fps, degrees/studs, relative to rest). |
| `rigs-and-animations/PlayerRagdoll/RCL_PlayerRagdoll_Rig_Animated.glb` | GLB | 216 KB | REAL 3D RIG (+ glTF animation clips) | Crash-test ragdoll: rig hierarchy + named parts + 6 node-animation clips (glTF animations: CannonLaunchReaction, FlightTumble, LandingBounce, RecoveryToStanding, CarryEgg, SafeGateBankGesture). For Blender/glTF viewers; Roblox importer may ignore animation. |
| `rigs-and-animations/PlayerRagdoll/RCL_PlayerRagdoll_Rig_RestPose.glb` | GLB | 161 KB | REAL 3D RIG (+ glTF animation clips) | Crash-test ragdoll: rest-pose rig mesh hierarchy without animation (import with Studio 3D Importer to get MeshParts). |
| `rigs-and-animations/PlayerRagdoll/RCL_PlayerRagdoll_Rig.rbxmx` | RBXMX | 705 KB | ROBLOX RIG + KEYFRAMESEQUENCES (untested) | Crash-test ragdoll: Roblox model (blockout Parts + Motor6D joints + AnimationController) with 6 KeyframeSequences in an AnimSaves folder. Insert via Explorer > Insert from File. |

### animation-sheets/ (reference)
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `animation-sheets/Egg/RCL_Egg_BankToGate_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Egg/BankToGate |
| `animation-sheets/Egg/RCL_Egg_BankToGate_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/BankToGate |
| `animation-sheets/Egg/RCL_Egg_CarriedGlow_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Egg/CarriedGlow |
| `animation-sheets/Egg/RCL_Egg_CarriedGlow_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/CarriedGlow |
| `animation-sheets/Egg/RCL_Egg_Crack_spritesheet.json` | JSON | 997 B | metadata for reference sheet | Frame layout, timing, loop info for Egg/Crack |
| `animation-sheets/Egg/RCL_Egg_Crack_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/Crack |
| `animation-sheets/Egg/RCL_Egg_HatchWobble_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Egg/HatchWobble |
| `animation-sheets/Egg/RCL_Egg_HatchWobble_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/HatchWobble |
| `animation-sheets/Egg/RCL_Egg_IdleBob_spritesheet.json` | JSON | 1017 B | metadata for reference sheet | Frame layout, timing, loop info for Egg/IdleBob |
| `animation-sheets/Egg/RCL_Egg_IdleBob_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/IdleBob |
| `animation-sheets/Egg/RCL_Egg_Open_spritesheet.json` | JSON | 988 B | metadata for reference sheet | Frame layout, timing, loop info for Egg/Open |
| `animation-sheets/Egg/RCL_Egg_Open_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/Open |
| `animation-sheets/Egg/RCL_Egg_PickupHop_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Egg/PickupHop |
| `animation-sheets/Egg/RCL_Egg_PickupHop_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/PickupHop |
| `animation-sheets/Egg/RCL_Egg_Reveal_spritesheet.json` | JSON | 1013 B | metadata for reference sheet | Frame layout, timing, loop info for Egg/Reveal |
| `animation-sheets/Egg/RCL_Egg_Reveal_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Egg/Reveal |
| `animation-sheets/Eggs/designs/RCL_EggDesign_AmberTeardrop.png` | PNG | 384x384 PNG | REFERENCE render | Egg design AmberTeardrop (transparent 384px) |
| `animation-sheets/Eggs/designs/RCL_EggDesign_BrassStitched.png` | PNG | 384x384 PNG | REFERENCE render | Egg design BrassStitched (transparent 384px) |
| `animation-sheets/Eggs/designs/RCL_EggDesign_GlowRibbed.png` | PNG | 384x384 PNG | REFERENCE render | Egg design GlowRibbed (transparent 384px) |
| `animation-sheets/Eggs/designs/RCL_EggDesign_MintSpeckle.png` | PNG | 384x384 PNG | REFERENCE render | Egg design MintSpeckle (transparent 384px) |
| `animation-sheets/Eggs/designs/RCL_EggDesign_MossyPatch.png` | PNG | 384x384 PNG | REFERENCE render | Egg design MossyPatch (transparent 384px) |
| `animation-sheets/Eggs/designs/RCL_EggDesign_TealBanded.png` | PNG | 384x384 PNG | REFERENCE render | Egg design TealBanded (transparent 384px) |
| `animation-sheets/Eggs/sequence/RCL_EggSequence_1_Pickup.png` | PNG | 384x384 PNG | REFERENCE render | Egg state "1_Pickup" from clip PickupHop at t=0.38s (transparent 384px) |
| `animation-sheets/Eggs/sequence/RCL_EggSequence_2_CarriedNotBanked.png` | PNG | 384x384 PNG | REFERENCE render | Egg state "2_CarriedNotBanked" from clip CarriedGlow at t=0.3s (transparent 384px) |
| `animation-sheets/Eggs/sequence/RCL_EggSequence_3_Banked.png` | PNG | 384x384 PNG | REFERENCE render | Egg state "3_Banked" from clip BankToGate at t=1.8s (transparent 384px) |
| `animation-sheets/Eggs/sequence/RCL_EggSequence_4_HatchReveal.png` | PNG | 384x384 PNG | REFERENCE render | Egg state "4_HatchReveal" from clip Reveal at t=1.3s (transparent 384px) |
| `animation-sheets/Guardian/model-views/RCL_Guardian_Back.png` | PNG | 640x640 PNG | REFERENCE render | Mossback Lantern-Warden back view (transparent) |
| `animation-sheets/Guardian/model-views/RCL_Guardian_Front.png` | PNG | 640x640 PNG | REFERENCE render | Mossback Lantern-Warden front view (transparent) |
| `animation-sheets/Guardian/model-views/RCL_Guardian_Side.png` | PNG | 640x640 PNG | REFERENCE render | Mossback Lantern-Warden side view (transparent) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_CalmEscaped.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "CalmEscaped" (transparent, 512px) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_Captured.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "Captured" (transparent, 512px) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_Chasing.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "Chasing" (transparent, 512px) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_Detected.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "Detected" (transparent, 512px) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_NearCapture.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "NearCapture" (transparent, 512px) |
| `animation-sheets/Guardian/poses/RCL_Guardian_Pose_Searching.png` | PNG | 512x512 PNG (transparent) | REFERENCE render | Guardian key pose "Searching" (transparent, 512px) |
| `animation-sheets/Guardian/RCL_Guardian_CalmEscaped_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/CalmEscaped |
| `animation-sheets/Guardian/RCL_Guardian_CalmEscaped_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/CalmEscaped |
| `animation-sheets/Guardian/RCL_Guardian_Captured_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/Captured |
| `animation-sheets/Guardian/RCL_Guardian_Captured_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/Captured |
| `animation-sheets/Guardian/RCL_Guardian_Chasing_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/Chasing |
| `animation-sheets/Guardian/RCL_Guardian_Chasing_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/Chasing |
| `animation-sheets/Guardian/RCL_Guardian_Detected_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/Detected |
| `animation-sheets/Guardian/RCL_Guardian_Detected_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/Detected |
| `animation-sheets/Guardian/RCL_Guardian_NearCapture_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/NearCapture |
| `animation-sheets/Guardian/RCL_Guardian_NearCapture_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/NearCapture |
| `animation-sheets/Guardian/RCL_Guardian_PoseSheet_6poses.json` | JSON | 259 B | metadata for reference sheet | Layout of the guardian pose sheet |
| `animation-sheets/Guardian/RCL_Guardian_PoseSheet_6poses.png` | PNG | 3072x512 PNG | REFERENCE sprite sheet | Guardian 6-pose sprite sheet (1 row, 512px cells, order: Searching, Detected, Chasing, NearCapture, Captured, CalmEscaped) |
| `animation-sheets/Guardian/RCL_Guardian_Searching_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Guardian/Searching |
| `animation-sheets/Guardian/RCL_Guardian_Searching_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Guardian/Searching |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_FollowWalk_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Bounder/FollowWalk |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_FollowWalk_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Bounder/FollowWalk |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_Happy_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Bounder/Happy |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_Happy_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Bounder/Happy |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_Idle_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Bounder/Idle |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_Idle_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Bounder/Idle |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_PerkReaction_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Bounder/PerkReaction |
| `animation-sheets/Pet_Bounder/RCL_Pet_Bounder_PerkReaction_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Bounder/PerkReaction |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_FollowWalk_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Peg/FollowWalk |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_FollowWalk_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Peg/FollowWalk |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_Happy_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Peg/Happy |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_Happy_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Peg/Happy |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_Idle_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Peg/Idle |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_Idle_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Peg/Idle |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_PerkReaction_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Peg/PerkReaction |
| `animation-sheets/Pet_Peg/RCL_Pet_Peg_PerkReaction_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Peg/PerkReaction |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_FollowWalk_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Tuckle/FollowWalk |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_FollowWalk_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Tuckle/FollowWalk |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_Happy_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Tuckle/Happy |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_Happy_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Tuckle/Happy |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_Idle_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Tuckle/Idle |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_Idle_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Tuckle/Idle |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_PerkReaction_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Tuckle/PerkReaction |
| `animation-sheets/Pet_Tuckle/RCL_Pet_Tuckle_PerkReaction_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Tuckle/PerkReaction |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_FollowWalk_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Wicklow/FollowWalk |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_FollowWalk_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Wicklow/FollowWalk |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_Happy_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Wicklow/Happy |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_Happy_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Wicklow/Happy |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_Idle_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Wicklow/Idle |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_Idle_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Wicklow/Idle |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_PerkReaction_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for Pet_Wicklow/PerkReaction |
| `animation-sheets/Pet_Wicklow/RCL_Pet_Wicklow_PerkReaction_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for Pet_Wicklow/PerkReaction |
| `animation-sheets/Pets/RCL_Pet_Bounder_IdlePose.png` | PNG | 512x512 PNG | REFERENCE render | Bounder idle pose (transparent 512px) |
| `animation-sheets/Pets/RCL_Pet_Peg_IdlePose.png` | PNG | 512x512 PNG | REFERENCE render | Peg idle pose (transparent 512px) |
| `animation-sheets/Pets/RCL_Pet_Tuckle_IdlePose.png` | PNG | 512x512 PNG | REFERENCE render | Tuckle idle pose (transparent 512px) |
| `animation-sheets/Pets/RCL_Pet_Wicklow_IdlePose.png` | PNG | 512x512 PNG | REFERENCE render | Wicklow idle pose (transparent 512px) |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_CannonLaunchReaction_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/CannonLaunchReaction |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_CannonLaunchReaction_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/CannonLaunchReaction |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_CarryEgg_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/CarryEgg |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_CarryEgg_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/CarryEgg |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_FlightTumble_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/FlightTumble |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_FlightTumble_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/FlightTumble |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_LandingBounce_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/LandingBounce |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_LandingBounce_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/LandingBounce |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_RecoveryToStanding_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/RecoveryToStanding |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_RecoveryToStanding_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/RecoveryToStanding |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_SafeGateBankGesture_spritesheet.json` | JSON | 1 KB | metadata for reference sheet | Frame layout, timing, loop info for PlayerRagdoll/SafeGateBankGesture |
| `animation-sheets/PlayerRagdoll/RCL_PlayerRagdoll_SafeGateBankGesture_spritesheet.png` | PNG | 1024x512 PNG | REFERENCE sprite sheet | Sprite sheet (4x2, 256px cells, row-major order f00..f07, transparent) for PlayerRagdoll/SafeGateBankGesture |
| `animation-sheets/Egg/BankToGate/RCL_Egg_BankToGate_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/CarriedGlow/RCL_Egg_CarriedGlow_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/Crack/RCL_Egg_Crack_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/HatchWobble/RCL_Egg_HatchWobble_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/IdleBob/RCL_Egg_IdleBob_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/Open/RCL_Egg_Open_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/PickupHop/RCL_Egg_PickupHop_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Egg/Reveal/RCL_Egg_Reveal_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/CalmEscaped/RCL_Guardian_CalmEscaped_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/Captured/RCL_Guardian_Captured_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/Chasing/RCL_Guardian_Chasing_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/Detected/RCL_Guardian_Detected_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/NearCapture/RCL_Guardian_NearCapture_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Guardian/Searching/RCL_Guardian_Searching_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Bounder/FollowWalk/RCL_Pet_Bounder_FollowWalk_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Bounder/Happy/RCL_Pet_Bounder_Happy_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Bounder/Idle/RCL_Pet_Bounder_Idle_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Bounder/PerkReaction/RCL_Pet_Bounder_PerkReaction_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Peg/FollowWalk/RCL_Pet_Peg_FollowWalk_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Peg/Happy/RCL_Pet_Peg_Happy_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Peg/Idle/RCL_Pet_Peg_Idle_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Peg/PerkReaction/RCL_Pet_Peg_PerkReaction_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Tuckle/FollowWalk/RCL_Pet_Tuckle_FollowWalk_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Tuckle/Happy/RCL_Pet_Tuckle_Happy_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Tuckle/Idle/RCL_Pet_Tuckle_Idle_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Tuckle/PerkReaction/RCL_Pet_Tuckle_PerkReaction_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Wicklow/FollowWalk/RCL_Pet_Wicklow_FollowWalk_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Wicklow/Happy/RCL_Pet_Wicklow_Happy_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Wicklow/Idle/RCL_Pet_Wicklow_Idle_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/Pet_Wicklow/PerkReaction/RCL_Pet_Wicklow_PerkReaction_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/CannonLaunchReaction/RCL_PlayerRagdoll_CannonLaunchReaction_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/CarryEgg/RCL_PlayerRagdoll_CarryEgg_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/FlightTumble/RCL_PlayerRagdoll_FlightTumble_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/LandingBounce/RCL_PlayerRagdoll_LandingBounce_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/RecoveryToStanding/RCL_PlayerRagdoll_RecoveryToStanding_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |
| `animation-sheets/PlayerRagdoll/SafeGateBankGesture/RCL_PlayerRagdoll_SafeGateBankGesture_f00.png ... _f07.png` (8 files) | PNG | 256x256 transparent | REFERENCE preview frames | Frames in order f00..f07; times/fps/loop in the `*_spritesheet.json` next to the folder |

### textures/
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `textures/RCL_tex_BoardwalkPlanks.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 BoardwalkPlanks texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_WarmWood / RCL_DarkWood, Roblox Material WoodPlanks). Procedurally generated, original. |
| `textures/RCL_tex_BrassBrushed.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 BrassBrushed texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_BrassWorkshop, Roblox Material Metal). Procedurally generated, original. |
| `textures/RCL_tex_CreamPaintedMetal.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 CreamPaintedMetal texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_CreamPaint, Roblox Material SmoothPlastic). Procedurally generated, original. |
| `textures/RCL_tex_FloorTileChecker.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 FloorTileChecker texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_Hub floor, Roblox Material SmoothPlastic). Procedurally generated, original. |
| `textures/RCL_tex_GrassGround.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 GrassGround texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_Grass, Roblox Material Grass / LeafyGrass). Procedurally generated, original. |
| `textures/RCL_tex_HazardStripes.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 HazardStripes texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_SafetyOrangePaint + RCL_InkDark, Roblox Material SmoothPlastic). Procedurally generated, original. |
| `textures/RCL_tex_LandingPadRings.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 LandingPadRings texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_TealPaddedFabric + cream, Roblox Material Fabric). Procedurally generated, original. |
| `textures/RCL_tex_MossyStone.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 MossyStone texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_MossStone, Roblox Material Slate). Procedurally generated, original. |
| `textures/RCL_tex_OrangePaintedMetal.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 OrangePaintedMetal texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_SafetyOrangePaint, Roblox Material Metal). Procedurally generated, original. |
| `textures/RCL_tex_StitchedSeam.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 StitchedSeam texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_StitchThread over teal, Roblox Material Fabric). Procedurally generated, original. |
| `textures/RCL_tex_StoneGrey.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 StoneGrey texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_Stone, Roblox Material Slate / Rock). Procedurally generated, original. |
| `textures/RCL_tex_TealPaddedFabric.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 TealPaddedFabric texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_TealPaddedFabric, Roblox Material Fabric). Procedurally generated, original. |
| `textures/RCL_tex_WarmWoodPlanks.png` | PNG | 512x512 PNG | GAME-READY TEXTURE (PNG) | Tileable 512x512 WarmWoodPlanks texture (use as SurfaceAppearance ColorMap / Texture; suits RCL_WarmWood, Roblox Material Wood / WoodPlanks). Procedurally generated, original. |
| `textures/signs/RCL_Sign_Gate_Banner_Face.png` | PNG | 1400x300 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1400x300 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Guardian_Zone_Face.png` | PNG | 600x600 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 600x600 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Hub_Hatchery_Face.png` | PNG | 1100x500 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1100x500 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Hub_Launch_Face.png` | PNG | 1100x500 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1100x500 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Hub_Upgrades_Face.png` | PNG | 1100x500 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1100x500 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Lane_Distance_100_Face.png` | PNG | 512x384 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 512x384 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Lane_Distance_150_Face.png` | PNG | 512x384 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 512x384 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Lane_Distance_25_Face.png` | PNG | 512x384 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 512x384 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Lane_Distance_50_Face.png` | PNG | 512x384 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 512x384 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Nest_Far_Face.png` | PNG | 1000x640 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1000x640 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Nest_Mid_Face.png` | PNG | 1000x640 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1000x640 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Nest_Near_Face.png` | PNG | 1000x640 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1000x640 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Route_Inner_Face.png` | PNG | 1100x500 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1100x500 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/signs/RCL_Sign_Route_Outer_Face.png` | PNG | 1100x500 PNG | GAME-READY TEXTURE (PNG) | Sign face texture 1100x500 (embedded in the matching GLB; also usable as a SurfaceAppearance ColorMap) |
| `textures/source-svg/RCL_tex_BoardwalkPlanks.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable SVG source for BoardwalkPlanks texture |
| `textures/source-svg/RCL_tex_BrassBrushed.svg` | SVG | 934 B | EDITABLE SOURCE (SVG) | Editable SVG source for BrassBrushed texture |
| `textures/source-svg/RCL_tex_CreamPaintedMetal.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG source for CreamPaintedMetal texture |
| `textures/source-svg/RCL_tex_FloorTileChecker.svg` | SVG | 936 B | EDITABLE SOURCE (SVG) | Editable SVG source for FloorTileChecker texture |
| `textures/source-svg/RCL_tex_GrassGround.svg` | SVG | 8 KB | EDITABLE SOURCE (SVG) | Editable SVG source for GrassGround texture |
| `textures/source-svg/RCL_tex_HazardStripes.svg` | SVG | 705 B | EDITABLE SOURCE (SVG) | Editable SVG source for HazardStripes texture |
| `textures/source-svg/RCL_tex_LandingPadRings.svg` | SVG | 448 B | EDITABLE SOURCE (SVG) | Editable SVG source for LandingPadRings texture |
| `textures/source-svg/RCL_tex_MossyStone.svg` | SVG | 963 B | EDITABLE SOURCE (SVG) | Editable SVG source for MossyStone texture |
| `textures/source-svg/RCL_tex_OrangePaintedMetal.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG source for OrangePaintedMetal texture |
| `textures/source-svg/RCL_tex_StitchedSeam.svg` | SVG | 686 B | EDITABLE SOURCE (SVG) | Editable SVG source for StitchedSeam texture |
| `textures/source-svg/RCL_tex_StoneGrey.svg` | SVG | 1001 B | EDITABLE SOURCE (SVG) | Editable SVG source for StoneGrey texture |
| `textures/source-svg/RCL_tex_TealPaddedFabric.svg` | SVG | 1020 B | EDITABLE SOURCE (SVG) | Editable SVG source for TealPaddedFabric texture |
| `textures/source-svg/RCL_tex_WarmWoodPlanks.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG source for WarmWoodPlanks texture |

### icons/
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `icons/RCL_icon_banked-egg_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Banked egg icon, transparent (small) |
| `icons/RCL_icon_banked-egg_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Banked egg icon, transparent |
| `icons/RCL_icon_carried-egg-not-banked_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Carried egg (not banked) icon, transparent (small) |
| `icons/RCL_icon_carried-egg-not-banked_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Carried egg (not banked) icon, transparent |
| `icons/RCL_icon_coins_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Coins icon, transparent (small) |
| `icons/RCL_icon_coins_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Coins icon, transparent |
| `icons/RCL_icon_guardian-warning_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Guardian warning icon, transparent (small) |
| `icons/RCL_icon_guardian-warning_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Guardian warning icon, transparent |
| `icons/RCL_icon_hatchery_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Hatchery icon, transparent (small) |
| `icons/RCL_icon_hatchery_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Hatchery icon, transparent |
| `icons/RCL_icon_inner-route_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Inner route (short, risky) icon, transparent (small) |
| `icons/RCL_icon_inner-route_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Inner route (short, risky) icon, transparent |
| `icons/RCL_icon_launch_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Launch icon, transparent (small) |
| `icons/RCL_icon_launch_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Launch icon, transparent |
| `icons/RCL_icon_outer-route_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Outer route (long, safer) icon, transparent (small) |
| `icons/RCL_icon_outer-route_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Outer route (long, safer) icon, transparent |
| `icons/RCL_icon_pets_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Pets icon, transparent (small) |
| `icons/RCL_icon_pets_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Pets icon, transparent |
| `icons/RCL_icon_retry_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Retry icon, transparent (small) |
| `icons/RCL_icon_retry_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Retry icon, transparent |
| `icons/RCL_icon_safe-gate_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Safe gate icon, transparent (small) |
| `icons/RCL_icon_safe-gate_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Safe gate icon, transparent |
| `icons/RCL_icon_upgrades_128.png` | PNG | 128x128 PNG (transparent) | GAME-READY ICON (PNG) | Upgrades icon, transparent (small) |
| `icons/RCL_icon_upgrades_512.png` | PNG | 512x512 PNG (transparent) | GAME-READY ICON (PNG) | Upgrades icon, transparent |
| `icons/source-svg/RCL_icon_banked-egg.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Banked egg icon |
| `icons/source-svg/RCL_icon_carried-egg-not-banked.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Carried egg (not banked) icon |
| `icons/source-svg/RCL_icon_coins.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Coins icon |
| `icons/source-svg/RCL_icon_guardian-warning.svg` | SVG | 870 B | EDITABLE SOURCE (SVG) | Editable vector source: Guardian warning icon |
| `icons/source-svg/RCL_icon_hatchery.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Hatchery icon |
| `icons/source-svg/RCL_icon_inner-route.svg` | SVG | 887 B | EDITABLE SOURCE (SVG) | Editable vector source: Inner route (short, risky) icon |
| `icons/source-svg/RCL_icon_launch.svg` | SVG | 896 B | EDITABLE SOURCE (SVG) | Editable vector source: Launch icon |
| `icons/source-svg/RCL_icon_outer-route.svg` | SVG | 694 B | EDITABLE SOURCE (SVG) | Editable vector source: Outer route (long, safer) icon |
| `icons/source-svg/RCL_icon_pets.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Pets icon |
| `icons/source-svg/RCL_icon_retry.svg` | SVG | 748 B | EDITABLE SOURCE (SVG) | Editable vector source: Retry icon |
| `icons/source-svg/RCL_icon_safe-gate.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Safe gate icon |
| `icons/source-svg/RCL_icon_upgrades.svg` | SVG | 1 KB | EDITABLE SOURCE (SVG) | Editable vector source: Upgrades icon |

### mockups/ (reference)
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `mockups/RCL_EggDesigns_Sheet.png` | PNG | 2000x620 PNG | DESIGN MOCKUP / REFERENCE | Egg designs overview sheet (reference) |
| `mockups/RCL_EggHatch_ResultCard.png` | PNG | 760x1040 PNG | DESIGN MOCKUP / REFERENCE | Egg-hatch result card design reference |
| `mockups/RCL_EggStates_Sequence.png` | PNG | 2000x760 PNG | DESIGN MOCKUP / REFERENCE | Visual sequence: egg pickup, carried (not banked), banked, hatch reveal (reference) |
| `mockups/RCL_HUD_Desktop_1920x1080_overlay_transparent.png` | PNG | 1920x1080 PNG (transparent) | DESIGN MOCKUP / REFERENCE | HUD overlay only, transparent PNG |
| `mockups/RCL_HUD_Desktop_1920x1080.png` | PNG | 1920x1080 PNG | DESIGN MOCKUP / REFERENCE | HUD design reference (desktop): phase, carried vs banked eggs, coins, guardian warning, one next action. Backdrop is a blurred preview render. NOT a game screenshot. |
| `mockups/RCL_HUD_Phone_2340x1080_overlay_transparent.png` | PNG | 2340x1080 PNG (transparent) | DESIGN MOCKUP / REFERENCE | HUD overlay only, transparent PNG |
| `mockups/RCL_HUD_Phone_2340x1080.png` | PNG | 2340x1080 PNG | DESIGN MOCKUP / REFERENCE | HUD design reference (phone landscape): phase, carried vs banked eggs, coins, guardian warning, one next action. Backdrop is a blurred preview render. NOT a game screenshot. |
| `mockups/RCL_NestSigns_Sheet.png` | PNG | 1750x560 PNG | DESIGN MOCKUP / REFERENCE | Nest signs (near/mid/far) design sheet |
| `mockups/RCL_PetCard_Bounder.png` | PNG | 600x860 PNG | DESIGN MOCKUP / REFERENCE | Pet card for Bounder (design reference; perk is a concept label) |
| `mockups/RCL_PetCard_Peg.png` | PNG | 600x860 PNG | DESIGN MOCKUP / REFERENCE | Pet card for Peg (design reference; perk is a concept label) |
| `mockups/RCL_PetCard_Tuckle.png` | PNG | 600x860 PNG | DESIGN MOCKUP / REFERENCE | Pet card for Tuckle (design reference; perk is a concept label) |
| `mockups/RCL_PetCard_Wicklow.png` | PNG | 600x860 PNG | DESIGN MOCKUP / REFERENCE | Pet card for Wicklow (design reference; perk is a concept label) |
| `mockups/RCL_PetConcepts_Sheet.png` | PNG | 2400x1280 PNG | DESIGN MOCKUP / REFERENCE | Pet concept sheet: 4 starter pets with idle poses + silhouette test (reference) |
| `mockups/RCL_Results_Captured_ByGuardian.png` | PNG | 1920x1080 PNG | DESIGN MOCKUP / REFERENCE | Results screen design reference: CAUGHT BY THE WARDEN. Not a game screenshot. |
| `mockups/RCL_Results_Fell_OffRoute.png` | PNG | 1920x1080 PNG | DESIGN MOCKUP / REFERENCE | Results screen design reference: SPLAT! YOU FELL. Not a game screenshot. |
| `mockups/RCL_Results_Success_Banked.png` | PNG | 1920x1080 PNG | DESIGN MOCKUP / REFERENCE | Results screen design reference: EGGS BANKED!. Not a game screenshot. |
| `mockups/source-svg/RCL_EggHatch_ResultCard.svg` | SVG | 6 KB | EDITABLE SOURCE (SVG) | Editable SVG layout |
| `mockups/source-svg/RCL_HUD_Desktop_1920x1080_overlay.svg` | SVG | 15 KB | EDITABLE SOURCE (SVG) | Editable vector overlay (HUD elements only; place over any backdrop) |
| `mockups/source-svg/RCL_HUD_Phone_2340x1080_overlay.svg` | SVG | 17 KB | EDITABLE SOURCE (SVG) | Editable vector overlay (HUD elements only; place over any backdrop) |
| `mockups/source-svg/RCL_PetCard_Bounder.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG (links the idle pose PNG relatively) |
| `mockups/source-svg/RCL_PetCard_Peg.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG (links the idle pose PNG relatively) |
| `mockups/source-svg/RCL_PetCard_Tuckle.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG (links the idle pose PNG relatively) |
| `mockups/source-svg/RCL_PetCard_Wicklow.svg` | SVG | 2 KB | EDITABLE SOURCE (SVG) | Editable SVG (links the idle pose PNG relatively) |
| `mockups/source-svg/RCL_Results_Captured_ByGuardian.svg` | SVG | 9 KB | EDITABLE SOURCE (SVG) | Editable SVG layout (art placeholders) |
| `mockups/source-svg/RCL_Results_Fell_OffRoute.svg` | SVG | 9 KB | EDITABLE SOURCE (SVG) | Editable SVG layout (art placeholders) |
| `mockups/source-svg/RCL_Results_Success_Banked.svg` | SVG | 10 KB | EDITABLE SOURCE (SVG) | Editable SVG layout (art placeholders) |

### previews/ (reference)
| file | format | dimensions / size | status | purpose |
|---|---|---|---|---|
| `previews/animation/RCL_Egg_AnimationOverview.png` | PNG | 1014 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Egg clips (reference image) |
| `previews/animation/RCL_Guardian_AnimationOverview.png` | PNG | 1269 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Guardian clips (reference image) |
| `previews/animation/RCL_Pet_Bounder_AnimationOverview.png` | PNG | 411 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Pet_Bounder clips (reference image) |
| `previews/animation/RCL_Pet_Peg_AnimationOverview.png` | PNG | 377 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Pet_Peg clips (reference image) |
| `previews/animation/RCL_Pet_Tuckle_AnimationOverview.png` | PNG | 589 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Pet_Tuckle clips (reference image) |
| `previews/animation/RCL_Pet_Wicklow_AnimationOverview.png` | PNG | 625 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all Pet_Wicklow clips (reference image) |
| `previews/animation/RCL_PlayerRagdoll_AnimationOverview.png` | PNG | 861 KB | REFERENCE / PREVIEW ONLY | Labeled frame overview for all PlayerRagdoll clips (reference image) |
| `previews/characters/RCL_Guardian_ModelSheet.png` | PNG | 1980x860 PNG | REFERENCE / PREVIEW ONLY | Guardian model sheet: front, side, back (reference image) |
| `previews/characters/RCL_Guardian_PoseSheet_Labeled.png` | PNG | 350 KB | REFERENCE / PREVIEW ONLY | Labeled guardian pose sheet (reference image) |
| `previews/design/RCL_DesignSystem_1_Palette_Type_Shapes.png` | PNG | 2000px wide PNG | REFERENCE / PREVIEW ONLY | Design system sheet 1: palette, typography, shape language, state redundancy, icon style (reference) |
| `previews/design/RCL_DesignSystem_1_Palette_Type_Shapes.svg` | SVG | 20 KB | EDITABLE SOURCE (SVG) | Editable SVG of design sheet 1 |
| `previews/design/RCL_DesignSystem_2_Materials_Lighting.png` | PNG | 2000px wide PNG | REFERENCE / PREVIEW ONLY | Design system sheet 2: material guide + lighting guide (reference) |
| `previews/design/RCL_DesignSystem_2_Materials_Lighting.svg` | SVG | 5201 KB | EDITABLE SOURCE (SVG) | Editable SVG of design sheet 2 |
| `previews/design/RCL_IconKit_Sheet.png` | PNG | 149 KB | REFERENCE / PREVIEW ONLY | Icon kit overview sheet (reference) |
| `previews/map/RCL_Map_FullAssembled.png` | PNG | 1600x900 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Map_FullAssembled |
| `previews/map/RCL_Map_Hub_Cannon_Hatchery.png` | PNG | 1600x900 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Map_Hub_Cannon_Hatchery |
| `previews/map/RCL_Map_LaunchLane.png` | PNG | 1600x900 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Map_LaunchLane |
| `previews/map/RCL_Map_LayoutPlan.png` | PNG | 1000x1500 PNG | REFERENCE / PREVIEW ONLY | Top-down layout plan diagram (design reference) |
| `previews/map/RCL_Map_NestArea.png` | PNG | 1600x900 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Map_NestArea |
| `previews/map/RCL_Map_Routes_SafeGate.png` | PNG | 1600x900 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Map_Routes_SafeGate |
| `previews/map/RCL_Map_TopDown.png` | PNG | 1000x1554 PNG | REFERENCE / PREVIEW ONLY | Top-down preview render of the full layout |
| `previews/models/RCL_Bush_Cover.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Bush_Cover |
| `previews/models/RCL_Cannon_Station.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Cannon_Station |
| `previews/models/RCL_Cover_LogBarrier_8.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Cover_LogBarrier_8 |
| `previews/models/RCL_Cover_StoneWall_8.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Cover_StoneWall_8 |
| `previews/models/RCL_Decor_GlowMushrooms.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Decor_GlowMushrooms |
| `previews/models/RCL_Egg_AmberTeardrop.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_AmberTeardrop |
| `previews/models/RCL_Egg_BrassStitched.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_BrassStitched |
| `previews/models/RCL_Egg_GlowRibbed.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_GlowRibbed |
| `previews/models/RCL_Egg_MintSpeckle.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_MintSpeckle |
| `previews/models/RCL_Egg_MossyPatch.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_MossyPatch |
| `previews/models/RCL_Egg_TealBanded.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Egg_TealBanded |
| `previews/models/RCL_Fern_Plant.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Fern_Plant |
| `previews/models/RCL_Grass_Patch_8x8.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Grass_Patch_8x8 |
| `previews/models/RCL_Grass_Tuft.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Grass_Tuft |
| `previews/models/RCL_Guardian_LanternPost.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Guardian_LanternPost |
| `previews/models/RCL_Guardian_PerchRock.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Guardian_PerchRock |
| `previews/models/RCL_Guardian_ZoneMarker_Ring.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Guardian_ZoneMarker_Ring |
| `previews/models/RCL_Hatchery_EggDisplayStand.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_EggDisplayStand |
| `previews/models/RCL_Hatchery_HeatLampRack.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_HeatLampRack |
| `previews/models/RCL_Hatchery_Incubator.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_Incubator |
| `previews/models/RCL_Hatchery_NestBox_Warmer.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_NestBox_Warmer |
| `previews/models/RCL_Hatchery_Shelf_8x7.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_Shelf_8x7 |
| `previews/models/RCL_Hatchery_Workbench_8x3.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hatchery_Workbench_8x3 |
| `previews/models/RCL_Hub_Beam_16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Beam_16 |
| `previews/models/RCL_Hub_Decor_CableReel.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_CableReel |
| `previews/models/RCL_Hub_Decor_CrateStack.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_CrateStack |
| `previews/models/RCL_Hub_Decor_GearPlaque.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_GearPlaque |
| `previews/models/RCL_Hub_Decor_HangLamp.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_HangLamp |
| `previews/models/RCL_Hub_Decor_PaddedBumper.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_PaddedBumper |
| `previews/models/RCL_Hub_Decor_ToolBench.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Decor_ToolBench |
| `previews/models/RCL_Hub_Door_Workshop_12x12.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Door_Workshop_12x12 |
| `previews/models/RCL_Hub_FloorTile_16x16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_FloorTile_16x16 |
| `previews/models/RCL_Hub_PaddedWall_16x10.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_PaddedWall_16x10 |
| `previews/models/RCL_Hub_PaddedWall_Post_2x10.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_PaddedWall_Post_2x10 |
| `previews/models/RCL_Hub_Pillar_Steel_12.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Pillar_Steel_12 |
| `previews/models/RCL_Hub_Platform_12x12.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Hub_Platform_12x12 |
| `previews/models/RCL_Lane_Arrow_Floor.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_Arrow_Floor |
| `previews/models/RCL_Lane_Chevron_Floor.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_Chevron_Floor |
| `previews/models/RCL_Lane_DistanceMarker_100.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_DistanceMarker_100 |
| `previews/models/RCL_Lane_DistanceMarker_150.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_DistanceMarker_150 |
| `previews/models/RCL_Lane_DistanceMarker_25.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_DistanceMarker_25 |
| `previews/models/RCL_Lane_DistanceMarker_50.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_DistanceMarker_50 |
| `previews/models/RCL_Lane_FloorSection_16x16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_FloorSection_16x16 |
| `previews/models/RCL_Lane_LandingZone_Edge_16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_LandingZone_Edge_16 |
| `previews/models/RCL_Lane_LandingZone_Pad_32x32.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_LandingZone_Pad_32x32 |
| `previews/models/RCL_Lane_SideRail_16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Lane_SideRail_16 |
| `previews/models/RCL_Nest_Log_Hollow.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Nest_Log_Hollow |
| `previews/models/RCL_Nest_Moss_Bowl.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Nest_Moss_Bowl |
| `previews/models/RCL_Nest_Stone_Ring.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Nest_Stone_Ring |
| `previews/models/RCL_Nest_Twig_Ring.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Nest_Twig_Ring |
| `previews/models/RCL_Rock_Large.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Rock_Large |
| `previews/models/RCL_Rock_Medium.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Rock_Medium |
| `previews/models/RCL_Rock_Slab.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Rock_Slab |
| `previews/models/RCL_Rock_Small.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Rock_Small |
| `previews/models/RCL_Route_GatePlaza_Tile_20x20.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_GatePlaza_Tile_20x20 |
| `previews/models/RCL_Route_Inner_HazardBarrier_6.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_HazardBarrier_6 |
| `previews/models/RCL_Route_Inner_HazardMarker_Cone.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_HazardMarker_Cone |
| `previews/models/RCL_Route_Inner_HazardMarker_Triangle.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_HazardMarker_Triangle |
| `previews/models/RCL_Route_Inner_Path_6x16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_Path_6x16 |
| `previews/models/RCL_Route_Inner_RockPiece_A.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_RockPiece_A |
| `previews/models/RCL_Route_Inner_RockPiece_B.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_RockPiece_B |
| `previews/models/RCL_Route_Inner_SteppingStones_6x8.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Inner_SteppingStones_6x8 |
| `previews/models/RCL_Route_Outer_Boardwalk_12x24_Open.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_Boardwalk_12x24_Open |
| `previews/models/RCL_Route_Outer_Boardwalk_12x24_Rails.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_Boardwalk_12x24_Rails |
| `previews/models/RCL_Route_Outer_Boardwalk_Corner_12x12.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_Boardwalk_Corner_12x12 |
| `previews/models/RCL_Route_Outer_CoverPlanter.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_CoverPlanter |
| `previews/models/RCL_Route_Outer_CoverPost.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_CoverPost |
| `previews/models/RCL_Route_Outer_LanternMarker.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Route_Outer_LanternMarker |
| `previews/models/RCL_SafeGate_Arch.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_SafeGate_Arch |
| `previews/models/RCL_SafeGate_BankPad_12x8.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_SafeGate_BankPad_12x8 |
| `previews/models/RCL_Sign_Guardian_Zone.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Guardian_Zone |
| `previews/models/RCL_Sign_Hub_Hatchery.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Hub_Hatchery |
| `previews/models/RCL_Sign_Hub_Launch.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Hub_Launch |
| `previews/models/RCL_Sign_Hub_Upgrades.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Hub_Upgrades |
| `previews/models/RCL_Sign_Nest_Far.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Nest_Far |
| `previews/models/RCL_Sign_Nest_Mid.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Nest_Mid |
| `previews/models/RCL_Sign_Nest_Near.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Nest_Near |
| `previews/models/RCL_Sign_Route_Inner.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Route_Inner |
| `previews/models/RCL_Sign_Route_Outer.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Sign_Route_Outer |
| `previews/models/RCL_Terrain_CliffEdge_16.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Terrain_CliffEdge_16 |
| `previews/models/RCL_Terrain_Mound_12.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Terrain_Mound_12 |
| `previews/models/RCL_Terrain_NestPlateau_80.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Terrain_NestPlateau_80 |
| `previews/models/RCL_Tree_Pine.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Tree_Pine |
| `previews/models/RCL_Tree_Round.png` | PNG | 800x600 PNG | REFERENCE / PREVIEW ONLY | Preview render of RCL_Tree_Round |
| `previews/RCL_ContactSheet.png` | PNG | 2800x4793 PNG | REFERENCE / PREVIEW ONLY | ONE contact sheet showing the whole visual family (reference) |

### README/ and source/
| file | purpose |
|---|---|
| `README/*.md` | Guides: import, map layout, animation setup, design |
| `MANIFEST.csv` | Every file in the pack with size and purpose |
| `source/generator/**` | Node.js generator (geometry, rigs, animation data, SVG art). Run `node tools/build.cjs` after `npm i sharp @resvg/resvg-js @expo-google-fonts/fredoka @expo-google-fonts/nunito` |
