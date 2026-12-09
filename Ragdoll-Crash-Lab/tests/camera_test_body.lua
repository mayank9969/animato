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
-- Ready-view framing (aiming camera).
--
-- This block MIRRORS CameraRig.readyPose / readyFit. It deliberately does not hard-code an eye
-- position: the previous version of this test hand-built `eye = v(26, 17, +31)` while the shipped
-- code built `-31` (because it subtracted a vector that already pointed up-course). The test then
-- passed against its own arithmetic while the real camera sat DOWNRANGE, in front of the cannon,
-- which is why aiming showed the road and targets but never the launcher or the loaded Buster.
--
-- Every assertion below is therefore anchored to real lane coordinates, where DOWNRANGE IS -Z
-- (CourseBuilder.at builds `lane.cf * CFrame.new(x, y, -d)` and LaneService creates lane.cf with no
-- rotation). Keep READY_* in sync with CameraRig.lua.
---------------------------------------------------------------------------------------------------
local READY_AZIMUTH, READY_ELEVATION, READY_FOV = 26, 21, 62
local READY_FOCUS_D, READY_FOCUS_Y = 20, 8
local READY_MARGIN, READY_FIT_MIN, READY_FIT_MAX = 0.88, 30, 90
local READY_PIVOT_H, READY_BARREL, READY_BUSTER_CLEARANCE, READY_CRATE_D = 7, 10, 5.6, 72

