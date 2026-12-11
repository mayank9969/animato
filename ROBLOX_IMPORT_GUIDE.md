# Importing into Roblox Studio

1. Open a place. **View > Asset Manager > Bulk Import** (or **File > Import 3D** / Avatar tab > Import 3D). Select the .glb files (e.g. everything in `models/`).
2. In the 3D importer: import as **Model**, keep `Scale` 1 and check the reported size against the table. Leave "Use Mesh Origin/Pivot" defaults unless you use the assembler (see MAP_LAYOUT_GUIDE).
3. Put imported models in `ReplicatedStorage > RCL_Modules`, named exactly as the file.
4. If your Studio build cannot read GLB: open the .obj in Blender (File > Import > Wavefront; or glTF), export FBX (Forward -Z, Up Y, Apply Transform), import that FBX.
5. Optional: apply textures from `textures/` (upload images in Asset Manager > Bulk Import > Image first; uploads need your account and moderation).
6. Icons/HUD: upload `icons/*_512.png`, use as ImageLabel `Image` ids. Rebuild the HUD from the mockups with real UI objects (UIStroke ink 4-6px, UICorner radius 24-30, Fredoka One).

## Assembling the map
- Quick: run `map-modules/RCL_MapAssembler.lua` after step 3 (details + coordinates in `README/MAP_LAYOUT_GUIDE.md`). Or import `map-modules/RCL_Map_*.glb`.
- The layout JSON lists every instance's position/rotation.

