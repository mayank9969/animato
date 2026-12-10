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
-- Power (operator setting, layered on top of the Heavy Spring upgrade)
---------------------------------------------------------------------
-- 0..100. The default maps to a x1.0 multiplier, so the tuned default shot is untouched; the ends
-- of the range give -18% / +18% of the speed the player's spring tier already provides. Power changes
-- REACH ONLY -- Config.Scoring is deliberately not touched by it, so a strong shot is not worth more
-- per crate than a weak one and the existing best-score records stay comparable.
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
	-- Three stacks, one per reward tier (Stage 3). Distances are the "reach" of each stack and map
	-- 1:1 onto Config.Scoring.crateTiers, so a tier's points and its position can never disagree.
	-- The three are spread across the existing length of the yard rather than moved to a new map.
	crateStacks = {
		{ d = 66, x = -8, tier = 1 },  -- Near staggered front-left
		{ d = 66, x = 8, tier = 1 },   -- Near staggered front-right
		{ d = 72, x = 0, tier = 1 },   -- Near center (lined up with default shot)
		{ d = 78, x = -6, tier = 1 },  -- Near staggered back-left
		{ d = 78, x = 6, tier = 1 },   -- Near staggered back-right
		{ d = 126, x = -14, tier = 2 }, -- Mid
		{ d = 168, x = 14, tier = 3 },  -- Far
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
	-- Zone name boards live at the LEFT roadside, 5 studs outside the playable edge and
	-- 7 studs up, so nothing decorative ever crosses the chase camera. Point values are
	-- deliberately NOT printed here: they belong in Help, not in giant floating text.
	zoneBoards = {
		{ d = 60, text = "CRATE ALLEY", color = Color3.fromRGB(255, 195, 40) },
		{ d = 150, text = "BOWLING YARD", color = Color3.fromRGB(140, 225, 255) },
		{ d = 236, text = "LANDING ZONE", color = Color3.fromRGB(120, 235, 150) },
	},
	-- Zone boards live BESIDE the course, outside the 14-stud wall, so nothing decorative ever
	-- crosses the chase camera's line of sight (brief §6). They still face the incoming player:
	-- the truck faces each board toward -forward, i.e. straight back at the launcher.
	-- setback is measured outward from the road edge (>= 2 studs clears the wall footprint).
	zoneBoardSize = { width = 30, height = 7, postHeight = 14, setback = 5 },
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
	-- Crate value is NOT uniform any more (Stage 3): a crate's points depend on the tier of the
	-- stack it belongs to, so distance from the launcher pays more. `tiers` is ordered near -> far
	-- and each entry carries its own points. Config.crate tier assignment lives in
	-- CourseBuilder, which stamps the value onto the prop model as an attribute; the server reads
	-- it back from there, so a client can never supply a reward value.
	crate = 50, -- legacy/compat only: distance-only clients and old saved runs. Scoring never uses it
	crateTiers = {
		{ id = "Near", distance = 72, points = 50, color = "Red", label = "50" },
		{ id = "Mid", distance = 126, points = 75, color = "Orange", label = "75" },
		{ id = "Far", distance = 168, points = 100, color = "Purple", label = "100" },
	},
	crateTierMax = 3,
	pin = 100,
	landing = { Bronze = 200, Silver = 400, Gold = 800 },
	sign = 1500,
	coinDivisor = 10, -- coins = ceil(score / 10)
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
	pets = {
		conePup = {
			id = "conePup",
			name = "Cone Pup",
			rarity = "Common",
			weight = 70,
			multiplier = 1.10,
			perkType = "speed",
			perkValue = 0.12,
			perkLabel = "+12% run speed",
		},
		springSlime = {
			id = "springSlime",
			name = "Spring Slime",
			rarity = "Rare",
			weight = 25,
			multiplier = 1.25,
			perkType = "luck",
			perkValue = 0.20,
			perkLabel = "-20% landing spread",
		},
		turboPigeon = {
			id = "turboPigeon",
			name = "Turbo Pigeon",
			rarity = "Epic",
			weight = 5,
			multiplier = 1.50,
			perkType = "hatch",
			perkValue = 0.25,
			perkLabel = "+25% hatch speed",
		},
	},
}

