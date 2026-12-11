-- BOOT HARNESS
--
-- Executes the REAL client script against a Roblox-ish environment and reports what it reached.
-- The important design choice: members are served from the pinned API index, not from a stub that
-- answers everything. Asking for a member Roblox does not have raises, so an invented API cannot
-- quietly pass here -- which is precisely how UserInputService.TouchCancelled shipped.
--
-- This file is compiled INTO the suite by tools/run-scoring-tests.mjs, which substitutes:
--   __API_INDEX__       the JSON from tools/roblox-api-index.json
--   __CLIENT_SOURCE__   the text of init.client.lua
--   __UI_SOURCE__       the text of UI.lua (only scanned, not executed)

local API = __API_INDEX__
local CLIENT_SOURCE = __CLIENT_SOURCE__
local UI_SOURCE = __UI_SOURCE__

local env = {}

-- Injected by the runner: every client module's real source, and the order to load them in.
env.MODULE_SOURCES = MODULE_SOURCES
env.MODULE_ORDER = MODULE_ORDER
env.loadedModules = {}

-------------------------------------------------------------------------------------------------
-- Faithful member lookup
-------------------------------------------------------------------------------------------------
local serviceMembers = {}
for svc, members in pairs(API.services) do
	serviceMembers[svc] = {}
	for _, m in ipairs(members) do
		serviceMembers[svc][m] = true
	end
end

--- Does `member` exist on the given service, per the API dump?
local function hasMember(svc, member)
	local set = serviceMembers[svc]
	return set ~= nil and set[member] == true
end

-------------------------------------------------------------------------------------------------
-- Per-run state
-------------------------------------------------------------------------------------------------
local S

local function freshState()
	return {
		fired = {}, -- remote name -> count
		subscribed = {},
		heartbeats = 0,
		zoneHeartbeats = 0,
		inputBegan = false,
		inputEnded = false,
		hooks = {}, -- event name -> callback
		opts = {},
		warnings = {},
		zoneBound = false,
		connections = {},
	}
end

local function inc(tbl, k)
	tbl[k] = (tbl[k] or 0) + 1
end

-- A signal object: remembers its callbacks so the harness can fire them, and refuses to connect a
-- non-function exactly as Roblox does ("Passed value is not a function").
local function newSignal(name, onConnect)
	local sig = { name = name, callbacks = {} }
	function sig:Connect(fn)
		if type(fn) ~= "function" then
			error('Attempt to connect failed: Passed value is not a function', 2)
		end
		table.insert(self.callbacks, fn)
		if onConnect then
			onConnect(fn)
		end
		return {
			Disconnect = function()
				self.connected = false
			end,
			connected = true,
		}
	end
	function sig:Fire(...)
		for _, fn in ipairs(self.callbacks) do
			fn(...)
		end
	end
	return sig
end

