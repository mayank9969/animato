-- Pure, server-authoritative special-move timing for nest guardians.
-- The fox pounce is telegraphed, dodgeable, and has a recovery window; it never changes capture range.
local GuardianTactics = {}

function GuardianTactics.step(ability, state, now, distance)
	if not ability then
		return "chase", state or {}
	end
	state = state or { phase = "idle", nextAt = 0 }
	state.phase = state.phase or "idle"
	state.nextAt = state.nextAt or 0

	if state.phase == "windup" then
		if distance > (ability.cancelDistance or math.huge) then
			state.phase = "idle"
			state.direction = nil
			return "chase", state
		end
		if now < (state.windupUntil or 0) then
			return "windup", state
		end
		state.phase = "burst"
		state.burstUntil = (state.windupUntil or now) + (ability.burstSeconds or 0)
		return "burst", state
	elseif state.phase == "burst" then
		if now < (state.burstUntil or 0) then
			return "burst", state
		end
		state.phase = "idle"
		state.direction = nil
		return "chase", state
	end

	if distance <= (ability.triggerDistance or 0) and now >= state.nextAt then
		state.phase = "windup"
		state.windupUntil = now + (ability.windupSeconds or 0)
		state.nextAt = state.windupUntil + (ability.burstSeconds or 0) + (ability.cooldownSeconds or 0)
		return "windup", state
	end
	return "chase", state
end

return GuardianTactics
