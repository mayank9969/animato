-- Focused unit checks for the server's safe-return egg-value payout helper.
local rewardChecks = 0
local function rewardCheck(name, actual, expected)
	if actual ~= expected then error("FAIL " .. name .. " got=" .. tostring(actual) .. " expected=" .. tostring(expected), 0) end
	rewardChecks += 1
	print("PASS " .. name)
end

rewardCheck("Mossy Egg safe-return value", ExpeditionService.bankValue({ "starter" }), 40)
rewardCheck("Bramble Egg safe-return value", ExpeditionService.bankValue({ "bramble" }), 75)
rewardCheck("Skyline Egg safe-return value", ExpeditionService.bankValue({ "farther" }), 110)
rewardCheck("carrying two configured eggs sums their bank values", ExpeditionService.bankValue({ "starter", "bramble" }), 115)
rewardCheck("two safe-return eggs pay their combined configured value", ExpeditionService.bankPayout(0, { "starter", "bramble" }), 115)
rewardCheck("unknown egg IDs cannot mint a return bonus", ExpeditionService.bankValue({ "unknown" }), 0)
rewardCheck("empty return has no payout", ExpeditionService.bankPayout(0, {}), 0)
rewardCheck("payout is clipped at the configured coin cap", ExpeditionService.bankPayout(Config.Data.maxCoins - 12, { "starter" }), 12)
rewardCheck("a profile already at coin cap receives no extra coins", ExpeditionService.bankPayout(Config.Data.maxCoins, { "farther" }), 0)
rewardCheck("a balance already above the cap is normalized before payout", ExpeditionService.bankPayout(Config.Data.maxCoins + 50, { "starter" }), 0)
print(string.format("EXPEDITION REWARD CHECKS PASSED (%d assertions)", rewardChecks))
