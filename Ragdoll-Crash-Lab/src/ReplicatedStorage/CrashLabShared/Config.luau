--!strict
--[[
	RAGDOLL CRASH LAB — Config.luau
	THE single source of tunable values. Every system (server, client, map builder,
	scoring, UI) reads gameplay numbers from this module. Nothing else should
	hard-code a physics, scoring, layout or economy value.

	This module is intentionally free of Roblox datatypes (no Vector3/Color3/CFrame)
	so it can be unit-tested in plain Luau. Colors are {r, g, b} triples and the
	builders convert them with Color3.fromRGB.

	All course distances are STUDS FORWARD from that lane's launch origin (lane-local
	+Z = forward, +X = right, +Y = up). Lane origin is at floor height (y = 0).
]]

local Config = {}

Config.Version = "1.0.0"
Config.GameName = "RAGDOLL CRASH LAB"

-- ---------------------------------------------------------------- palette ----
-- Numeric triples, converted by the builders. Bright cartoon test-yard look.
Config.Colors = {
	Blue = { 22, 122, 232 },
	BlueDark = { 12, 64, 140 },
	BlueLight = { 96, 186, 255 },
	Yellow = { 255, 205, 34 },
	YellowDark = { 196, 148, 8 },
	Orange = { 255, 118, 26 },
	Concrete = { 168, 170, 176 },
	ConcreteDark = { 122, 125, 132 },
	Asphalt = { 74, 78, 86 },
	Turf = { 74, 176, 92 },
	White = { 246, 248, 250 },
	Black = { 32, 34, 38 },
	Red = { 226, 62, 62 },
	Green = { 62, 196, 116 },
	Purple = { 150, 96, 226 },
	Bronze = { 198, 122, 62 },
	Silver = { 196, 204, 214 },
	Gold = { 245, 190, 40 },
	Rubber = { 44, 48, 54 },
	Dummy = { 242, 214, 168 },
	DummyDark = { 214, 178, 124 },
	Grease = { 90, 84, 60 },
}

-- ---------------------------------------------------------------- lanes ------
Config.Lane = {
	MaxPlayers = 4,
	Spacing = 80, -- studs between lane centre lines (lanes are separate copies)
	Width = 56,
	HalfWidth = 28,
	Length = 340, -- one continuous course, launcher deck to backstop
	FloorThickness = 6,
	WallHeight = 14,
	WallThickness = 2,
	BackstopZ = 338,
	MaxDebrisPerLane = 36,
	DebrisLifetime = 9,
	-- Where the operator avatar stands on the control deck (lane-local).
	OperatorPad = { x = -11, y = 0.2, z = -6 },
	OperatorRadius = 42, -- client keeps the aim camera while inside this radius
}

-- -------------------------------------------------------------- launcher -----
Config.Launcher = {
	PivotY = 5.0, -- turntable pivot height above the lane floor
	BarrelLength = 6.5, -- pivot -> muzzle
	MuzzleClearance = 7.5, -- spawn the torso this far past the muzzle; all body parts start clear of the barrel
	BaseSpeed = 150, -- studs/s at upgrade tier 0 (tuned: see docs/TUNING.md)
	YawMin = -15,
	YawMax = 15,
	PitchMin = 10,
	PitchMax = 60,
	DefaultYaw = 0,
	DefaultPitch = 22, -- lands Buster in the first crate stack on a clean default shot
	YawStep = 1,
	PitchStep = 1,
	AimSendInterval = 0.05,
	FireCooldown = 0.75, -- server-side guard between launches
	TurntableRadius = 5,
}

-- -------------------------------------------------------------- physics ------
Config.Physics = {
	Gravity = 196.2, -- also applied to Workspace.Gravity by the server
	Density = 0.55, -- Buster part density (light cartoon toy)
	BounceBase = 0.26, -- share of downward speed returned upward on a bounce
	BouncePerTier = 0.11, -- Superball Rubber adds this per tier
	BounceForwardKeep = 0.985, -- forward speed kept through a bounce
	BounceMinDownSpeed = 12, -- below this, no cartoon bounce assist
	BounceMinForwardSpeed = 16,
	BounceMinUpSpeed = 6,
	BounceCooldown = 0.35, -- seconds between assists
	MaxBouncesPerRun = 9, -- bounds "bounce forever"
	SignBreakSpeed = 34, -- Buster must still be moving this fast to break the final sign
	SignBreakCooldown = 0.5,
	Friction = { 0.85, 0.66, 0.48, 0.32 }, -- index = Greased Bearings tier
	Elasticity = { 0.10, 0.20, 0.30, 0.40 },
	FrictionWeight = 1,
	ElasticityWeight = 0.6,
	LaunchSpin = 2.4, -- random angular kick so the ragdoll tumbles
	LimbCollisionGroup = "CrashLabBuster",
	LauncherCollisionGroup = "CrashLabLauncher",
	PropCollisionGroup = "CrashLabProps",
}

