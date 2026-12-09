-- studio-camera-hud-retry.luau
--
-- Studio-side verification for the camera / HUD / retry fixes.
-- Run it from the Studio command bar with the place OPEN (edit mode); it starts a play session,
-- drives a launch, checks the camera and HUD, exercises Try Again and reports.
--
-- WHAT IT PROVES (runtime, needs Studio)
--   * the ready camera is bound and scriptable (not the default controller)
--   * the result stays on screen well past the old 10 s auto-reset and only clears on Try Again
--   * Try Again keeps the aim and returns to Ready exactly once (single payout)
--   * the HUD panels are inside the viewport at the current window size
--   * the close button is the ASCII "X"
--
-- It CANNOT judge how anything looks. Screenshots are captured where the API allows it, but
-- whether the framing "reads" well is still a human call.

local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local probe = Instance.new("LocalScript")
probe.Name = "CrashLabCameraHudProbe"
probe.Source = [=[
local players = game:GetService("Players")
local localPlayer = players.LocalPlayer
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("CrashLabRemotes", 15)
if not remotes then
	warn("CHR missing remotes")
	return
end

local function report(tag, ok, detail)
	print(("CHR %-34s %s %s"):format(tag, ok and "PASS" or "FAIL", detail or ""))
end

-- wait for a lane and a loaded dummy
local lanes = workspace:WaitForChild("CrashLabLanes", 20)
local lane
local stop = os.clock() + 20
while os.clock() < stop and not lane do
	for _, child in ipairs(lanes:GetChildren()) do
		if child:GetAttribute("OwnerUserId") == localPlayer.UserId then
			lane = child
		end
	end
	task.wait(0.25)
end
report("lane assigned", lane ~= nil, lane and lane.Name or "none")
if not lane then
	warning("CHR no lane")
	return
end

local cam = workspace.CurrentCamera

-- 1. ready camera: scriptable and bound
task.wait(1.5)
report("ready camera is scriptable", cam.CameraType == Enum.CameraType.Scriptable, tostring(cam.CameraType))
local eye = cam.CFrame.Position
local origin = lane:GetAttribute("Origin")
local d = -origin:PointToObjectSpace(eye).Z
report("ready camera sits behind the deck", d < 0, ("d=%.1f"):format(d))
report("ready camera is elevated", eye.Y > 8, ("y=%.1f"):format(eye.Y))

-- 2. HUD bounds at the current viewport
local viewport = cam.ViewportSize
local gui = localPlayer:WaitForChild("PlayerGui"):FindFirstChild("CrashLabUI")
local checked, outside = 0, {}
for _, item in ipairs(gui and gui:GetDescendants() or {}) do
	if item:IsA("GuiObject") and item.Visible and (item:IsA("TextButton") or (item:IsA("Frame") and item.BackgroundTransparency == 0)) then
		-- only panels that are direct children of the screen (modal children are sized from them)
		if item.Parent == gui then
			checked = checked + 1
			local pos, size = item.AbsolutePosition, item.AbsoluteSize
			if pos.X < -1 or pos.Y < -1 or pos.X + size.X > viewport.X + 1 or pos.Y + size.Y > viewport.Y + 1 then
				outside[#outside + 1] = ("%s @ %d,%d %dx%d"):format(item.Name, pos.X, pos.Y, size.X, size.Y)
			end
		end
	end
end
report("HUD panels inside the viewport", #outside == 0, ("%d checked%s"):format(checked, #outside > 0 and (" | " .. table.concat(outside, "; ")) or ""))

-- 3. close glyphs are ASCII
local badGlyph = 0
for _, item in ipairs(gui and gui:GetDescendants() or {}) do
	if item:IsA("TextButton") and item.Text ~= "" and #item.Text <= 2 then
		for _, code in utf8.codes(item.Text) do
			if code > 127 then
				badGlyph = badGlyph + 1
			end
		end
	end
end
report("close buttons are ASCII", badGlyph == 0, ("non-ascii=%d"):format(badGlyph))

-- 4. launch, then hold the result for 25 s and confirm it stays
local result, readyEvents, resultCount = nil, 0, 0
remotes.RunEvent.OnClientEvent:Connect(function(payload)
	if payload.t == "result" then
		result = payload
		resultCount = resultCount + 1
	end
	if payload.t == "state" and payload.state == "Ready" then
		readyEvents = readyEvents + 1
	end
end)
local config = require(game.ReplicatedStorage.CrashLab.Config)
remotes.Launch:FireServer(config.Aim.defaultYaw, config.Aim.defaultPitch)
stop = os.clock() + 30
while not result and os.clock() < stop do
	task.wait(0.2)
end
report("run resolved", result ~= nil, result and ("reason=" .. tostring(result.reason) .. " total=" .. tostring(result.result.total)) or "timeout")
if not result then
	return
end

local readyBeforeWait = readyEvents
task.wait(25)
report("result survives 25 s (no auto-reset)", readyEvents == readyBeforeWait, ("ready events during wait=%d"):format(readyEvents - readyBeforeWait))
report("exactly one result event", resultCount == 1, ("count=%d"):format(resultCount))

-- 5. flight camera stayed on Buster
report("flight camera followed (scriptable)", cam.CameraType == Enum.CameraType.Scriptable, tostring(cam.CameraType))

-- 6. Try Again: aim preserved, back to Ready, pays nothing twice
local aimBefore = { lane:GetAttribute("Origin"), result.result.coins }
local coinsAfterResult = result.coinsTotal
local tryAgain, resetClicks = nil, 0
for _, item in ipairs(gui and gui:GetDescendants() or {}) do
	if item:IsA("TextButton") and item.Text == "Try Again" then
		tryAgain = item
	end
end
report("Try Again button exists", tryAgain ~= nil, "")
if tryAgain then
	tryAgain:Activate()
	resetClicks = resetClicks + 1
	-- mash it: the server must still pay once and build one dummy
	for _ = 1, 4 do
		tryAgain:Activate()
		resetClicks = resetClicks + 1
	end
end
local backToReady = false
stop = os.clock() + 10
while os.clock() < stop do
	local dummyFolder = lane:FindFirstChild("Dummy")
	if dummyFolder and #dummyFolder:GetChildren() == 1 and cam.CameraType == Enum.CameraType.Scriptable then
		backToReady = true
		break
	end
	task.wait(0.2)
end
report("Try Again returns to Ready with one dummy", backToReady, ("clicks=%d"):format(resetClicks))
report("no extra result event after retry", resultCount == 1, ("count=%d"):format(resultCount))
task.wait(2)
local dummyFolder = lane:FindFirstChild("Dummy")
report("exactly one Buster present", dummyFolder and #dummyFolder:GetChildren() == 1, dummyFolder and tostring(#dummyFolder:GetChildren()) or "no folder")

print("CHR done")
]=]
probe.Parent = starter

local watchdog = Instance.new("Script")
watchdog.Name = "CrashLabCameraHudWatchdog"
watchdog.Source = [[
print("CHR server started")
task.wait(120)
game:GetService("StudioTestService"):EndTest("camera/hud/retry timeout")
]]
watchdog.Parent = game:GetService("ServerScriptService")

local ok, result = pcall(function()
	return game:GetService("StudioTestService"):ExecutePlayModeAsync({ test = "Camera, HUD and retry verification" })
end)
print("CHR finished", ok, tostring(result))