-------------------------------------------------------------------------------------------------
-- Instance scaffolding (enough for the client to build its HUD and find its lane)
-------------------------------------------------------------------------------------------------
local function newInstance(class, name)
	local inst = {
		ClassName = class,
		Name = name or class,
		children = {},
		attributes = {},
		Parent = nil,
		Visible = true,
		Enabled = true,
	}
	function inst:IsA(c)
		return self.ClassName == c
			or (c == "BasePart" and (self.ClassName == "Part" or self.ClassName == "SpawnLocation"))
			or (c == "GuiObject" and self.ClassName == "TextLabel")
	end
	function inst:FindFirstChild(n)
		for _, c in ipairs(self.children) do
			if c.Name == n then
				return c
			end
		end
		return nil
	end
	function inst:WaitForChild(n)
		return self:FindFirstChild(n)
	end
	function inst:FindFirstChildOfClass(c)
		for _, ch in ipairs(self.children) do
			if ch.ClassName == c then
				return ch
			end
		end
		return nil
	end
	function inst:GetChildren()
		return self.children
	end
	function inst:GetDescendants()
		local out = {}
		for _, c in ipairs(self.children) do
			table.insert(out, c)
			for _, d in ipairs(c:GetDescendants()) do
				table.insert(out, d)
			end
		end
		return out
	end
	function inst:Destroy()
		self.destroyed = true
		self.Parent = nil
	end
	function inst:SetAttribute(k, v)
		self.attributes[k] = v
	end
	function inst:GetAttribute(k)
		return self.attributes[k]
	end
	function inst:GetAttributeChangedSignal(k)
		self._attributeSignals = self._attributeSignals or {}
		self._attributeSignals[k] = self._attributeSignals[k] or newSignal(self.Name .. ".Attribute." .. k)
		return self._attributeSignals[k]
	end
	function inst:GetFullName()
		return self.Name
	end
	function inst:Clone()
		return newInstance(self.ClassName, self.Name)
	end
	function inst:GetPropertyChangedSignal(prop)
		-- Properties are served from the API index so an invented property raises here too.
		local cls = API.classes[self.ClassName]
		local known = cls ~= nil
		if known then
			local found = false
			for _, m in ipairs(cls) do
				if m == prop then
					found = true
					break
				end
			end
			if not found then
				error(("'%s' is not a valid member of %s"):format(prop, self.ClassName), 2)
			end
		end
		local sig = newSignal(prop)
		S.hooks[prop] = sig
		return sig
	end
	-- gui-ish behaviour used by UI.lua
	function inst:GetRelativePoint()
		return 0, 0
	end
	-- Standard Instance events the game connects to. In the REAL engine these exist on every
	-- Instance, so modelling them is faithful rather than permissive; anything the game invents
	-- beyond this set still fails below.
	for _, evName in ipairs({ "Activated", "MouseButton1Click", "InputBegan", "InputEnded", "Destroying", "Touched", "Changed", "AncestryChanged" }) do
		local sig = newSignal(evName)
		inst[evName] = sig
	end
	-- A property write that the API says does not exist should fail like Roblox. Instance instances
	-- are open tables here, so only GetPropertyChangedSignal needs the closed-set check (done above).
	return inst
end

local function cf(x, y, z)
	local c = { X = x or 0, Y = y or 0, Z = z or 0 }
	c.__index = c
	function c:PointToObjectSpace(v)
		return { X = (v.X or 0) - self.X, Y = (v.Y or 0) - self.Y, Z = (v.Z or 0) - self.Z }
	end
	function c:__tostring()
		return "cf"
	end
	return setmetatable(c, {
		__mul = function(a, b)
			return cf(a.X + (b.X or 0), a.Y + (b.Y or 0), a.Z + (b.Z or 0))
		end,
	})
end

