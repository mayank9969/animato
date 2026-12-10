-- BOOT ORDER (Stage 5 startup regression)
--
-- Runs the REAL init.client.lua against a moderately faithful Roblox environment and asserts that
-- a fresh client actually reaches the end of its initialization. This exists because the client
-- threw at load time ("TouchCancelled is not a valid member of UserInputService") about 170 lines
-- before the end of the script, and everything downstream of that line silently never ran: the
-- launcher-zone watcher never bound, so "Use Launcher" never appeared, E did nothing, and
-- remotes.ClientReady:FireServer() was never called.
--
-- The point of this suite is ORDER, not depth. It asserts the things that stop a client from
-- becoming playable, and it deliberately does not stub away the parts that matter:
--
--   * UserInputService is built from the REAL API index (tools/roblox-api-index.json), so touching
--     a member that Roblox does not have raises exactly as it would in Studio. A permissive stub
--     that answers every property is what let the original bug through.
--   * remotes.ClientReady:FireServer() must actually be called. This is the handshake the whole
--     server-side session depends on, and it is the LAST line of the script.
--   * The launcher-zone watcher must actually bind a Heartbeat and resolve
--     Lane -> Static -> ControlDeck -> LauncherZone.

local env = MODS.BOOT_ENV
local results = { pass = 0, fail = 0 }

local function check(name, got, want)
	if got == want then
		results.pass = results.pass + 1
		print(string.format("PASS %s", name))
	else
		results.fail = results.fail + 1
		print(string.format("FAIL %s got=%s want=%s", name, tostring(got), tostring(want)))
	end
end

local function truthy(name, got)
	check(name, got and true or false, true)
end

-------------------------------------------------------------------------------------------------
-- 1. The client ran to completion
-------------------------------------------------------------------------------------------------
do
	local r = env.run()

	if r.ok then
		results.pass = results.pass + 1
		print("PASS the real client script loaded without error")
	else
		-- This is the assertion that catches the startup regression. Print the error verbatim:
		-- the sandbox message and the Studio message should be the same sentence.
		results.fail = results.fail + 1
		print(("FAIL the real client script loaded without error got=false want=true"))
		print(("FAIL   it raised: %s"):format(tostring(r.error)))
	end

	-- ClientReady is the final line of init.client.lua. If it did not fire, the server never
	-- learned this client exists, which takes the run state, the dummy and the HUD down with it.
	check("the ClientReady handshake was fired", env.fired("ClientReady"), true)
	check("it was fired exactly once", env.fireCount("ClientReady"), 1)
end

-------------------------------------------------------------------------------------------------
-- 2. Required subsystems were reached, in the right order
-------------------------------------------------------------------------------------------------
do
	-- The launcher watcher is the LAST Heartbeat the client binds, and identifying it by name is
	-- what makes this assertion mean anything: a heartbeat bound earlier in the file must not be
	-- able to satisfy it. With the TouchCancelled bug present the script died ~150 lines before
	-- reaching this connection.
	truthy("the launcher-zone watcher was bound", env.zoneWatcherBound())

	-- Heartbeat inventory, stated rather than guessed:
	--   Sfx.init()          - one, if the sound layer starts at all
	--   held buttons        - one
	--   launcher zone       - one, only once a zone could be resolved
	-- Music adds one more ONLY when an asset id is configured. The shipped build has no id, so it
	-- must NOT have started a music tick: starting one would mean playing unconfigured audio.
	check("three Heartbeats: sound, held buttons, launcher zone", env.heartbeatCount(), 3)
	check("no music tick started while unconfigured", env.musicTickStarted(), false)

	-- The state + run-event subscriptions must exist, or the HUD never updates.
	truthy("the State event was subscribed", env.subscribed("State"))
	truthy("the RunEvent event was subscribed", env.subscribed("RunEvent"))

	-- Keyboard and touch input.
	truthy("keyboard input was bound", env.hasInputBegan())
	truthy("touch/pointer input was bound", env.hasInputEnded())
end

-------------------------------------------------------------------------------------------------
-- 3. The reported crash cannot come back
-------------------------------------------------------------------------------------------------
do
	-- The invalid member must not merely be absent from the final file: the environment must
	-- REJECT it, so the guard is proven rather than assumed.
	local raised = env.probe("UserInputService.TouchCancelled")
	truthy("the environment rejects UserInputService.TouchCancelled (as Roblox does)", raised)

	-- ... while every event the client actually uses is accepted.
	for _, name in ipairs({
		"InputBegan",
		"InputChanged",
		"InputEnded",
		"TouchEnded",
		"WindowFocusReleased",
	}) do
		truthy("the environment accepts UserInputService." .. name, not env.probe("UserInputService." .. name))
	end
