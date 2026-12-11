local passed = 0
local function check(name, snapshot, now, expectedId, expectedText)
	local actual = TutorialState.fromSnapshot(snapshot, now)
	assert(actual.id == expectedId, string.format("%s state got %s, want %s", name, tostring(actual.id), expectedId))
	assert(actual.instruction == expectedText, string.format("%s instruction got %q, want %q", name, tostring(actual.instruction), expectedText))

	-- The tutorial's render contract is one derived instruction, never a list/stack of competing
	-- tutorial steps. UI.setTutorial replaces this single string on every authoritative snapshot.
	local fields = 0
	for _ in pairs(actual) do fields += 1 end
	assert(fields == 2 and type(actual.instruction) == "string" and actual.instruction ~= "",
		name .. " must produce exactly one renderable tutorial instruction")
	local renderedLines = 0
	for _ in string.gmatch(actual.instruction, "[^\n]+") do renderedLines += 1 end
	assert(renderedLines == 1, name .. " rendered more than one tutorial instruction")

	passed += 1
	print("PASS tutorial " .. name .. " -> " .. actual.id .. ": " .. actual.instruction)
end

local spawn = { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {} }
check("fresh spawn", spawn, 100, "approach", "FIRST TRIP: walk to a cannon, aim for Mossy Nest, then launch. Watch the landing marker.")
check("launcher entered does not advance", { ready = true, state = "Ready", launcherMode = true, expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {} },
	100, "approach", "FIRST TRIP: walk to a cannon, aim for Mossy Nest, then launch. Watch the landing marker.")
check("landing alone does not advance", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {} },
	100, "approach", "FIRST TRIP: walk to a cannon, aim for Mossy Nest, then launch. Watch the landing marker.")
check("authoritative pickup during chase", { ready = true, state = "Ready", expeditionState = "Chased", carriedEggs = { "starter" }, bankedEggs = {}, hatchedCreatures = {} },
	100, "chase", "Guardian alerted! Follow the warning and run to the SAFE GATE. Do not stop to fight.")
check("safe gate return while carrying egg", { ready = true, state = "Ready", expeditionState = "Returned", carriedEggs = { "starter" }, bankedEggs = {}, hatchedCreatures = {} },
	100, "bankEgg", "Safely back at the gate. Bank your Mossy Egg.")
check("caught with no egg clears carry and retries", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, lastTrip = { outcome = "Captured", eggs = {} } },
	100, "retry", "No egg was banked. Return to the cannon and retry Mossy Nest.")
check("caught with no egg does not surface an older banked step", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = { "starter" }, hatchedCreatures = {}, lastTrip = { outcome = "Captured", eggs = {} } },
	100, "retry", "No egg was banked. Return to the cannon and retry Mossy Nest.")
check("caught carrying egg clears stale carry guidance", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, lastTrip = { outcome = "Captured", eggs = { "starter" } } },
	100, "retryLostEgg", "The guardian caught you; your egg returned to its nest. Retry when ready.")
check("successful safe return and bank", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = { "starter" }, hatchedCreatures = {}, lastTrip = { outcome = "Banked", eggs = { "starter" } } },
	100, "incubate", "Egg banked. Visit the incubator to start hatching it.")
check("incubation start", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, incubating = { eggId = "starter", startedAt = 100, duration = 60 } },
	120, "incubating", "Egg incubating — 40s left. It hatches automatically.")
check("timer elapsed but server has not marked hatch ready", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, incubating = { eggId = "starter", startedAt = 100, duration = 60 } },
	160, "hatchPending", "Incubation is complete. Waiting for the hatchery update...")
check("incubation completion from server snapshot", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = { { eggId = "starter" } }, incubating = nil },
	160, "collect", "Your creature hatched and is earning coins. Visit the collector.")
check("fell result states the cause and lost bonus", { ready = true, state = "Ready", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, lastTrip = { outcome = "Fell", eggs = { "starter" } } },
	200, "retryFell", "You fell out of the course; your carried egg returned to its nest. No bank bonus. Retry when ready.")
check("retry launch waits for landing", { ready = true, state = "Flying", expeditionState = "Hub", carriedEggs = {}, bankedEggs = {}, hatchedCreatures = {}, lastTrip = { outcome = "Captured", eggs = {} } },
	200, "flight", "Shot in progress. Watch the landing, then retrieve an egg.")

print(string.format("TUTORIAL STATE CHECKS PASSED (%d scenarios)", passed))
