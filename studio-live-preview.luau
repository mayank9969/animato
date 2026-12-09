local test = game:GetService("StudioTestService")
local ok, result = pcall(function()
    return test:ExecutePlayModeAsync({test = "Ragdoll Crash Lab live preview"})
end)
if not ok then
    warn("CRASHLAB_LIVE_PREVIEW", result)
end
