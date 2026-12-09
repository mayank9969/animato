--!nocheck
-- ScoreboardService.lua (ModuleScript)
--
-- Glue between the session scoreboard (pure maths, ReplicatedStorage/CrashLab/SessionBoard.lua) and
-- the running server: it feeds in resolved runs, drops rows when players leave, and broadcasts the
-- visible board to everyone.
--
-- Scope, deliberately: name + best score this session. No global rankings, no persistence, no
-- trading, no rounds. Nothing here touches the DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local SessionBoard = require(CrashLab:WaitForChild("SessionBoard"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local ScoreboardService = {}

local board = SessionBoard.new(Config.Scoreboard and Config.Scoreboard.maxRows or 8)

--- Broadcast the current board. Cheap: at most a few rows of two fields.
function ScoreboardService.broadcast()
	Remotes.Scoreboard:FireAllClients({ entries = board:entries() })
end

--- Feed in a resolved run. Only a player's BEST session score is kept, so a bad run never pushes a
--- good one off the board.
function ScoreboardService.record(player, score)
	if not player or not player.Parent then
		return false
	end
	if board:record(player, score) then
		ScoreboardService.broadcast()
		return true
	end
	return false
end

--- A player left: drop their row so nobody sees a ghost entry, and tell everyone.
function ScoreboardService.remove(player)
	if board:remove(player) then
		ScoreboardService.broadcast()
		return true
	end
	return false
end

--- Send the current board to one client (on join / on request).
function ScoreboardService.send(player)
	if player and player.Parent then
		Remotes.Scoreboard:FireClient(player, { entries = board:entries() })
	end
end

--- Test/ops helper. Not used by gameplay.
function ScoreboardService.entries()
	return board:entries()
end

function ScoreboardService.count()
	return board:count()
end

return ScoreboardService
