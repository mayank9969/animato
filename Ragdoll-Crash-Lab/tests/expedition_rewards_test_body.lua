-- Focused unit checks for the server's safe-return egg-value payout helper.
local rewardChecks = 0
local function rewardCheck(name, actual, expected)
	if actual ~= expected then error("FAIL " .. name .. " got=" .. tostring(actual) .. " expected=" .. tostring(expected), 0) end
	rewardChecks += 1
	print("PASS " .. name)
end

local foxAbility = Config.Nests.items.bramble.guardianAbility
local phase, foxState = GuardianTactics.step(foxAbility, nil, 10, 40)
rewardCheck("Bramble Fox does not pounce outside its threat radius", phase, "chase")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 10, 28)
rewardCheck("Bramble Fox telegraphs a pounce before its burst", phase, "windup")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 10.3, 28)
rewardCheck("pounce telegraph remains active for the full dodge window", phase, "windup")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 10.66, 28)
rewardCheck("Fox enters the bounded leap only after its telegraph", phase, "burst")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 11.21, 28)
rewardCheck("Fox returns to ordinary pursuit after the leap", phase, "chase")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 12, 28)
rewardCheck("Fox cannot immediately chain another pounce", phase, "chase")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 15.71, 28)
rewardCheck("Fox can re-arm after its full recovery cooldown", phase, "windup")
phase, foxState = GuardianTactics.step(foxAbility, foxState, 15.8, 50)
rewardCheck("Fox pounce windup cancels when the carrier creates distance", phase, "chase")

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
local sharedNest = { available = true }
rewardCheck("first nearby player claims the shared nest", ExpeditionService.claimNest(sharedNest, 0, 1) and 1 or 0, 1)
rewardCheck("a second player cannot claim an already-owned egg", ExpeditionService.claimNest(sharedNest, 0, 1) and 1 or 0, 0)
local fullNest = { available = true }
rewardCheck("full carry capacity does not reserve an egg", ExpeditionService.claimNest(fullNest, 1, 1) and 1 or 0, 0)
rewardCheck("capacity rejection leaves the egg available", fullNest.available and 1 or 0, 1)
local simultaneousBank = { state = "Chased", carried = { "starter", "bramble" } }
rewardCheck("first safe-gate callback atomically claims the carried eggs", ExpeditionService.claimBank(simultaneousBank) and 1 or 0, 1)
rewardCheck("a simultaneous second bank callback is rejected", ExpeditionService.claimBank(simultaneousBank) and 1 or 0, 0)
rewardCheck("bank claim leaves the state closed before payout and persistence", simultaneousBank.state, "Returned")
local capturedTrip = { state = "Hub", carried = {} }
rewardCheck("capture/reset state cannot claim a gate payout", ExpeditionService.claimBank(capturedTrip) and 1 or 0, 0)
local bankA = { state = "Chased", carried = { "starter" } }
local bankB = { state = "Chased", carried = { "bramble" } }
local paidA = ExpeditionService.claimBank(bankA) and ExpeditionService.bankPayout(0, bankA.carried) or 0
local paidB = ExpeditionService.claimBank(bankB) and ExpeditionService.bankPayout(0, bankB.carried) or 0
rewardCheck("two players can bank separate valid trips at the same time", paidA + paidB, 115)
rewardCheck("neither simultaneous bank can pay the same trip a second time", (ExpeditionService.claimBank(bankA) and 1 or 0) + (ExpeditionService.claimBank(bankB) and 1 or 0), 0)
local routes = Config.ReturnRoutes
rewardCheck("the short lane and outer detour have distinct server-classified footprints", ExpeditionService.classifyReturnRoute(17.5, 66.5) == "risky" and ExpeditionService.classifyReturnRoute(29, 164) == "safe", true)
rewardCheck("route choice has a server-owned speed consequence", ExpeditionService.guardianSpeed("farther", "risky") > 16 and ExpeditionService.guardianSpeed("farther", "safe") < 13.12, true)
local function length(points)
	local total = 0
	for index = 2, #points do
		local dx, dd = points[index][1] - points[index - 1][1], points[index][2] - points[index - 1][2]
		total += math.sqrt(dx * dx + dd * dd)
	end
	return total
end
local nestRoute = Config.Nests.items.farther
local gateRoute = routes.gate
local startPoint, gatePoint = { nestRoute.x, nestRoute.d }, { gateRoute.x, gateRoute.d }
local safeA, safeB = routes.safe.segments[1], routes.safe.segments[2]
local shortPoints = { startPoint, gatePoint }
local safePoints = { startPoint, { safeA.x, safeA.d }, { safeB.x, safeA.d }, { safeB.x, safeB.d - safeB.sizeD / 2 }, gatePoint }
rewardCheck("outer route is measurably longer than the near-direct shortcut", length(safePoints) > length(shortPoints) + 10, true)
local function simulateReturn(routeName, playerSpeed)
	local playerPos, guardianPos = { nestRoute.x, nestRoute.d }, { nestRoute.x, nestRoute.d + 16 }
	local waypoints = routeName == "safe" and { safePoints[2], safePoints[3], safePoints[4], safePoints[5] } or { gatePoint }
	local waypointIndex, routeChoice, elapsed, dt = 1, nil, 0, 0.02
	while elapsed < 35 do
		local target = waypoints[waypointIndex]
		local dx, dd = target[1] - playerPos[1], target[2] - playerPos[2]
		local dist = math.sqrt(dx * dx + dd * dd)
		if dist <= playerSpeed * dt then
			playerPos[1], playerPos[2] = target[1], target[2]
			waypointIndex = math.min(waypointIndex + 1, #waypoints)
		elseif dist > 0 then
			playerPos[1] += dx / dist * playerSpeed * dt
			playerPos[2] += dd / dist * playerSpeed * dt
		end
		if not routeChoice and playerPos[2] <= routes.decisionD then
			routeChoice = ExpeditionService.classifyReturnRoute(playerPos[1], playerPos[2])
		end
		elapsed += dt
		if elapsed > nestRoute.alertDelay then
			local gx, gd = playerPos[1] - guardianPos[1], playerPos[2] - guardianPos[2]
			local gap = math.sqrt(gx * gx + gd * gd)
			if gap <= nestRoute.guardianRange then return "caught", elapsed, routeChoice end
			if gap > 0 then
				local speed = ExpeditionService.guardianSpeed(nestRoute.id, routeChoice)
				local step = math.min(gap, speed * dt)
				guardianPos[1] += gx / gap * step
				guardianPos[2] += gd / gap * step
			end
		end
		local gateX, gateD = playerPos[1] - gatePoint[1], playerPos[2] - gatePoint[2]
		if math.sqrt(gateX * gateX + gateD * gateD) <= 14 then return "banked", elapsed, routeChoice end
	end
	return "timeout", elapsed, routeChoice
end
local safeOutcome, _, safeChoice = simulateReturn("safe", 13.12) -- includes the existing two-egg carry slowdown
local riskyOutcome, _, riskyChoice = simulateReturn("risky", 16)
rewardCheck("outer route remains bankable even at the two-egg carry speed", safeOutcome == "banked" and safeChoice == "safe", true)
rewardCheck("near-direct route exposes a standard-speed runner to the stronger chase", riskyOutcome == "caught" and riskyChoice == "risky", true)
print(string.format("EXPEDITION REWARD CHECKS PASSED (%d assertions)", rewardChecks))
