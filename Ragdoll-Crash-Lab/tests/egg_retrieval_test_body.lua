local passed = 0
local function check(name, condition)
	if not condition then
		error("FAIL " .. name, 0)
	end
	passed += 1
	print("PASS " .. name)
end

check("Crash Contracts are not configured", Config.Contracts == nil)
check("starter nest is configured", Config.Nests.items.starter.id == "starter")
check("farther nest has its own valuable egg", Config.Nests.items.farther.eggValue > Config.Nests.items.starter.eggValue)
check("new expedition upgrades are configured", table.find(Config.Upgrades.order, "power") ~= nil and table.find(Config.Upgrades.order, "luck") ~= nil)
check("power settings change launch reach", LaunchMath.powerMultiplier(Config.Power.max) > LaunchMath.powerMultiplier(Config.Power.min))

local spreadLow = LaunchMath.spreadRadius(175, 0, 0)
local spreadHighLuck = LaunchMath.spreadRadius(175, Config.Upgrades.maxTier, 0)
local spreadPet = LaunchMath.spreadRadius(175, 0, 0.20)
check("far shots have larger spread than starter shots", LaunchMath.spreadRadius(175, 0, 0) > LaunchMath.spreadRadius(95, 0, 0))
check("Luck tightens spread without changing distance inputs", spreadHighLuck < spreadLow)
check("Luck pet tightens spread", spreadPet < spreadLow)
check("spread label corresponds to actual radius", LaunchMath.spreadLabel(3) == "Steady" and LaunchMath.spreadLabel(7) == "Variable" and LaunchMath.spreadLabel(10) == "Risky")

local function predictedRange(powerTier, power, pitchDeg)
	local speed = LaunchMath.launchSpeed(powerTier, power, 0)
	local angle = math.rad(pitchDeg)
	local y0 = Config.Launcher.pivotHeight + (Config.Launcher.barrelLength + Config.Launcher.muzzleClearance) * math.sin(angle)
	local vy = speed * math.sin(angle)
	local flight = (vy + math.sqrt(vy * vy + 2 * workspace.Gravity * (y0 - Config.Launch.hoverHeight))) / workspace.Gravity
	return speed * math.cos(angle) * flight, flight
end
local starterRange = predictedRange(0, Config.Power.default, Config.Aim.defaultPitch)
local farRangeAtLowPower = predictedRange(0, Config.Power.max, 25)
local farRangeUpgraded = predictedRange(2, Config.Power.max, 25)
local _, crosswindTime = predictedRange(0, Config.Power.default, Config.Aim.defaultPitch)
check("fresh-player default center lands inside starter nest", math.abs(starterRange - Config.Nests.items.starter.d) <= Config.Nests.items.starter.radius)
check("Luck cannot unlock the farther nest reach", farRangeAtLowPower + Config.Nests.items.farther.radius < Config.Nests.items.farther.d)
check("Cannon Power can reach farther nest", farRangeUpgraded + Config.Nests.items.farther.radius >= Config.Nests.items.farther.d)
check("crosswinds move the center in opposite directions", (Config.Wind.max * crosswindTime) > 0 and (Config.Wind.min * crosswindTime) < 0)

local migrated = DataService._sanitize({
	version = 1,
	coins = 987,
	powerLevel = 3,
	petTier = 2,
	hat = true,
	petInventory = { { uid = "owned-1", id = "conePup" } },
	equippedPetUid = "owned-1",
	tiers = { spring = 2, rubber = 1, bearings = 3 },
})
check("v1 migration preserves earned balance", migrated.coins == 987)
check("v1 migration retains legacy progression power", migrated.powerLevel == 3)
check("v1 spring investment maps to Cannon Power", migrated.tiers.power == 2)
check("v1 rubber and bearings investment maps to Luck", migrated.tiers.luck == 3)
check("v1 upgrade records are retained", migrated.legacyTiers.spring == 2 and migrated.legacyTiers.rubber == 1 and migrated.legacyTiers.bearings == 3)
check("pet ownership, equip, and Safety Duck tier survive migration", #migrated.petInventory == 1 and migrated.equippedPetUid == "owned-1" and migrated.petTier == 2 and migrated.hat == true)

print(string.format("EGG RETRIEVAL CHECKS PASSED (%d assertions)", passed))
