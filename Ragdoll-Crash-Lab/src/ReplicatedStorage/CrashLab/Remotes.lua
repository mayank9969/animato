--!nocheck
-- Remotes.lua  (ModuleScript, ReplicatedStorage/CrashLab/Remotes)
-- Server creates the RemoteEvents once; the client waits for them.
--   Client -> Server: SetAim(yaw, pitch), Launch(yaw, pitch), Reset(), Buy(upgradeId), ClientReady(),
--                     Cosmetic(variantId) - presentation only, never a reward
--   Server -> Client: State(snapshot), RunEvent(payload), ExpeditionEvent(payload)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local NAMES = { "SetAim", "Launch", "Reset", "Buy", "ClientReady", "State", "RunEvent", "Cosmetic", "HatchPet", "HatchResult", "EquipPet", "TrainSpeed", "StartIncubation", "CollectHatchery", "ExpeditionEvent", "UpdateSettings", "CannonStation", "Cheer" }
local cache = nil

function Remotes.server()
	if cache then
		return cache
	end
	local folder = ReplicatedStorage:FindFirstChild("CrashLabRemotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CrashLabRemotes"
		folder.Parent = ReplicatedStorage
	end
	local t = {}
	for _, name in ipairs(NAMES) do
		local e = folder:FindFirstChild(name)
		if not e then
			e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
		t[name] = e
	end
	cache = t
	return t
end

function Remotes.client()
	local folder = ReplicatedStorage:WaitForChild("CrashLabRemotes")
	local t = {}
	for _, name in ipairs(NAMES) do
		t[name] = folder:WaitForChild(name)
	end
	return t
end

return Remotes