local function buildEnvironment(opts)
	local e = {}
	e.opts = opts or {}

	-- ---- ReplicatedStorage.CrashLab remotes -----------------------------------------------------
	local remotes = {}
	local REGISTRY = {
		"State",
		"PlayerState",
		"RunEvent",
		"Launch",
		"Reset",
		"Buy",
		"ClientReady",
		"Cosmetic", "HatchPet", "HatchResult", "EquipPet", "TrainSpeed", "StartIncubation", "CollectHatchery", "ExpeditionEvent",
		"SetPower",
	}
	local remoteFolder = newInstance("Folder", "CrashLab")
	for _, n in ipairs(REGISTRY) do
		local r = newInstance("RemoteEvent", n)
		function r:FireServer(...)
			inc(S.fired, n)
			S.lastFire = { name = n, args = { ... } }
		end
		function r:OnClientEvent() -- a signal; assigned below
		end
		remotes[n] = r
		table.insert(remoteFolder.children, r)
	end
	-- turn OnClientEvent into a real signal
	for _, n in ipairs(REGISTRY) do
		local r = remotes[n]
		local sig = newSignal(n .. ".OnClientEvent")
		r.OnClientEvent = sig
		function r:OnClientEvent()
			return sig
		end
	end
	-- RemoteFunction-less design; the client only uses events.

	-- ---- lane, with the required hierarchy ------------------------------------------------------
	local lanesFolder = newInstance("Folder", "CrashLabLanes")
	local lane = newInstance("Folder", "Lane1")
	local static = newInstance("Folder", "Static")
	local deck = newInstance("Folder", "ControlDeck")
	local zone = newInstance("Part", "LauncherZone")
	zone.Size = { X = 12, Y = 2, Z = 12 }
	zone.CFrame = cf(0, 2, 0)
	zone.Position = { X = 0, Y = 2, Z = 0 }
	if opts.zone ~= "missing" then
		table.insert(deck.children, zone)
	end
	table.insert(static.children, deck)
	table.insert(lane.children, static)
	local dummy = newInstance("Model", "Dummy")
	table.insert(lane.children, dummy)
	table.insert(lanesFolder.children, lane)

	-- ---- workspace ------------------------------------------------------------------------------
	local ws = newInstance("Workspace", "Workspace")
	table.insert(ws.children, lanesFolder)
	local camera = newInstance("Camera", "Camera")
	camera.ViewportSize = { X = 1280, Y = 720 }
	camera.FieldOfView = 70
	camera.CameraType = "Custom"
	camera.CFrame = cf(0, 10, 20)
	ws.CurrentCamera = camera
	ws.Gravity = 196
	env.setViewportSize = function(width, height)
		camera.ViewportSize = { X = width, Y = height }
	end

	-- ---- services, validated against the API index ----------------------------------------------
	local function guardedService(name, extra)
		local svc = {}
		local members = serviceMembers[name] or {}
		local function makeEvent(member)
			local sig = newSignal(name .. "." .. member)
			if member == "Heartbeat" then
				sig.Connect = function(self, fn)
					if type(fn) ~= "function" then
						error("Attempt to connect failed: Passed value is not a function", 2)
					end
					S.heartbeats = S.heartbeats + 1
					-- Identify the launcher watcher by its callback: watchZone binds a function named
					-- `refresh` from inside a function that calls findZone. A traceback is the only
					-- reliable way to tell the three Heartbeats apart, since all three are anonymous
					-- closures.
					local tb = debug and debug.traceback and debug.traceback("", 2) or ""
					if string.find(tb, "watchZone", 1, true) then
						S.zoneWatcherBound = true
					end
					if string.find(tb, "musicStep", 1, true) then
						S.musicTicked = true
					end
					table.insert(self.callbacks, fn)
					return { Disconnect = function() end }
				end
			elseif member == "InputBegan" then
				sig.Connect = function(self, fn)
					if type(fn) ~= "function" then
						error("Attempt to connect failed: Passed value is not a function", 2)
					end
					S.inputBegan = true
					table.insert(self.callbacks, fn)
					return { Disconnect = function() end }
				end
			elseif member == "InputEnded" then
				sig.Connect = function(self, fn)
					if type(fn) ~= "function" then
						error("Attempt to connect failed: Passed value is not a function", 2)
					end
					S.inputEnded = true
					table.insert(self.callbacks, fn)
					S.inputEndedCallbacks = S.inputEndedCallbacks or {}
					table.insert(S.inputEndedCallbacks, fn)
					return { Disconnect = function() end }
				end
			elseif member == "WindowFocusReleased" then
				sig.Connect = function(self, fn)
					if type(fn) ~= "function" then
						error("Attempt to connect failed: Passed value is not a function", 2)
					end
					S.focusRelease = true
					table.insert(self.callbacks, fn)
					return { Disconnect = function() end }
				end
			end
			return sig
		end

		return setmetatable(svc, {
			__index = function(_, k)
				if extra and extra[k] ~= nil then
					return extra[k]
				end
				if members[k] then
					-- It is a real member. Make it behave like an event if it is one, else like a
					-- property/function placeholder. Which one is not important here: the check is
					-- that the NAME exists.
					return makeEvent(k)
				end
				-- Not in the API. This is the line that reproduces the Studio error.
				error(("%s is not a valid member of %s"):format(tostring(k), name), 2)
			end,
		})
	end

	local uis = guardedService("UserInputService", {
		TouchEnabled = true,
		KeyboardEnabled = not (opts and opts.touchOnly == true),
		MouseEnabled = true,
		GamepadEnabled = false,
		GetFocusedTextBox = function()
			return nil
		end,
		GetKeysPressed = function()
			return {}
		end,
		GetMouseButtonsPressed = function()
			return {}
		end,
	})
	env.userInputService = uis

	local guiService = guardedService("GuiService", {
		TopbarInset = { Min = { X = 0, Y = 58 } },
		GetGuiInset = function()
			return { X = 0, Y = 58 }, { X = 0, Y = 0 }
		end,
	})

	local runService = guardedService("RunService", {
		IsStudio = function() return false end,
		IsRunning = function() return false end,
	})
	local lighting = guardedService("Lighting", {})
	local debris = guardedService("Debris", {
		AddItem = function() end,
	})
	local soundService = guardedService("SoundService", {
		FindFirstChildOfClass = function()
			return nil
		end,
		PlayLocalSound = function() end,
	})
	local tween = guardedService("TweenService", {
		Create = function()
			return {
				Play = function() end,
				Cancel = function() end,
				Completed = newSignal("tween"),
			}
		end,
	})
	local contextAction = guardedService("ContextActionService", {
		BindAction = function()
			return true
		end,
		UnbindAction = function() end,
	})
	local players
	players = guardedService("Players", {
		GetPlayers = function() return players.LocalPlayer and { players.LocalPlayer } or {} end,
	})
	local replicated = guardedService("ReplicatedStorage", {
		WaitForChild = function(_, n)
			if n == "CrashLab" then
				return remoteFolder
			end
			return newInstance("Folder", n)
		end,
		FindFirstChild = function(_, n)
			if n == "CrashLab" then
				return remoteFolder
			end
			return nil
		end,
		CrashLab = remoteFolder,
	})

	local player = newInstance("Player", "Tester")
	player.UserId = 1
	-- The client resolves its lane from the LaneIndex attribute the server sets (or from a snapshot
	-- it has not received yet). Without this the launcher zone cannot be found, and the watcher --
	-- correctly -- never binds.
	player:SetAttribute("LaneIndex", 1)
	player.Character = nil
	player.CameraMode = "Classic"
	-- NOTE: do NOT override GetAttribute here. An earlier version did, returning nil, which
	-- shadowed the real attribute table and made findLaneFolder() fail -- the suite then reported
	-- a dead launcher watcher that did not exist in the game.
	local charAdded = newSignal("CharacterAdded")
	player.CharacterAdded = charAdded
	function player:WaitForChild(n)
		return nil
	end
	players.LocalPlayer = player

	-- ---- globals ---------------------------------------------------------------------------------
	e.globals = {
		game = {
			GetService = function(_, n)
				if n == "UserInputService" then
					return uis
				elseif n == "GuiService" then
					return guiService
				elseif n == "ProximityPromptService" then
					return { PromptTriggered = { Connect = function() return { Disconnect = function() end } end } }
				elseif n == "RunService" then
					return runService
				elseif n == "Lighting" then
					return lighting
				elseif n == "TweenService" then
					return tween
				elseif n == "Players" then
					return players
				elseif n == "ReplicatedStorage" then
					return replicated
				elseif n == "Debris" then
					return debris
				elseif n == "SoundService" then
					return soundService
				elseif n == "ContextActionService" then
					return contextAction
				end
				return {}
			end,
			FindService = function()
				return nil
			end,
			PlaceId = 0,
		},
		workspace = ws,
		Instance = { new = newInstance },
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
			new = function(r, g, b)
				return { r, g, b }
			end,
			fromHSV = function()
				return { 0, 0, 0 }
			end,
		},
		Vector2 = {
			new = function(x, y)
				return { X = x or 0, Y = y or 0 }
			end,
		},
		Vector3 = {
			new = function(x, y, z)
				return { X = x or 0, Y = y or 0, Z = z or 0 }
			end,
			zero = { X = 0, Y = 0, Z = 0 },
		},
		CFrame = {
			new = cf,
			Angles = function()
				return cf()
			end,
			fromEulerAnglesXYZ = function()
				return cf()
			end,
			lookAt = function()
				return cf()
			end,
		},
		UDim = {
			new = function(s, o)
				return { Scale = s, Offset = o }
			end,
		},
		UDim2 = {
			new = function(xs, xo, ys, yo)
				return { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } }
			end,
			fromOffset = function(x, y)
				return { X = { Scale = 0, Offset = x }, Y = { Scale = 0, Offset = y } }
			end,
			fromScale = function(x, y)
				return { X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } }
			end,
		},
		Rect = {
			new = function(x, y, w, h)
				return { X = x, Y = y, Width = w, Height = h }
			end,
		},
		TweenInfo = {
			new = function()
				return {}
			end,
		},
		NumberRange = {
			new = function(a, b)
				return { Min = a, Max = b or a }
			end,
		},
		NumberSequence = {
			new = function()
				return {}
			end,
		},
		ColorSequence = {
			new = function()
				return {}
			end,
		},
		PhysicalProperties = {
			new = function()
				return {}
			end,
		},
		Font = {
			new = function()
				return {}
			end,
			FromEnum = function(x)
				return x
			end,
		},
		Enum = setmetatable({}, {
			__index = function(_, enumName)
				local items = API.enums[enumName]
				if not items then
					error(("Enum.%s is not a valid Enum"):format(tostring(enumName)), 2)
				end
				return setmetatable({}, {
					__index = function(_, item)
						for _, v in ipairs(items) do
							if v == item then
								return enumName .. "." .. item
							end
						end
						error(("Enum.%s.%s is not a valid member"):format(enumName, tostring(item)), 2)
					end,
				})
			end,
		}),
		task = {
			delay = function(_, f, ...)
				if f then
					f(...)
				end
			end,
			defer = function(f, ...)
				if f then
					f(...)
				end
			end,
			spawn = function(f, ...)
				if f then
					f(...)
				end
			end,
			wait = function() end,
		},
		typeof = function(v)
			return type(v)
		end,
		tick = function()
			return os.clock()
		end,
		wait = function() end,
		warn = function(...)
			table.insert(S.warnings, table.concat({ ... }, " "))
		end,
		require = function(x)
			return x
		end,
	}

	-- ---- modules the client requires ------------------------------------------------------------
	e.modules = {}
	return e
