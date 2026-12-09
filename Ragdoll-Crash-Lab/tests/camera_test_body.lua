-- Camera placement regression tests (brief section 2).
--
-- These mirror CameraRig.clampToCourse exactly. The original bug: the chase camera clamped
-- forward travel as a POSITIVE +Z range, but lanes travel along NEGATIVE Z (CourseBuilder.at),
-- which pushed the camera to the far end of the course instead of behind Buster.
--
-- OFFSET_Y / OFFSET_Z below mirror CameraRig.lua's OFFSET_NEAR (0, 7, 17) / OFFSET_FAR (0, 9, 20).
-- Keep them in sync if the camera tuning changes.
local function vec(x,y,z) return {X=x,Y=y,Z=z} end

-- replicate clampToCourse with the real constants
local COURSE_START_D, COURSE_END_D = -25, 335
local COURSE_HALF_WIDTH, WALL_H = 45, 14
local MIN_CAM_Y, CAM_WALL_MARGIN = 4, 3
local FOLLOW_D_MIN, FOLLOW_D_MAX = COURSE_START_D - 6, COURSE_END_D + 14

local function clampToCourse(p)
  local d = math.clamp(-p.Z, FOLLOW_D_MIN, FOLLOW_D_MAX)
  local lateral = p.X
  local y = math.max(p.Y, MIN_CAM_Y)
  if y <= WALL_H + 2 then
    lateral = math.clamp(lateral, -(COURSE_HALF_WIDTH - CAM_WALL_MARGIN), COURSE_HALF_WIDTH - CAM_WALL_MARGIN)
  end
  return vec(lateral, y, -d)
end

local function check(name, got, want)
  print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

-- Buster at 199 studs down the course => lane-space z = -199, y = 12
local torso = vec(0, 12, -199)
local OFFSET_Y, OFFSET_Z = 9, 20
-- camera goes BEHIND (toward +Z, i.e. back up the course) and up
local desired = clampToCourse(vec(torso.X, torso.Y + OFFSET_Y, torso.Z + OFFSET_Z))
check("camera stays behind Buster (+Z = uphill)", desired.Z > torso.Z, true)
check("camera is above Buster", desired.Y > torso.Y, true)
check("camera height is torso+offset", desired.Y, 21)
check("camera trails by OFFSET_Z", desired.Z, -179)
-- forward distance of the camera must be LESS than Buster's
check("camera d < Buster d (trailing)", -desired.Z < -torso.Z, true)

-- near the end wall: camera must not be pushed past the end clamp in the WRONG direction
local late = clampToCourse(vec(0, 10, -COURSE_END_D + 5))
check("late-run camera not clamped to +Z", late.Z <= 0, true)
check("late-run camera d <= FOLLOW_D_MAX", -late.Z <= FOLLOW_D_MAX, true)

-- behind the deck: camera may trail to the deck clamp but no further
local early = clampToCourse(vec(0, 10, 90))
check("early camera clamped at FOLLOW_D_MIN", -early.Z, FOLLOW_D_MIN)

-- lateral clamp inside the walls
local wide = clampToCourse(vec(200, 6, -100))
check("lateral clamped inside the wall", wide.X, COURSE_HALF_WIDTH - CAM_WALL_MARGIN)

-- above the walls the lateral clamp is released
local high = clampToCourse(vec(200, 40, -100))
check("lateral free above wall height", high.X, 200)

-- floor clamp
local low = clampToCourse(vec(0, -5, -100))
check("camera never dips under the road", low.Y, MIN_CAM_Y)

-- frame-rate independence: same result at 30 and 240 fps
local function sim(fps, total)
  local v, target = 0, 1
  local steps = math.floor(total * fps)
  for _ = 1, steps do
    v = v + (target - v) * (1 - math.exp(-8 * (total / steps)))
  end
  return v
end
local a, b = sim(30, 1), sim(240, 1)
check("smoothing is frame-rate independent", math.abs(a - b) < 0.01, true)

---------------------------------------------------------------------------------------------------
-- Ready-view framing: the barrel, the loaded Buster and the first crate group must all be inside
-- the frustum, the horizon must stay level, and the player's avatar must not sit over the barrel.
-- Mirrors CameraRig.ready -- READY_RIGHT / READY_UP / READY_BEHIND / READY_FOV must stay in sync.
---------------------------------------------------------------------------------------------------
local READY_RIGHT, READY_UP, READY_BEHIND = 26, 17, 31
local READY_LOOK_AHEAD, READY_LOOK_UP, READY_FOV = 46, 6, 62

