local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local probe = Instance.new("LocalScript")
probe.Name = "CrashLabReviewClient"
probe.Source = [=[
local players = game:GetService("Players")
local capture = game:GetService("CaptureService")
local localPlayer = players.LocalPlayer
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("CrashLabRemotes", 15)
if not remotes then warn("CRASHLAB_REVIEW missing remotes") return end
local result, defaultAim
remotes.RunEvent.OnClientEvent:Connect(function(payload)
    if payload.t == "result" then result = payload.result end
end)
remotes.State.OnClientEvent:Connect(function(payload)
    if payload.state == "Ready" and payload.dataLoaded ~= false then
        defaultAim = {payload.yaw, payload.pitch}
    end
end)
local function shot(name)
    local done = false
    local ok, err = pcall(function()
        capture:CaptureScreenshot(function(content)
            print("CRASHLAB_REVIEW_CAPTURE", name, tostring(content))
            done = true
        end)
    end)
    if not ok then warn("CRASHLAB_REVIEW_CAPTURE_ERROR", tostring(err)) return end
    local stop = os.clock() + 5
    while not done and os.clock() < stop do task.wait(.1) end
end
task.wait(4)
local gui = localPlayer:WaitForChild("PlayerGui")
local size = workspace.CurrentCamera.ViewportSize
local visible = {}
for _, item in ipairs(gui:GetDescendants()) do
    if (item:IsA("TextLabel") or item:IsA("TextButton")) and (item.Text == "Launch Buster" or item.Text == "LOADING..." or item.Text == "Upgrades") then
        table.insert(visible, ("%s / size=%s / pos=%s"):format(item.Text, tostring(item.AbsoluteSize), tostring(item.AbsolutePosition)))
    end
end
print("CRASHLAB_REVIEW HUD", tostring(size), table.concat(visible, " | "))
shot("spawn")
local config = require(game.ReplicatedStorage.CrashLab.Config)
local aim = defaultAim or {config.Aim.defaultYaw, config.Aim.defaultPitch}
remotes.Launch:FireServer(aim[1], aim[2])
local finish = os.clock()+26
while result == nil and os.clock() < finish do task.wait(.1) end
if result then
    print("CRASHLAB_REVIEW SCORE", game:GetService("HttpService"):JSONEncode(result))
    task.wait(.2)
    shot("result")
else
    warn("CRASHLAB_REVIEW Launch had no result")
end
game:GetService("StudioTestService"):EndTest("review finished")
]=]
probe.Parent = starter
local watchdog = Instance.new("Script")
watchdog.Name = "CrashLabReviewWatchdog"
watchdog.Source = [[
print("CRASHLAB_REVIEW server started")
task.wait(45)
game:GetService("StudioTestService"):EndTest("review timeout")
]]
watchdog.Parent = game:GetService("ServerScriptService")
local ok, result = pcall(function()
    return game:GetService("StudioTestService"):ExecutePlayModeAsync({test = "First launch review"})
end)
print("CRASHLAB_REVIEW finished", ok, tostring(result))