end

-------------------------------------------------------------------------------------------------
-- Run the real client
-------------------------------------------------------------------------------------------------
--- Load a module source as a chunk with the given environment, caching the result.
--- Modules are loaded lazily and once, exactly as Roblox requires a ModuleScript once.
function env.loadModules(e)
	local loaded = {}
	local loading = {}

	local function loadModule(name)
		if loaded[name] then
			return loaded[name]
		end
		if loading[name] then
			error("cyclic require: " .. name)
		end
		local src = env.MODULE_SOURCES and env.MODULE_SOURCES[name]
		if not src then
			error("boot harness has no source for module '" .. name .. "'")
		end
		loading[name] = true
		local factory, err = loadstring("return function(__env)\n" .. src .. "\nend", "@" .. name .. ".lua")
		if not factory then
			error("syntax error in " .. name .. ": " .. tostring(err))
		end
		local chunk = factory()
		setfenv(chunk, e.moduleEnv)
		local value = chunk()
		loading[name] = nil
		-- A Roblox module returns exactly one value.
		loaded[name] = value
		return value
	end

	e.requireModule = loadModule
	return loaded
end

function env.run(opts)
	opts = opts or {}
	S = freshState()
	S.opts = opts
	local e = buildEnvironment(opts)

	-- Run the real client source as a chunk with OUR environment as its global table.
	--
	-- The Luau CLI ships a READONLY _G, so installing globals by assignment into _G is not possible
	-- (and would be wrong anyway: it would leak between runs). Instead the source is wrapped in a
	-- function whose first argument is the environment table, and every global the client reads is
	-- resolved through it via a metatable. That keeps each run isolated, which matters because the
	-- suite runs the client several times with different failures injected.
	local wrapper = "return function(__env)\n" .. CLIENT_SOURCE .. "\nend"
	local factory, compileErr = loadstring(wrapper, "@init.client.lua")
	if not factory then
		return { ok = false, error = "syntax error: " .. tostring(compileErr) }
	end
	local chunk = factory()

	-- Globals resolved from our environment, falling back to the real ones for anything the game
	-- does not define (math, string, table, pairs, pcall, ...).
	-- `script` is per-chunk: the CLIENT sees a LocalScript whose Parent exposes the sibling modules
	-- by name, and a MODULE sees itself, which is what `script.Parent.PowerSlider` requires.
	local function makeEnv(getScript)
		return setmetatable({}, {
			__index = function(_, k)
				if k == "script" then
					return getScript()
				end
				if k == "require" and e.moduleRequire then
					return e.moduleRequire
				end
				local v = e.globals[k]
				if v ~= nil then
					return v
				end
				return _G[k]
			end,
			__newindex = function(t, k, v)
				rawset(t, k, v)
			end,
		})
	end

	-- `require` inside a module takes the MODULE TABLE Roblox would hand it. Our modules are written
	-- against the real idiom `require(CrashLab:WaitForChild("Config"))`, so we resolve by walking a
	-- fake ReplicatedStorage.CrashLab whose children are the module tables.
	local moduleCache = {}
	local moduleScripts = {}

	local function requireModule(name)
		if moduleCache[name] ~= nil then
			return moduleCache[name]
		end
		local src = env.MODULE_SOURCES and env.MODULE_SOURCES[name]
		if not src then
			error("boot harness has no source for module '" .. name .. "'", 0)
		end
		local factory, err = loadstring("return function(__env)\n" .. src .. "\nend", "@" .. name .. ".lua")
		if not factory then
			error("syntax error in " .. name .. ": " .. tostring(err), 0)
		end
		local chunkFn = factory()
		local scriptObj = newInstance("ModuleScript", name)
		local modEnv = makeEnv(function()
			return scriptObj
		end)
		-- Modules see their siblings through script.Parent.<Name>, resolved by our require.
		scriptObj.Parent = setmetatable({}, {
			__index = function(_, k)
				if k == "Config" or k == "Scoring" or k == "LaunchMath" then
					return moduleScripts[k]
				end
				if env.MODULE_SOURCES[k] then
					return moduleScripts[k]
				end
				return nil
			end,
		})
		setfenv(chunkFn, modEnv)
		local value = chunkFn()
		moduleCache[name] = value
		env.loadedModules[name] = value
		return value
	end

	-- Pre-create the module "scripts" so script.Parent lookups resolve to something with a name.
	for name in pairs(env.MODULE_SOURCES or {}) do
		moduleScripts[name] = newInstance("ModuleScript", name)
	end

	-- Build the module tables FIRST: the client requires them at its top.
	local requireForClient
	requireForClient = function(target)
		if type(target) == "table" and target.__moduleName then
			return requireModule(target.__moduleName)
		end
		return target
	end

	-- Resolve a module by its Roblox-style lookup object.
	local function asModuleScript(name)
		local obj = moduleScripts[name]
		if obj then
			obj.__moduleName = name
		end
		return obj
	end
	for name, obj in pairs(moduleScripts) do
		obj.__moduleName = name
	end
	-- ReplicatedStorage:WaitForChild("CrashLab") returns the folder, and
	-- CrashLab:WaitForChild("Config") returns the module script object. Both must be REAL objects
	-- with methods, because modules call :WaitForChild on them.
	local replicated = e.globals.game.GetService(nil, "ReplicatedStorage")
	local crashLabFolder = newInstance("Folder", "CrashLab")
	function crashLabFolder:WaitForChild(n)
		return moduleScripts[n]
	end
	function crashLabFolder:FindFirstChild(n)
		return moduleScripts[n]
	end
	replicated.CrashLab = crashLabFolder

	-- Remotes.lua:client() does ReplicatedStorage:WaitForChild("CrashLabRemotes") and expects the
	-- RemoteEvents to already exist. Provide them, with FireServer recorded so the suite can prove
	-- the ClientReady handshake actually happened.
	local remotesFolder = newInstance("Folder", "CrashLabRemotes")
	local REMOTE_NAMES = { "SetAim", "Launch", "Reset", "Buy", "ClientReady", "State", "RunEvent", "Scoreboard", "Cosmetic", "HatchPet", "HatchResult", "EquipPet", "TrainSpeed", "StartIncubation", "CollectHatchery", "ExpeditionEvent", "UpdateSettings" }
	for _, n in ipairs(REMOTE_NAMES) do
		local r = newInstance("RemoteEvent", n)
		local sig = newSignal(n)
		-- Record whether the client subscribed, which is what proves the state/run-event wiring
		-- was reached. A client that dies early never reaches these Connect calls.
		local baseConnect = sig.Connect
		function sig:Connect(fn)
			inc(S.subscribed, n)
			return baseConnect(self, fn)
		end
		r.OnClientEvent = sig
		function r:FireServer(...)
			inc(S.fired, n)
			S.lastFire = { name = n, args = { ... } }
		end
		table.insert(remotesFolder.children, r)
	end
	function remotesFolder:WaitForChild(n)
		return self:FindFirstChild(n)
	end
	replicated.CrashLabRemotes = remotesFolder
	local repWait = replicated.WaitForChild
	function replicated:WaitForChild(n)
		if n == "CrashLabRemotes" then
			return remotesFolder
		end
		if n == "CrashLab" then
			return crashLabFolder
		end
		return repWait(self, n)
	end
	function replicated:FindFirstChild(n)
		if n == "CrashLab" then
			return crashLabFolder
		end
		return moduleScripts[n]
	end

	-- The client's sibling modules (UI, CameraRig, ...) via script:WaitForChild("UI").
	local moduleParent = {}
	local scriptObj = newInstance("LocalScript", "init.client")
	scriptObj.Parent = setmetatable(moduleParent, {
		__index = function(_, k)
			return asModuleScript(k)
		end,
	})
	function scriptObj:WaitForChild(n)
		return asModuleScript(n)
	end

	local envTable = makeEnv(function()
		return scriptObj
	end)

	-- `require` for both the client and its modules: accepts a module script object and returns
	-- the loaded table. Both environments share it, so a module's own requires resolve identically
	-- to the client's.
	local function requireImpl(target)
		local name = target and target.__moduleName
		if name then
			return requireModule(name)
		end
		error("require: unresolved target", 2)
	end
	envTable.require = requireImpl
	e.moduleRequire = requireImpl

	-- Load every module the client needs, in dependency order, BEFORE running the client. This is
	-- what makes the suite meaningful: a module that throws at load time fails here, with the real
	-- error, instead of being stubbed away.
	local modErr
	local okMods, errMods = pcall(function()
		for _, name in ipairs(env.MODULE_ORDER or {}) do
			requireModule(name)
		end
	end)
	if not okMods then
		return { ok = false, error = tostring(errMods), phase = "module load" }
	end

	-- Execute the client.
	local ok, err
	setfenv(chunk, envTable)
	ok, err = pcall(chunk)
	return { ok = ok, error = err }
