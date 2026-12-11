# Asset-pack integration (Studio import required)

The game keeps its existing shared hub, cannon stations, launch/course coordinates, nest prompts, guardian chase logic, and server-authoritative egg ownership/banking. The supplied asset pack is integrated as an **optional visual layer** over that world; imported MeshParts are anchored and have collision, touch, and query disabled. Without imports, the current procedural visuals remain as fallbacks.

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

## Import steps

1. Open `RagdollCrashLab.rbxlx` in Roblox Studio.
2. Use **View → Asset Manager → Bulk Import** (or **File → Import 3D**) for the selected GLBs above. Import as Models, keep scale 1, and check the imported bounds against the asset-pack `MAP_LAYOUT_GUIDE.md`.
3. Create `ServerStorage > RCL_Modules` and put each imported Model there. `ReplicatedStorage > RCL_Modules` is also supported. Names must exactly match the table.
4. Start a Studio Play session. The server clones available visuals into the shared world. The egg's existing invisible anchor continues to own its ProximityPrompt and the server's pickup/reset logic. The added scene pieces cannot collide with characters or alter route classification.
5. Save the Studio place if you want the imported Models embedded in your Roblox place. The generated `.rbxlx` contains the bridge scripts but cannot contain locally imported GLB geometry until you import it in Studio.

The bridge uses the asset pack's bounding-box-centre corrections (in studs) for placement. Its authored convention is Y-up, front `-Z`, 1 glTF unit = 1 stud. It does not require Roblox asset IDs because imported Models are stored in the place.

## Map compatibility note

`RCL_MapAssembler.lua` and `RCL_Map_Layout.json` describe the asset pack's separate 308-instance reference map. The live game has its own hub layout, three shared cannon stations, current nest coordinates, and server-defined risky/safe return footprints. **Do not run the standalone assembler in the live game world**: that would add a second map with different coordinates. `CourseBuilder.lua` instead places selected pack scenery around the current course and uses egg/nest models at the existing nests without changing gameplay geometry or progression.

## Verification limits

The scripts and generated place can be checked in this repository, but Roblox Studio import, mesh pivots after Studio conversion, appearance, performance, and device rendering have not been verified here. Before publishing, check the imported egg alignment, route-lantern positions, and mobile part/render budget in Studio. If a model import is missing, the procedural visual fallback should remain visible and gameplay should still function.
