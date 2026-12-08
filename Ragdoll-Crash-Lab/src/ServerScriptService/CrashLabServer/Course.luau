--!nonstrict
--[[
	RAGDOLL CRASH LAB — Course.luau (server)
	Builds ONE complete Crashyard lane (all four areas of the single 320-stud course)
	as a standalone model that the server clones per player.

	Lane-local frame: +Z forward (down the course), +X right, +Y up, origin on the
	deck floor at the launcher. Lane N is placed at X = N * Config.Lane.Spacing so
	copies never touch.

	Everything is generated: no meshes, no asset IDs, no paid assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.CrashLabShared.Config)
local Build = require(script.Parent.Build)

local Course = {}

local L = Config.Layout

local function at(x: number, y: number, z: number, rotY: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
end

local function makeFolder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

---------------------------------------------------------------------------
-- Floor, deck, walls, markings
---------------------------------------------------------------------------
local function buildGround(model: Model, folder: Folder)
	local length = Config.Lane.Length
	local width = Config.Lane.Width

	-- Main concrete/asphalt run, slightly raised above the deck for a level course.
	Build.Part({
		parent = folder,
		name = "CourseFloor",
		size = Vector3.new(width, Config.Lane.FloorThickness, length),
		cframe = at(0, -Config.Lane.FloorThickness / 2, length / 2 - 15),
		color = "Concrete",
		material = Enum.Material.Concrete,
		anchored = true,
	})
	-- Asphalt strip through crate alley / bowling yard.
	Build.Part({
		parent = folder,
		name = "AsphaltStrip",
		size = Vector3.new(width - 6, 0.3, 200),
		cframe = at(0, 0.15, 145),
		color = "Asphalt",
		material = Enum.Material.Asphalt,
		anchored = true,
		canCollide = false,
		castShadow = false,
	})
	-- Green turf under the bowling yard.
	Build.Part({
		parent = folder,
		name = "Turf",
		size = Vector3.new(width - 10, 0.32, 76),
		cframe = at(0, 0.16, 192),
		color = "Turf",
		material = Enum.Material.Grass,
		anchored = true,
		canCollide = false,
		castShadow = false,
	})
	-- Raised control deck.
	Build.Part({
		parent = folder,
		name = "ControlDeck",
		size = Vector3.new(width, L.Deck.Raise, L.Deck.ZTo - L.Deck.ZFrom),
		cframe = at(0, L.Deck.Raise / 2, (L.Deck.ZFrom + L.Deck.ZTo) / 2),
		color = "ConcreteDark",
		material = Enum.Material.Concrete,
		anchored = true,
	})

	-- Yellow hazard stripes along both edges of the whole course.
	for _, side in ipairs({ -1, 1 }) do
		for z = -12, 322, 8 do
			Build.Part({
				parent = folder,
				name = "HazardStripe",
				size = Vector3.new(1.6, 0.12, 4),
				cframe = at(side * (width / 2 - 1.6), 0.06, z),
				color = "Yellow",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				castShadow = false,
			})
		end
		-- Side safety wall (keeps Buster inside his own lane).
		Build.Part({
			parent = folder,
			name = "SideWall",
			size = Vector3.new(Config.Lane.WallThickness, Config.Lane.WallHeight, Config.Lane.Length),
			cframe = at(side * (width / 2 + Config.Lane.WallThickness / 2), Config.Lane.WallHeight / 2, Config.Lane.Length / 2 - 15),
			color = if side < 0 then "BlueDark" else "Blue",
			material = Enum.Material.SmoothPlastic,
			anchored = true,
			transparency = 0.25,
		})
	end

	-- Far backstop behind the sign.
	Build.Part({
		parent = folder,
		name = "Backstop",
		size = Vector3.new(width + 4, 26, 3),
		cframe = at(0, 13, Config.Lane.BackstopZ),
		color = "Blue",
		material = Enum.Material.DiamondPlate,
		anchored = true,
	})
	Build.TextSurface(
		Build.Part({
			parent = folder,
			name = "BackstopSign",
			size = Vector3.new(width - 8, 10, 0.4),
			cframe = at(0, 16, Config.Lane.BackstopZ - 1.7) * CFrame.Angles(math.rad(-4), 0, 0),
			color = "Yellow",
			canCollide = false,
			canQuery = false,
		}),
		"SAFETY THIRD!",
		Enum.NormalId.Back,
		"Black",
		"Yellow"
	)

	-- Distance markers every 40 studs (readable from the deck).
	for _, z in ipairs(L.LaneMarkers) do
		if z > 0 then
			local marker = Build.Part({
				parent = folder,
				name = "DistanceMarker",
				size = Vector3.new(2, 0.14, 2),
				cframe = at(Config.Lane.HalfWidth - 4, 0.08, z),
				color = "White",
				material = Enum.Material.Neon,
				canCollide = false,
				canQuery = false,
				castShadow = false,
			})
			Build.FloatingLabel(marker, tostring(z), 2.2, "White", 20)
		end
	end

	-- Orange traffic cones down both sides.
	for z = L.ConeStartZ, L.ConeEndZ, L.ConeSpacing do
		for _, side in ipairs({ -1, 1 }) do
			local coneBase = Build.Part({
				parent = folder,
				name = "Cone",
				size = Vector3.new(2.6, 0.5, 2.6),
				cframe = at(side * (width / 2 - 4.4), 0.25, z),
				color = "Orange",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
			})
			local coneTop = Build.Part({
				parent = folder,
				name = "ConeTip",
				size = Vector3.new(1.4, 2.6, 1.4),
				cframe = at(side * (width / 2 - 4.4), 1.6, z),
				color = "Orange",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				castShadow = false,
			})
			local stripe = Build.Part({
				parent = folder,
				name = "ConeStripe",
				size = Vector3.new(1.45, 0.45, 1.45),
				cframe = at(side * (width / 2 - 4.4), 1.35, z),
				color = "White",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				castShadow = false,
			})
			for _, p in ipairs({ coneBase, coneTop, stripe }) do
				p:SetAttribute("Decor", true)
			end
		end
	end

	-- Area name banners, readable from the launcher.
	local banners = {
		{ z = 26, text = "CRATE ALLEY", color = "Red" },
		{ z = 152, text = "BOWLING YARD", color = "Green" },
		{ z = 238, text = "BULLSEYE BASIN", color = "Gold" },
	}
	for _, banner in ipairs(banners) do
		for _, side in ipairs({ -1, 1 }) do
			local post = Build.Part({
				parent = folder,
				name = "BannerPost",
				size = Vector3.new(1, 20, 1),
				cframe = at(side * (Config.Lane.HalfWidth + 3), 10, banner.z),
				color = "BlueDark",
				material = Enum.Material.Metal,
				canCollide = false,
			})
			local board = Build.Part({
				parent = folder,
				name = "Banner",
				size = Vector3.new(16, 5, 0.6),
				cframe = at(side * (Config.Lane.HalfWidth + 3), 18, banner.z) * CFrame.Angles(0, 0, 0),
				color = banner.color,
				canCollide = false,
				canQuery = false,
			})
			Build.TextSurface(board, banner.text, if side < 0 then Enum.NormalId.Right else Enum.NormalId.Left, "White", banner.color)
			board:SetAttribute("Decor", true)
			post:SetAttribute("Decor", true)
		end
	end
end

---------------------------------------------------------------------------
-- Control deck: launcher, operator pad, boards
---------------------------------------------------------------------------
-- The launcher is its own model pinned at the turntable pivot, so the client can
-- swing the whole cannon with one PivotTo (yaw) and pitch the barrel folder.
local function buildLauncher(lane: Model)
	local cannon = Instance.new("Model")
	cannon.Name = "Launcher"
	cannon:SetAttribute("Decor", true)

	local base = Build.Part({
		parent = cannon,
		name = "Turntable",
		size = Vector3.new(9, 2.2, 9),
		cframe = at(0, 1.1, 0),
		color = "Blue",
		material = Enum.Material.DiamondPlate,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	Build.Part({
		parent = cannon,
		name = "TurntableStripe",
		size = Vector3.new(9.4, 0.4, 9.4),
		cframe = at(0, 2.1, 0),
		color = "Yellow",
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	-- Operator stool behind the cannon (not collideable, purely a prop).
	Build.Part({
		parent = cannon,
		name = "OperatorStool",
		size = Vector3.new(3.4, 2.2, 3.4),
		cframe = at(0, 1.1, -6.5),
		color = "BlueDark",
		material = Enum.Material.Metal,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})

	-- Barrel folder: pivot at the turntable axis, parts run toward +Z.
	local barrel = Instance.new("Folder")
	barrel.Name = "Barrel"
	barrel.Parent = cannon
	local pivot = at(0, Config.Launcher.PivotY, 0)
	local length = Config.Launcher.BarrelLength
	local tube = Build.Part({
		parent = barrel,
		name = "PneumaticBarrel",
		size = Vector3.new(4.6, 4.6, length),
		cframe = pivot * CFrame.new(0, 0, length / 2),
		shape = Enum.PartType.Cylinder,
		color = "Blue",
		material = Enum.Material.Metal,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	-- Cylinders are aligned to X; rotate so the tube runs down +Z.
	tube.CFrame = pivot * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -length / 2)

	local ring = Build.Part({
		parent = barrel,
		name = "MuzzleRing",
		size = Vector3.new(0.9, 5.6, 5.6),
		cframe = pivot * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -length),
		shape = Enum.PartType.Cylinder,
		color = "Yellow",
		material = Enum.Material.Neon,
		anchored = true,
		canCollide = false,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	Build.Part({
		parent = barrel,
		name = "Breech",
		size = Vector3.new(5.4, 5.4, 2.4),
		cframe = pivot * CFrame.Angles(0, math.rad(90), 0),
		shape = Enum.PartType.Cylinder,
		color = "BlueDark",
		material = Enum.Material.Metal,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})

	-- Chunky upgrade/tuning hardware (visible from tier 1 upward).
	local spring = Build.Part({
		parent = cannon,
		name = "SpringAssembly",
		size = Vector3.new(4, 1.6, 4),
		cframe = at(0, 2.9, -2.4),
		color = "Yellow",
		material = Enum.Material.CorrodedMetal,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	local tank = Build.Part({
		parent = cannon,
		name = "AirTank",
		size = Vector3.new(2.4, 2.4, 5),
		cframe = at(-3.4, 4.2, -2) * CFrame.Angles(0, 0, math.rad(90)),
		shape = Enum.PartType.Cylinder,
		color = "BlueLight",
		material = Enum.Material.Metal,
		anchored = true,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})
	-- Under the cradle so a loaded Buster visibly sits on something.
	Build.Part({
		parent = cannon,
		name = "Cradle",
		size = Vector3.new(5, 0.8, 8),
		cframe = at(0, 3.2, 2.4) * CFrame.Angles(math.rad(6), 0, 0),
		color = "Yellow",
		material = Enum.Material.Metal,
		anchored = true,
		canCollide = false,
		collisionGroup = Config.Physics.LauncherCollisionGroup,
	})

	-- Upgrade bolt-ons: hidden until the matching tier is bought.
	local extras = {}
	local function extra(name: string, size: Vector3, cframe: CFrame, colorName: string, shape: any?)
		local part = Build.Part({
			parent = cannon,
			name = name,
			size = size,
			cframe = cframe,
			color = colorName,
			material = Enum.Material.Neon,
			shape = shape,
			anchored = true,
			canCollide = false,
			canQuery = false,
			collisionGroup = Config.Physics.LauncherCollisionGroup,
		})
		part.Transparency = 1
		part:SetAttribute("UpgradeExtra", true)
		extras[name] = part
		return part
	end
	extra("SpringTier2", Vector3.new(1.2, 1.2, 5), at(-2.2, Config.Launcher.PivotY - 1.4, -1.8) * CFrame.Angles(0, 0, math.rad(90)), "Orange", Enum.PartType.Cylinder)
	extra("SpringTier3", Vector3.new(1.2, 1.2, 5), at(2.2, Config.Launcher.PivotY - 1.4, -1.8) * CFrame.Angles(0, 0, math.rad(90)), "Red", Enum.PartType.Cylinder)
	extra("GreaseHopper", Vector3.new(2.4, 2.8, 2.4), at(4.4, 2.6, 0), "Grease")

	cannon.PrimaryPart = base
	cannon.Parent = lane

	-- Operator pad marking on the deck.
	local operatorPad = Build.Part({
		parent = lane,
		name = "OperatorPad",
		size = Vector3.new(9, 0.2, 9),
		cframe = at(L.OperatorPad.x, L.Deck.Raise + 0.12, L.OperatorPad.z),
		color = "Yellow",
		material = Enum.Material.Neon,
		canCollide = false,
		canQuery = false,
		castShadow = false,
	})
	Build.FloatingLabel(operatorPad, "OPERATOR", 2.5, "Yellow", 22)
	operatorPad:SetAttribute("Decor", true)

	return {
		model = cannon,
		base = base,
		barrel = barrel,
		tube = tube,
		muzzle = ring,
		spring = spring,
		tank = tank,
		extras = extras,
		operatorPad = operatorPad,
	}
end

local function buildBoards(folder: Folder, laneIndex: number)
	-- Upgrade board (hologram-style; real shop lives in the screen UI).
	local board = Build.Part({
		parent = folder,
		name = "UpgradeBoard",
		size = Vector3.new(14, 9, 0.6),
		cframe = at(-Config.Lane.HalfWidth + 8, 9, 4) * CFrame.Angles(0, math.rad(14), 0),
		color = "BlueDark",
		material = Enum.Material.SmoothPlastic,
		anchored = true,
	})
	Build.TextSurface(board, "UPGRADE LAB\nHEAVY SPRING\nSUPERBALL RUBBER\nGREASED BEARINGS\n\nPRESS [E] TO OPEN", Enum.NormalId.Back, "Yellow", "BlueDark")

	-- Personal best board.
	local bestBoard = Build.Part({
		parent = folder,
		name = "PersonalBestBoard",
		size = Vector3.new(14, 9, 0.6),
		cframe = at(Config.Lane.HalfWidth - 8, 9, 4) * CFrame.Angles(0, math.rad(-14), 0),
		color = "Blue",
		material = Enum.Material.SmoothPlastic,
		anchored = true,
	})
	Build.TextSurface(bestBoard, "PERSONAL BESTS\nDISTANCE: 0\nPROPS: 0\nSCORE: 0", Enum.NormalId.Back, "White", "Blue")
	-- The server rewrites the label text with the player's live bests.
	bestBoard:SetAttribute("BestBoard", true)

	-- Small sign beside the launcher.
	local sign = Build.Part({
		parent = folder,
		name = "SafetySign",
		size = Vector3.new(10, 4, 0.4),
		cframe = at(0, 14, -8) * CFrame.Angles(math.rad(-6), 0, 0),
		color = "Yellow",
		anchored = true,
		canCollide = false,
		canQuery = false,
	})
	Build.TextSurface(sign, "DON'T WORRY,\nWE HAVE MORE BUSTERS.", Enum.NormalId.Back, "Black", "Yellow")
	return board, bestBoard
end

---------------------------------------------------------------------------
-- Crate Alley (15 scoring crates)
---------------------------------------------------------------------------
local function buildCrates(folder: Folder, laneIndex: number)
	local cratesFolder = makeFolder(folder, "Crates")
	local def = L.Crates
	local size = def.Size
	local index = 0
	for _, stack in ipairs(def.Stacks) do
		local rowIndex = 0
		for _, count in ipairs(stack.rows) do
			for i = 1, count do
				index += 1
				local offsetX = (i - (count + 1) / 2) * (size + def.Gap)
				local colorName = def.Palette[((index - 1) % #def.Palette) + 1]
				local crate = Build.Part({
					parent = cratesFolder,
					name = string.format("Crate_%02d", index),
					size = Vector3.new(size, size, size),
					cframe = at(stack.x + offsetX, rowIndex * (size + def.Gap) + size / 2, stack.z),
					color = colorName,
					material = Enum.Material.WoodPlanks,
					anchored = true,
					collisionGroup = Config.Physics.PropCollisionGroup,
				})
				Build.TagProp(crate, "crate", string.format("crate_%02d", index), laneIndex)
				crate:SetAttribute("HomeCFrame", crate.CFrame)
				crate:SetAttribute("Points", Config.Scoring.CratePoints)
				-- Stencil stripe on the front face so the crates read as targets.
				local stripe = Build.Part({
					parent = cratesFolder,
					name = "CrateStripe",
					size = Vector3.new(size + 0.1, 0.7, size + 0.1),
					cframe = crate.CFrame,
					color = "White",
					material = Enum.Material.SmoothPlastic,
					canCollide = false,
					canQuery = false,
					massless = true,
					castShadow = false,
				})
				Build.Weld(crate, stripe).Name = "StripeWeld"
				stripe:SetAttribute("Decor", true)
			end
			rowIndex += 1
		end
	end
	return cratesFolder
end

---------------------------------------------------------------------------
-- Bowling Yard (10 oversized pins)
---------------------------------------------------------------------------
local function buildPins(folder: Folder, laneIndex: number)
	local pinsFolder = makeFolder(folder, "Pins")
	local def = L.Pins
	local index = 0
	for row = 1, #def.Rows do
		local count = def.Rows[row]
		local z = def.CenterZ + (row - 1) * def.RowSpacing
		for i = 1, count do
			index += 1
			local x = (i - (count + 1) / 2) * def.PinSpacing
			local bodyHeight = def.Height * def.BodyFraction
			local body = Build.Part({
				parent = pinsFolder,
				name = string.format("Pin_%02d", index),
				size = Vector3.new(def.Radius * 2, bodyHeight, def.Radius * 2),
				cframe = at(x, bodyHeight / 2, z),
				color = "White",
				material = Enum.Material.SmoothPlastic,
				anchored = true,
				collisionGroup = Config.Physics.PropCollisionGroup,
			})
			Build.TagProp(body, "pin", string.format("pin_%02d", index), laneIndex)
			body:SetAttribute("HomeCFrame", body.CFrame)
			body:SetAttribute("Points", Config.Scoring.PinPoints)

			-- Neck / head block on top (welded).
			local neck = Build.Part({
				parent = pinsFolder,
				name = "PinNeck",
				size = Vector3.new(def.NeckRadius * 2, def.Height - bodyHeight, def.NeckRadius * 2),
				cframe = at(x, bodyHeight + (def.Height - bodyHeight) / 2, z),
				color = "Red",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				massless = true,
			})
			neck:SetAttribute("Decor", true)
			Build.Weld(body, neck).Name = "NeckWeld"

			local stripe = Build.Part({
				parent = pinsFolder,
				name = "PinStripe",
				size = Vector3.new(def.Radius * 2 + 0.06, 1.4, def.Radius * 2 + 0.06),
				cframe = at(x, bodyHeight * 0.62, z),
				color = "Red",
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				massless = true,
			})
			stripe:SetAttribute("Decor", true)
			Build.Weld(body, stripe).Name = "StripeWeld"

			-- Aiming lane line on the turf pointing at each pin.
			local laneLine = Build.Part({
				parent = pinsFolder,
				name = "AimLine",
				size = Vector3.new(0.5, 0.12, 60),
				cframe = at(x, 0.36, def.CenterZ - 30),
				color = "White",
				material = Enum.Material.Neon,
				canCollide = false,
				canQuery = false,
				castShadow = false,
			})
			laneLine:SetAttribute("Decor", true)
		end
	end
	return pinsFolder
end

---------------------------------------------------------------------------
-- Bullseye Basin: landing pads + the unbreakable sign
---------------------------------------------------------------------------
local function buildBasin(folder: Folder, laneIndex: number)
	local basinFolder = makeFolder(folder, "Basin")
	for _, pad in ipairs(L.Pads) do
		local disc = Build.Part({
			parent = basinFolder,
			name = "Pad" .. pad.name,
			size = Vector3.new(pad.radius * 2, L.PadHeight, pad.radius * 2),
			cframe = at(0, L.PadHeight / 2, pad.z),
			shape = Enum.PartType.Cylinder,
			color = pad.color,
			material = Enum.Material.Neon,
			anchored = true,
			canCollide = false,
		})
		disc.CFrame = at(0, L.PadHeight / 2, pad.z) * CFrame.Angles(0, 0, math.rad(90))
		disc:SetAttribute("PadName", pad.name)
		disc:SetAttribute("LandingPad", true)
		-- Concentric ring detail.
		local ring = Build.Part({
			parent = basinFolder,
			name = "PadRing" .. pad.name,
			size = Vector3.new(pad.radius * 1.1, L.PadHeight + 0.05, pad.radius * 1.1),
			cframe = disc.CFrame,
			shape = Enum.PartType.Cylinder,
			color = "White",
			material = Enum.Material.Neon,
			canCollide = false,
			canQuery = false,
			castShadow = false,
		})
		ring:SetAttribute("PadName", pad.name)
		ring:SetAttribute("LandingPad", true)
		local bonus = (Config.Scoring.LandingBonus :: any)[pad.name] or 0
		Build.FloatingLabel(disc, string.format("%s  +%d", string.upper(pad.name), bonus), 5, pad.color, 26)
	end

	-- The final target: a big board that shatters into props.
	local signDef = L.Sign
	local signFolder = makeFolder(basinFolder, "FinalSign")
	signFolder:SetAttribute("BreakableSign", true)

	for _, side in ipairs({ -1, 1 }) do
		Build.Part({
			parent = signFolder,
			name = "SignPost",
			size = Vector3.new(signDef.postWidth, signDef.postHeight, signDef.postWidth),
			cframe = at(side * (signDef.boardWidth / 2 - 3), signDef.postHeight / 2, signDef.z),
			color = "BlueDark",
			material = Enum.Material.Metal,
			anchored = true,
		})
	end

	-- Board split into planks so it can break convincingly (all scoring parts share
	-- the sign id, the server only pays the bonus once).
	local plankHeight = signDef.boardHeight / signDef.plankRows
	local plankWidth = (signDef.boardWidth - 1) / 3
	local boardY = signDef.postHeight
	local signIndex = 0
	for row = 1, signDef.plankRows do
		for col = 1, 3 do
			signIndex += 1
			local plank = Build.Part({
				parent = signFolder,
				name = string.format("SignPlank_%02d", signIndex),
				size = Vector3.new(plankWidth - 0.4, plankHeight - 0.3, signDef.thickness),
				cframe = at(-signDef.boardWidth / 2 + plankWidth * (col - 0.5) + 0.5, boardY - plankHeight * (row - 1), signDef.z),
				color = if row <= 1 then "Yellow" else "White",
				material = Enum.Material.SmoothPlastic,
				anchored = true,
				collisionGroup = Config.Physics.PropCollisionGroup,
			})
			Build.TagProp(plank, "sign", string.format("sign_%02d", signIndex), laneIndex)
			plank:SetAttribute("HomeCFrame", plank.CFrame)
			plank:SetAttribute("Points", Config.Scoring.SignPoints)
		end
	end

	-- Face text plate (decor, welded to nothing: it is destroyed with the sign).
	local face = Build.Part({
		parent = signFolder,
		name = "SignFace",
		size = Vector3.new(signDef.boardWidth, signDef.boardHeight, 0.3),
		cframe = at(0, boardY - signDef.boardHeight / 2 + plankHeight / 2, signDef.z + signDef.thickness / 2 + 0.2),
		color = "Yellow",
		material = Enum.Material.SmoothPlastic,
		anchored = true,
		canCollide = false,
		canQuery = false,
		transparency = 1,
	})
	face:SetAttribute("SignFace", true)
	local surface = Build.TextSurface(face, signDef.title, Enum.NormalId.Back, "Black", "Yellow")
	surface.PixelsPerStud = 48
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.fromScale(1, 0.2)
	sub.Position = UDim2.fromScale(0, 0.82)
	sub.BackgroundTransparency = 1
	sub.Text = signDef.subtitle
	sub.TextScaled = true
	sub.Font = Enum.Font.FredokaOne
	sub.TextColor3 = Build.Color("Black")
	sub.Parent = surface
	face.Transparency = 0

	-- "Break me" hint arrow.
	local arrow = Build.Part({
		parent = signFolder,
		name = "SignArrow",
		size = Vector3.new(3, 1, 1),
		cframe = at(0, boardY + 4, signDef.z),
		color = "Red",
		material = Enum.Material.Neon,
		canCollide = false,
		canQuery = false,
	})
	Build.FloatingLabel(arrow, "1500 PTS\nIF YOU CAN", 5, "Red", 30)
	arrow:SetAttribute("Decor", true)

	return basinFolder
end

---------------------------------------------------------------------------
-- Public: build one whole lane
---------------------------------------------------------------------------
function Course.Build(parent: Instance, laneIndex: number, laneCFrame: CFrame)
	local lane = Instance.new("Model")
	lane.Name = "Lane_" .. laneIndex
	lane:SetAttribute("LaneIndex", laneIndex)
	lane:SetAttribute("Owner", "")

	local geometry = makeFolder(lane, "Geometry")
	local ground = makeFolder(geometry, "Ground")
	local deck = makeFolder(geometry, "ControlDeck")
	local crates = buildCrates(geometry, laneIndex)
	local pins = buildPins(geometry, laneIndex)
	local basin = buildBasin(geometry, laneIndex)

	buildGround(lane, ground)
	local launcher = buildLauncher(lane, deck)
	local upgradeBoard, bestBoard = buildBoards(deck, laneIndex)

	local props = makeFolder(lane, "Props")
	crates.Parent = props
	pins.Parent = props

	local effects = makeFolder(lane, "Effects")
	local debris = makeFolder(lane, "Debris")
	local dummies = makeFolder(lane, "Dummies")

	-- Operator spawn marker. A real SpawnLocation is deliberately NOT used: several
	-- enabled SpawnLocations would scatter players across other people's lanes. The
	-- server teleports each player's character onto this pad instead.
	local spawn = Build.Part({
		parent = lane,
		name = "OperatorSpawn",
		size = Vector3.new(6, 0.4, 6),
		cframe = at(L.OperatorPad.x, L.Deck.Raise + 0.6, L.OperatorPad.z),
		transparency = 1,
		canCollide = false,
		canQuery = false,
		castShadow = false,
	})
	spawn:SetAttribute("SpawnPad", true)

	-- Lane origin marker used by scripts (world position of lane-local (0,0,0)).
	local origin = Build.Part({
		parent = lane,
		name = "LaneOrigin",
		size = Vector3.new(0.2, 0.2, 0.2),
		cframe = CFrame.new(0, 0, 0),
		transparency = 1,
		canCollide = false,
		canQuery = false,
		castShadow = false,
	})
	origin:SetAttribute("LaneIndex", laneIndex)

	lane.PrimaryPart = origin
	lane.Parent = parent
	-- laneCFrame must be the world CFrame of lane-local (0,0,0), and the origin
	-- part is exactly there, so its world CFrame *is* the lane frame.
	lane:PivotTo(laneCFrame)

	-- Anything parented after PivotTo is in lane-local space, so the builders above
	-- run before the pivot. Guard in case a caller re-parents later: nothing else
	-- is added to the model by the server.
	lane:SetAttribute("Built", true)

	return {
		model = lane,
		geometry = geometry,
		props = props,
		crates = crates,
		pins = pins,
		basin = basin,
		launcher = launcher,
		upgradeBoard = upgradeBoard,
		bestBoard = bestBoard,
		effects = effects,
		debris = debris,
		dummies = dummies,
		spawn = spawn,
		origin = origin,
		laneIndex = laneIndex,
	}
end

-- Lane world frame: lane N sits at X = N * Spacing.
function Course.LaneCFrame(laneIndex: number): CFrame
	return CFrame.new((laneIndex - 1) * Config.Lane.Spacing, 0, 0)
end

return Course
