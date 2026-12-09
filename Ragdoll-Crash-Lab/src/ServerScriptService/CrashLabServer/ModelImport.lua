--!nocheck
-- ModelImport.lua (ModuleScript)
--
-- Turns the Sculta .glb models in art/sculta/out into a Roblox visual layer.
--
-- WHY THIS EXISTS
--   DummyBuilder.lua builds Buster out of Parts on purpose: the ragdoll IS the constraint rig
--   (no Humanoid fighting the physics), and the scoring/physics is pinned by Config. A single
--   imported mesh cannot be split across the six BallSocketConstraints, so the meshes do not
--   replace the rig. They ride on it:
--
--     1. as the VISUAL (a MeshPart welded to each existing part - massless, non-colliding)
--     2. as the modelling reference for anything rebuilt by hand in Studio
--
--   The rig stays exactly as tested; only what you see changes.
--
-- HOW TO GET THE MESHES IN
--   Studio > Insert > Import 3D, pick art/sculta/out/buster.glb (one file per expression).
--   Studio creates MeshParts named after the .glb nodes (torso, head, arm_l, ...). Drop them
--   somewhere in Workspace and either set Config.Visual.meshes or call ModelImport.setMesh().
--   Until then `Config.Visual.enabled` is false and the game uses the Part-built Buster, so
--   nothing here runs and nothing changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local ModelImport = {}

-- rig part name (DummyBuilder's names) -> node name inside the .glb scene
ModelImport.NODE_FOR_PART = {
	Torso = "torso",
	Head = "head",
	LeftArm = "arm_l",
	RightArm = "arm_r",
	LeftLeg = "leg_l",
	RightLeg = "leg_r",
}

-- the face is a separate layer in the source, so an expression can be swapped per pose
ModelImport.FACE_FILES = {
	neutral = "buster.glb",
	shocked = "buster-shocked.glb",
	happy = "buster-happy.glb",
	cringe = "buster-cringe.glb",
}

-- Authored 1:1 with the Part rig (1 Sculta unit = 1 stud) and exported Y-up, so no correction
-- is needed. Named so a re-export in different units has one obvious place to change.
ModelImport.SCALE = 1

--- Registers a MeshPart for a rig part name, e.g. setMesh("Torso", meshPart).
function ModelImport.setMesh(rigPartName, meshPart)
	Config.Visual = Config.Visual or {}
	Config.Visual.meshes = Config.Visual.meshes or {}
	Config.Visual.meshes[rigPartName] = meshPart
	Config.Visual.enabled = true
end

--- The configured mesh for a rig part, or nil when visuals have not been imported yet.
function ModelImport.meshFor(rigPartName)
	local visual = Config.Visual or {}
	if not visual.enabled then
		return nil
	end
	return (visual.meshes or {})[rigPartName]
end

--- Welds a massless, non-colliding mesh onto a rig part. Returns the MeshPart or nil.
-- The rig part keeps all of its physics and collision; the mesh only rides along.
function ModelImport.attach(rigPart)
	local template = ModelImport.meshFor(rigPart.Name)
	if not template then
		return nil
	end

	local mesh = template:Clone()
	mesh.Name = rigPart.Name .. "Visual"
	mesh.Anchored = false
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.Massless = true
	mesh.CFrame = rigPart.CFrame
	mesh.Size = mesh.Size * ModelImport.SCALE
	mesh.Parent = rigPart

	local weld = Instance.new("WeldConstraint")
	weld.Name = "VisualWeld"
	weld.Part0 = rigPart
	weld.Part1 = mesh
	weld.Parent = mesh

	return mesh
end

--- Attaches visuals to every part of a Buster model. Returns how many were attached (0 = none).
function ModelImport.attachRig(buster)
	local attached = 0
	for _, part in ipairs(buster:GetDescendants()) do
		if part:IsA("BasePart") and ModelImport.NODE_FOR_PART[part.Name] then
			if ModelImport.attach(part) then
				attached += 1
			end
		end
	end
	return attached
end

return ModelImport