-- Crash Contracts (provisional prototype): optional target challenges locked at launch.
Config.Contracts = {
	order = { "crateSweep", "pinShot" },
	items = {
		crateSweep = {
			id = "crateSweep",
			name = "Crate Sweep",
			shortLabel = "Crate Sweep (4+)",
			goalText = "Hit 4 crates",
			targetType = "crates",
			targetCount = 4,
			bonusCoins = 5,
		},
		pinShot = {
			id = "pinShot",
			name = "Pin Shot",
			shortLabel = "Pin Shot (1+)",
			goalText = "Hit 1 pin",
			targetType = "pins",
			targetCount = 1,
			bonusCoins = 8,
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
	order = { "starter", "farther" },
	items = {
		starter = {
			id = "starter",
			name = "Mossy Nest",
			d = 95,
			x = 0,
			radius = 22,
			eggId = "mossy",
			eggName = "Mossy Egg",
			eggValue = 40,
			hatchSeconds = 12,
			coinRate = 3,
			guardianSpeed = 13,
			guardianRange = 5.5,
			alertDelay = 0.8,
		},
		farther = {
			id = "farther",
			name = "Skyline Nest",
			d = 175,
			x = 18,
			radius = 14,
			eggId = "skyline",
			eggName = "Skyline Egg",
			eggValue = 110,
			hatchSeconds = 25,
			coinRate = 8,
			guardianSpeed = 16,
			guardianRange = 6.0,
			alertDelay = 0.6,
		},
	},
}

Config.Upgrades = {
	maxTier = 5,
	order = { "power", "speed", "luck", "carry", "hatch" },
	items = {
		power = { name = "Cannon Power", costs = { 30, 75, 160, 320, 600 }, blurb = "+10% launch speed per level" },
		speed = { name = "Runner Boots", costs = { 25, 65, 140, 280, 520 }, blurb = "+1.5 walkspeed per level" },
		luck = { name = "Steady Sight", costs = { 35, 80, 175, 350, 650 }, blurb = "-12% landing spread per level" },
		carry = { name = "Egg Satchel", costs = { 80, 200, 450, 900, 1600 }, blurb = "+1 egg carry capacity" },
		hatch = { name = "Warm Incubator", costs = { 40, 100, 220, 440, 800 }, blurb = "+15% hatch speed per level" },
	},
}

---------------------------------------------------------------------
-- Bounds on active physics objects
---------------------------------------------------------------------
---------------------------------------------------------------------
-- Session scoreboard (name + best score this session; nothing persists)
---------------------------------------------------------------------
Config.Scoreboard = {
	maxRows = 8, -- how many rows the HUD renders
}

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
	order = { "toaster", "banana", "cardboard" },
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
	},
}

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
	-- Impact lines, by tier, so a far crate sounds like a bigger deal than a near one.
	crate = { "Safety Third!", "Crate expectations!", "Warranty voided!" },
	crateNear = { "Cardboard, mostly.", "That one was empty.", "Gentle. Very gentle." },
	crateMid = { "Now we're testing!", "Somebody heard that!", "Mid-yard carnage!" },
	crateFar = { "THAT one counts!", "Maximum distance! Maximum noise!", "The far end is now shorter!" },
	pin = { "Pin-credible!", "Strike-ish!", "Bowled over!" },
	sign = { "UNBREAKABLE? Not anymore!", "Certified... broken!" },
	landing = { Bronze = "Bronze landing!", Silver = "Silver landing!", Gold = "GOLD LANDING!" },
	reset = {
		"Don't worry, we have more Busters.",
		"Safety Third!",
		"Buster is fine. Probably.",
		"Recalibrating the Bust-o-matic...",
		-- Stage 5, in the voice of the absurd testing company
		"Test inconclusive. Again.",
		"Please sign the waiver. Anywhere.",
		"That was a data point!",
		"The clipboard says no.",
		"Head office has been notified. They are thrilled.",
		"Somewhere, an inspector just fainted.",
	},
	hat = "Golden Hardhat unlocked!",
	-- Short result-card reactions, keyed by outcome. Brief by design: one line, never a cutscene.
	reaction = {
		newBest = { "PERSONAL BEST. Tell someone.", "That is going on the wall." },
		hat = { "The sign broke. The hat is yours.", "Corporate will hear about this." },
		zero = { "Buster did not move. Bold choice.", "Zero studs. A statement." },
	},
}

---------------------------------------------------------------------
-- Visuals: the 3D character models (art/sculta/out/*.glb)
---------------------------------------------------------------------
-- Buster's rig is built from Parts because the ragdoll IS the constraint rig. The Sculta
-- meshes are a visual layer welded onto those parts (see ModelImport.lua), so physics is
-- untouched. Off by default: until a MeshPart is registered, the game draws the Part-built
-- Buster exactly as before and nothing can break.
Config.Visual = {
	enabled = false,
	meshes = {}, -- [rigPartName] = MeshPart, e.g. meshes.Torso = importedMesh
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