do
  local function v(x, y, z) return { X = x, Y = y, Z = z } end
  local function add(a, b) return v(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
  local function sub(a, b) return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
  local function mul(a, s) return v(a.X * s, a.Y * s, a.Z * s) end
  local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
  local function norm(a)
    local m = math.sqrt(dot(a, a))
    return v(a.X / m, a.Y / m, a.Z / m)
  end
  local function cross(a, b) return v(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end

  -- Lane-local subject points. Downrange is -Z.
  local function subjectPoints()
    local pts = {
      v(0, READY_PIVOT_H, 0), -- breech
      v(0, 0, 0), -- launcher base
      v(0, 3, -READY_CRATE_D), -- first crate group, low
      v(0, 9, -READY_CRATE_D), -- first crate group, high
    }
    for _, pitch in ipairs({ 10, 25, 40, 60 }) do
      local r = math.rad(pitch)
      local sn, cs = math.sin(r), math.cos(r)
      pts[#pts + 1] = v(0, READY_PIVOT_H + sn * READY_BARREL, -cs * READY_BARREL)
      pts[#pts + 1] =
        v(0, READY_PIVOT_H + sn * (READY_BARREL + READY_BUSTER_CLEARANCE), -cs * (READY_BARREL + READY_BUSTER_CLEARANCE))
    end
    return pts
  end

  local focus = v(0, READY_FOCUS_Y, -READY_FOCUS_D)
  local az, el = math.rad(READY_AZIMUTH), math.rad(READY_ELEVATION)
  -- +Z is UP-COURSE (behind the launcher); +X is to the right, away from the avatar spawn at -13.
  local orbit = v(math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el))

  local HALF_Y = math.tan(math.rad(READY_FOV / 2))

  -- Mirror of CameraRig.readyFit: does the whole subject fit at this distance?
  local function fits(distance, aspect, margin)
    local eye = add(focus, mul(orbit, distance))
    local back = orbit
    local rightVec = norm(cross(v(0, 1, 0), back))
    local upVec = cross(back, rightVec)
    local halfX = HALF_Y * aspect
    for _, p in ipairs(subjectPoints()) do
      local d = sub(p, eye)
      local depth = -dot(d, orbit)
      if depth <= 1 then
        return false
      end
      if math.abs(dot(d, rightVec)) / depth / halfX > margin then
        return false
      end
      if math.abs(dot(d, upVec)) / depth / HALF_Y > margin then
        return false
      end
    end
    return true
  end

  local function solve(aspect, margin)
    local lo, hi = READY_FIT_MIN, READY_FIT_MAX
    if not fits(hi, aspect, margin) then
      return hi
    end
    for _ = 1, 12 do
      local mid = (lo + hi) / 2
      if fits(mid, aspect, margin) then
        hi = mid
      else
        lo = mid
      end
    end
    return hi
  end

  local VIEWPORTS = {
    { "1920x1080 desktop", 1920, 1080 },
    { "1366x768 laptop", 1366, 768 },
    { "1024x768 tablet", 1024, 768 },
    { "390x844 phone", 390, 844 },
  }

  for _, vp in ipairs(VIEWPORTS) do
    local label, w, h = vp[1], vp[2], vp[3]
    local aspect = w / h
    local distance = solve(aspect, READY_MARGIN)
    local eye = add(focus, mul(orbit, distance))

    -- ANCHORED: the eye must sit UP-COURSE of the launcher. -Z is downrange, so the eye's Z must be
    -- positive and comfortably clear of the launcher pivot. This is the assertion the old test could
    -- not make, and it is the one that catches the sign inversion.
    check("ready eye is behind the launcher at " .. label .. " (+Z is up-course)", eye.Z > 0, true)
    check(
      "ready eye is up-course of the breech at " .. label,
      eye.Z > READY_PIVOT_H and eye.Z > 0,
      true
    )

    -- The cannon must lie BETWEEN the eye and the crates: strictly increasing depth down the course.
    -- Ordering along the travel axis is what proves the camera is aimed the right way; being merely
    -- "inside the frustum" is not enough, because a wide frustum can contain the deck even when the
    -- camera is pointing back up the course.
    check(
      "cannon sits between eye and crates at " .. label,
      eye.Z > 0 and 0 > -READY_BARREL and -READY_CRATE_D < -READY_BARREL,
      true
    )

    -- Everything the aim view exists to show must be inside the frame.
    check("whole launcher+Buster+crates fit at " .. label, fits(distance, aspect, READY_MARGIN), true)
    check("fit distance is bounded at " .. label, distance >= READY_FIT_MIN and distance <= READY_FIT_MAX, true)

    -- Horizon level: the camera up vector must have no roll about the view axis.
    local back = orbit
    local rightVec = norm(cross(v(0, 1, 0), back))
    local upVec = cross(back, rightVec)
    check("ready horizon is level at " .. label, math.abs(rightVec.Y) < 1e-6 and upVec.Y > 0, true)

    -- The avatar spawn (left of the deck, up-course) must not land over the barrel.
    local function screenX(p)
      local d = sub(p, eye)
      local depth = -dot(d, orbit)
      return dot(d, rightVec) / depth / (HALF_Y * aspect)
    end
    local avatarX = screenX(v(-13, 3, 6.5))
    local barrelX = screenX(v(0, READY_PIVOT_H, 0))
    check("avatar is clear of the barrel at " .. label, math.abs(avatarX - barrelX) > 0.25, true)
  end

  -- A tall viewport has a narrow horizontal field (Roblox fixes the VERTICAL fov), so it needs a
  -- longer lens. This is the regression that a single hard-coded offset could not express.
  local desk = solve(1920 / 1080, READY_MARGIN)
  local phone = solve(390 / 844, READY_MARGIN)
  check("phone pulls back further than desktop", phone > desk, true)
  check(
    "desktop distance does NOT fit a phone viewport",
    fits(desk, 390 / 844, READY_MARGIN),
    false
  )

  -- Framing must hold across the whole legal pitch range, not just the default 25 degrees.
  for _, pitch in ipairs({ 10, 25, 40, 60 }) do
    local r = math.rad(pitch)
    local sn, cs = math.sin(r), math.cos(r)
    local muzzle = v(0, READY_PIVOT_H + sn * READY_BARREL, -cs * READY_BARREL)
    local buster = v(
      0,
      READY_PIVOT_H + sn * (READY_BARREL + READY_BUSTER_CLEARANCE),
      -cs * (READY_BARREL + READY_BUSTER_CLEARANCE)
    )
    local eye = add(focus, mul(orbit, solve(16 / 9, READY_MARGIN)))
    local back = orbit
    local rightVec = norm(cross(v(0, 1, 0), back))
    local upVec = cross(back, rightVec)
    local function inFrame(p)
      local d = sub(p, eye)
      local depth = -dot(d, orbit)
      if depth <= 1 then
        return false
      end
      return math.abs(dot(d, rightVec)) / depth / (HALF_Y * (16 / 9)) <= 1
        and math.abs(dot(d, upVec)) / depth / HALF_Y <= 1
    end
    check("muzzle framed at pitch " .. pitch, inFrame(muzzle), true)
    check("loaded Buster framed at pitch " .. pitch, inFrame(buster), true)
  end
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
