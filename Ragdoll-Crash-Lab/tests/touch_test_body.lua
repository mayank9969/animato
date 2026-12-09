-- Touch ownership rules for the aiming UI.
--
-- The bug class this file exists to prevent: a touch that began on a button was ignored on BEGIN
-- (InputBegan reports gameProcessed) but NOT on CHANGE (InputChanged does not), so a finger sliding
-- off the Power button drove the barrel. And with nothing remembering which finger had claimed the
-- aim pad, a second finger could take over mid-drag.
--
-- Every rule below is a line from the brief's INPUT OWNERSHIP section.

local TouchInput = script.Parent.TouchInput

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local function truthy(name, v)
	check(name, v and true or false, true)
end

-- Two regions that overlap on purpose: the slider is drawn on top of the aim pad, so a touch in
-- the overlap belongs to the slider. This is the layering rule.
local REGIONS = {
	{ name = "aimPad", x = 0, y = 400, w = 380, h = 200 },
	{ name = "powerSlider", x = 20, y = 520, w = 340, h = 56 },
}

-------------------------------------------------------------------------------------------------
-- 1. Region hit-testing, including the topmost-wins rule.
-------------------------------------------------------------------------------------------------
check("a point on the bare pad is the pad", TouchInput.regionAt(REGIONS, 10, 410), "aimPad")
check("a point on the slider is the slider", TouchInput.regionAt(REGIONS, 100, 540), "powerSlider")
check("the slider wins where they overlap", TouchInput.regionAt(REGIONS, 100, 530), "powerSlider")
check("a point off both is UI (never an aim gesture)", TouchInput.regionAt(REGIONS, 5, 5), "ui")
check("the right edge is inside", TouchInput.regionAt(REGIONS, 379, 410), "aimPad")
check("just past the right edge is outside", TouchInput.regionAt(REGIONS, 381, 410), "ui")
check("a nil region list degrades to UI", TouchInput.regionAt(nil, 10, 410), "ui")

-------------------------------------------------------------------------------------------------
-- 2. A touch that begins on a button/slider never becomes an aim drag.
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	check("a press on the UI is refused", t:begin(1, 5, 5, "ui"), nil)
	check("the UI press did not claim the pad", t:ownsAim(), false)
	check("a refused press produces no move delta", t:move(1, 40, 40), nil)
	check("a refused press is counted, not silently dropped", t.rejected, 1)
end

-------------------------------------------------------------------------------------------------
-- 3. One owner at a time; a second finger cannot hijack.
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	check("finger 1 claims the pad", t:begin(1, 50, 420, "aimPad"), "aimPad")
	truthy("the pad is owned", t:ownsAim())
	local region, dx, dy = t:move(1, 60, 420)
	check("the owner produces a delta", region, "aimPad")
	check("the delta is the real movement", dx, 10)
	check("vertical delta is reported too", dy, 0)

	-- A second finger landing on the pad must NOT take ownership.
	check("finger 2 cannot claim an owned pad", t:begin(2, 200, 450, "aimPad"), nil)
	check("finger 2 produces no delta", t:move(2, 260, 450), nil)
	check("finger 1 still owns it", t:isAimOwner(1), true)
	check("finger 2 is not the owner", t:isAimOwner(2), false)

	-- Even a second finger on the SLIDER must not disturb the aim owner.
	check("finger 2 may claim the slider independently", t:begin(2, 100, 540, "powerSlider"), "powerSlider")
	truthy("the slider is now owned", t:ownsPower())
	-- (compared field by field: Lua table equality is identity, not structure)
	check("both gestures are owned at once (aim)", t:ownsAim(), true)
	check("both gestures are owned at once (power)", t:ownsPower(), true)
	local r2, dx2 = t:move(2, 110, 540)
	check("the slider delta went to the slider", r2, "powerSlider")
	check("the slider delta is its own", dx2, 10)
	check("sliding did not move the barrel owner", t:isAimOwner(1), true)
end

-------------------------------------------------------------------------------------------------
-- 4. Ending one touch leaves the other untouched.
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	t:begin(1, 50, 420, "aimPad")
	t:begin(2, 100, 540, "powerSlider")
	t:endTouch(1)
	check("ending the pad frees the pad", t:ownsAim(), false)
	check("ending the pad leaves the slider owned", t:ownsPower(), true)
	check("the slider still reports deltas", (t:move(2, 120, 540)), "powerSlider")
	check("the freed pad does not report deltas", t:move(1, 60, 420), nil)
	-- and a new finger can now take the pad
	check("a new finger can claim the freed pad", t:begin(3, 60, 420, "aimPad"), "aimPad")
end

-------------------------------------------------------------------------------------------------
-- 5. cancelAll is the single "everything stops" path.
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	t:begin(1, 50, 420, "aimPad")
	t:begin(2, 100, 540, "powerSlider")
	t:cancelAll()
	check("cancelAll frees the pad", t:ownsAim(), false)
	check("cancelAll frees the slider", t:ownsPower(), false)
	check("cancelAll produces no deltas afterwards", t:move(1, 90, 430), nil)
	check("cancelAll forgets the anchors", t:move(2, 200, 540), nil)
	-- and the surfaces are claimable again
	check("the pad is claimable after cancelAll", t:begin(4, 50, 420, "aimPad"), "aimPad")
end

-------------------------------------------------------------------------------------------------
-- 6. Duplicate begin events for the same id keep one claim (touch begin can repeat).
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	check("first claim", t:begin(7, 10, 400, "aimPad"), "aimPad")
	check("duplicate begin is still the pad", t:begin(7, 20, 410, "aimPad"), "aimPad")
	check("the duplicate did not double-count claims", t.claims, 1)
	check("moving from the LATEST anchor is correct", (t:move(7, 30, 410)), "aimPad")
end

-------------------------------------------------------------------------------------------------
-- 7. A move from an id that never began is ignored (a stale id must not steer anything).
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	t:begin(1, 50, 420, "aimPad")
	check("an unknown id produces no delta", t:move(99, 300, 300), nil)
	check("the real owner is unaffected", t:isAimOwner(1), true)
	check("begin with a nil id is refused", t:begin(nil, 10, 10, "aimPad"), nil)
	check("isAimOwner(nil) is false, not an error", t:isAimOwner(nil), false)
end

-------------------------------------------------------------------------------------------------
-- 8. A press that BEGINS on UI and later drags over the pad still never aims.
--    This is the exact reported sequencing: press the button, slide, expect no barrel movement.
-------------------------------------------------------------------------------------------------
do
	local t = TouchInput.new()
	check("begins on UI", t:begin(5, 30, 540, "ui"), nil)
	-- the finger slides up onto the pad; the input layer asks move(), and because the id has no
	-- ownership the answer is nil no matter where the finger physically is now.
	check("sliding onto the pad does not grant ownership", t:move(5, 30, 420), nil)
	check("the pad is still unowned", t:ownsAim(), false)
	check("another finger can still take the pad", t:begin(6, 60, 430, "aimPad"), "aimPad")
end

print(failures == 0 and "TOUCH CHECKS PASSED" or ("TOUCH CHECKS FAILED: " .. failures))
if failures > 0 then
	error("touch tests failed", 0)
end
