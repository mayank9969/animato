# Animation setup guide

**Honesty note:** the author had no Roblox Studio. None of the Roblox-side steps below were executed. The data and files are real; the import steps are written from Roblox documentation knowledge and may need small adjustments.

## What exists for every rig (Guardian, PlayerRagdoll, Egg, Pet_Wicklow, Pet_Peg, Pet_Tuckle, Pet_Bounder)
| file | what it is |
|---|---|
| `RCL_<Rig>_Rig.rbxmx` | Roblox model: invisible bone Parts joined by **Motor6D**s, visible blockout Parts welded to bones (MeshParts cannot be referenced from a file without uploading), an `AnimationController`+`Animator`, and an `AnimSaves` folder containing one **KeyframeSequence per clip**. |
| `RCL_<Rig>_Rig_Animated.glb` | The real chunky meshes as a node hierarchy (one node per bone, pivots = joints) + glTF animation clips. Open in Blender / any glTF viewer. Studio's importer may ignore the animation channels. |
| `RCL_<Rig>_Rig_RestPose.glb` | Same hierarchy, no animation. Import for the final-looking meshes. |
| `RCL_<Rig>_animations.json` | All keyframes (12 fps) as JSON: `[rx,ry,rz,tx,ty,tz]` per bone, degrees/studs, relative to rest pose, rotation order = `CFrame.Angles(rx,ry,rz)`. |
| `lua/RCL_AnimationData.lua` + `lua/RCL_ProceduralAnimator.lua` | Plays the same data at runtime by writing `Motor6D.Transform` - **no upload or Animation Editor needed**. |

## Route 1 - fastest: run the data directly (no upload)
1. Insert `RCL_Guardian_Rig.rbxmx` (Explorer > right-click Workspace > Insert From File).
2. Unanchor-or-keep `HumanoidRootPart` anchored (it is anchored so the rig does not fall; unanchor for physics).
3. Put the two Luau files from `rigs-and-animations/lua/` into ReplicatedStorage as ModuleScripts (`RCL_AnimationData`, `RCL_ProceduralAnimator`).
4. Run: `local A = require(RS.RCL_ProceduralAnimator).new(workspace.RCL_Guardian_Rig, require(RS.RCL_AnimationData).Guardian); A:Play("Searching")`

## Route 2 - real Roblox animation assets (KeyframeSequence -> uploaded Animation)
1. Insert the .rbxmx rig. 2. Open the **Animation Editor** (Avatar tab > Animation Editor) and select the rig. 3. In the editor's menu choose **Load** and pick a clip from `AnimSaves` (e.g. `Guardian_Searching`). 4. Check the timeline, then **Publish to Roblox** to get an `rbxassetid://` id. 5. Play with `Animator:LoadAnimation`. Loop flags and priorities are pre-set (see table).

## Route 3 - from the GLB animation (Blender)
Import the animated GLB into Blender, check clips, export FBX (Apply Transform; Forward -Z, Up Y), then use the Animation Editor's Import from FBX on a rig with matching joint names. Only useful if you want to hand-polish in Blender.

## Using these with a different character (e.g. your R15 player)
The player clips are authored for the supplied chunky ragdoll rig (bone names below). To retarget to R15, map: Torso->UpperTorso, UpperArm_L->LeftUpperArm, LowerArm_L->LeftLowerArm, UpperLeg_L->LeftUpperLeg, LowerLeg_L->LeftLowerLeg, Head->Head, HumanoidRootPart->HumanoidRootPart, and re-key manually; the rotations are in the pose JSON. R15 joint pivots differ, so expect to tweak.

## Bone names per rig
- **Guardian** (Mossback Lantern-Warden): `HumanoidRootPart`, `Body`, `Eye`, `Antler_L`, `Antler_L_Tip`, `Antler_R`, `Antler_R_Tip`, `Arm_L`, `Arm_R`, `MossBack`, `AlertMark`, `Foot_L`, `Foot_R`
- **PlayerRagdoll** (Crash-test ragdoll): `HumanoidRootPart`, `Torso`, `Head`, `CarriedEgg`, `UpperArm_L`, `LowerArm_L`, `UpperLeg_L`, `LowerLeg_L`, `UpperArm_R`, `LowerArm_R`, `UpperLeg_R`, `LowerLeg_R`
- **Egg** (Egg): `HumanoidRootPart`, `EggBody`, `ShellBottom`, `ShellTop`, `CrackLines`, `Hatchling`, `SparkRing`, `Spark_1`, `Spark_2`, `Spark_3`, `Spark_4`
- **Pet_Wicklow** (Wicklow): `HumanoidRootPart`, `Body`, `Head`, `Ear_L`, `Ear_R`, `Tail`, `TailTip`, `Foot_L`, `Foot_R`
- **Pet_Peg** (Peg): `HumanoidRootPart`, `Body`, `Head`, `Wing_L`, `Wing_R`, `Leg_L`, `Leg_R`
- **Pet_Tuckle** (Tuckle): `HumanoidRootPart`, `Body`, `Head`, `Tail`, `Foot_L`, `Foot_R`
- **Pet_Bounder** (Bounder): `HumanoidRootPart`, `Body`, `Head`, `Ear_L`, `Ear_R`, `Tail`, `Spring_L`, `Spring_R`

