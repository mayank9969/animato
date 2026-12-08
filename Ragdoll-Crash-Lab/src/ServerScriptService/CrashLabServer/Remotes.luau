--!nonstrict
--[[
	RAGDOLL CRASH LAB — Remotes.luau (server)
	Creates (or reuses) the ReplicatedStorage/CrashLabRemotes folder and returns every
	RemoteEvent by name. The client script looks for the exact same names.

	Client -> server : SetAim, RequestLaunch, RequestReset, RequestBuy, RequestState
	Server -> client : RunEvent, StateEvent, Notice
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local EVENT_NAMES = {
	"SetAim",
	"RequestLaunch",
	"RequestReset",
	"RequestBuy",
	"RequestState",
	"RunEvent",
	"StateEvent",
	"Notice",
	"RequestLane",
}

function Remotes.Setup(): { [string]: RemoteEvent }
	local existing = ReplicatedStorage:FindFirstChild("CrashLabRemotes")
	if existing then
		if not existing:IsA("Folder") then
			existing:Destroy()
			existing = nil
		end
	end
	local folder
	if existing then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = "CrashLabRemotes"
		folder.Parent = ReplicatedStorage
	end
	local events = {}
	for _, name in ipairs(EVENT_NAMES) do
		local event = folder:FindFirstChild(name)
		if not event or not event:IsA("RemoteEvent") then
			if event then
				event:Destroy()
			end
			event = Instance.new("RemoteEvent")
			event.Name = name
			event.Parent = folder
		end
		events[name] = event
	end
	return events
end

return Remotes
