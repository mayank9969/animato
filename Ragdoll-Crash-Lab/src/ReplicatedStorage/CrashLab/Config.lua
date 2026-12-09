--!nocheck
-- Config.lua  (ModuleScript, ReplicatedStorage/CrashLab/Config)
-- ONE place for every tunable value in RAGDOLL CRASH LAB.
-- Server and client both require this module.

local Config = {}

Config.Version = "0.1.0"

---------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------
Config.Data = {
	storeName = "RagdollCrashLab_v1",
	loadAttempts = 3,
	retryDelay = 1.0, -- seconds, multiplied by attempt number
	saveAttempts = 3,
	autosaveInterval = 60,
	maxCoins = 1000000000,
}

---------------------------------------------------------------------
-- Lanes (one private copy of the course per player, max 4)
---------------------------------------------------------------------
Config.Lanes = {
	max = 4,
	spacing = 150, -- studs between lane origins along +X (course is 90 wide)
	originX = 1000, -- keeps lanes away from a default Baseplate at the world origin
	originY = 0,
	originZ = 0,
}

---------------------------------------------------------------------
-- Aiming
---------------------------------------------------------------------
Config.Aim = {
	yawMin = -15,
	yawMax = 15,
	pitchMin = 10,
	pitchMax = 60,
	defaultYaw = 0,
	defaultPitch = 25, -- default shot is tuned to reach Crate Alley stack A
	quantum = 0.5, -- aim snaps to 0.5 degree steps on the client
	holdRate = 14, -- degrees per second while a button/key is held
	sendInterval = 0.1, -- client -> server aim sync throttle
	serverMinInterval = 0.04,
}

---------------------------------------------------------------------
-- Launcher geometry (lane-local, forward = -Z, origin = pivot on the floor)
---------------------------------------------------------------------
Config.Launcher = {
	pivotHeight = 7,
	barrelLength = 10,
	barrelDiameter = 6,
	muzzleClearance = 5.6, -- torso centre is this far ahead of the muzzle; feet end ~1.4 studs clear
	spawnX = -13,
	spawnD = -6.5,
}

---------------------------------------------------------------------
-- Launch physics
---------------------------------------------------------------------
Config.Launch = {
	baseSpeed = 105, -- studs/second at tier 0
	springBonusPerTier = 0.15, -- Heavy Spring: +15% per tier
	spin = 3, -- rad/s of forward tumble given to the torso
	minInterval = 0.3, -- server-side launch request throttle
	hoverHeight = 1.6, -- client preview: torso height treated as "on the ground"
}

---------------------------------------------------------------------
-- Run lifecycle
---------------------------------------------------------------------
Config.Run = {
	settleSpeed = 3, -- studs/s (torso linear)
	settleAngular = 4, -- rad/s (torso angular)
	settleTime = 1.5, -- seconds grounded + slow before the run ends
	minRunTime = 1.2, -- a run can never finish earlier than this
	timeout = 22, -- hard bound on any run
	groundRay = 4.6, -- studs below the torso that count as "grounded"
	settleAssistDelay = 1.2, -- after this long grounded, bleed off residual jitter
	settleAssistDrag = 0.85, -- velocity multiplier applied every tick during that assist
	tick = 0.1, -- run monitor step
	progressInterval = 0.2, -- UI progress updates
	autoResetDelay = 10, -- seconds the result stays on screen before auto-reset
	boundsMargin = 30,
}

---------------------------------------------------------------------
-- Physical materials (PhysicalProperties). Index = upgrade tier + 1.
---------------------------------------------------------------------
Config.Physics = {
	ground = { density = 0.7, friction = 0.25, elasticity = 0.35 },
	dummy = {
		density = 2.0,
		frictionByTier = { 0.8, 0.45, 0.2, 0.0 }, -- Greased Bearings
		elasticityByTier = { 0.1, 0.3, 0.5, 0.75 }, -- Superball Rubber
	},
}

