# Asset-pack integration (Studio import required for GLB/PNG rendering)

The runtime now places the supplied course modules at the authored hub, launch lane, risky shortcut, safer boardwalk, safe gate, nests, guardian zones, and hatchery locations. Imported models are anchored and non-colliding; the continuous ground, collision perimeter, pickup prompts, chase logic, and server-owned banking remain authoritative. The four supplied pet rigs are embedded by `tools/build-rbxlx.mjs` under `ReplicatedStorage.CrashLab.PetRigs` and drive both followers and inventory previews.

Important: the generated `.rbxlx` cannot render repository GLBs or PNGs merely because their files exist. Studio must import the GLB Models into `ServerStorage.RCL_Modules` (or `ReplicatedStorage.RCL_Modules`) for the new mesh visuals to appear. The runtime uses procedural course geometry and pet blockout/rig fallbacks when imports are absent. This is a Roblox Studio content-import constraint, not a headless-build failure.

## Models the game uses

Import the following GLBs as **Models**, at scale 1, using the exact stem (filename without `.glb`) as the imported Model name:

| Model name | Source | In-game use |
|---|---|---|
| `RCL_Egg_MossyPatch` | `models/eggs/RCL_Egg_MossyPatch.glb` | Mossy starter-nest egg |
| `RCL_Egg_BrassStitched` | `models/eggs/RCL_Egg_BrassStitched.glb` | Bramble-nest egg |
| `RCL_Egg_GlowRibbed` | `models/eggs/RCL_Egg_GlowRibbed.glb` | Skyline-nest egg |
| `RCL_Nest_Twig_Ring` | `models/nest-area/RCL_Nest_Twig_Ring.glb` | Starter nest dressing |
| `RCL_Nest_Stone_Ring` | `models/nest-area/RCL_Nest_Stone_Ring.glb` | Bramble nest dressing |
| `RCL_Nest_Moss_Bowl` | `models/nest-area/RCL_Nest_Moss_Bowl.glb` | Skyline nest dressing |
| `RCL_Tree_Pine` | `models/nest-area/RCL_Tree_Pine.glb` | Course-edge scenery |
| `RCL_Tree_Round` | `models/nest-area/RCL_Tree_Round.glb` | Course-edge scenery |
| `RCL_Rock_Large` | `models/nest-area/RCL_Rock_Large.glb` | Course-edge scenery |
| `RCL_Rock_Medium` | `models/nest-area/RCL_Rock_Medium.glb` | Course-edge scenery |
| `RCL_Bush_Cover` | `models/nest-area/RCL_Bush_Cover.glb` | Course-edge scenery |
| `RCL_Fern_Plant` | `models/nest-area/RCL_Fern_Plant.glb` | Course-edge scenery |
| `RCL_Decor_GlowMushrooms` | `models/nest-area/RCL_Decor_GlowMushrooms.glb` | Skyline-edge ambience |
| `RCL_Route_Outer_LanternMarker` | `models/routes/RCL_Route_Outer_LanternMarker.glb` | Marks the existing safer return fork |

The runtime also looks for the supplied scene modules below (exact Model names, matching `models/**/<name>.glb`):

- Hub walls/decor/signs: `RCL_Hub_PaddedWall_16x10`, `RCL_Hub_Decor_CrateStack`, `RCL_Hub_Decor_ToolBench`, `RCL_Hub_Decor_HangLamp`, `RCL_Hub_Decor_PaddedBumper`, `RCL_Sign_Hub_Launch`, `RCL_Sign_Hub_Upgrades`, `RCL_Sign_Hub_Hatchery`.
- Hatchery: `RCL_Hatchery_Incubator`, `RCL_Hatchery_EggDisplayStand`, `RCL_Hatchery_HeatLampRack`, `RCL_Hatchery_Workbench_8x3`, `RCL_Hatchery_NestBox_Warmer`.
- Launch lane: `RCL_Lane_FloorSection_16x16`, `RCL_Lane_SideRail_16`, `RCL_Lane_Chevron_Floor`, `RCL_Lane_DistanceMarker_25`, `RCL_Lane_DistanceMarker_50`, `RCL_Lane_DistanceMarker_100`, `RCL_Lane_DistanceMarker_150`.
- Routes/gate: `RCL_Route_Inner_Path_6x16`, `RCL_Route_Inner_HazardMarker_Cone`, `RCL_Route_Inner_HazardMarker_Triangle`, `RCL_Route_Outer_Boardwalk_12x24_Rails`, `RCL_Route_Outer_Boardwalk_Corner_12x12`, `RCL_Route_Outer_CoverPost`, `RCL_SafeGate_Arch`, `RCL_SafeGate_BankPad_12x8`, `RCL_Route_GatePlaza_Tile_20x20`.
- Nests/guardians: `RCL_Nest_Log_Hollow`, `RCL_Sign_Nest_Near`, `RCL_Sign_Nest_Mid`, `RCL_Sign_Nest_Far`, `RCL_Guardian_ZoneMarker_Ring`, `RCL_Guardian_LanternPost`, `RCL_Guardian_PerchRock`.

## Import steps

1. Open `RagdollCrashLab.rbxlx` in Roblox Studio.
2. Use **View → Asset Manager → Bulk Import** (or **File → Import 3D**) for the selected GLBs above. Import as Models, keep scale 1, and check the imported bounds against the asset-pack `MAP_LAYOUT_GUIDE.md`.
3. Create `ServerStorage > RCL_Modules` and put each imported Model there. `ReplicatedStorage > RCL_Modules` is also supported. Names must exactly match the table.
4. Start a Studio Play session. The server clones available visuals into the shared world. The egg's existing invisible anchor continues to own its ProximityPrompt and the server's pickup/reset logic. The added scene pieces cannot collide with characters or alter route classification.
5. Save the Studio place if you want the imported Models embedded in your Roblox place. The generated `.rbxlx` contains the bridge scripts but cannot contain locally imported GLB geometry until you import it in Studio.

The bridge uses the asset pack's bounding-box-centre corrections (in studs) for placement. Its authored convention is Y-up, front `-Z`, 1 glTF unit = 1 stud. Imported Models are stored in the place and do not need asset IDs. The PNG icon kit is different: Roblox UI image controls need uploaded image asset IDs. No IDs are present in this repository, so the UI currently uses compact built-in button glyphs rather than broken/blank image links. To show the exact PNG icon artwork, upload the supplied `icons/*_128.png` files and add their returned IDs to the UI image mapping before publishing.

## Map compatibility note

`RCL_MapAssembler.lua` and `RCL_Map_Layout.json` describe the asset pack's separate 308-instance reference map. The live game has its own hub layout, three shared cannon stations, current nest coordinates, and server-defined risky/safe return footprints. **Do not run the standalone assembler in the live game world**: that would add a second map with different coordinates. `CourseBuilder.lua` instead places the lane, hub wall skins, two route styles, safe-gate plaza, nest/guardian dressing, and hatchery props against the current course coordinates without changing gameplay progression. The runtime course uses one continuous floor and a collision-solid outer wall ring around the spawn-to-Skyline play area; it does not stack equal-height ground pads that can visibly z-fight. The reference GLB is not automatically inserted into the game as a second overlapping map.

## Verification limits

The scripts and generated place can be checked in this repository, but Roblox Studio import, mesh pivots after Studio conversion, appearance, performance, and device rendering have not been verified here. Before publishing, check the imported egg alignment, route-lantern positions, and mobile part/render budget in Studio. If a model import is missing, the procedural visual fallback should remain visible and gameplay should still function.
