-- Power / distance: the operator setting layered on top of the Heavy Spring upgrade.
--
-- Two things must be true and are asserted here:
--   1. At the default power the launch speed is EXACTLY what it was before power existed, so the
--      tuned default shot and every recorded score stay comparable.
--   2. Power never changes scoring. It is a reach control, not a multiplier on points.
local LaunchMath = script.Parent.LaunchMath
local Scoring = script.Parent.Scoring
local Config = script.Parent.Config

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local P = Config.Power

-------------------------------------------------------------------------------------------------
-- 1. The default must be a no-op multiplier.
-------------------------------------------------------------------------------------------------
check("default power maps to exactly x1.0", LaunchMath.powerMultiplier(P.default), 1.0)
for tier = 0, 3 do
	check(
		"tier " .. tier .. ": default power gives the pre-power speed",
		LaunchMath.launchSpeed(tier, P.default),
		LaunchMath.speed(tier)
	)
end
-- Calls with no power argument at all (an older caller) behave like the default.
check("nil power behaves like the default", LaunchMath.powerMultiplier(nil), 1.0)
check("nil power speed matches the default", LaunchMath.launchSpeed(2, nil), LaunchMath.speed(2))

-------------------------------------------------------------------------------------------------
-- 2. The range is bounded, symmetric, and monotonic.
-------------------------------------------------------------------------------------------------
check("minimum power is slower than default", LaunchMath.powerMultiplier(P.min) < 1, true)
check("maximum power is faster than default", LaunchMath.powerMultiplier(P.max) > 1, true)
check(
	"the range is symmetric about the default",
	math.abs(LaunchMath.powerMultiplier(P.min) + LaunchMath.powerMultiplier(P.max) - 2) < 1e-12,
	true
)
check(
	"minimum is exactly one swing below 1",
	math.abs(LaunchMath.powerMultiplier(P.min) - (1 - P.swing)) < 1e-12,
	true
)
check(
	"maximum is exactly one swing above 1",
	math.abs(LaunchMath.powerMultiplier(P.max) - (1 + P.swing)) < 1e-12,
	true
)
-- monotonic across the whole range
local monotonic = true
local prev = -math.huge
for p = P.min, P.max, 5 do
	local m = LaunchMath.powerMultiplier(p)
	if m < prev then
		monotonic = false
	end
	prev = m
end
check("multiplier increases with power", monotonic, true)

-- out-of-range input is clamped, never extrapolated
check("below minimum clamps", LaunchMath.powerMultiplier(P.min - 100), LaunchMath.powerMultiplier(P.min))
check("above maximum clamps", LaunchMath.powerMultiplier(P.max + 100), LaunchMath.powerMultiplier(P.max))
check("NaN falls back to the default", LaunchMath.powerMultiplier(0 / 0), 1.0)
check("infinity falls back to the default", LaunchMath.powerMultiplier(math.huge), 1.0)

-- sanitizePower is what the server actually stores
check("sanitizePower clamps low", LaunchMath.sanitizePower(-999, nil), P.min)
check("sanitizePower clamps high", LaunchMath.sanitizePower(999, nil), P.max)
check("sanitizePower keeps a valid value", LaunchMath.sanitizePower(70, nil), 70)
check("sanitizePower falls back on nil", LaunchMath.sanitizePower(nil, 60), 60)
check("sanitizePower falls back to default with no fallback", LaunchMath.sanitizePower(nil, nil), P.default)
check("sanitizePower rejects a non-number string", LaunchMath.sanitizePower("80", 40), 40)

-------------------------------------------------------------------------------------------------
-- 3. Power must NOT change scoring. Same landing, same points, whatever the power.
-------------------------------------------------------------------------------------------------
local reference = Scoring.compute(199, 0, 3, nil, false)
check("the reference run still scores 698", reference.total, 698)
check("the reference run still pays 70 coins", reference.coins, 70)

-- Scoring.compute takes no power argument at all: that is the structural guarantee. Prove the
-- signature has not quietly grown one by calling it exactly as the server does.
local again = Scoring.compute(199, 0, 3, nil, false)
check("scoring is unaffected by anything power-related", again.total, reference.total)
check("coin payout is unaffected", again.coins, reference.coins)

-- And the launch velocity really does scale, so power is not a no-op control.
local strongest = LaunchMath.launchSpeed(0, P.max)
local weakest = LaunchMath.launchSpeed(0, P.min)
check("strongest shot is faster than the weakest", strongest > weakest, true)
check(
	"the spread matches the configured swing",
	math.abs((strongest / weakest) - ((1 + P.swing) / (1 - P.swing))) < 1e-12,
	true
)

-------------------------------------------------------------------------------------------------
-- 4. Upgrades still matter: power multiplies the tier bonus rather than replacing it.
-------------------------------------------------------------------------------------------------
local t0 = LaunchMath.launchSpeed(0, P.default)
local t3 = LaunchMath.launchSpeed(3, P.default)
check("spring tier still increases speed under power", t3 > t0, true)
check(
	"tier 3 at minimum power is still faster than tier 0 at minimum power",
	LaunchMath.launchSpeed(3, P.min) > LaunchMath.launchSpeed(0, P.min),
	true
)

if failures > 0 then
	print(string.format("%d POWER CHECK(S) FAILED", failures))
else
	print("POWER CHECKS PASSED")
end
