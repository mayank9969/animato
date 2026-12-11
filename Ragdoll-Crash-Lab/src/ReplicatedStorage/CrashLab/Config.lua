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
	maxCoins = 1000000000000,
}

---------------------------------------------------------------------
-- Shared public world: up to fourteen players use three reservable community cannons.
---------------------------------------------------------------------
Config.Lanes = {
	max = 14,
	spacing = 220, -- retained for compatibility; player lanes are logical, not world copies
	originX = 1000, -- keeps the shared forest away from a default Baseplate at the world origin
	originY = 0,
	originZ = 0,
}
Config.Cannons = {
	stations = {
		{ id = "left", x = -25 },
		{ id = "center", x = 0 },
		{ id = "right", x = 25 },
	},
	queueLimit = 14,
	reserveDistance = 16,
}
Config.CommunityGoal = { eggsPerMilestone = 12, rewardCoins = 35 }
Config.DailyChallenges = {
	{ id = "launch", activity = "launch", title = "Take 3 cannon rides", target = 3, reward = 30 },
	{ id = "pickup", activity = "pickup", title = "Collect 2 nest eggs", target = 2, reward = 45 },
	{ id = "return", activity = "return", title = "Bring an egg home", target = 1, reward = 60 },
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
	defaultPitch = 30, -- starter nest is the first reliable flight at default cannon power
	quantum = 0.5, -- aim snaps to 0.5 degree steps on the client
	holdRate = 14, -- degrees per second while a button/key is held
	sendInterval = 0.1, -- client -> server aim sync throttle
	serverMinInterval = 0.04,
}

---------------------------------------------------------------------
-- Aim Power (short-term cannon control layered on permanent Cannon Power).
---------------------------------------------------------------------
-- Power changes reach only; Luck changes landing spread and never increases reach.
Config.Power = {
	min = 0,
	max = 100,
	default = 50,
	swing = 0.18, -- fraction of speed added/removed at the ends of the range
	quantum = 2, -- button/press step
	holdRate = 45, -- units per second while a -/+ button or key is held
}

---------------------------------------------------------------------
-- Launcher geometry (lane-local, forward = -Z, origin = pivot on the floor)
---------------------------------------------------------------------
Config.Launcher = {
	pivotHeight = 7,
	barrelLength = 10,
	barrelDiameter = 6,
	muzzleClearance = 5.6, -- torso centre is this far ahead of the muzzle; feet end ~1.4 studs clear
	spawnX = 0,
	spawnD = -25,
}