end

--- Ask the environment whether a member exists, exercising the same guard the client hits.
--- Returns true if accessing it RAISES (i.e. it is not a real member).
function env.probe(path)
	local ok = pcall(function()
		local e = buildEnvironment({})
		local parts = {}
		for seg in string.gmatch(path, "[^.]+") do
			table.insert(parts, seg)
		end
		local obj
		if parts[1] == "UserInputService" then
			obj = e.globals.game.GetService(nil, "UserInputService")
			for i = 2, #parts do
				obj = obj[parts[i]]
			end
		end
	end)
	return not ok
end

function env.fired(name)
	return (S.fired[name] or 0) > 0
end

function env.fireCount(name)
	return S.fired[name] or 0
end

function env.subscribed(name)
	return (S.subscribed[name] or 0) > 0
end

function env.hasHeartbeat()
	return S.heartbeats > 0
end

--- How many Heartbeat connections the client made.
function env.heartbeatCount()
	return S.heartbeats
end

--- Did the client reach the launcher-zone watcher? That is a Heartbeat bound from inside watchZone,
--- which is the LAST thing the script does before the retry loop and the handshake. It is
--- distinguished from the held-button tick by the stack: the watcher connects from `watchZone`.
function env.zoneWatcherBound()
	return S.zoneWatcherBound == true
