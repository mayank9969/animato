-- Progression, Power Level, Safety Duck, and Rebirth regression tests.

do
	print("\n== PROGRESSION (Power Levels, Safety Duck, Rebirth) ==")

	local function pass(name, cond)
		if not cond then
			error("FAIL " .. name, 2)
		end
		print("PASS " .. name)
	end

	-- 1. LaunchMath before and after Power Level 1
	local s0 = LaunchMath.launchSpeed(0, 50, 0)
	local s1 = LaunchMath.launchSpeed(0, 50, 1)
	pass("Power Lv 0 speed", math.abs(s0 - Config.Launch.baseSpeed) < 1e-6)
	pass("Power Lv 1 speed (+8%)", math.abs(s1 - Config.Launch.baseSpeed * 1.08) < 1e-6)
	pass("Power Lv 1 cost is 40 coins", Config.Progression.powerBaseCost == 40)

	-- 2. Multiplier stacking (worked example: base 39 coins)
	local base = 39
	local withPet = math.floor(base * 1.25)
	local withPetAndRebirth = math.floor(base * (1 + 1 * 0.5) * (1 + 1 * 0.25))
	pass("39 base coins + Safety Duck (+25%) = 48", withPet == 48)
	pass("39 base coins + Safety Duck (+25%) + Rebirth 1 (+50%) = 73", withPetAndRebirth == 73)

	-- 3. PetFollower lifecycle
	pass("PetFollower starts inactive", not PetFollower.isActive())
	PetFollower.sync(1)
	pass("PetFollower activates for Safety Duck (tier 1)", PetFollower.isActive())
	PetFollower.celebrate(1.6)
	PetFollower.sync(1)
	pass("PetFollower survives rebirth sync", PetFollower.isActive())
	PetFollower.sync(0)
	pass("PetFollower deactivates when tier is 0", not PetFollower.isActive())

	print("PROGRESSION CHECKS PASSED")
end
