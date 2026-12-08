--!nonstrict
--[[
	RAGDOLL CRASH LAB — tuning table printer (headless).
	Run:  luau tools/tune.luau

	Prints the approximate result of every aim in the legal range for each upgrade
	combination, using the same Tuning/Config values as the game. Use it to re-balance
	Config.luau without opening Studio. Numbers are the balcony model's, not the
	engine's (see docs/TUNING.md).
]]

local Shared = "../src/ReplicatedStorage/CrashLabShared/"
local Config = require(Shared .. "Config")
local Scoring = require(Shared .. "Scoring")
local BalconySim = require(Shared .. "BalconySim")

local function sweep(spring: number, rubber: number, bearing: number)
	local base = Config.Launcher.BaseSpeed * (1 + Config.Upgrades.spring.SpeedPerTier * spring)
	local best = nil
	for pitch = Config.Launcher.PitchMin, Config.Launcher.PitchMax, 2 do
		for yaw = Config.Launcher.YawMin, Config.Launcher.YawMax, 5 do
			local result = BalconySim.Simulate(yaw, pitch, spring, rubber, bearing, base)
			if best == nil or result.score > best.result.score then
				best = { yaw = yaw, pitch = pitch, result = result }
			end
		end
	end
	local mid = BalconySim.Simulate(0, Config.Launcher.DefaultPitch, spring, rubber, bearing, base)
	print(string.format(
		"spring %d rubber %d bearing %d | speed %6.1f | default shot: %6.1f studs %2d crates %2d pins %4d pts (%3d coins) | best: %d pts at yaw %d pitch %d (sign %s)",
		spring, rubber, bearing, base,
		mid.distance, #mid.crates, #mid.pins, mid.score, Scoring.CoinsFromScore(mid.score),
		best.result.score, best.yaw, best.pitch, tostring(best.result.sign)
	))
end

print("RAGDOLL CRASH LAB — approximate tuning sweep")
print("Zones: crates 80/102/124 | pins 196-220 | Bronze 258 | Silver 284 | Gold 308 | sign 315")
print("")
sweep(0, 0, 0)
sweep(1, 0, 0)
sweep(2, 0, 0)
sweep(3, 0, 0)
sweep(0, 1, 0)
sweep(0, 0, 1)
sweep(1, 1, 1)
sweep(2, 1, 1)
sweep(3, 2, 2)
sweep(3, 3, 3)