-- ---------------------------------------------------------- run lifecycle ----
Config.Run = {
	SettleSpeed = 2.6, -- max speed of any Buster part to count as still
	SettleSeconds = 0.9, -- grounded + still for this long ends the run
	MinRunSeconds = 2.0, -- never finish sooner (brief slow flight is not a finish)
	MaxRunSeconds = 25, -- bounded timeout
	PollInterval = 0.1,
	OutOfBoundsY = -35,
	ResultCameraHold = 6, -- client keeps the result view this long after Result
	ResetLockSeconds = 0.4, -- ignore a double-reset within this window
}

-- -------------------------------------------------------------- scoring ------
Config.Scoring = {
	ForwardMultiplier = 2, -- score = floor(distance * 2) + props + landing + sign
	CratePoints = 50,
	PinPoints = 100,
	SignPoints = 1500,
	CoinsDivisor = 10, -- coins = ceil(score / 10)
	LandingBonus = {
		Bronze = 200,
		Silver = 400,
		Gold = 800,
	},
	DistanceEpsilon = 1e-6, -- float-noise guard before floor() only
}

-- ------------------------------------------------------------------ rig -----
-- Buster's blocky proportions and joint pivots, as plain numbers so the headless
-- tests can verify the articulation. Each joint pivot is expressed relative to the
-- PARENT part's centre; the child's local pivot is derived at build time.
Config.Rig = {
	Parts = {
		{ name = "Torso", size = { 2.2, 2.4, 1.1 }, offset = { 0, 0, 0 }, color = "Dummy" },
		{ name = "Head", size = { 1.7, 1.7, 1.7 }, offset = { 0, 2.1, 0 }, color = "Dummy" },
		{ name = "LeftUpperArm", size = { 0.8, 2.0, 0.8 }, offset = { -1.5, -0.25, 0 }, color = "Dummy" },
		{ name = "RightUpperArm", size = { 0.8, 2.0, 0.8 }, offset = { 1.5, -0.25, 0 }, color = "Dummy" },
		{ name = "LeftLowerArm", size = { 0.75, 1.8, 0.75 }, offset = { -1.5, -2.15, 0 }, color = "Dummy" },
		{ name = "RightLowerArm", size = { 0.75, 1.8, 0.75 }, offset = { 1.5, -2.15, 0 }, color = "Dummy" },
		{ name = "LeftUpperLeg", size = { 0.95, 2.0, 0.95 }, offset = { -0.6, -2.15, 0 }, color = "DummyDark" },
		{ name = "RightUpperLeg", size = { 0.95, 2.0, 0.95 }, offset = { 0.6, -2.15, 0 }, color = "DummyDark" },
		{ name = "LeftLowerLeg", size = { 0.9, 2.0, 0.9 }, offset = { -0.6, -4.15, 0 }, color = "DummyDark" },
		{ name = "RightLowerLeg", size = { 0.9, 2.0, 0.9 }, offset = { 0.6, -4.15, 0 }, color = "DummyDark" },
	},
	-- kind "ball" = BallSocketConstraint (shoulders, hips, neck)
	-- kind "hinge" = HingeConstraint with limits (elbows, knees)
	Joints = {
		{ name = "Neck", part0 = "Torso", part1 = "Head", pivot = { 0, 1.15, 0 }, kind = "ball", limit = 45 },
		{ name = "LeftShoulder", part0 = "Torso", part1 = "LeftUpperArm", pivot = { -1.1, 0.9, 0 }, kind = "ball", limit = 80 },
		{ name = "RightShoulder", part0 = "Torso", part1 = "RightUpperArm", pivot = { 1.1, 0.9, 0 }, kind = "ball", limit = 80 },
		{ name = "LeftElbow", part0 = "LeftUpperArm", part1 = "LeftLowerArm", pivot = { 0, -1.0, 0 }, kind = "hinge", lower = -120, upper = 0 },
		{ name = "RightElbow", part0 = "RightUpperArm", part1 = "RightLowerArm", pivot = { 0, -1.0, 0 }, kind = "hinge", lower = -120, upper = 0 },
		{ name = "LeftHip", part0 = "Torso", part1 = "LeftUpperLeg", pivot = { -0.6, -1.15, 0 }, kind = "ball", limit = 70 },
		{ name = "RightHip", part0 = "Torso", part1 = "RightUpperLeg", pivot = { 0.6, -1.15, 0 }, kind = "ball", limit = 70 },
		{ name = "LeftKnee", part0 = "LeftUpperLeg", part1 = "LeftLowerLeg", pivot = { 0, -1.0, 0 }, kind = "hinge", lower = -90, upper = 0 },
		{ name = "RightKnee", part0 = "RightUpperLeg", part1 = "RightLowerLeg", pivot = { 0, -1.0, 0 }, kind = "hinge", lower = -90, upper = 0 },
	},
	Boots = {
		{ name = "LeftBoot", parent = "LeftLowerLeg", offset = { -0.6, -5.35, 0.28 }, size = { 1.05, 0.55, 1.6 } },
		{ name = "RightBoot", parent = "RightLowerLeg", offset = { 0.6, -5.35, 0.28 }, size = { 1.05, 0.55, 1.6 } },
	},
}

