-- Pure tutorial selector: every state comes from a server-authored player snapshot.
-- No launch-attempt flags or UI-local progress counters belong here.
local TutorialState = {}

local function count(list)
	return type(list) == "table" and #list or 0
end

local function step(id, instruction)
	return { id = id, instruction = instruction }
end

function TutorialState.fromSnapshot(snapshot, now)
	if type(snapshot) ~= "table" or snapshot.ready ~= true then
		return step("loading", "Loading your expedition...")
	end

	local carriedCount = count(snapshot.carriedEggs)
	local bankedCount = count(snapshot.bankedEggs)
	local hatchedCount = count(snapshot.hatchedCreatures)
	local expeditionState = snapshot.expeditionState

	-- Flight status is authoritative too. Do not let an older trip result become the current
	-- instruction while a retry launch is in progress.
	if snapshot.state == "Flying" or snapshot.state == "Resolved" then
		return step("flight", "Shot in progress. Watch the landing, then retrieve an egg.")
	end

	-- Return/banking copy is reserved for a server-confirmed safe-gate interaction. A pickup or
	-- active chase alone must not claim that the player has returned safely.
	if carriedCount > 0 then
		if expeditionState == "Returned" then
			local eggId = snapshot.carriedEggs[1]
			local nest = snapshot.nestDetails and snapshot.nestDetails[eggId]
			local eggName = nest and nest.eggName
			if not eggName then
				eggName = eggId == "starter" and "Mossy Egg" or (eggId == "farther" and "Skyline Egg" or "Egg")
			end
			return step("bankEgg", "Safely back at the gate. Bank your " .. eggName .. ".")
		elseif expeditionState == "Chased" then
			return step("chase", "Guardian alerted! Follow the warning and run to the SAFE GATE. Do not stop to fight.")
		end
		return step("syncing", "Checking your egg status...")
	end

	if expeditionState == "Chased" or expeditionState == "Returned" then
		return step("syncing", "Checking your egg status...")
	end

	-- A completed expedition without a banked egg must explicitly lead to a retry. Check this
	-- before old inventory/hatchery state so earlier progress cannot mask the latest trip result.
	local lastTrip = snapshot.lastTrip
	if type(lastTrip) == "table" and (lastTrip.outcome == "Captured" or lastTrip.outcome == "Fell" or lastTrip.outcome == "Empty") then
		if lastTrip.outcome == "Fell" then
			return step("retryFell", count(lastTrip.eggs) > 0 and "You fell out of the course; your carried egg returned to its nest. No bank bonus. Retry when ready." or "You fell out of the course. No egg was banked. Retry when ready.")
		elseif count(lastTrip.eggs) > 0 then
			return step("retryLostEgg", "The guardian caught you; your egg returned to its nest. Retry when ready.")
		end
		return step("retry", "No egg was banked. Return to the cannon and retry Mossy Nest.")
	end

	-- Incubation is actionable only after the server has moved an egg out of the banked list and
	-- created the incubation record. A completed timer is not collection-ready until the server
	-- moves the egg into hatchedCreatures.
	local incubation = snapshot.incubating
	if type(incubation) == "table" then
		local completedAt = (tonumber(incubation.startedAt) or 0) + (tonumber(incubation.duration) or 0)
		local remaining = math.max(0, completedAt - (tonumber(now) or os.time()))
		if remaining > 0 then
			return step("incubating", string.format("Egg incubating — %ds left. It hatches automatically.", remaining))
		end
		return step("hatchPending", "Incubation is complete. Waiting for the hatchery update...")
	end

	if bankedCount > 0 then
		return step("incubate", "Egg banked. Visit the incubator to start hatching it.")
	end

	if hatchedCount > 0 then
		return step("collect", "Your creature hatched and is earning coins. Visit the collector.")
	end

	return step("approach", "FIRST TRIP: walk to a cannon, aim for Mossy Nest, then launch. Watch the landing marker.")
end

return TutorialState