---------------------------------------------------------------------
-- Launch physics
---------------------------------------------------------------------
Config.Launch = {
	baseSpeed = 125, -- tuned so a default aim can reach the forgiving starter nest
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
	-- NOTE: there is deliberately no autoResetDelay. A finished run stays in Resolved until the
	-- player presses Try Again / Reset Run, so the result card is never yanked away mid-read.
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
-- Egg expedition lane bounds and local VFX tuning
---------------------------------------------------------------------
Config.Course = {
	halfWidth = 40,
	startD = -38,
	endD = 248,
	vfx = {
		popupLifetime = 0.7,
		maxPopups = 6,
		dustBurstParts = 8,
		shakeMax = 0.15,
		shakeDecay = 0.12,
		reducedMotionParticles = 3,
	},
}

---------------------------------------------------------------------
-- Upgrades (provisional prices)
---------------------------------------------------------------------
Config.Progression = {
	maxPower = 10,
	maxRebirths = 20,
	powerBaseCost = 40,
	rebirthBaseCost = 2500,
	petCosts = { 500, 2500, 10000 },
	petNames = { "Safety Duck", "Turbo Toaster", "Golden Gizmo" },
}

-- Pet Dispenser (provisional capsule values; gameplay-earned Crash Coins only, no Robux)
Config.PetDispenser = {
	hatchCost = 150,
	tripleCost = 450,
	maxInventory = 24,
	equipSlots = 1,
	autoLimitDefault = 5,
	autoLimitMax = 20,
	rangeStuds = 22,
	order = { "conePup", "springSlime", "turboPigeon" },
	-- Keep saved pet IDs, hatch odds, and perk values stable. These are presentation-only rig swaps.
	defaultVisualRig = "Pet_Tuckle", -- replaces the legacy tier-unlocked Safety Duck follower
	pets = {
		conePup = {
			id = "conePup",
			name = "Wicklow",
			visualRig = "Pet_Wicklow",
			roleLabel = "Runner",
			rarity = "Common",
			weight = 70,
			perkType = "speed",
			perkValue = 0.12,
			perkLabel = "+12% run speed",
		},
		springSlime = {
			id = "springSlime",
			name = "Bounder",
			visualRig = "Pet_Bounder",
			roleLabel = "Aim",
			rarity = "Rare",
			weight = 25,
			perkType = "luck",
			perkValue = 0.20,
			perkLabel = "-20% landing spread",
		},
		turboPigeon = {
			id = "turboPigeon",
			name = "Peg",
			visualRig = "Pet_Peg",
			roleLabel = "Hatch",
			rarity = "Epic",
			weight = 5,
			perkType = "hatch",
			perkValue = 0.25,
			perkLabel = "+25% hatch speed",
		},
	},
}

-- Egg-Retrieval Configuration (Version 2)
Config.Wind = {
	min = -12,
	max = 12,
	changeInterval = 12,
}

Config.Spread = {
	baseRadius = 2.0,
	distanceFactor = 0.045,
	luckReductionPerLevel = 0.12,
	maxReduction = 0.72,
}

Config.Nests = {
	order = { "starter", "bramble", "farther" },
	items = {
		starter = {
			id = "starter",
			name = "Mossy Nest",
			danger = "LOW",
			d = 95,
			x = 0,
			radius = 22,
			eggId = "mossy",
			eggName = "Mossy Egg",
			hatchlingName = "Moss Hopper",
			eggValue = 40,
			hatchSeconds = 12,
			coinRate = 3,
			guardianSpeed = 13,
			guardianRange = 5.5,
			alertDelay = 2.5, -- gives a fresh, untrained carrier time to react and follow the marked route
		},
		bramble = {
			id = "bramble",
			name = "Bramble Nest",
			danger = "MEDIUM",
			d = 137,
			x = -19,
			radius = 15,
			eggId = "bramble",
			eggName = "Bramble Egg",
			hatchlingName = "Bramble Sprout",
			eggValue = 75,
			hatchSeconds = 18,
			coinRate = 5,
			guardianSpeed = 14,
			guardianRange = 5.8,
			alertDelay = 1.2,
			guardianAbility = {
				id = "pounce",
				triggerDistance = 30,
				cancelDistance = 44,
				windupSeconds = 0.65,
				burstSeconds = 0.55,
				cooldownSeconds = 4.5,
				burstMultiplier = 1.65,
			},
		},
		farther = {
			id = "farther",
			name = "Skyline Nest",
			danger = "HIGH",
			d = 175,
			x = 18,
			radius = 14,
			eggId = "skyline",
			eggName = "Skyline Egg",
			hatchlingName = "Skyglider",
			eggValue = 110,
			hatchSeconds = 25,
			coinRate = 8,
			guardianSpeed = 12.5,
			guardianRange = 6.0,
			alertDelay = 1.8,
		},
	},
}

-- Shared, server-readable path footprints for the Skyline return fork. CourseBuilder uses the
-- same dimensions for walkable geometry; ExpeditionService uses them to lock a single route choice.
-- Coordinates are lane-local (d studs forward, x studs right); yaw is degrees around Y.
Config.ReturnRoutes = {
	gate = { x = 17, d = -42, range = 14 },
	decisionD = 160,
	margin = 0.5,
	risky = {
		label = "SHORT / RISKY",
		guardianMultiplier = 1.6,
		segments = {
			{ name = "RiskyExitPath", x = 17.5, d = 66.5, sizeX = 5, sizeD = 217, yaw = 0 },
		},
	},
	safe = {
		label = "LONGER / SAFER",
		guardianMultiplier = 0.65,
		segments = {
			{ name = "SafeExitOuter", x = 29, d = 164, sizeX = 14, sizeD = 20, yaw = 0 },
			{ name = "SafeExitReturn", x = 36, d = 77.5, sizeX = 8, sizeD = 175, yaw = 0 },
			{ name = "SafeExitGate", x = 26.5, d = -26, sizeX = 8, sizeD = 42, yaw = -30.7 },
		},
	},
}

Config.Upgrades = {
	maxTier = 5,
	order = { "power", "luck", "carry", "hatch" },
	items = {
		power = { name = "Cannon Power", costs = { 30, 75, 160, 320, 600 }, blurb = "+15% launch speed per level", tradeoff = "Longer shots have wider spread" },
		luck = { name = "Steady Sight", costs = { 35, 80, 175, 350, 650 }, blurb = "-12% landing spread per level", tradeoff = "Does not extend launch range" },
		carry = { name = "Egg Satchel", costs = { 80, 200, 450, 900, 1600 }, blurb = "+1 carry slot per level", tradeoff = "2+ eggs slow run speed 18%" },
		hatch = { name = "Warm Incubator", costs = { 40, 100, 220, 440, 800 }, blurb = "+15% hatch speed per level", tradeoff = "Does not increase bank payout" },

	},
}

---------------------------------------------------------------------
-- Bounds on active physics objects
---------------------------------------------------------------------
---------------------------------------------------------------------
-- Stage 5: ORIGINAL cosmetic variants
--
-- Three silly crash-dummy outfits on the EXISTING rig. Everything here is presentation:
--   * no physics changes (every part is Massless, CanCollide false, welded to the rig)
--   * no scoring changes of any kind
--   * no purchases, no random rewards, no persistence - selection is per-session, held on the
--     client and sent with the launch-free remotes; nothing is saved, so nothing needs migrating
--
-- Each variant's meshes live in art/sculta/out/<model>.glb. Import them in Studio (Insert >
-- Import 3D) and register the MeshIds in Config.Visual.cosmetics to see the sculpted version; the
-- procedural parts below are used until then, so the outfits exist either way.
---------------------------------------------------------------------
Config.Cosmetics = {
	enabled = true,
	-- Order is the cycle order on the button.
	order = { "toaster", "banana", "cardboard", "campScout", "eggBuddy" },
	variants = {
		toaster = {
			name = "TOAST-1",
			blurb = "Head replaced with domestic hardware. Toast not included.",
			model = "buster-toaster",
			primary = Color3.fromRGB(198, 204, 214), -- chrome
			accent = Color3.fromRGB(130, 88, 46), -- toast
			face = "Shocked",
		},
		banana = {
			name = "INSP. BANANA",
			blurb = "Full-body safety suit. Clipboard is load-bearing.",
			model = "buster-banana",
			primary = Color3.fromRGB(250, 212, 40), -- peel
			accent = Color3.fromRGB(255, 107, 15), -- hardhat
			face = "Happy",
		},
		cardboard = {
			name = "PREMIUM TECH",
			blurb = "Advanced armour. Corrugated. Hand-drawn sticker.",
			model = "buster-cardboard",
			primary = Color3.fromRGB(184, 138, 84), -- card
			accent = Color3.fromRGB(245, 76, 86), -- sticker
			face = "Cringe",
		},
		campScout = {
			name = "CAMP SCOUT",
			blurb = "Trail-ready colours and a tiny explorer cap.",
			model = "buster-camp-scout",
			primary = Color3.fromRGB(67, 142, 93),
			accent = Color3.fromRGB(246, 193, 73),
			face = "Happy",
		},
		eggBuddy = {
			name = "EGG BUDDY",
			blurb = "A wobbly egg-shell suit for brave nest runners.",
			model = "buster-egg-buddy",
			primary = Color3.fromRGB(245, 221, 170),
			accent = Color3.fromRGB(104, 181, 134),
			face = "Shocked",
		},
	},
}

