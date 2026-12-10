--!nocheck
-- Cosmetics.lua (ModuleScript)
--
-- Five original outfits, built procedurally on the existing six-part rig.
--
-- Hard rules, enforced here rather than trusted:
--   * every part is Massless, CanCollide false and welded to a rig part, so the outfit cannot
--     change the physics of a launch. The rig's own parts, their sizes and their welds are never
--     touched.
--   * nothing here can change scoring: no part is added to the scoring path, no attribute that
--     RunController reads is written.
--   * no persistence. The chosen variant is a per-session value, so there is nothing to migrate
--     and no way to gate anything behind saved data.
--
-- The sculpted versions are Sculta models (art/sculta/out/buster-<variant>.glb). Until those are
-- imported into Studio and their MeshIds registered in Config.Visual.cosmetics, these procedural
-- parts are what you see - the outfits exist either way.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))

local Build = require(script.Parent.Build)

local Cosmetics = {}

local C = Build.Colors

local function variantOf(id)
	local cos = Config.Cosmetics
	if not cos or cos.enabled ~= true then
		return nil
	end
	if type(id) ~= "string" then
		return nil
	end
	return cos.variants[id]
end

function Cosmetics.isValid(id)
	return variantOf(id) ~= nil
end

function Cosmetics.list()
	local out = {}
	local cos = Config.Cosmetics
	if not cos or cos.enabled ~= true then
		return out
	end
	for _, id in ipairs(cos.order or {}) do
		local v = cos.variants[id]
		if v then
			out[#out + 1] = { id = id, name = v.name, blurb = v.blurb }
		end
	end
	return out
end

--- The next variant in the cycle. Used by the "next outfit" button, so the client never has to
--- know the order.
function Cosmetics.next(id)
	local cos = Config.Cosmetics
	if not cos or cos.enabled ~= true then
		return nil
	end
	local order = cos.order or {}
	local at = nil
	for i, v in ipairs(order) do
		if v == id then
			at = i
			break
		end
	end
	if not at then
		return order[1]
	end
	return order[(at % #order) + 1]
end

--- Add one detail part to the rig. Massless + non-colliding + welded, always.
local function add(parts, model, name, size, rel, color, parentName, shape, material)
	local parent = parts[parentName or "Torso"]
	if not parent then
		return nil
	end
	local extra = Build.decor({ Massless = true, CollisionGroup = "Dummy", CanCollide = false })
	local p
	-- `rel` is an offset in the PARENT part's local space, so a detail follows the limb it is on.
	local cf = parent.CFrame * rel
	if shape == "ball" then
		p = Build.ball(model, name, size.X, cf, color, material or Enum.Material.SmoothPlastic, extra)
	elseif shape == "cyl" then
		p = Build.part(model, name, size, cf, color, material or Enum.Material.SmoothPlastic, extra)
		p.Shape = Enum.PartType.Cylinder
	else
		p = Build.part(model, name, size, cf, color, material or Enum.Material.SmoothPlastic, extra)
	end
	Build.weld(parent, p)
	return p
end

-------------------------------------------------------------------------------------------------
-- TOAST-1: a chrome toaster for a head.
-------------------------------------------------------------------------------------------------
local function buildToaster(parts, model, v)
	local chrome = v.primary
	local toast = v.accent
	-- the toaster body sits where the head is, and is slightly bigger than it
	local head = parts.Head
	if not head then
		return
	end
	add(parts, model, "ToasterBody", Vector3.new(3.0, 2.6, 3.0), CFrame.new(0, 0.15, 0), chrome, "Head", nil, Enum.Material.Metal)
	-- the head sphere is gone behind that, so draw the face ON the toaster's front instead:
	-- Roblox front is -Z, so the face is at negative Z
	add(parts, model, "ToasterEyeL", Vector3.new(0.62, 0.62, 0.2), CFrame.new(-0.62, 0.45, -1.55), C.White, "Head")
	add(parts, model, "ToasterEyeR", Vector3.new(0.62, 0.62, 0.2), CFrame.new(0.62, 0.45, -1.55), C.White, "Head")
	add(parts, model, "ToasterPupilL", Vector3.new(0.26, 0.26, 0.24), CFrame.new(-0.62, 0.45, -1.62), C.Black, "Head")
	add(parts, model, "ToasterPupilR", Vector3.new(0.26, 0.26, 0.24), CFrame.new(0.62, 0.45, -1.62), C.Black, "Head")
	add(parts, model, "ToasterMouth", Vector3.new(0.9, 0.2, 0.2), CFrame.new(0, -0.35, -1.56), C.Black, "Head")
	-- two bread slots and a slice of toast
	add(parts, model, "ToasterSlotL", Vector3.new(1.0, 0.16, 1.8), CFrame.new(-0.7, 1.32, 0), C.Black, "Head")
	add(parts, model, "ToasterSlotR", Vector3.new(1.0, 0.16, 1.8), CFrame.new(0.7, 1.32, 0), C.Black, "Head")
	add(parts, model, "Toast", Vector3.new(1.1, 1.4, 1.7), CFrame.new(-0.7, 1.95, 0), toast, "Head")
	add(parts, model, "ToastCrust", Vector3.new(1.16, 0.2, 1.76), CFrame.new(-0.7, 2.62, 0), C.Black, "Head")
	-- side lever and dial
	add(parts, model, "ToasterLever", Vector3.new(0.2, 0.9, 0.22), CFrame.new(-1.56, 0.35, 0), C.Black, "Head")
	add(parts, model, "ToasterKnob", Vector3.new(0.5, 0.5, 0.22), CFrame.new(-1.56, -0.05, 0), C.White, "Head")
	add(parts, model, "ToasterDial", Vector3.new(0.55, 0.55, 0.2), CFrame.new(1.56, 0.35, 0), C.White, "Head")
end

-------------------------------------------------------------------------------------------------
-- INSP. BANANA: a banana suit with a hard hat and a clipboard.
-------------------------------------------------------------------------------------------------
local function buildBanana(parts, model, v)
	local peel = v.primary
	local hat = v.accent
	-- three body lobes make a banana silhouette; the torso is inside them
	add(parts, model, "PeelMid", Vector3.new(3.4, 3.4, 3.2), CFrame.new(0, 0, 0), peel, "Torso", "ball")
	add(parts, model, "PeelTop", Vector3.new(2.8, 2.8, 2.6), CFrame.new(0, 1.5, 0.1), peel, "Torso", "ball")
	add(parts, model, "PeelLow", Vector3.new(3.0, 3.0, 2.8), CFrame.new(0, -1.6, 0), peel, "Torso", "ball")
	-- a collar closes the neck, so the suit reads as a costume rather than a bib
	add(parts, model, "PeelCollar", Vector3.new(2.2, 2.2, 1.2), CFrame.new(0, 1.55, 0), peel, "Torso", "ball")
	-- the stalk, sticking out of the peel on the shoulder line
	add(parts, model, "Stalk", Vector3.new(0.5, 0.5, 0.9), CFrame.new(0.9, 1.9, 0.2), Color3.fromRGB(107, 71, 26), "Torso", "cyl")
	-- THE FACE GOES ON THE HEAD. An earlier version put these on the Torso, which left the dummy's
	-- own eyes and mouth showing on the bare head ABOVE a second pair of eyes on the belly: one
	-- face split across two body parts. These sit on the head, at the same offsets the default
	-- face uses (eyes y+0.25, mouth y-0.35), and just proud of the head's front face at z=-1.2.
	add(parts, model, "BananaEyeL", Vector3.new(0.66, 0.66, 0.2), CFrame.new(-0.55, 0.25, -1.27), C.White, "Head")
	add(parts, model, "BananaEyeR", Vector3.new(0.66, 0.66, 0.2), CFrame.new(0.55, 0.25, -1.27), C.White, "Head")
	add(parts, model, "BananaPupilL", Vector3.new(0.28, 0.28, 0.24), CFrame.new(-0.55, 0.25, -1.33), C.Black, "Head")
	add(parts, model, "BananaPupilR", Vector3.new(0.28, 0.28, 0.24), CFrame.new(0.55, 0.25, -1.33), C.Black, "Head")
	add(parts, model, "BananaMouth", Vector3.new(1.1, 0.2, 0.2), CFrame.new(0, -0.35, -1.27), C.Black, "Head")
	-- hard hat on the real head
	add(parts, model, "SafetyHat", Vector3.new(1.9, 0.7, 1.9), CFrame.new(0, 1.15, 0), hat, "Head")
	add(parts, model, "SafetyBrim", Vector3.new(2.6, 0.2, 2.6), CFrame.new(0, 0.82, -0.15), hat, "Head")
	-- clipboard, held out to one side
	add(parts, model, "Clipboard", Vector3.new(0.16, 1.5, 1.1), CFrame.new(2.9, 0, 0.4), C.White, "RightArm")
	add(parts, model, "ClipboardNotes", Vector3.new(0.1, 1.0, 0.7), CFrame.new(3.0, 0, 0.4), C.Black, "RightArm")
end

-------------------------------------------------------------------------------------------------
-- PREMIUM TECH: a cardboard exo-suit with a hand-drawn sticker.
-------------------------------------------------------------------------------------------------
local function buildCardboard(parts, model, v)
	local card = v.primary
	local sticker = v.accent
	-- chest plate, proud of the torso front (-Z)
	add(parts, model, "ChestPlate", Vector3.new(3.4, 3.2, 0.3), CFrame.new(0, 0, -1.72), card, "Torso")
	add(parts, model, "Sticker", Vector3.new(1.7, 0.7, 0.12), CFrame.new(-0.1, 0.5, -1.90), sticker, "Torso")
	add(parts, model, "StickerBarA", Vector3.new(1.2, 0.14, 0.1), CFrame.new(-0.1, 0.62, -1.97), C.White, "Torso")
	add(parts, model, "StickerBarB", Vector3.new(0.9, 0.14, 0.1), CFrame.new(-0.1, 0.40, -1.97), C.White, "Torso")
	-- corrugation ribs
	for i = 1, 4 do
		add(parts, model, "Rib" .. i, Vector3.new(3.2, 0.1, 0.08), CFrame.new(0, -1.4 + (i - 1) * 0.55, -1.90), Color3.fromRGB(150, 112, 68), "Torso")
	end
	-- shoulder caps
	add(parts, model, "PadL", Vector3.new(1.6, 0.35, 1.6), CFrame.new(0, 0.95, 0), card, "LeftArm")
	add(parts, model, "PadR", Vector3.new(1.6, 0.35, 1.6), CFrame.new(0, 0.95, 0), card, "RightArm")
	-- a box helmet, deliberately too big
	add(parts, model, "Helmet", Vector3.new(3.0, 2.7, 2.8), CFrame.new(0, 0.2, 0), card, "Head")
	add(parts, model, "HelmetEyeL", Vector3.new(0.62, 0.62, 0.2), CFrame.new(-0.6, 0.35, -1.48), C.Black, "Head")
	add(parts, model, "HelmetEyeR", Vector3.new(0.62, 0.62, 0.2), CFrame.new(0.6, 0.35, -1.48), C.Black, "Head")
	add(parts, model, "HelmetVent", Vector3.new(0.9, 0.24, 0.2), CFrame.new(0, -0.45, -1.48), C.Black, "Head")
	-- antenna: a straw and a beacon
	add(parts, model, "Antenna", Vector3.new(0.14, 0.14, 1.5), CFrame.new(0.85, 1.9, 0), Color3.fromRGB(222, 200, 140), "Head", "cyl")
	add(parts, model, "Beacon", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0.85, 2.7, 0), sticker, "Head", "ball")
end

local function buildCampScout(parts, model, v)
	add(parts, model, "ScoutVest", Vector3.new(3.2, 3.4, 2.8), CFrame.new(0, 0, 0), v.primary, "Torso", "ball")
	add(parts, model, "ScoutBadge", Vector3.new(0.8, 0.8, 0.2), CFrame.new(0.65, 0.45, -1.52), v.accent, "Torso", "ball")
	add(parts, model, "ScoutCap", Vector3.new(2.4, 0.5, 2.2), CFrame.new(0, 0.92, 0), v.accent, "Head")
	add(parts, model, "ScoutBrim", Vector3.new(2.6, 0.16, 1.1), CFrame.new(0, 0.7, -0.68), v.accent, "Head")
end

local function buildEggBuddy(parts, model, v)
	add(parts, model, "EggShell", Vector3.new(3.3, 4.1, 3.0), CFrame.new(0, -0.1, 0), v.primary, "Torso", "ball")
	add(parts, model, "EggShellStripe", Vector3.new(3.12, 0.28, 2.9), CFrame.new(0, 0.1, -0.08), v.accent, "Torso")
	add(parts, model, "EggShellTop", Vector3.new(2.6, 2.3, 2.6), CFrame.new(0, 1.35, 0), v.primary, "Torso", "ball")
	add(parts, model, "EggBuddyEyeL", Vector3.new(0.3, 0.3, 0.12), CFrame.new(-0.28, 0.2, -1.25), C.Black, "Head", "ball")
	add(parts, model, "EggBuddyEyeR", Vector3.new(0.3, 0.3, 0.12), CFrame.new(0.28, 0.2, -1.25), C.Black, "Head", "ball")
end

local BUILDERS = {
	toaster = buildToaster,
	banana = buildBanana,
	cardboard = buildCardboard,
	campScout = buildCampScout,
	eggBuddy = buildEggBuddy,
}

--- Dress a rig in a variant. Safe to call with an unknown or nil id (does nothing).
--- Returns the number of parts added, which is all the caller needs to know.
function Cosmetics.apply(model, parts, id)
	local v = variantOf(id)
	local builder = v and BUILDERS[id]
	if not builder or not model or not parts then
		return 0
	end
	-- Snapshot the parts BEFORE building, so "what this cosmetic added" is answered by IDENTITY.
	-- (An earlier version matched part NAMES against a list of prefixes, which silently missed any
	-- part whose name was not on the list - the interesting failure mode being a part that collides
	-- and is not caught by the safety pass.)
	local before = {}
	for name, p in pairs(parts) do
		before[p] = name
	end

	-- pcall: a cosmetic is presentation. It must never be able to stop a Buster being built.
	local ok, err = pcall(builder, parts, model, v)
	if not ok then
		warn("[CrashLab] cosmetic " .. tostring(id) .. " failed to build: " .. tostring(err))
		return 0
	end

	-- Belt and braces: every part this builder added is forced massless and non-colliding, and the
	-- count is derived from that same set. Nothing about the rig itself is touched.
	local added = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and before[d] == nil then
			added = added + 1
			pcall(function()
				d.CanCollide = false
				d.Massless = true
			end)
		end
	end
	return added
end

return Cosmetics
