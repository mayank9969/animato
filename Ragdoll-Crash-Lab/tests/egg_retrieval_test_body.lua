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
local starter = Config.Nests.items.starter
local baseWalkSpeed = 16
local pickupReaction = 1.5
local gatePromptD = -30 + 11 -- safe gate center plus its default prompt range
local routeDistance = starter.d - gatePromptD
local initialGuardianGap = 9 -- guardian stands 9 studs behind the egg, away from the gate
local preChaseDistance = baseWalkSpeed * math.max(0, starter.alertDelay - pickupReaction)
local chaseStartGap = initialGuardianGap + preChaseDistance
local chaseTravel = math.max(0, (routeDistance - preChaseDistance) / baseWalkSpeed)
local gateGap = chaseStartGap + (baseWalkSpeed - starter.guardianSpeed) * chaseTravel
local stationaryCaptureTime = starter.alertDelay + math.max(0, initialGuardianGap - starter.guardianRange) / starter.guardianSpeed
check("starter grace covers a 1.5s pickup-and-turn reaction", starter.alertDelay > pickupReaction)
check("fresh base-speed carrier clears capture range on marked route", gateGap > starter.guardianRange)
check("waiting carrier remains capturable in under 3 seconds", stationaryCaptureTime < 3)
check("Skyline guardian gives a readable warning and stays slower on the unmarked route", Config.Nests.items.farther.alertDelay == 1.8 and Config.Nests.items.farther.guardianSpeed == 12.5)
check("new expedition upgrades are configured", table.find(Config.Upgrades.order, "power") ~= nil and table.find(Config.Upgrades.order, "luck") ~= nil)
local petConfig = Config.PetDispenser
local commonPet = petConfig.pets.conePup
local totalPetWeight = 0
local distinctPetRoles = {}
for _, petId in ipairs(petConfig.order) do
	local pet = petConfig.pets[petId]
	totalPetWeight += pet.weight
	distinctPetRoles[pet.perkType] = pet.roleLabel
end
check("common runner is attainable after at most four starter banks", petConfig.hatchCost <= Config.Nests.items.starter.eggValue * 4 and commonPet.weight >= 50)
check("existing pets cover distinct runner, aim, and hatchery support roles", totalPetWeight == 100 and distinctPetRoles.speed == "Runner" and distinctPetRoles.luck == "Aim" and distinctPetRoles.hatch == "Hatch")
local upgradesHaveTradeoffs = true
for _, id in ipairs(Config.Upgrades.order) do
	local upgrade = Config.Upgrades.items[id]
	upgradesHaveTradeoffs = upgradesHaveTradeoffs and #upgrade.costs == Config.Upgrades.maxTier and type(upgrade.tradeoff) == "string" and #upgrade.tradeoff > 0
end
check("every existing upgrade tier has a configured price and disclosed trade-off", upgradesHaveTradeoffs)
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
local laneFrame = { RightVector = Vector3.new(1, 0, 0), PointToObjectSpace = function(_, p) return p end }
local previewStart = Vector3.new(0, 8, 0)
local previewVelocity = Vector3.new(0, 50, -30)
local _, _, calmX = LaunchMath.predictedLanding(laneFrame, previewStart, previewVelocity, 0, 0)
local _, _, rightWindX, previewAdjusted = LaunchMath.predictedLanding(laneFrame, previewStart, previewVelocity, 0, 6)
local _, _, leftWindX = LaunchMath.predictedLanding(laneFrame, previewStart, previewVelocity, 0, -6)
local actualAdjusted = LaunchMath.windAdjustedVelocity(previewVelocity, 6, laneFrame)
check("positive crosswind moves the predicted landing to lane right", rightWindX > calmX)
check("negative crosswind moves the predicted landing to lane left", leftWindX < calmX)
check("predicted and actual launch wind velocities are identical", previewAdjusted.X == actualAdjusted.X and previewAdjusted.Y == actualAdjusted.Y and previewAdjusted.Z == actualAdjusted.Z)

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
local settingsSaved = DataService._sanitize({ settings = { music = false, soundEffects = false, cameraShake = false, reducedMotion = true, showPets = false, showGuidance = false } })
local settingsLegacy = DataService._sanitize({ coins = 12 })
check("saved settings preserve explicit false values", settingsSaved.settings.music == false and settingsSaved.settings.showPets == false and settingsSaved.settings.cameraShake == false)
check("legacy saves receive safe settings defaults", settingsLegacy.coins == 12 and settingsLegacy.settings.music == true and settingsLegacy.settings.reducedMotion == false)
local dayNumber = math.floor(os.time() / 86400)
local today = tostring(dayNumber)
local dailySpec = Config.DailyChallenges[(dayNumber % #Config.DailyChallenges) + 1]
local dailyFresh = DataService._sanitize({})
local dailySaved = DataService._sanitize({ daily = { day = today, id = dailySpec.id, progress = dailySpec.target, claimed = true } })
local dailyOld = DataService._sanitize({ daily = { day = "yesterday", id = dailySpec.id, progress = dailySpec.target, claimed = true } })
check("daily challenge begins on the current UTC day", dailyFresh.daily.day == today and dailyFresh.daily.id == dailySpec.id and dailyFresh.daily.progress == 0)
check("daily challenge completion survives reload once claimed", dailySaved.daily.progress == dailySpec.target and dailySaved.daily.claimed == true)
check("expired daily challenge resets rather than retaining stale progress", dailyOld.daily.day == today and dailyOld.daily.progress == 0 and dailyOld.daily.claimed == false)
local tripSaved = DataService._sanitize({ lastTrip = { outcome = "Banked", eggs = { "starter", "not-a-nest" }, at = 1234 } })
check("last-trip summary validates outcome and egg IDs", tripSaved.lastTrip.outcome == "Banked" and #tripSaved.lastTrip.eggs == 1 and tripSaved.lastTrip.at == 1234)
local emptyTripSaved = DataService._sanitize({ lastTrip = { outcome = "Empty", eggs = {}, at = 4321 } })
check("empty safe return is recorded without inventing a banked egg", emptyTripSaved.lastTrip and emptyTripSaved.lastTrip.outcome == "Empty" and #emptyTripSaved.lastTrip.eggs == 0)

print(string.format("EGG RETRIEVAL CHECKS PASSED (%d assertions)", passed))
