--!nocheck
-- TouchInput.lua (ModuleScript, client)
--
-- The gesture arbiter for touch aiming. Deliberately contains NO Roblox types: it is a pure state
-- machine over (touch id, x, y) so the ownership rules can be unit-tested in a plain Luau runtime.
-- init.client.lua feeds it real input and applies the deltas.
--
-- WHY THIS EXISTS
--   The previous build began an aim drag from UserInputService.InputChanged whenever *any* touch
--   moved while no drag was active. InputBegan reports `gameProcessed` so a press that started on a
--   button was ignored, but InputChanged does NOT report it -- so a second finger that landed on the
--   Power button and then slid was read as an aim drag. Worse, a single touch could be claimed by
--   the aim pad AND drive the slider, because nothing remembered which id had claimed what.
--
-- THE RULES (each one is asserted in tests/touch_test_body.lua)
--   1. Exactly one touch owns the aim gesture at a time.
--   2. Exactly one touch owns the power slider at a time (they are separate gestures on purpose:
--      dragging the barrel and dragging the slider are different intentions).
--   3. A touch that begins in the "ui" region is never claimed by anything.
--   4. A second touch cannot hijack an owned gesture; it is simply not the owner and reports nothing.
--   5. Only the OWNING id ever produces a delta, so unrelated fingers move nothing.
--   6. cancelAll() drops every owner, which is what touch cancellation, menu opening, exiting the
--      launcher, respawn and state changes all call.
--
-- Ownership is tracked by the touch's own identity (an opaque id), never by count or by "the last
-- one". That is what makes rules 3-5 hold when three fingers are on the screen at once.

local TouchInput = {}
TouchInput.__index = TouchInput

-- Regions a touch can begin in. "ui" is the catch-all for everything that is not a game surface.
local AIM = "aimPad"
local POWER = "powerSlider"
local UI = "ui"

TouchInput.AIM = AIM
TouchInput.POWER = POWER
TouchInput.UI = UI

function TouchInput.new()
	local self = setmetatable({}, TouchInput)
	self.aimOwner = nil
	self.powerOwner = nil
	self.last = {} -- [id] = { x = , y = }
	self.claims = 0 -- lifetime count of successful claims, for tests/diagnostics
	self.rejected = 0 -- lifetime count of refused claims
	return self
end

--- Which surface did a point land on? `regions` is an ordered list of
--- { name = "aimPad"|"powerSlider", x, y, w, h }. Later entries win, so a slider drawn on top of
--- the pad claims the touch (the UI is layered, and the topmost thing is what the finger hit).
function TouchInput.regionAt(regions, x, y)
	if type(regions) ~= "table" then
		return UI
	end
	local found = UI
	for _, r in ipairs(regions) do
		if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
			found = r.name or UI
		end
	end
	return found
end

--- Begin a touch. Returns the region actually granted ("aimPad" / "powerSlider") or nil.
--- Passing region == nil/"ui" always returns nil: UI presses must never become aim gestures.
function TouchInput:begin(id, x, y, region)
	if id == nil then
		return nil
	end
	-- A repeated begin for an id that already owns something is a duplicate event, not a new
	-- gesture: keep the existing owner rather than stacking a second claim on the same id.
	if id == self.aimOwner then
		self.last[id] = { x = x, y = y }
		return AIM
	end
	if id == self.powerOwner then
		self.last[id] = { x = x, y = y }
		return POWER
	end

	if region == AIM and self.aimOwner == nil then
		self.aimOwner = id
		self.last[id] = { x = x, y = y }
		self.claims = self.claims + 1
		return AIM
	elseif region == POWER and self.powerOwner == nil then
		self.powerOwner = id
		self.last[id] = { x = x, y = y }
		self.claims = self.claims + 1
		return POWER
	end

	-- Refused: either it began on the UI, or another finger already owns that gesture.
	self.rejected = self.rejected + 1
	self.last[id] = { x = x, y = y }
	return nil
end

--- Move a touch. Returns (region, dx, dy) ONLY for the owning id, otherwise nil.
--- This is the whole anti-hijack rule in one place.
function TouchInput:move(id, x, y)
	local prev = self.last[id]
	if not prev then
		return nil
	end
	local dx, dy = x - prev.x, y - prev.y
	prev.x, prev.y = x, y
	-- A zero-delta move still updates the anchor but is not worth reporting.
	if id == self.aimOwner then
		return AIM, dx, dy
	elseif id == self.powerOwner then
		return POWER, dx, dy
	end
	return nil
end

--- End / cancel a single touch. Frees whatever it owned.
function TouchInput:endTouch(id)
	self.last[id] = nil
	if id == self.aimOwner then
		self.aimOwner = nil
	end
	if id == self.powerOwner then
		self.powerOwner = nil
	end
end

--- Drop every owner. Called on touch interruption, menu opening, exit, respawn and state change.
--- Returns the number of owners it actually dropped, so a caller (and a test) can tell "this
--- cleaned something up" apart from "this ran and there was nothing to clean". That distinction is
--- what a stale-gesture bug looks like: the cleanup runs but never had an owner to release.
function TouchInput:cancelAll()
	local dropped = 0
	if self.aimOwner ~= nil then
		dropped = dropped + 1
	end
	if self.powerOwner ~= nil then
		dropped = dropped + 1
	end
	self.aimOwner = nil
	self.powerOwner = nil
	self.last = {}
	return dropped
end

function TouchInput:ownsAim()
	return self.aimOwner ~= nil
end

function TouchInput:ownsPower()
	return self.powerOwner ~= nil
end

--- Is this id the thing currently steering the barrel? Used by the input layer to decide whether a
--- movement delta belongs to aiming or to the default camera.
function TouchInput:isAimOwner(id)
	return id ~= nil and id == self.aimOwner
end

return TouchInput
