local test = game:GetService("StudioTestService")
local server = game:GetService("ServerScriptService"):FindFirstChild("CrashLabServer")
assert(server and server:FindFirstChild("Main"), "Crash Lab server scripts missing")
print("CRASHLAB_CHECK Studio loaded server entry point", tostring(server.Main.Enabled))

local probe = Instance.new("Script")
probe.Name = "CrashLabPlayCheck"
probe.Source = [=[
local players = game:GetService("Players")
local test = game:GetService("StudioTestService")
local modules = script.Parent.CrashLabServer
local function verify()
    local laneService = require(modules.LaneService)
    local dataService = require(modules.DataService)
    local runController = require(modules.RunController)
    local deadline = os.clock() + 20
    local player, lane
    repeat
        player = players:GetPlayers()[1]
        lane = player and laneService.get(player)
        if lane and lane.state == "Ready" and dataService.get(player) then break end
        task.wait(0.2)
    until os.clock() >= deadline
    assert(player, "No test player joined")
    assert(lane and lane.folder:IsDescendantOf(workspace), "Player joined but the course did not spawn")
    assert(lane.state == "Ready" and dataService.get(player), "Course spawned but did not finish loading")
    assert(#lane.props == 26, "Unexpected prop count: " .. tostring(#lane.props))
    print("CRASHLAB_CHECK Course spawned with", #lane.props, "props")
    runController.launch(player, lane.yaw, lane.pitch)
    assert(lane.state == "Flying" or lane.state == "Resolved", "Test launch did not start")
    print("CRASHLAB_CHECK Test launch started")
    local finish = os.clock() + 25
    while lane.state == "Flying" and os.clock() < finish do task.wait(.2) end
    assert(lane.state == "Resolved", "Test launch did not resolve")
    return "Course spawned with 26 props; launch completed"
end
local ok, result = pcall(verify)
print("CRASHLAB_CHECK", ok, result)
test:EndTest({ok = ok, result = tostring(result)})
]=]
probe.Parent = server.Parent
local ok, result = pcall(function()
    return test:ExecutePlayModeAsync({test = "CrashLab startup"})
end)
print("CRASHLAB_CHECK playtest call", ok, typeof(result) == "table" and game:GetService("HttpService"):JSONEncode(result) or tostring(result))