## Clip table
| rig | clip | duration | loop | priority |
|---|---|---|---|---|
| Guardian | Searching | 3s | loop | Idle |
| Guardian | Detected | 1.4s | one-shot (holds last pose) | Action |
| Guardian | Chasing | 0.8s | loop | Movement |
| Guardian | NearCapture | 1s | loop | Action |
| Guardian | Captured | 2s | one-shot (holds last pose) | Action2 |
| Guardian | CalmEscaped | 4s | loop | Idle |
| PlayerRagdoll | CannonLaunchReaction | 1.4s | one-shot (holds last pose) | Action |
| PlayerRagdoll | FlightTumble | 1.2s | loop | Action |
| PlayerRagdoll | LandingBounce | 1.6s | one-shot (holds last pose) | Action2 |
| PlayerRagdoll | RecoveryToStanding | 2.2s | one-shot (holds last pose) | Action |
| PlayerRagdoll | CarryEgg | 1s | loop | Movement |
| PlayerRagdoll | SafeGateBankGesture | 2.2s | one-shot (holds last pose) | Action |
| Egg | IdleBob | 2s | loop | Idle |
| Egg | PickupHop | 0.8s | one-shot (holds last pose) | Action |
| Egg | CarriedGlow | 1.2s | loop | Idle |
| Egg | BankToGate | 1.8s | one-shot (holds last pose) | Action |
| Egg | HatchWobble | 1.5s | one-shot (holds last pose) | Action |
| Egg | Crack | 1s | one-shot (holds last pose) | Action |
| Egg | Open | 1s | one-shot (holds last pose) | Action |
| Egg | Reveal | 1.8s | one-shot (holds last pose) | Action |
| Pet_Wicklow | Idle | 2s | loop | Idle |
| Pet_Wicklow | FollowWalk | 0.8s | loop | Movement |
| Pet_Wicklow | Happy | 1.2s | one-shot (holds last pose) | Action |
| Pet_Wicklow | PerkReaction | 1.4s | one-shot (holds last pose) | Action |
| Pet_Peg | Idle | 2s | loop | Idle |
| Pet_Peg | FollowWalk | 0.8s | loop | Movement |
| Pet_Peg | Happy | 1.2s | one-shot (holds last pose) | Action |
| Pet_Peg | PerkReaction | 1.4s | one-shot (holds last pose) | Action |
| Pet_Tuckle | Idle | 2s | loop | Idle |
| Pet_Tuckle | FollowWalk | 0.8s | loop | Movement |
| Pet_Tuckle | Happy | 1.2s | one-shot (holds last pose) | Action |
| Pet_Tuckle | PerkReaction | 1.4s | one-shot (holds last pose) | Action |
| Pet_Bounder | Idle | 2s | loop | Idle |
| Pet_Bounder | FollowWalk | 0.8s | loop | Movement |
| Pet_Bounder | Happy | 1.2s | one-shot (holds last pose) | Action |
| Pet_Bounder | PerkReaction | 1.4s | one-shot (holds last pose) | Action |

## Frame sheet conventions (reference only)
Every clip has 8 preview frames at 256x256 transparent PNG, row-major order f00..f07 (sprite sheet 4x2). Loop clips: frame times t = i*duration/8, frame 7 returns to frame 0. One-shot clips: t = i*duration/7 (last frame = clip end). Suggested sprite playback fps = frames/duration (loop) or 7/duration (one-shot); exact numbers are in each `*_spritesheet.json`. Keyframe data itself is 12 fps. These images are **not animations**; they are renders of the rig data.

## Effects notes
Effects are short, non-violent and mobile-friendly: guardian "!" pop-up (a bone), egg sparkles (4 small bones orbiting), crack lines (3-4 thin boxes) - no particles needed. Lantern-eye brightness/colour changes per state are left to a PointLight (not animated in the data).