Config.Limits = {
	maxDebris = 24, -- live debris parts per lane
	debrisLifetime = 4,
	maxClientFx = 14,
}

---------------------------------------------------------------------
-- Visuals: the 3D character models (art/sculta/out/*.glb)
---------------------------------------------------------------------
-- Buster and launcher remain procedural unless their Studio-imported Models are placed under
-- ServerStorage.CrashLabVisuals (see art/sculta/README.md). ModelImport validates each complete
-- set before enabling it; every clone is visual-only and the original physics stays authoritative.
Config.Visual = {
	enabled = false,
	meshes = {}, -- legacy per-part registration; normal flow discovers complete imported Models
	scale = 1, -- models are authored 1:1 with the rig, so 1 needs no correction
}

---------------------------------------------------------------------
-- Audio
---------------------------------------------------------------------
-- Two separate things live here:
--
--   sounds  - the PA announcer VOICE lines. Still empty: they would need recorded or synthesised
--             speech uploaded per line. Announcer.lua is fully wired and simply stays silent.
--   sfx     - the game's sound EFFECTS. Every one is a real project-owned file in assets/audio/,
--             synthesised by tools/gen-audio.mjs, and each key below names the file that will
--             fill it.
--
-- WHY THE VALUES ARE EMPTY. A published Roblox place cannot read a file out of this repository:
-- it plays uploaded assets addressed as rbxassetid://<id>. The .ogg files are the source of truth
-- and they exist, but the ids only exist after they are uploaded to the creator's account. Paste
-- each id into its key below and set enabled = true - no code change is needed. Until then the
-- game is silent BY DESIGN and says so; see CrashLabClient/Sfx.lua and TESTING.md.
--
-- To fill this in:
--   1. node tools/gen-audio.mjs                     (writes assets/audio/*.ogg)
--   2. upload those .ogg files in Studio (Asset Manager > Audio), or with your own upload tool
--   3. copy each new asset id in below, then flip enabled
Config.Audio = {
	enabled = false, -- master switch: ids decide WHAT plays, this decides WHETHER any of it plays
	sounds = {}, -- PA voice lines: ["LCH-01"] = "rbxassetid://<id>"
	sfx = {
		-- key (read by Sfx.lua) | file (assets/audio/)                | when it fires
		launch = "", --    blast.ogg   the cannon blast itself, on launch
		hiss = "", --      hiss.ogg    pressure release, a beat before the blast
		crateHit = "", --  crate.ogg   a crate takes the hit
		pinHit = "", --    pin.ogg     the pin deck is struck
		signBreak = "", -- sign.ogg    the final sign shatters
		bodyFall = "", --  thud.ogg    the dummy meets the ground
		landing = "", --   thud.ogg    landing bonus confirmed (same file, different mix)
		streamerFly = "", -- whistle.ogg looping whistle while he is airborne, pitched by speed
		coinTally = "", -- coins.ogg   coins awarded
		missThud = "", --  thud.ogg    a run that scored nothing - deliberately a softer mix
		uiClick = "", --   click.ogg   button press
		goodShot = "", -- good.ogg    a shot that actually connected (crates/pins/landing)
		upgrade = "", --   upgrade.ogg an upgrade is installed
		newBest = "", --   best.ogg    a new personal best
	},
	-- MUSIC is configured separately from the effects above, because it has its own mute and its
	-- own volume. An empty id means "no music", which is the honest state until the loop is
	-- uploaded and its id pasted here. See TESTING.md for the provenance of assets/audio/music.ogg.
	music = {
		id = "", -- music.ogg, uploaded by the owner
		volume = 0.22, -- modest: impacts and the announcer must stay clear over it
		fadeIn = 1.2, -- seconds
		fadeOut = 0.8, -- seconds
		-- Ducking: the music dips briefly under the important cues and comes back. A fixed `level`
		-- plus a short hold and release is deliberate - continuous ducking is the "pumping" the
		-- brief calls out, and it sounds broken.
		duckLevel = 0.55, -- multiplier while ducked
		duckDepth = 0.35, -- how far to dip (0 = no ducking)
		duckHold = 0.45, -- seconds held down after the cue
		duckRelease = 0.55, -- seconds to come back up
		duckCues = { "newBest", "landing", "signBreak", "upgrade" },
	},
}

return Config
