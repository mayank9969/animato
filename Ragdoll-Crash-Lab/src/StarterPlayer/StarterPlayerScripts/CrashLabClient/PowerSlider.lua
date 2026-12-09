--!nocheck
-- PowerSlider.lua (ModuleScript, client)
--
-- Pure maths for the labelled Power slider. No Roblox types, so it is unit-testable.
--
-- The slider is the ONE control whose whole job is a single number, so it is deliberately not a
-- drag-mapped-to-a-hidden-axis like the barrel: the knob position IS the value, and the value is
-- printed next to it. That makes it usable with a thumb without looking away from the cannon.
--
-- All positions are in logical pixels relative to the track's left edge, which is what the layout
-- hands us. A non-zero track width is assumed; a zero width degrades to the minimum rather than
-- dividing by zero.

local PowerSlider = {}
-- Colon-call methods live on the table, so instances need __index pointing back at it. Without
-- this a slider object has data but no methods.
PowerSlider.__index = PowerSlider

function PowerSlider.new(minValue, maxValue, quantum)
	-- setmetatable, not a bare table: every method below is a colon call, and a plain table would
	-- raise "attempt to call missing method 'snap'". Caught by tests/powerslider_test_body.lua.
	local self = setmetatable({
		min = tonumber(minValue) or 0,
		max = tonumber(maxValue) or 100,
		quantum = math.max(tonumber(quantum) or 1, 0.0001),
	}, PowerSlider)
	if self.max < self.min then
		self.min, self.max = self.max, self.min
	end
	return self
end

--- Clamp + snap a raw power value into the legal range, on the quantum grid.
function PowerSlider:snap(value)
	local v = tonumber(value)
	if v == nil or v ~= v then
		return self.min
	end
	local q = self.quantum
	v = math.floor(v / q + 0.5) * q
	if v < self.min then
		v = self.min
	elseif v > self.max then
		v = self.max
	end
	-- Guard against float dust from the division above landing just outside the ends.
	if v < self.min then
		v = self.min
	elseif v > self.max then
		v = self.max
	end
	return v
end

--- 0..1 position of a value along the track.
function PowerSlider:fraction(value)
	local span = self.max - self.min
	if span <= 0 then
		return 0
	end
	return math.clamp((self:snap(value) - self.min) / span, 0, 1)
end

--- Value at a 0..1 position.
function PowerSlider:valueAt(fraction)
	local f = math.clamp(tonumber(fraction) or 0, 0, 1)
	return self:snap(self.min + f * (self.max - self.min))
end

--- Value for a touch at logical x on a track of the given width.
function PowerSlider:valueAtX(x, trackWidth)
	local w = tonumber(trackWidth) or 0
	if w <= 0 then
		return self.min
	end
	return self:valueAt((tonumber(x) or 0) / w)
end

--- Convert a horizontal drag delta into a value delta. Used for the whole-track drag, so a thumb
--- that starts mid-track keeps moving relative to where it grabbed instead of teleporting.
function PowerSlider:valueForDrag(startValue, dx, trackWidth)
	local w = tonumber(trackWidth) or 0
	if w <= 0 then
		return self:snap(startValue)
	end
	local span = self.max - self.min
	return self:snap(startValue + (dx / w) * span)
end

--- The knob's centre, in logical pixels from the left edge, for a knob of `knobSize` pixels.
--- Clamped so the knob never overhangs either end of the track.
function PowerSlider:knobX(value, trackWidth, knobSize)
	local w = tonumber(trackWidth) or 0
	local k = math.max(tonumber(knobSize) or 0, 0)
	local travel = math.max(w - k, 0)
	return self:fraction(value) * travel
end

--- Human label. Integers read "50%", fractional quanta keep one decimal.
function PowerSlider:label(value)
	local v = self:snap(value)
	if v == math.floor(v) then
		return string.format("%d%%", math.floor(v))
	end
	return string.format("%.1f%%", v)
end

return PowerSlider