end

-------------------------------------------------------------------------------------------------
-- 4. Optional systems cannot take startup down
-------------------------------------------------------------------------------------------------
do
	-- Music is unconfigured in the shipped build (no asset id). That is a pending state, not a
	-- failure: a client with no music must still be fully playable.
	local r = env.run({ music = "unconfigured" })
	truthy("an unconfigured music id does not stop startup", r.ok)
	check("ClientReady still fires without music", env.fired("ClientReady"), true)

	-- A cosmetic that throws while building must not stop the dummy or the client.
	local r2 = env.run({ cosmetic = "throws" })
	truthy("a throwing cosmetic does not stop startup", r2.ok)

	-- A missing launcher zone must not stop startup either: the prompt just never appears.
	local r3 = env.run({ zone = "missing" })
	truthy("a missing launcher zone does not stop startup", r3.ok)
	check("ClientReady still fires with no zone", env.fired("ClientReady"), true)
end

-------------------------------------------------------------------------------------------------
-- 5. Layout hooks connect real functions
-------------------------------------------------------------------------------------------------
do
	-- UI.lua used to connect the bare name applyLayout, which was not a local, so it was nil and
	-- :Connect threw. Assert the safe-area hook is connected to the real relayout function.
	local hooked = env.layoutHookTarget()
	check("the TopbarInset hook connects the real relayout", hooked, "applyLayoutNow")
end

-------------------------------------------------------------------------------------------------
-- 5b. Gesture cleanup reaches the real handlers
-------------------------------------------------------------------------------------------------
do
	-- The replaced TouchCancelled path must still clean up after an interrupted touch. The supported
	-- signal is InputEnded with UserInputState.Cancel, so fire exactly that at the REAL handler the
	-- client connected and assert the gesture state is released.
	truthy("the client bound an InputEnded handler", env.hasInputEnded())
	truthy("the client bound a window-focus handler", env.hasFocusRelease())
	-- Drive the documented cancellation signal (UserInputState.Cancel) through the handler the
	-- client actually connected. This is what replaces the invented TouchCancelled event: the test
	-- does not ask "did a fake event fire", it exercises the real path.
	truthy("an interrupted touch is handled without error", env.simulateCancel())
end

-------------------------------------------------------------------------------------------------
-- 6. Audio status is reported honestly, not silently faked
-------------------------------------------------------------------------------------------------
do
	-- The shipped build has no music asset id. That must produce a warning that says so, and no
	-- music instance. "The file exists in the repo" is not the same as "music works in Roblox":
	-- the asset has to be uploaded and its id configured, and neither has happened.
	local warnings = env.warnings()
	local mentioned = false
	for _, w in ipairs(warnings) do
		if string.find(w, "music", 1, true) and string.find(w, "id", 1, true) then
			mentioned = true
		end
	end
	truthy("an unconfigured music id is reported in Output", mentioned)
	check("no music tick is running without an asset", env.musicTickStarted(), false)
	-- The sound layer still reports itself so the help panel can be honest about it.
	truthy("the sound summary is available to the UI", env.audioSummary() ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 7. Pet Dispenser & Pets Inventory modal regression
-------------------------------------------------------------------------------------------------
do
	local UI = env.loadedModules.UI
	local hatchCalls = 0
	local testUi = UI.create({
		onHatchPet = function()
			hatchCalls = hatchCalls + 1
		end,
	})
	truthy("UI.create exposes openDispenser", type(testUi.openDispenser) == "function")
	truthy("UI.create exposes closeDispenser", type(testUi.closeDispenser) == "function")

	testUi.openDispenser()
	check("openDispenser sets ui.modalOpen = true", testUi.modalOpen, true)

	testUi.closeDispenser()
	check("closeDispenser resets ui.modalOpen = false", testUi.modalOpen, false)

	-- Dismissing dispenser stops Auto Hatch from scheduling another batch after an in-flight batch finishes
	testUi.openDispenser()
	testUi.onHatchResult({ ok = true, hatched = { { uid = "u1", id = "conePup" } }, coins = 300 })
	testUi.closeDispenser()
	check("closing dispenser leaves ui.modalOpen = false", testUi.modalOpen, false)
	check("no extra hatch scheduled after close", hatchCalls, 0)
end

print("")
if results.fail == 0 then
	print("BOOT ORDER CHECKS PASSED")
else
	print(string.format("BOOT ORDER CHECKS FAILED (%d)", results.fail))
	error("boot order checks failed", 0)
end