-- ---------------------------------------------------------------- layout -----
-- Everything here is lane-local. Builders convert it into geometry.
Config.Layout = {
	Deck = { ZFrom = -14, ZTo = 10, Raise = 1.2 }, -- slightly raised concrete pad
	LaneMarkers = { 0, 40, 70, 100, 130, 160, 190, 220, 250, 285, 315 },
	ConeSpacing = 20,
	ConeStartZ = 24,
	ConeEndZ = 300,

	Crates = {
		Size = 5,
		Gap = 0.15,
		Stacks = {
			{ z = 82, x = 0, rows = { 3, 2 } },
			{ z = 104, x = -9, rows = { 3, 2 } },
			{ z = 126, x = 9, rows = { 3, 2 } },
		},
		Palette = { "Yellow", "Red", "Blue", "Green", "Orange", "Purple" },
	},
	Pins = {
		CenterZ = 196,
		Rows = { 1, 2, 3, 4 }, -- 10 pins total
		RowSpacing = 8,
		PinSpacing = 8,
		Height = 13,
		Radius = 2.3,
		NeckRadius = 1.1,
		BodyFraction = 0.62, -- lower body height fraction (top is the neck/head)
	},

	-- Landing pads, measured by their centre. Radius in studs.
	Pads = {
		{ name = "Bronze", z = 258, radius = 9, color = "Bronze" },
		{ name = "Silver", z = 284, radius = 8, color = "Silver" },
		{ name = "Gold", z = 308, radius = 7, color = "Gold" },
	},
	PadHeight = 0.3,

	Sign = {
		z = 316, -- board centre; front face is ~315.25
		boardWidth = 40,
		boardHeight = 14,
		thickness = 1.5,
		postHeight = 25,
		postWidth = 2.2,
		plankRows = 4,
		title = "CERTIFIED UNBREAKABLE*",
		subtitle = "*Under normal conditions.",
	},
}

-- -------------------------------------------------------------- upgrades -----
Config.Upgrades = {
	order = { "spring", "rubber", "bearing" },
	spring = {
		Name = "Heavy Spring",
		MaxTier = 3,
		Costs = { 20, 100, 300 },
		SpeedPerTier = 0.15, -- +15% launch speed per tier (additive)
		Blurb = "+15% launch speed per tier",
		Visual = "Bigger air tanks and spring coils on the cannon",
	},
	rubber = {
		Name = "Superball Rubber",
		MaxTier = 3,
		Costs = { 70, 175, 400 },
		BouncePerTier = 0.11, -- added to Config.Physics.BounceBase per tier
		Blurb = "Bouncier Buster on every impact",
		Visual = "Coloured rubber bands on Buster's limbs",
	},
	bearing = {
		Name = "Greased Bearings",
		MaxTier = 3,
		Costs = { 90, 225, 500 },
		FrictionPerTier = 0.17, -- sliding friction reduction (bounded below)
		Blurb = "Less sliding friction after landing",
		Visual = "Polished hardware and a grease hopper on the deck",
	},
}

-- ------------------------------------------------------------------ data -----
Config.Data = {
	StoreName = "CrashLab_PlayerData_v1",
	KeyPrefix = "player_",
	SchemaVersion = 1,
	SaveRetries = 3,
	RetryDelay = 1.5,
	AutosaveInterval = 120,
}

-- --------------------------------------------------------------- messages ----
Config.Messages = {
	Loaded = "SAFETY THIRD!",
	Launched = "TRAJECTORY IS MERELY A SUGGESTION.",
	Missed = "TRY A DIFFERENT ANGLE.",
	NewBest = "NEW PERSONAL BEST!",
	TemporarySave = "TEMPORARY SESSION — PROGRESS WON'T SAVE.",
	YardFull = "YARD BUSY — WAITING FOR A FREE LANE...",
	SignBroken = "CERTIFIED UNBREAKABLE* ...WAS A LIE.",
	Hardhat = "GOLDEN HARDHAT UNLOCKED!",
	CratesBroken = "DON'T WORRY, WE HAVE MORE BUSTERS.",
	NoCoins = "NOT ENOUGH COINS — KEEP CRASHING.",
	MaxTier = "ALREADY MAXED OUT.",
}

-- ------------------------------------------------------------- helpers -------
-- Colour helper kept here so builders never invent colours.
function Config.rgb(name: string): { number }
	local c = Config.Colors[name]
	if c then
		return c
	end
	return Config.Colors.White
end

function Config.upgradeCost(key: string, nextTier: number): number?
	local def = (Config.Upgrades :: any)[key]
	if not def then
		return nil
	end
	local cost = def.Costs[nextTier]
	return cost
end

return Config