do
  local function v(x, y, z) return { X = x, Y = y, Z = z } end
  local function sub(a, b) return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
  local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
  local function norm(a)
    local m = math.sqrt(dot(a, a))
    return v(a.X / m, a.Y / m, a.Z / m)
  end
  local function cross(a, b) return v(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end

  local eye = v(READY_RIGHT, READY_UP, READY_BEHIND) -- behind = +Z (forward is -Z)
  local target = v(0, READY_LOOK_UP, -READY_LOOK_AHEAD)
  local fwd = norm(sub(target, eye))
  local right = norm(cross(fwd, v(0, 1, 0)))
  local up = cross(right, fwd)
  local tanV = math.tan(math.rad(READY_FOV / 2))
  local tanH = tanV * (16 / 9)

  local function screenX(p)
    local d = sub(p, eye)
    local z = dot(d, fwd)
    return dot(d, right) / z, z
  end
  local function visible(p)
    local d = sub(p, eye)
    local z = dot(d, fwd)
    if z <= 0.1 then
      return false
    end
    return math.abs(dot(d, right) / z) <= tanH and math.abs(dot(d, up) / z) <= tanV
  end

  -- the things the ready view exists to show
  check("ready view frames the barrel", visible(v(0, 7, -10)), true)
  check("ready view frames loaded Buster", visible(v(0, 12.5, -15.6)), true)
  check("ready view frames crate stack A", visible(v(0, 2, -72)), true)
  check("ready view frames crate stack C", visible(v(14, 2, -126)), true)
  check("ready view shows the road ahead", visible(v(0, 0, -60)), true)

  -- horizon level: the camera's up vector must have no roll against world up
  check("ready horizon is level", math.abs(dot(up, v(0, 1, 0)) - 1) < 0.02, true)

  -- avatar separation: the spawn point must be meaningfully left of the barrel, not on top of it
  local ax = screenX(v(-13, 3, 6.5))
  local bx = screenX(v(0, 7, -10))
  check("avatar does not sit over the barrel", math.abs(ax - bx) > 0.25, true)

  -- the camera must be behind the launcher: its forward distance d is negative (up-course)
  check("ready camera sits behind the deck (d < 0)", -eye.Z < 0, true)
end


-------------------------------------------------------------------------------------------------
-- Camera ownership contract (the measured movement bug).
-------------------------------------------------------------------------------------------------
-- The bug: CameraRig.ready() forced CameraType = Scriptable and re-bound the camera EVERY frame,
-- while movement itself was never disabled. So the player could walk -- they just could not see
-- where they were going, and had no mouse-look. The fix is that aiming is a deliberate mode: the
-- camera is only Scriptable while aiming or chasing, and returning to normal walking always hands
-- BOTH the camera and the controls back.
--
-- These checks are structural, against the real source, because the failure mode was an
-- interaction between two functions rather than bad arithmetic.
local src = SRC_CameraRig

local function count(pattern)
  local n = 0
  for _ in src:gmatch(pattern) do n = n + 1 end
  return n
end

-- 1. There must be an explicit explore() entry point.
check("CameraRig exposes explore()", src:find("function CameraRig%.explore%(%)") ~= nil, true)
-- 2. Every place that disables the controls must be inside an aiming/flying path.
-- Movement is NEVER held while aiming now (the operator can walk around the launcher); the only
-- place the controls are held is during flight, where the avatar must not wander into the lane.
check("controls are held in exactly one place (flight)", count("setControlsEnabled%(false%)"), 1)
-- 3. restore() must re-enable the controls unconditionally, not just if a chase was running.
local function bodyOf(name)
  -- Depth-aware: count if/for/while/function/do against "end" so an inner block does not
  -- truncate the body. A naive "up to the next end" stopped at the first inner `end` inside
  -- ready() and reported a false failure the first time this test was written.
  -- ready(folder) takes an argument, explore() does not: match the opening paren, not "()".
  local start = src:find("function CameraRig%." .. name .. "%(")
  if not start then return nil end
  local rest = src:sub(start)
  local lines = {}
  for line in rest:gmatch("[^\n]*") do
    lines[#lines + 1] = line
  end
  local depth = 0
  local out = {}
  for _, line in ipairs(lines) do
    out[#out + 1] = line
    -- strip strings and comments crudely; the file has no "end" inside a string literal
    local code = line:gsub("%-%-.*", "")
    for word in code:gmatch("%a+") do
      if word == "function" or word == "if" or word == "for" or word == "while" or word == "do" then
        depth = depth + 1
      elseif word == "end" then
        depth = depth - 1
      end
    end
    if depth <= 0 and #out > 1 then
      return table.concat(out, "\n")
    end
  end
  return table.concat(out, "\n")
end
local restoreBody = bodyOf("restore")
check("restore() exists and has a body", restoreBody ~= nil, true)
if restoreBody then
  check("restore() re-enables the controls", restoreBody:find("setControlsEnabled%(true%)") ~= nil, true)
  check("restore() returns the camera to Custom", restoreBody:find("CameraType = Enum%.CameraType%.Custom") ~= nil, true)
end
-- 4. explore() must do the same three things.
local exploreBody = bodyOf("explore")
if exploreBody then
  check("explore() uses the default camera", exploreBody:find("CameraType = Enum%.CameraType%.Custom") ~= nil, true)
  check("explore() restores movement", exploreBody:find("setControlsEnabled%(true%)") ~= nil, true)
  check("explore() unbinds the render step", exploreBody:find("unbind%(%)") ~= nil, true)
  check("explore() clears the aim eye", exploreBody:find("readyEye, readyTarget = nil") ~= nil, true)
end
-- 5. ready() must hold movement, and must not be the only way to reach a Scriptable camera.
local readyBody = bodyOf("ready")
-- ready() must NOT disable movement: free movement inside the launcher is a product requirement,
-- and the framed camera plus the off-deck auto-exit is what keeps that usable.
check("ready() leaves movement enabled", readyBody ~= nil and readyBody:find("setControlsEnabled%(false%)") == nil, true)
-- 6. The dead helper from the previous design must be gone: a defined-but-never-called function is
--    exactly the kind of leftover that makes a state machine impossible to reason about.
check("the unused respawnHandled helper is gone", src:find("respawnHandled") == nil, true)
-- 7. The aim mode must be the default-off state: the module starts in explore, not in aim.
check("the rig starts in explore mode", src:find('local mode = "explore"') ~= nil, true)
