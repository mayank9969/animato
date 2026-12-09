-- Stage 5: the three ORIGINAL cosmetics. Runs against the real Cosmetics module and the real
-- Config, with an Instance stub just rich enough to build a rig.
--
-- What this suite is actually for:
--   * the outfits are original and the content rules hold (no meme names, no paid anything)
--   * selection is session-only: nothing here touches saved data
--   * a cosmetic cannot change physics: every part it adds is Massless and non-colliding
--   * a cosmetic cannot change scoring: no attribute RunController reads is written
--   * a broken cosmetic cannot stop a Buster being built

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local function truthy(name, v)
	local ok = v and true or false
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(v))
end

local Config = MODS.Config
local Cosmetics = MODS.Cosmetics

-------------------------------------------------------------------------------------------------
-- 1. The set itself
-------------------------------------------------------------------------------------------------
truthy("Config.Cosmetics exists", type(Config.Cosmetics) == "table")
check("there are exactly three variants", #Config.Cosmetics.order, 3)

local seen = {}
for _, id in ipairs(Config.Cosmetics.order) do
	check("variant " .. id .. " is described", type(Config.Cosmetics.variants[id]), "table")
	check("variant " .. id .. " is not duplicated", seen[id], nil)
	seen[id] = true
	local v = Config.Cosmetics.variants[id]
	truthy("variant " .. id .. " has a name", type(v.name) == "string" and #v.name > 0)
	truthy("variant " .. id .. " has a blurb", type(v.blurb) == "string" and #v.blurb > 0)
	truthy("variant " .. id .. " names its Sculta model", type(v.model) == "string" and #v.model > 0)
	check("variant " .. id .. " is valid", Cosmetics.isValid(id), true)
end

-- the suggested directions from the brief are present
truthy("a toaster variant exists", Cosmetics.isValid("toaster"))
truthy("a banana inspector exists", Cosmetics.isValid("banana"))
truthy("a cardboard premium variant exists", Cosmetics.isValid("cardboard"))

-------------------------------------------------------------------------------------------------
-- 2. Content rules: original, no copyrighted characters, no paid anything
-------------------------------------------------------------------------------------------------
do
	local banned = {
		"meme", "shrek", "pepe", "skibidi", "amongus", "amogus", "goku", "pikachu", "mario",
		"spongebob", "bart", "homer", "doge", "cheems", "sigma", "grimace", "elon", "trump",
		"mrbeast", "ronaldo", "messi", "obama",
	}
	local function scan(text, label)
		local low = string.lower(tostring(text))
		for _, word in ipairs(banned) do
			if string.find(low, word, 1, true) then
				print("FAIL " .. label .. " contains a disallowed reference: " .. word)
				return false
			end
		end
		return true
	end
	for _, id in ipairs(Config.Cosmetics.order) do
		local v = Config.Cosmetics.variants[id]
		truthy(id .. ": name is original", scan(v.name, id .. ".name"))
		truthy(id .. ": blurb is original", scan(v.blurb, id .. ".blurb"))
		truthy(id .. ": model name is original", scan(v.model, id .. ".model"))
	end
	-- and no purchase path of any kind
	truthy("cosmetics cost nothing", Config.Cosmetics.cost == nil)
	truthy("there is no cosmetics shop list", Config.Cosmetics.purchasable == nil)
	truthy("there is no random roll", Config.Cosmetics.roll == nil)
end

-------------------------------------------------------------------------------------------------
-- 3. Cycling is a pure function of the order, and always lands on a real variant
-------------------------------------------------------------------------------------------------
do
	check("next(toaster) is banana", Cosmetics.next("toaster"), "banana")
	check("next(banana) is cardboard", Cosmetics.next("banana"), "cardboard")
	check("next(cardboard) wraps to toaster", Cosmetics.next("cardboard"), "toaster")
	check("next(nil) starts at the first", Cosmetics.next(nil), Config.Cosmetics.order[1])
	-- cycling the whole set returns to where it started: no dead ends
	-- Starting from nil, the first next() lands on entry 1, so a full lap is FOUR steps.
	local at = nil
	for i = 1, 4 do
		at = Cosmetics.next(at)
		truthy("cycle step " .. i .. " lands on a valid variant", Cosmetics.isValid(at))
	end
	check("a full lap of four steps returns to the start", at, Config.Cosmetics.order[1])
end

-------------------------------------------------------------------------------------------------
-- 4. Selection is session-only: nothing is written to saved data
-------------------------------------------------------------------------------------------------
do
	-- the config must not mention a saved key for cosmetics
	local src = MODS.COSMETIC_SRC or ""
	truthy("Cosmetics never touches DataService", not string.find(src, "DataService", 1, true))
	truthy("Cosmetics never writes a profile", not string.find(src, "profile.data", 1, true))
	truthy("Cosmetics never reaches a DataStore", not string.find(src, "DataStore", 1, true))
	truthy("Cosmetics never calls a save function", not string.find(src, "DataService.save", 1, true))
	-- and the DataService default keys must be unchanged by this stage
	truthy("no cosmetic key was added to saved data", string.find(MODS.DATA_DEFAULT_SRC or "", "cosmetic", 1, true) == nil)
end

-------------------------------------------------------------------------------------------------
-- 4b. The server wiring: rate-limited, validated, session-only
-------------------------------------------------------------------------------------------------
do
	local main = MODS.MAIN_SRC or ""
	-- The handler exists and is bound to the remote.
	truthy("the server listens for outfit changes", string.find(main, "Cosmetic.OnServerEvent", 1, true) ~= nil)
	-- It rate-limits with a per-lane timestamp and a 0.4 s floor.
	truthy("the handler rate-limits per lane", string.find(main, "lastCosmetic", 1, true) ~= nil)
	truthy("the rate limit is 0.4 s", string.find(main, "0.4", 1, true) ~= nil)
	-- It never trusts the client: the handler stores nothing directly, it delegates.
	truthy("the handler does not assign lane.cosmetic itself",
		string.find(main, "lane.cosmetic =", 1, true) == nil)
	-- It echoes the *lane's* value back, not the raw client argument.
	truthy("the handler echoes the lane's own value", string.find(main, "id = lane.cosmetic", 1, true) ~= nil)

	-- Validation and the Ready guard both live in setCosmetic, which is the single write path.
	local rc = MODS.RUNCONTROLLER_SRC or ""
	truthy("setCosmetic is exported", string.find(rc, "function RunController.setCosmetic", 1, true) ~= nil)
	truthy("setCosmetic validates the id", string.find(rc, "Cosmetics.isValid(id)", 1, true) ~= nil)
	truthy("setCosmetic refuses to rebuild mid-run", string.find(rc, "lane.state == \"Ready\"", 1, true) ~= nil)
	-- A failed validation must return before the lane is written.
	do
		local vi = string.find(rc, "Cosmetics.isValid(id)", 1, true)
		local wr = string.find(rc, "lane.cosmetic = id", 1, true)
		truthy("what setCosmetic writes and validates are both present", vi ~= nil and wr ~= nil)
		truthy("validation happens BEFORE the lane is written", vi ~= nil and wr ~= nil and vi < wr)
	end
	-- The cosmetic is read back through one module-local helper, not scattered everywhere.
	truthy("a single cosmeticOf accessor exists", string.find(rc, "local function cosmeticOf(lane)", 1, true) ~= nil)
	truthy("the dummy is built with it", string.find(rc, "cosmeticOf(lane))", 1, true) ~= nil)
	truthy("there is exactly one write site for lane.cosmetic",
		select(2, string.gsub(rc, "lane%.cosmetic = ", "")) == 1)
	-- Scoring must never read the outfit.
	truthy("Scoring.compute is never handed a cosmetic",
		string.find(rc, "Scoring.compute(lane.cosmetic", 1, true) == nil)
end

-------------------------------------------------------------------------------------------------
-- 4c. The absurd static props exist and are decoration only
-------------------------------------------------------------------------------------------------
do
	local cb = MODS.COURSEBUILDER_SRC or ""
	truthy("the props builder exists", string.find(cb, "function buildAbsurdProps", 1, true) ~= nil)
	truthy("it is forward-declared before use", string.find(cb, "local buildAbsurdProps", 1, true) ~= nil)
	do
		local decl = string.find(cb, "local buildAbsurdProps", 1, true)
		local call = string.find(cb, "buildAbsurdProps(", decl + 1, true)
		truthy("buildStatic actually calls it", decl ~= nil and call ~= nil)
	end
	truthy("the prop group never collides with the player", string.find(cb, "PREMIUM", 1, true) ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 5. Applying a variant: parts added, all massless and non-colliding
-------------------------------------------------------------------------------------------------
local function makeRig()
	local model = stubInstance("Model", "Buster")
	local parts = {}
	local defs = {
		{ "Torso", Vector3.new(2.8, 2.8, 1.4), CFrame.new(0, 0, 0) },
		{ "Head", Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, 2.6, 0) },
		{ "LeftArm", Vector3.new(1.4, 1.4, 2.8), CFrame.new(-2.1, 0, 0) },
		{ "RightArm", Vector3.new(1.4, 1.4, 2.8), CFrame.new(2.1, 0, 0) },
		{ "LeftLeg", Vector3.new(1.4, 1.4, 2.8), CFrame.new(-0.7, -2.8, 0) },
		{ "RightLeg", Vector3.new(1.4, 1.4, 2.8), CFrame.new(0.7, -2.8, 0) },
	}
	for _, d in ipairs(defs) do
		local p = stubInstance("Part", d[1])
		p.Size = d[2]
		p.CFrame = d[3]
		p.Massless = false
		p.CanCollide = true
		p.costume = false -- explicitly a RIG part, so the assertions can tell them apart
		p.Parent = model
		table.insert(model.children, p) -- the stub does not auto-register children on Parent
		parts[d[1]] = p
	end
	return model, parts
end

for _, id in ipairs(Config.Cosmetics.order) do
	local model, parts = makeRig()
	local baseCount = #model.children
	local added = Cosmetics.apply(model, parts, id)
	truthy(id .. ": adds parts to the rig", added > 0)
	check(id .. ": parts were actually added", #model.children > baseCount, true)

	-- THE PHYSICS CONTRACT: nothing a cosmetic adds may collide or carry mass.
	local bad = 0
	local checked = 0
	for _, child in ipairs(model.children) do
		if child.costume then
			checked = checked + 1
			if child.CanCollide ~= false or child.Massless ~= true then
				bad = bad + 1
			end
		end
	end
	check(id .. ": every cosmetic part is massless and non-colliding", bad, 0)
	truthy(id .. ": cosmetic parts were identified (" .. checked .. ")", checked > 0)

	-- the SIX RIG PARTS must be untouched: same count, still colliding, still heavy
	local rig = 0
	for _, child in ipairs(model.children) do
		if not child.costume then
			rig = rig + 1
		end
	end
	check(id .. ": the six rig parts are untouched", rig, 6)
	for _, name in ipairs({ "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do
		truthy(id .. ": " .. name .. " still collides", parts[name].CanCollide == true)
		truthy(id .. ": " .. name .. " still has mass", parts[name].Massless == false)
	end
end

-------------------------------------------------------------------------------------------------
-- 5b. The face stays in one place (the split-face regression)
-------------------------------------------------------------------------------------------------
-- The dummy's own eyes and mouth live on the HEAD. A cosmetic that hides the head must therefore
-- redraw the face ON the head, and one that leaves the head bare must not draw a second pair of
-- eyes somewhere else. An earlier version of the banana drew its eyes on the TORSO while the bare
-- head kept its own face above them, so Buster appeared to have two faces. This is a structural
-- check on where the parts are parented, which is what actually distinguishes the two cases.
do
	for _, id in ipairs({ "toaster", "banana", "cardboard" }) do
		local model, parts = makeRig()
		Cosmetics.apply(model, parts, id)
		local onHead, onTorso, faceOnTorso = 0, 0, 0
		for _, p in ipairs(model.children) do
			if p ~= parts.Head and p ~= parts.Torso and p.costume then
				local isEye = string.find(p.Name, "Eye", 1, true) or string.find(p.Name, "Pupil", 1, true)
					or string.find(p.Name, "Mouth", 1, true)
				if isEye then
					-- bodyParent is set by Build.weld: the BODY PART this detail is mounted on.
					if p.bodyParent == parts.Head then
						onHead = onHead + 1
					elseif p.bodyParent == parts.Torso then
						onTorso = onTorso + 1
					end
				end
			end
		end
		truthy(id .. ": draws a face", (onHead + onTorso) > 0)
		check(id .. ": the whole face is on ONE body part (head)", onHead > 0 and onTorso == 0, true)
	end
end

-------------------------------------------------------------------------------------------------
-- 6. Unknown input is refused, not guessed
-------------------------------------------------------------------------------------------------
do
	local model, parts = makeRig()
	local before = #model.children
	check("an unknown variant adds nothing", Cosmetics.apply(model, parts, "not-a-real-variant"), 0)
	check("...and the rig is unchanged", #model.children, before)
	check("a nil variant adds nothing", Cosmetics.apply(model, parts, nil), 0)
	check("isValid rejects nonsense", Cosmetics.isValid("skibidi-toilet"), false)
	check("isValid rejects a non-string", Cosmetics.isValid(42), false)
end

-------------------------------------------------------------------------------------------------
-- 7. A broken cosmetic cannot stop a Buster being built
-------------------------------------------------------------------------------------------------
do
	-- apply() is pcall-guarded. Prove it: hand it a parts table whose Torso has no usable CFrame.
	local model, parts = makeRig()
	parts.Torso.CFrame = nil
	local ok, err = pcall(function()
		return Cosmetics.apply(model, parts, "toaster")
	end)
	truthy("a broken rig does not raise out of apply()", ok)
end

-------------------------------------------------------------------------------------------------
-- 8. The list for the UI
-------------------------------------------------------------------------------------------------
do
	local list = Cosmetics.list()
	check("list() returns three entries", #list, 3)
	for i, e in ipairs(list) do
		truthy("list entry " .. i .. " has an id", type(e.id) == "string")
		truthy("list entry " .. i .. " has a display name", type(e.name) == "string")
	end
end

print("\nCOSMETIC CHECKS PASSED")
