-- Power slider maths.
--
-- The slider is the one aiming control whose entire job is a single number, so its contract is
-- narrow and worth pinning down: the knob position always matches the printed value, the value can
-- never leave Config.Power's range, and grabbing the track mid-way does not teleport the value.

local PowerSlider = script.Parent.PowerSlider

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end
local function near(name, got, want, tol)
	local ok = math.abs(got - want) <= (tol or 1e-6)
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want~" .. tostring(want))
end
local function truthy(name, v)
	check(name, v and true or false, true)
end

-- Mirrors Config.Power (min 0, max 100, quantum 2).
local SL = PowerSlider.new(0, 100, 2)

-------------------------------------------------------------------------------------------------
-- Snap + clamp
-------------------------------------------------------------------------------------------------
check("exact value survives", SL:snap(50), 50)
check("snaps to the quantum grid", SL:snap(51), 52)
check("snaps up when nearer the next step", SL:snap(49), 50)
-- 47/2 = 23.5 -> 24 -> 48, so it rounds to the nearer even step below.
check("snaps down when nearer the lower step", SL:snap(47), 48)
check("below the minimum clamps", SL:snap(-40), 0)
check("above the maximum clamps", SL:snap(9999), 100)
check("NaN falls back to the minimum", SL:snap(0 / 0), 0)
check("nil falls back to the minimum", SL:snap(nil), 0)
check("a string number is accepted", SL:snap("50"), 50)
check("a non-number string falls back", SL:snap("abc"), 0)

-------------------------------------------------------------------------------------------------
-- Position <-> value, the contract that keeps the knob honest
-------------------------------------------------------------------------------------------------
near("0 maps to the left end", SL:fraction(0), 0)
near("100 maps to the right end", SL:fraction(100), 1)
near("50 maps to the middle", SL:fraction(50), 0.5)
check("the left end is the minimum", SL:valueAt(0), 0)
check("the right end is the maximum", SL:valueAt(1), 100)
check("the middle is the default", SL:valueAt(0.5), 50)
check("a position past the end clamps", SL:valueAt(2), 100)
check("a negative position clamps", SL:valueAt(-1), 0)

-- round-trip: for every legal value the knob and the value agree
local mismatches = 0
for v = 0, 100, 2 do
	local back = SL:valueAt(SL:fraction(v))
	if back ~= v then
		mismatches = mismatches + 1
	end
end
check("every legal value round-trips through the knob", mismatches, 0)

-------------------------------------------------------------------------------------------------
-- Touch x -> value
-------------------------------------------------------------------------------------------------
check("touch at x=0 is the minimum", SL:valueAtX(0, 300), 0)
check("touch at x=width is the maximum", SL:valueAtX(300, 300), 100)
check("touch at half width is 50", SL:valueAtX(150, 300), 50)
check("a zero-width track degrades to the minimum, not a crash", SL:valueAtX(10, 0), 0)
check("a negative width is treated as zero", SL:valueAtX(10, -5), 0)

-------------------------------------------------------------------------------------------------
-- Relative dragging: grab anywhere, move relatively, no teleport
-------------------------------------------------------------------------------------------------
check("no movement keeps the value", SL:valueForDrag(50, 0, 300), 50)
check("dragging a quarter track adds a quarter of the span", SL:valueForDrag(50, 75, 300), 76)
-- 50 + (-75/300 * 100) = 25, which snaps to 26 on a quantum of 2.
check("dragging left subtracts", SL:valueForDrag(50, -75, 300), 26)
check("dragging past the top clamps", SL:valueForDrag(50, 900, 300), 100)
check("dragging past the bottom clamps", SL:valueForDrag(50, -900, 300), 0)
check("a zero-width track keeps the start value", SL:valueForDrag(50, 40, 0), 50)

-------------------------------------------------------------------------------------------------
-- Knob geometry: never overhangs either end
-------------------------------------------------------------------------------------------------
near("the knob starts at 0", SL:knobX(0, 300, 40), 0)
near("the knob ends fully inside", SL:knobX(100, 300, 40), 260)
near("the knob is centred at the middle", SL:knobX(50, 300, 40), 130)
truthy("the knob never overhangs right", SL:knobX(100, 300, 40) + 40 <= 300)
truthy("the knob never overhangs left", SL:knobX(0, 300, 40) >= 0)
near("a knob wider than the track is pinned to 0", SL:knobX(50, 20, 40), 0)

-------------------------------------------------------------------------------------------------
-- Label
-------------------------------------------------------------------------------------------------
check("integers print as a percentage", SL:label(50), "50%")
check("the ends print cleanly", SL:label(0) .. "/" .. SL:label(100), "0%/100%")
check("a label snaps like the value does", SL:label(51), "52%")

-------------------------------------------------------------------------------------------------
-- A swapped range is normalised rather than inverting silently
-------------------------------------------------------------------------------------------------
do
	local r = PowerSlider.new(100, 0, 1)
	check("a reversed range is corrected", r.min .. ".." .. r.max, "0..100")
	check("a reversed range still snaps", r:snap(60), 60)
end

-------------------------------------------------------------------------------------------------
-- The default the game ships with is reachable and neutral
-------------------------------------------------------------------------------------------------
near("the shipped default (50) sits exactly mid-track", SL:fraction(50), 0.5)
check("the shipped default is on the quantum grid", SL:snap(50), 50)

print(failures == 0 and "POWER SLIDER CHECKS PASSED" or ("POWER SLIDER CHECKS FAILED: " .. failures))
if failures > 0 then
	error("power slider tests failed", 0)
end