---------------------------------------------------------------------
-- Course (distances are studs forward of the launch origin)
---------------------------------------------------------------------
Config.Course = {
	halfWidth = 45,
	wallHeight = 14,
	startD = -25,
	endD = 335,
	floorSegments = {
		{ from = -25, to = 40, color = Color3.fromRGB(160, 160, 166), material = Enum.Material.Concrete },
		{ from = 40, to = 150, color = Color3.fromRGB(88, 94, 104), material = Enum.Material.Concrete },
		{ from = 150, to = 240, color = Color3.fromRGB(205, 160, 100), material = Enum.Material.WoodPlanks },
		{ from = 240, to = 335, color = Color3.fromRGB(226, 208, 150), material = Enum.Material.Concrete },
	},
	-- Crate Alley: 3 stacks x 5 crates = 15 scoring crates
	crateStacks = {
		{ d = 72, x = 0 },
		{ d = 100, x = -14 },
		{ d = 126, x = 14 },
	},
	-- Bowling Yard: 4-3-2-1 triangle = 10 pins
	pins = { frontD = 172, rowSpacing = 9, lateralSpacing = 7, rows = 4 },
	-- Bullseye Basin pads. Radii chosen so pads never overlap.
	pads = {
		{ name = "Bronze", d = 260, radius = 12, color = Color3.fromRGB(205, 127, 50) },
		{ name = "Silver", d = 285, radius = 11, color = Color3.fromRGB(200, 205, 215) },
		{ name = "Gold", d = 310, radius = 9, color = Color3.fromRGB(255, 200, 30) },
	},
	sign = { d = 315, width = 36, panelHeight = 8, thickness = 2 },
	arches = {
		{ d = 36, text = "CONTROL DECK  0-40" },
		{ d = 64, text = "CRATE ALLEY  70-130  |  CRATE = 50" },
		{ d = 154, text = "BOWLING YARD  160-220  |  PIN = 100" },
		{ d = 244, text = "BULLSEYE BASIN  250-320" },
	},
}

---------------------------------------------------------------------
-- Props
---------------------------------------------------------------------
Config.Props = {
	crateSize = 4,
	crateMinHitSpeed = 12, -- studs/s the dummy must be moving to count as a direct hit
	pinMinHitSpeed = 8,
	signBreakSpeed = 35,
	crate = { density = 0.25, friction = 0.5, elasticity = 0.2 },
	pin = { density = 0.3, friction = 0.5, elasticity = 0.2 },
}

---------------------------------------------------------------------
-- Scoring: the ONE source of truth (see Scoring.lua)
---------------------------------------------------------------------
Config.Scoring = {
	distanceMultiplier = 2, -- floor(distance * 2)
	crate = 50,
	pin = 100,
	landing = { Bronze = 200, Silver = 400, Gold = 800 },
	sign = 1500,
	coinDivisor = 10, -- coins = ceil(score / 10)
}

---------------------------------------------------------------------
-- Upgrades (provisional prices)
---------------------------------------------------------------------
Config.Upgrades = {
	maxTier = 3,
	order = { "spring", "rubber", "bearings" },
	items = {
		spring = { name = "Heavy Spring", costs = { 20, 100, 300 }, blurb = "Launch speed +15% per tier" },
		rubber = { name = "Superball Rubber", costs = { 70, 175, 400 }, blurb = "Buster bounces more" },
		bearings = { name = "Greased Bearings", costs = { 90, 225, 500 }, blurb = "Less sliding friction" },
	},
}

---------------------------------------------------------------------
-- Bounds on active physics objects
---------------------------------------------------------------------
Config.Limits = {
	maxDebris = 24, -- live debris parts per lane
	crateDebrisPieces = 3,
	debrisLifetime = 4,
	maxClientFx = 14,
}

---------------------------------------------------------------------
-- Text
---------------------------------------------------------------------
Config.Text = {
	crate = { "Safety Third!", "Crate expectations!", "Warranty voided!" },
	pin = { "Pin-credible!", "Strike-ish!", "Bowled over!" },
	sign = { "UNBREAKABLE? Not anymore!", "Certified... broken!" },
	landing = { Bronze = "Bronze landing!", Silver = "Silver landing!", Gold = "GOLD LANDING!" },
	reset = {
		"Don't worry, we have more Busters.",
		"Safety Third!",
		"Buster is fine. Probably.",
		"Recalibrating the Bust-o-matic...",
	},
	hat = "Golden Hardhat unlocked!",
}

return Config