end

--- Did the client bind a window-focus-released handler?
function env.hasFocusRelease()
	return S.focusRelease == true
end

--- Fire a REAL cancelled touch at the REAL InputEnded handlers, exactly as Roblox does when the
--- system takes a touch away. Returns true if the client's handlers ran without error.
---
--- This is the assertion that replaces the invented TouchCancelled event: instead of asking whether
--- a fake event fired, it drives the documented cancellation signal (UserInputState.Cancel) through
--- the handler the client actually connected.
function env.simulateCancel()
	if not S.inputEndedCallbacks or #S.inputEndedCallbacks == 0 then
		return false
	end
	local ok = pcall(function()
		for _, fn in ipairs(S.inputEndedCallbacks) do
			fn({
				UserInputType = "Enum.UserInputType.Touch",
				UserInputState = "Enum.UserInputState.Cancel",
				Position = { X = 100, Y = 100 },
			})
		end
	end)
	return ok
end

--- Did startMusic() connect its per-frame tick? With no asset id it must not have.
function env.musicTickStarted()
	return S.musicTicked == true
end

--- Is a music asset actually configured? The boot suite must not assume one either way.
function env.musicConfigured()
	local cfg = S.moduleConfig
	return cfg ~= nil and cfg.Audio ~= nil and cfg.Audio.music ~= nil and cfg.Audio.music.id ~= nil
		and cfg.Audio.music.id ~= ""
end

function env.hasInputBegan()
	return S.inputBegan
end

function env.hasInputEnded()
	return S.inputEnded
end

function env.zoneBound()
	return S.zoneBound
end

function env.layoutHookTarget()
	-- Scan UI.lua for the safe-area hook and report the identifier it connects.
	for line in string.gmatch(UI_SOURCE, "[^\n]+") do
		if string.find(line, "TopbarInset", 1, true) and string.find(line, "Connect", 1, true) then
			local target = string.match(line, "Connect%(%s*([%w_]+)%s*%)")
			if target then
				return target
			end
		end
	end
	return nil
end

function env.warnings()
	return S.warnings
end

--- The string the help panel shows. It must reflect what the audio layer actually resolves to.
function env.audioSummary()
	local Sfx = env.loadedModules and env.loadedModules.Sfx
	if Sfx and Sfx.summary then
		return Sfx.summary()
	end
	return nil
end

return env
