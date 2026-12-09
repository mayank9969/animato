// Runs the headless test bodies against the real source with the standalone Luau CLI.
// `luau` must be on PATH (build it from https://github.com/luau-lang/luau) or pass LUAU=/path/to/luau.
// Usage: node tools/run-scoring-tests.mjs
//
// Two suites:
//   tests/scoring_test_body.lua       - scoring + coins (the two spec examples must match exactly)
//   tests/presentation_test_body.lua  - announcer queue, camera smoothing, layout invariants
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const rd = (p) => fs.readFileSync(path.join(root, p), "utf8");
const shared = "src/ReplicatedStorage/CrashLab/";
const client = "src/StarterPlayer/StarterPlayerScripts/CrashLabClient/";

// Shims for the handful of Roblox globals our modules touch at load time.
// The announcer's own clock is injected by the test, so time here is deterministic.
const prelude = [
  "Color3={fromRGB=function(r,g,b) return {r,g,b} end}",
  "Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k..'.'..k2 end}) end})",
  "local script={Parent={}}",
  "local function load(name, body)",
  "  local chunk = assert(loadstring(body, name))",
  "  return chunk()",
  "end",
].join("\n");

function wrap(name, file) {
  return `do ${prelude}\nlocal function mod()\n${rd(file)}\nend\nreturn mod()\nend`;
}

// Convert JSON text to a Luau table literal. Used to feed the pinned Roblox API index into a suite
// as real data, so the test can validate against the engine's actual surface instead of a stub.
function toLuauTable(jsonText) {
  const v = JSON.parse(jsonText);
  const walk = (x) => {
    if (x === null) return "nil";
    if (Array.isArray(x)) return "{" + x.map(walk).join(",") + "}";
    if (typeof x === "object")
      return "{" + Object.entries(x).map(([k, val]) => `[${JSON.stringify(k)}]=${walk(val)}`).join(",") + "}";
    if (typeof x === "string") return JSON.stringify(x);
    return String(x);
  };
  return walk(v);
}

function runSuite(name, parts, bodyFile, extraDefs) {
  const chunks = [];
  chunks.push("local script={Parent={}}");
  chunks.push(
    "Color3={fromRGB=function(r,g,b) return {r,g,b} end, new=function(r,g,b) return {r,g,b} end}",
    "Vector2={new=function(x,y) return {X=x,Y=y} end}",
    "UDim={new=function(a,b) return {Scale=a,Offset=b} end}",
    "UDim2={fromOffset=function(x,y) return {X={Offset=x},Y={Offset=y}} end, fromScale=function(x,y) return {X={Scale=x},Y={Scale=y}} end, new=function() return {} end}",
    "typeof=function(v) return type(v) end",
    "TweenInfo={new=function() return {} end}",
    "TweenService={Create=function() return {Play=function() end, Completed={Connect=function() end}} end}",
    "Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k..'.'..k2 end}) end})",
    "Instance={new=function() return {Play=function() end, Stop=function() end, Parent=nil} end}",
    "SoundService={FindFirstChildOfClass=function() return nil end}",
    "workspace={FindFirstChild=function() return nil end}",
    "local MODS = {}",
    "local RS_STUB = {}",
    "function RS_STUB.WaitForChild(_, name) return MODS[name] or RS_STUB end",
    "RS_STUB.CrashLab = RS_STUB",
    "game={GetService=function(_, n) if n == 'ReplicatedStorage' then return RS_STUB end return {} end, FindService=function() return nil end}",
    "task={delay=function() end, defer=function() end, spawn=function() end}"
  );
  // Config first: everything else requires it.
  const configSrc = rd(shared + "Config.lua").replace(/^--!nocheck\s*/m, "");
  chunks.push(`local function mod_Config()\n${configSrc}\nend`);
  chunks.push("local Config = mod_Config()");
  // Modules here use the Roblox require(script.Parent.X) idiom; resolve it to our locals.
  chunks.push("script.Parent.Config = Config");
  chunks.push("MODS.Config = Config");
  // script.Parent.X resolves through MODS, so server siblings (and test stubs registered in
  // MODS) behave like real ModuleScript children.
  chunks.push("script = setmetatable({ Parent = {} }, { __index = function(t, k) return MODS[k] or t[k] end })");
  chunks.push("script.Parent = setmetatable({}, { __index = function(_, k) return MODS[k] end })");
  chunks.push(
    "function require(target) if type(target) == 'string' then error('require: unresolved ' .. target) end return target end"
  );
  // Service stubs must exist BEFORE the modules are loaded, because a module reads its
  // dependencies at load time (e.g. `local C = Build.Colors`).
  if (extraDefs) chunks.push(extraDefs);
  for (const [varName, file] of parts) {
    const src = rd(file).replace(/^--!nocheck\s*/m, "");
    chunks.push(`local function mod_${varName}()\n${src}\nend`);
    chunks.push(`local ${varName} = mod_${varName}()`);
    chunks.push(`script.Parent.${varName} = ${varName}`);
    chunks.push(`MODS.${varName} = ${varName}`);
  }
  chunks.push(rd(bodyFile));
  const out = chunks.join("\n");
  const tmp = path.join(os.tmpdir(), `crashlab_${name}.lua`);
  fs.writeFileSync(tmp, out);

  const luau = process.env.LUAU || "luau";
  const r = spawnSync(luau, [tmp], { encoding: "utf8" });
  if (r.error) {
    console.error(`\nCould not run the Luau CLI (${luau}): ${r.error.message}`);
    console.error("Install Luau or set LUAU=/path/to/luau. Tests were NOT run.\n");
    process.exit(2);
  }
  process.stdout.write(r.stdout || "");
  process.stderr.write(r.stderr || "");
  const failed = (r.stdout || "").split("\n").filter((l) => l.startsWith("FAIL")).length;
  return { status: r.status ?? 1, failed };
}

let failures = 0;

console.log("== SCORING ==");
{
  const res = runSuite(
    "scoring",
    [
      ["Scoring", shared + "Scoring.lua"],
      ["Config", shared + "Config.lua"],
    ],
    "tests/scoring_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== PRESENTATION (announcer, camera, layout) ==");
{
  const res = runSuite(
    "presentation",
    [
      ["Scoring", shared + "Scoring.lua"],
      ["Announcer", client + "Announcer.lua"],
    ],
    "tests/presentation_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== RETRY / SINGLE PAYOUT (RunController) ==");
{
  // RunController pulls in server siblings and Roblox services. Provide inert stubs that are
  // just real enough for the state machine: no instances, no physics, no yields.
  const serverStubs = [
    "local LANE = nil",
    "local function stubOf(name) return setmetatable({}, { __index = function() return function() end end, __newindex = function() end }) end",
    "local MODS_BUILD = stubOf('Build')",
    "MODS.Build = MODS_BUILD",
    "MODS_BUILD.Colors = { White = 0, Yellow = 0, Red = 0, Blue = 0, DarkBlue = 0, Concrete = 0, Black = 0, Orange = 0, Green = 0, Purple = 0, Teal = 0 }",
    "MODS.DataService = { get = function() return nil end, markDirty = function() end }",
    // all() must mirror LANE: RunController.step() iterates it, so a stub that always returns {}
    // silently skips the whole monitor loop and any payout test would be vacuous.
    "MODS.LaneService = { get = function() return LANE end, all = function() if LANE then return { LANE } end return {} end }",
    "MODS.CourseBuilder = { aimLauncher = function() end, updateLauncherVisuals = function() end, clearProps = function() end, buildProps = function() end, releaseProps = function() end }",
    "MODS.DummyBuilder = { build = function() return nil end, mainParts = function() return {} end, setAnchored = function() end, attachHatToCharacter = function() end }",
    "MODS.PlayerState = { event = function() end, push = function() end }",
    "warn = function() end",
    "workspace = { Raycast = function() return nil end, Gravity = 196.2, FindFirstChild = function() return nil end }",
    "RaycastParams = { new = function() return { FilterDescendantsInstances = {} } end }",
    "CFrame = { new = function() return { Position = { X=0,Y=0,Z=0 }, LookVector = { X=0,Y=0,Z=-1 } } end, Angles = function() return {} end }",
    "Vector3 = { new = function(x,y,z) return { X=x or 0, Y=y or 0, Z=z or 0, Magnitude=0, Unit={X=0,Y=0,Z=0} } end, zero = { X=0,Y=0,Z=0 } }",
    "PhysicalProperties = { new = function() return {} end }",
    "LANE = LANE",
  ].join("\n");
  const res = runSuite(
    "retry",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
      ["RunController", "src/ServerScriptService/CrashLabServer/RunController.lua"],
    ],
    "tests/retry_test_body.lua",
    serverStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== COSMETICS (Stage 5) ==");
{
  // A rig stub rich enough for Cosmetics.apply: Instances with Size/CFrame/Parent and the two
  // properties the physics contract is about (Massless, CanCollide).
  const cosmeticStubs = [
    "local ALL = {}",
    "ALL = ALL",
    "local function stubInstance(class, name)",
    "  local o = { ClassName = class, Name = name or class, children = {}, Parent = nil, Massless = false, CanCollide = true, CFrame = nil }",
    "  function o.IsA(self, c) return self.ClassName == c or (c == 'BasePart' and (self.ClassName == 'Part' or self.ClassName == 'MeshPart')) end",
    "  function o.GetChildren(self) return self.children end",
    "  function o.GetDescendants(self)",
    "    local out = {}",
    "    for _, c in ipairs(self.children) do out[#out+1] = c for _, d in ipairs(o.GetDescendants(c)) do out[#out+1] = d end end",
    "    return out",
    "  end",
    "  function o.Destroy(self) self.Parent = nil end",
    "  function o.SetAttribute(self, k, v) self['__attr_' .. k] = v end",
    "  function o.GetAttribute(self, k) return self['__attr_' .. k] end",
    "  return o",
    "end",
    "stubInstance = stubInstance",
    "Instance = { new = function(class) local o = stubInstance(class) ALL[#ALL+1] = o return o end }",
    "Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. '.' .. k2 end }) end })",
    "Color3 = { fromRGB = function(r,g,b) return { r, g, b } end, new = function(r,g,b) return { r, g, b } end }",
    "Vector3 = { new = function(x,y,z) return { X = x, Y = y, Z = z } end }",
    "UDim2 = { fromOffset = function() return {} end, fromScale = function() return {} end }",
    // CFrame needs real composition: every cosmetic detail is placed with `parent.CFrame * rel`.
    // Without __mul the builders raise, apply() swallows it (correctly, by design) and the parts
    // silently never appear - which is exactly the bug this stub now prevents.
    "local CFm = {}",
    "CFm.__index = CFm",
    "local function CFnew(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, CFm) end",
    "function CFm.__mul(a, b)",
    "  if getmetatable(b) ~= CFm then error('CFrame * non-CFrame', 2) end",
    "  return CFnew(a.X + b.X, a.Y + b.Y, a.Z + b.Z)",
    "end",
    "CFrame = { new = function(x,y,z) return CFnew(x,y,z) end, Angles = function() return CFnew(0,0,0) end }",
    "PhysicalProperties = { new = function() return {} end }",
    "warn = function() end",
    // Build is stubbed: this suite is about the cosmetic layer, not about part construction.
    "MODS.Build = {",
    "  Colors = { White = 0, Yellow = 0, Red = 0, Blue = 0, DarkBlue = 0, Concrete = 0, Black = 0, Orange = 0, Green = 0, Purple = 0, Teal = 0 },",
    "  decor = function(over) local t = { Massless = true, CanCollide = false } for k,v in pairs(over or {}) do t[k]=v end return t end,",
    "  part = function(parent, name, size, cf, color, material, props)",
    "    local p = stubInstance('Part', name)",
    "    p.Size = size p.CFrame = cf",
    "    if props then if props.Massless ~= nil then p.Massless = props.Massless end if props.CanCollide ~= nil then p.CanCollide = props.CanCollide end end",
    "    p.costume = true",
    "    p.Parent = parent table.insert(parent.children, p)",
    "    return p",
    "  end,",
    "  ball = function(parent, name, r, cf, color, material, props)",
    "    local p = stubInstance('Part', name) p.Shape = 'Ball' p.Size = r p.CFrame = cf",
    "    if props then if props.Massless ~= nil then p.Massless = props.Massless end if props.CanCollide ~= nil then p.CanCollide = props.CanCollide end end",
    "    p.costume = true p.Parent = parent table.insert(parent.children, p) return p",
    "  end,",
    // weld() is where a cosmetic part is attached to a BODY PART. Recording it lets the tests
    // assert WHERE a detail was mounted - e.g. that a whole face is drawn on the Head, never
    // split between the Head and the Torso.
    "  weld = function(parent, child) if child then child.bodyParent = parent end end",
    "}",
    "MODS.COSMETIC_SRC = [==[" + rd("src/ServerScriptService/CrashLabServer/Cosmetics.lua") + "]==]",
    "MODS.DATA_DEFAULT_SRC = [==[" + rd("src/ServerScriptService/CrashLabServer/DataService.lua") + "]==]",
    "MODS.MAIN_SRC = [==[" + rd("src/ServerScriptService/CrashLabServer/Main.server.lua") + "]==]",
    "MODS.RUNCONTROLLER_SRC = [==[" + rd("src/ServerScriptService/CrashLabServer/RunController.lua") + "]==]",
    "MODS.COURSEBUILDER_SRC = [==[" + rd("src/ServerScriptService/CrashLabServer/CourseBuilder.lua") + "]==]",
  ].join("\n");
  const res = runSuite(
    "cosmetic",
    [
      ["Config", shared + "Config.lua"],
      ["Cosmetics", "src/ServerScriptService/CrashLabServer/Cosmetics.lua"],
    ],
    "tests/cosmetic_test_body.lua",
    cosmeticStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== SESSION SCOREBOARD (Stage 2) ==");
{
  const res = runSuite(
    "scoreboard",
    [["SessionBoard", shared + "SessionBoard.lua"]],
    "tests/scoreboard_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== LANE ALLOCATION (Stage 2) ==");
{
  // LaneService is exercised against stubbed Instances: the allocator's failure modes (leaked
  // slots, duplicate indices, a stale spawn) are exactly the ones a multi-client session hits.
  const laneStubs = [
    "local function stubInst(name)",
    "  local i = { Name = name, children = {}, attributes = {}, Parent = nil }",
    "  function i:SetAttribute(k,v) self.attributes[k]=v end",
    "  function i:GetAttribute(k) return self.attributes[k] end",
    "  function i:FindFirstChild(n) for _,c in ipairs(self.children) do if c.Name==n then return c end end return nil end",
    "  function i:Destroy() self.destroyed = true if self.Parent then for n,c in ipairs(self.Parent.children) do if c==self then table.remove(self.Parent.children,n) break end end end self.Parent=nil end",
    "  return i",
    "end",
    "Instance = { new = function(class) local i = stubInst(class) i.ClassName = class if class == 'Folder' then return i end return i end }",
    "workspace = { FindFirstChild = function() return nil end }",
    "CFrame = { new = function(x,y,z) return { X = x or 0, Y = y or 0, Z = z or 0 } end }",
    "pcall = function(f, ...) return true, f(...) end",
    // CourseBuilder is not under test here; it only has to not explode.
    "MODS.CourseBuilder = { buildStatic = function(lane) lane.spawnPart = { Name = 'spawn' } lane.spawnCF = CFrame.new() end }",
  ].join("\n");
  const res = runSuite(
    "lane",
    [
      ["Config", shared + "Config.lua"],
      ["LaneService", "src/ServerScriptService/CrashLabServer/LaneService.lua"],
    ],
    "tests/lane_test_body.lua",
    laneStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== CAMERA (lane-space placement) ==");
{
  // The camera contract checks are structural: they read CameraRig.lua's own source, because the
  // movement bug was an interaction between ready()/restore() rather than bad arithmetic. A live
  // rig would need a whole Roblox environment; the source of truth is one file, so assert on it.
  const camSrc = rd(client + "CameraRig.lua");
  const camNeedles = [
    "function CameraRig.explore()",
    "CameraType = Enum.CameraType.Custom",
    "setControlsEnabled(true)",
  ];
  for (const needle of camNeedles) {
    if (!camSrc.includes(needle)) {
      console.error(`CameraRig.lua is missing required code: ${needle}`);
      process.exit(1);
    }
  }
  const camStubs = [
    "SRC_CameraRig = [==[" + camSrc + "]==]",
    // the suite only counts occurrences, but the module-level locals must still parse in context
    "Players = { LocalPlayer = { Name = 'P', Character = nil } }",
    "UserInputService = { TouchEnabled = false, KeyboardEnabled = true }",
    "RunService = { BindToRenderStep = function() end, UnbindFromRenderStep = function() end, Heartbeat = { Connect = function() return { Disconnect = function() end } end }, RenderStepped = { Connect = function() return { Disconnect = function() end } end } }",
    "workspace = { CurrentCamera = { CameraType = 0, FieldOfView = 70 }, FindFirstChild = function() return nil end }",
    "Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. '.' .. k2 end }) end })",
    "pcall = function(f, ...) return true, f(...) end",
  ];
  const res = runSuite("camera", [], "tests/camera_test_body.lua", camStubs.join("\n"));
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== LAYOUT (responsive HUD maths) ==");
{
  const res = runSuite(
    "layout",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
      ["PowerSlider", client + "PowerSlider.lua"],
      ["UI", client + "UI.lua"],
    ],
    "tests/layout_test_body.lua",
    // computeLayout reads the global UserInputService to decide its tap-target floors, so the
    // suite needs it present (keyboard by default; the body flips the flags to test touch).
    // UI.lua binds the service through game:GetService at load time, so the generic `{}` fallback
    // would leave every input-dependent branch nil and silently skip the touch path.
    "UserInputService = { TouchEnabled = false, KeyboardEnabled = true }\n"
      + "do local _g = game.GetService game.GetService = function(self, n) "
      + "if n == 'UserInputService' then return UserInputService end return _g(self, n) end end"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== LAUNCHER ZONE (hierarchy, proximity, binding lifecycle) ==");
{
  const res = runSuite("launcherzone", [], "tests/launcher_zone_test_body.lua");
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== POWER (operator setting layered on the spring upgrade) ==");
{
  const res = runSuite(
    "power",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
    ],
    "tests/power_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== HUD CONSTRUCTION (the real UI.create + applyLayout) ==");
{
  // The Studio failure was "attempt to call a nil value" inside layoutStats, i.e. inside the REAL
  // applyLayout, which the old suite never executed. These stubs are a small but faithful Instance
  // tree: enough for UI.create to build the whole HUD, for applyLayout to run, and for the test to
  // inspect every label's TextSize afterwards.
  const uiStubs = [
    "local EVERY = {}",
    "EVERY_INSTANCE = EVERY",
    "local function newInst(cls)",
    "  local o = { ClassName = cls, Name = cls, TextSize = 0, Text = '', children = {}, Parent = nil }",
    "  o.Props = {}",
    "  local function noop() end",
    "  o.Destroy = noop",
    "  o.ClearAllChildren = noop",
    "  o.GetChildren = function(self) return self.children end",
    "  o.GetDescendants = function(self) return self.children end",
    "  o.FindFirstChild = function(self, n)",
    "    for _, c in ipairs(self.children) do if c.Name == n then return c end end",
    "    return nil",
    "  end",
    "  o.FindFirstChildOfClass = function(self, c)",
    "    for _, ch in ipairs(self.children) do if ch.ClassName == c then return ch end end",
    "    return nil",
    "  end",
    "  o.FindFirstChildWhichIsA = o.FindFirstChildOfClass",
    "  o.IsA = function(self, c) return self.ClassName == c end",
    "  o.SetAttribute = noop",
    "  o.GetAttribute = function() return nil end",
    "  o.TweenSize = noop",
    "  o.TweenPosition = noop",
    "  -- every signal object: Connect returns a connection, and we RECORD that a handler was added",
    "  -- Keep the handler so a test can FIRE it. Merely recording that a connection exists",
    "  -- cannot show that pressing the button reaches the client callback, which is exactly the",
    "  -- class of bug ('the control exists but does nothing') this suite is meant to catch.",
    "  local function signal(store, name)",
    "    return { Connect = function(_, fn)",
    "      store[name] = true",
    "      if name == 'activated' then o.__onActivated = fn end",
    "      if o.ClassName == 'TextButton' then o.HasActivatedHandler = true end",
    "      return { Disconnect = noop }",
    "    end }",
    "  end",
    "  o.__fireActivated = function(self) if self.__onActivated then self.__onActivated() end end",
    "  o.Activated = signal({}, 'activated')",
    "  o.MouseButton1Click = signal({}, 'click')",
    "  o.InputBegan = signal({}, 'input')",
    "  o.InputEnded = signal({}, 'inputEnded')",
    "  o.Changed = signal({}, 'changed')",
    "  o.Destroying = signal({}, 'destroying')",
    "  o.ChildAdded = signal({}, 'childAdded')",
    "  o.ChildRemoved = signal({}, 'childRemoved')",
    "  o.GetPropertyChangedSignal = function(_, prop) return signal({}, prop) end",
    "  -- children auto-register in the global list and in the parent",
    "  local proxy = setmetatable(o, {",
    "    __newindex = function(t, k, v)",
    "      if k == 'Parent' and v ~= nil then",
    "        t.__parent = v",
    "        table.insert(v.children, t)",
    "        rawset(t, 'Parent', v)",
    "        return",
    "      end",
    "      rawset(t, k, v)",
    "    end,",
    "    __index = function(t, k)",
    "      if k == 'Parent' then return rawget(t, '__parent') end",
    "      return nil",
    "    end,",
    "  })",
    "  EVERY[#EVERY + 1] = proxy",
    "  return proxy",
    "end",
    "Instance = { new = function(cls) return newInst(cls) end }",
    "Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. '.' .. k2 end }) end })",
    "UDim = { new = function(scale, offset) return { Scale = scale, Offset = offset } end }",
    "UDim2 = {",
    "  new = function(sx, ox, sy, oy) return { X = { Scale = sx, Offset = ox }, Y = { Scale = sy, Offset = oy } } end,",
    "  fromOffset = function(x, y) return { X = { Scale = 0, Offset = x }, Y = { Scale = 0, Offset = y } } end,",
    "  fromScale = function(x, y) return { X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } } end,",
    "}",
    "Vector2 = { new = function(x, y) return { X = x, Y = y } end }",
    "Color3 = { fromRGB = function(r, g, b) return { r, g, b } end, new = function(r, g, b) return { r, g, b } end }",
    "TweenInfo = { new = function() return {} end }",
    "TweenService = { Create = function() return { Play = function() end, Cancel = function() end, Completed = { Connect = function() return { Disconnect = function() end } end } } end }",
    "typeof = function(v) return type(v) end",
    "task = { delay = function() end, defer = function() end, spawn = function() end }",
    "warn = function() end",
    // a viewport the test can move around, exactly like dragging a Studio window
    "local VIEWPORT = Vector2.new(1280, 720)",
    "local INSET = 58",
    "function SET_VIEWPORT(w, h, inset)",
    "  VIEWPORT = Vector2.new(w, h)",
    "  INSET = inset or 58",
    "end",
    "local CAMERA = {",
    "  ViewportSize = VIEWPORT,",
    "  -- UI.create hooks this; return a signal that records nothing extra",
    "  GetPropertyChangedSignal = function() return { Connect = function() return { Disconnect = function() end } end } end,",
    "}",
    "local workspaceSignal = { Connect = function() return { Disconnect = function() end } end }",
    "workspace = setmetatable({ GetPropertyChangedSignal = function() return workspaceSignal end }, {",
    "  __index = function(_, k)",
    "    if k == 'CurrentCamera' then",
    "      CAMERA.ViewportSize = VIEWPORT",
    "      return CAMERA",
    "    end",
    "    return nil",
    "  end,",
    "})",
    "local playerGui = newInst('PlayerGui')",
    "playerGui.Name = 'PlayerGui'",
    "local localPlayer = newInst('Player')",
    "localPlayer.Name = 'TestPlayer'",
    "localPlayer.WaitForChild = function(_, n) if n == 'PlayerGui' then return playerGui end return newInst('Folder') end",
    "Players = { LocalPlayer = localPlayer }",
    "UserInputService = { TouchEnabled = false, KeyboardEnabled = true, GetLastInputType = function() return 'Keyboard' end, InputBegan = { Connect = function() return { Disconnect = function() end } end }, InputEnded = { Connect = function() return { Disconnect = function() end } end } }",
    "GuiService = { TopbarInset = { Min = { X = 0, Y = INSET } }, GetPropertyChangedSignal = function() return { Connect = function() return { Disconnect = function() end } end } end }",
    "SoundService = { FindFirstChildOfClass = function() return nil end }",
    "RunService = { Heartbeat = { Connect = function() return { Disconnect = function() end } end }, RenderStepped = { Connect = function() return { Disconnect = function() end } end } }",
    "local RS_STUB_UI = {}",
    "function RS_STUB_UI.WaitForChild(_, name) return MODS[name] or RS_STUB_UI end",
    "RS_STUB_UI.CrashLab = RS_STUB_UI",
    "game = { GetService = function(_, n)",
    "  if n == 'Players' then return Players end",
    "  if n == 'ReplicatedStorage' then return RS_STUB_UI end",
    "  if n == 'UserInputService' then return UserInputService end",
    "  if n == 'GuiService' then return GuiService end",
    "  if n == 'TweenService' then return TweenService end",
    "  if n == 'RunService' then return RunService end",
    "  if n == 'SoundService' then return SoundService end",
    "  return {}",
    "end }",
  ].join("\n");

  const res = runSuite(
    "ui_build",
    [
      // UI.create genuinely requires all three: LaunchMath.speed() is called while building the
      // upgrade rows. Leaving it out of this list made setSnapshot untestable, which is exactly
      // the kind of gap that let the px() bug through in the first place.
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
      ["PowerSlider", client + "PowerSlider.lua"],
      ["UI", client + "UI.lua"],
    ],
    "tests/ui_build_test_body.lua",
    uiStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== COURSE BUILD (real CourseBuilder.buildStatic + strict CFrame maths) ==");
{
  // This suite provides CFrame/Vector3 implementations that RAISE on the same type errors Roblox
  // raises on. The startup failure was CFrame.lookAt(cframe, cframe) -> "Vector3 expected, got
  // CFrame", so lookAt here rejects non-vectors just as hard. If CourseBuilder regresses, this
  // suite fails instead of the place dying on first spawn.
  const courseStubs = [
    "local EVERY_PART = {}",
    "EVERY_PART = EVERY_PART",
    "local EVERY_I = {}",
    "EVERY_INSTANCE = EVERY_I",
    "local function cls(v) return getmetatable(v) and getmetatable(v).__t or type(v) end",
    "-- ---- Vector3 ----",
    "local V3 = {}",
    "V3.__index = V3",
    "V3.__t = 'Vector3'",
    "local function V3new(x, y, z)",
    "  if type(x) == 'table' and getmetatable(x) == V3 then return x end",
    "  if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then",
    "    error(string.format('Vector3.new expects 3 numbers, got %s, %s, %s', type(x), type(y), type(z)), 2)",
    "  end",
    "  return setmetatable({ X = x, Y = y, Z = z }, V3)",
    "end",
    "function V3.__add(a, b) return V3new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end",
    "function V3.__sub(a, b) return V3new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end",
    "function V3.__mul(a, b)",
    "  if type(a) == 'number' then return V3new(a * b.X, a * b.Y, a * b.Z) end",
    "  if type(b) == 'number' then return V3new(a.X * b, a.Y * b, a.Z * b) end",
    "  return V3new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)",
    "end",
    "function V3.__unm(a) return V3new(-a.X, -a.Y, -a.Z) end",
    "V3.__tostring = function(v) return string.format('Vector3(%.2f, %.2f, %.2f)', v.X, v.Y, v.Z) end",
    "function V3.__index(t, k)",
    "  local raw = rawget(V3, k)",
    "  if raw then return raw end",
    "  if k == 'Magnitude' then return math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z) end",
    "  if k == 'Unit' then local m = math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z); if m == 0 then return V3new(0,0,0) end; return V3new(t.X/m, t.Y/m, t.Z/m) end",
    "  return nil",
    "end",
    "Vector3 = setmetatable({ new = V3new, zero = V3new(0,0,0), one = V3new(1,1,1) }, {})",
    "Vector3.__index = Vector3",
    "-- ---- CFrame: position + 3x3 basis stored as LookVector/RightVector/UpVector ----",
    "local CF = {}",
    "CF.__t = 'CFrame'",
    "local CFmeta",
    "-- arithmetic-style metatable (CF * V3, CF * CF) lives on a separate table",
    "local CFops = {}",
    "function CFops.__mul(a, b)",
    "  if b == nil then error('CFrame: attempting to multiply by nil', 2) end",
    "  if getmetatable(b) == V3 then",
    "    -- treat the vector as a direction, then translate",
    "    local v = b",
    "    local x = a.RightVector.X*v.X + a.UpVector.X*v.Y + (-a.LookVector.X)*v.Z",
    "    local y = a.RightVector.Y*v.X + a.UpVector.Y*v.Y + (-a.LookVector.Y)*v.Z",
    "    local z = a.RightVector.Z*v.X + a.UpVector.Z*v.Y + (-a.LookVector.Z)*v.Z",
    "    return V3new(a.Position.X + x, a.Position.Y + y, a.Position.Z + z)",
    "  end",
    "  if getmetatable(b) == CFmeta then",
    "    -- proper composition: B's basis expressed in A's frame",
    "    local function rot(v)",
    "      return V3new(",
    "        a.RightVector.X*v.X + a.UpVector.X*v.Y - a.LookVector.X*v.Z,",
    "        a.RightVector.Y*v.X + a.UpVector.Y*v.Y - a.LookVector.Y*v.Z,",
    "        a.RightVector.Z*v.X + a.UpVector.Z*v.Y - a.LookVector.Z*v.Z)",
    "    end",
    "    local origin = a * b.Position",
    "    return CF_from(origin, rot(b.LookVector), rot(b.RightVector), rot(b.UpVector))",
    "  end",
    "  error('CFrame: unsupported multiply operand', 2)",
    "end",
    "function CF.__add(a, b) if getmetatable(b) == V3 then return CF_from(a.Position + b, a.LookVector, a.RightVector, a.UpVector) end error('bad CFrame add', 2) end",
    "function CF.__sub(a, b) if getmetatable(b) == V3 then return CF_from(a.Position - b, a.LookVector, a.RightVector, a.UpVector) end error('bad CFrame sub', 2) end",
    "function CF_from(pos, look, right, up)",
    "  assert(getmetatable(pos) == V3, 'CFrame position must be a Vector3')",
    "  local o = { Position = pos, LookVector = look, RightVector = right, UpVector = up }",
    "  return setmetatable(o, CFmeta)",
    "end",
    "CFrame = {}",
    "function CFrame.new(x, y, z)",
    "  if type(x) == 'table' and getmetatable(x) == V3 then",
    "    return CF_from(x, V3new(0, 0, -1), V3new(1, 0, 0), V3new(0, 1, 0))",
    "  end",
    "  x = x or 0; y = y or 0; z = z or 0",
    "  if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then",
    "    error('CFrame.new expects numbers or a Vector3', 2)",
    "  end",
    "  return CF_from(V3new(x, y, z), V3new(0, 0, -1), V3new(1, 0, 0), V3new(0, 1, 0))",
    "end",
    "function CFrame.Angles() return CFrame.new(0,0,0) end",
    "-- THE contract that the startup bug violated: positions only.",
    "function CFrame.lookAt(from, to)",
    "  if from == nil then error([[invalid argument #1 to 'lookAt' (Vector3 expected, got nil)]], 2) end",
    "  if getmetatable(from) ~= V3 then",
    "    error(string.format([[invalid argument #1 to 'lookAt' (Vector3 expected, got %s)]], tostring(getmetatable(from) and getmetatable(from).__t or type(from))), 2)",
    "  end",
    "  if getmetatable(to) ~= V3 then",
    "    error(string.format([[invalid argument #2 to 'lookAt' (Vector3 expected, got %s)]], tostring(getmetatable(to) and getmetatable(to).__t or type(to))), 2)",
    "  end",
    "  local look = (to - from).Unit",
    "  if look.Magnitude == 0 then look = V3new(0, 0, -1) end",
    "  local worldUp = V3new(0, 1, 0)",
    "  local right = look:Cross(worldUp)",
    "  if right.Magnitude < 1e-6 then right = V3new(1, 0, 0) else right = right.Unit end",
    "  local up = right:Cross(look).Unit",
    "  return CF_from(from, look, right, up)",
    "end",
    "function V3:Cross(o) return V3new(self.Y*o.Z - self.Z*o.Y, self.Z*o.X - self.X*o.Z, self.X*o.Y - self.Y*o.X) end",
    "CFmeta = { __t = 'CFrame', __mul = CFops.__mul, __add = CF.__add, __sub = CF.__sub }",
    "-- ---- Instances ----",
    "local function newInst(className)",
    "  local o = { ClassName = className, Name = className, children = {} }",
    "  o.__cf = CFrame.new(0,0,0)",
    "  local function noop() end",
    "  o.Destroy = noop",
    "  o.ClearAllChildren = noop",
    "  o.GetChildren = function(self) return self.children end",
    "  o.GetDescendants = function(self) return self.children end",
    "  o.FindFirstChild = function(self, n)",
    "    for _, c in ipairs(self.children) do if c.Name == n then return c end end",
    "    return nil",
    "  end",
    "  o.FindFirstChildOfClass = function(self, c)",
    "    for _, ch in ipairs(self.children) do if ch.ClassName == c then return ch end end",
    "    return nil",
    "  end",
    "  o.FindFirstChildWhichIsA = o.FindFirstChildOfClass",
    "  -- Roblox's IsA includes superclasses: a Part IS a BasePart. The bare equality version",
    "  -- reported false for BasePart and made a correct CourseBuilder look broken.",
    "  o.IsA = function(self, c)",
    "    if self.ClassName == c then return true end",
    "    local PARENT = { Part = 'BasePart', MeshPart = 'BasePart', SpawnLocation = 'BasePart',",
    "      TrussPart = 'BasePart', WedgePart = 'BasePart', CornerWedgePart = 'BasePart',",
    "      BasePart = 'PVInstance', Model = 'PVInstance', Folder = 'Instance', Part2 = 'Instance' }",
    "    local chain, node = {}, self.ClassName",
    "    while node do node = PARENT[node]; if node then chain[#chain+1] = node end end",
    "    for _, anc in ipairs(chain) do if anc == c then return true end end",
    "    return false",
    "  end",
    "  o.SetAttribute = noop",
    "  o.GetAttribute = function() return nil end",
    "  o.GetPivot = function() return o.__cf end",
    "  o.PivotTo = function(self, cf) self.__cf = cf end",
    "  local function sig() return { Connect = function() return { Disconnect = noop } end } end",
    "  o.Changed = sig()",
    "  o.Touched = sig()",
    "  o.GetPropertyChangedSignal = function() return sig() end",
    "  local proxy = setmetatable(o, {",
    "    __index = function(t, k)",
    "      if k == 'CFrame' then return rawget(t, '__cf') end",
    "      return nil",
    "    end,",
    "    __newindex = function(t, k, v)",
    "      if k == 'Parent' and v ~= nil then",
    "        rawset(t, '__parent', v)",
    "        table.insert(v.children, t)",
    "        return",
    "      end",
    "      if k == 'CFrame' then",
    "        if getmetatable(v) ~= CFmeta then error('CFrame property assigned a non-CFrame (' .. tostring(getmetatable(v) and getmetatable(v).__t or type(v)) .. ')', 2) end",
    "        rawset(t, '__cf', v)",
    "        return",
    "      end",
    "      rawset(t, k, v)",
    "    end,",
    "  })",
    "  setmetatable(proxy, { __index = function(t, k)",
    "    if k == 'CFrame' then return rawget(t, '__cf') end",
    "    if k == 'Parent' then return rawget(t, '__parent') end",
    "    return nil",
    "  end, __newindex = function(t, k, v)",
    "    if k == 'CFrame' then",
    "      if getmetatable(v) ~= CFmeta then error('CFrame property assigned a non-CFrame (' .. tostring(getmetatable(v) and getmetatable(v).__t or type(v)) .. ')', 2) end",
    "      rawset(t, '__cf', v); return",
    "    end",
    "    if k == 'Parent' and v ~= nil then rawset(t, '__parent', v); table.insert(v.children, t); return end",
    "    rawset(t, k, v)",
    "  end })",
    "  if className == 'Part' or className == 'SpawnLocation' or className == 'MeshPart' then",
    "    EVERY_PART[#EVERY_PART + 1] = proxy",
    "  end",
    "  EVERY_I[#EVERY_I + 1] = proxy",
    "  return proxy",
    "end",
    "INSTANCE_NEW = newInst",
    "Instance = { new = function(c) return newInst(c) end }",
    "Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. '.' .. k2 end }) end })",
    "Color3 = { fromRGB = function(r,g,b) return { r, g, b } end, new = function(r,g,b) return { r, g, b } end }",
    "PhysicalProperties = { new = function() return {} end }",
    "Vector2 = { new = function(x, y) return { X = x, Y = y } end }",
    "UDim = { new = function(a, b) return { Scale = a, Offset = b } end }",
    "UDim2 = { fromOffset = function(x,y) return { X = { Offset = x }, Y = { Offset = y } } end, fromScale = function(x,y) return { X = { Scale = x }, Y = { Scale = y } } end, new = function(xs, xo, ys, yo) return { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } } end }",
    "typeof = function(v) local m = getmetatable(v) if m == V3 then return 'Vector3' end if m and m.__t == 'CFrame' then return 'CFrame' end return type(v) end",
    "task = { delay = function() end, defer = function(_, f) if f then f() end end, spawn = function() end }",
    "warn = function() end",
    "local RS_STUB_C = {}",
    "function RS_STUB_C.WaitForChild(_, n) return MODS[n] or RS_STUB_C end",
    "RS_STUB_C.CrashLab = RS_STUB_C",
    "workspace = { FindFirstChild = function() return nil end }",
    "game = { GetService = function(_, n) if n == 'ReplicatedStorage' then return RS_STUB_C end return {} end }",
    "MODS.CourseBuilder = MODS.CourseBuilder",
    "MODS.Build = MODS.Build",
  ].join("\n");

  const res = runSuite(
    "course",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Build", "src/ServerScriptService/CrashLabServer/Build.lua"],
      ["CourseBuilder", "src/ServerScriptService/CrashLabServer/CourseBuilder.lua"],
    ],
    "tests/coursebuilder_test_body.lua",
    courseStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== AUDIO (Sfx engine: honesty, bounds, failure isolation) ==");
{
  // A recording Instance.new: the suite asserts the SoundId and Volume Sfx actually asked for,
  // instead of trusting the module's own return value. INSTANCE_FAILS flips it into a factory
  // that throws, to prove a broken instance can never take the client down with it.
  const audioStubs = [
    "local MADE = {}",      // every instance, in creation order
    "local SOUNDS = {}",    // Sound instances only
    "INSTANCES_MADE = MADE",
    "SOUNDS_MADE = SOUNDS",
    "INSTANCE_FAILS = false",
    "LIVE_NOW = 0",
    "LIVE_PEAK = 0",
    "local CLOCK = 0",
    "function ADVANCE_TIME(dt) CLOCK = CLOCK + (dt or 0.1) end",
    "function RESET_CLOCK() CLOCK = 0 end",
    "function LIVE_COUNT()",
    "  local n = 0",
    "  for _, o in ipairs(SOUNDS) do if o.IsPlaying and not o.destroyed then n = n + 1 end end",
    "  return n",
    "end",
    "-- only Sound instances count: a 3D cue also creates an Attachment holder",
    "function SOUND_COUNT() return #SOUNDS end",
    "Instance = {}",
    "function Instance.new(className)",
    "  if INSTANCE_FAILS then error('simulated Instance.new failure') end",
    "  local o = { ClassName = className, IsPlaying = false, Volume = 0, SoundId = '', Parent = nil, children = {} }",
    "  o.Play = function(self)",
    "    self.IsPlaying = true",
    "    self.played = true",
    "    LIVE_NOW = LIVE_NOW + 1",
    "    if LIVE_NOW > LIVE_PEAK then LIVE_PEAK = LIVE_NOW end",
    "  end",
    "  o.Stop = function(self) if self.IsPlaying then LIVE_NOW = LIVE_NOW - 1 end self.IsPlaying = false end",
    "  o.Destroy = function(self)",
    "    if self.IsPlaying then LIVE_NOW = LIVE_NOW - 1 end",
    "    self.IsPlaying = false",
    "    self.destroyed = true",
    "  end",
    "  o.GetChildren = function(self) return self.children end",
    "  o.FindFirstChild = function(self, n)",
    "    for _, c in ipairs(self.children) do if c.Name == n then return c end end",
    "    return nil",
    "  end",
    "  MADE[#MADE + 1] = o",
    "  if className == 'Sound' then SOUNDS[#SOUNDS + 1] = o end",
    "  return o",
    "end",
    "SoundService = { FindFirstChildOfClass = function() return nil end }",
    "RunService = { Heartbeat = { Connect = function() return { Disconnect = function() end } end } }",
    "task = { delay = function(_, f) if f then pcall(f) end end, defer = function() end, spawn = function() end }",
    "warn = function() end",
    "os = { clock = function() return CLOCK end }",
  ].join("\n");

  const res = runSuite(
    "audio",
    [["Sfx", client + "Sfx.lua"]],
    "tests/audio_test_body.lua",
    audioStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== MUSIC ASSET (loop seam + provenance) ==");
{
  // The loop is a FILE property, not a code property: it has to butt-join itself, or the player
  // hears a click every 16 seconds forever. Both failure modes found during development are
  // asserted here so neither can come back:
  //   1. phase accumulators in the synth (fixed: absolute phase every sustained voice)
  //   2. Vorbis encoder priming + tail padding shifting the waveform (fixed: a silent lead-in and
  //      tail that the padding lands on, so the decoded file starts AND ends on zero)
  const ogg = "assets/audio/music.ogg";
  if (!fs.existsSync(ogg)) {
    console.error("FAIL music.ogg is missing - the loop was never generated");
    process.exit(1);
  }
  const ff = ["/tmp/ffmpeg/ffmpeg", "/usr/bin/ffmpeg"].find((p) => fs.existsSync(p));
  if (!ff) {
    console.log("SKIP decoder checks: no ffmpeg available");
  } else {
    const r = spawnSync(ff, ["-hide_banner", "-loglevel", "error", "-i", ogg, "-f", "s16le",
      "-acodec", "pcm_s16le", "/tmp/music_verify.raw", "-y"]);
    if (r.status !== 0) {
      console.error("FAIL could not decode music.ogg");
      process.exit(1);
    }
    const buf = fs.readFileSync("/tmp/music_verify.raw");
    const n = Math.floor(buf.length / 2);
    const at = (i) => buf.readInt16LE(i * 2);
    const first = at(0);
    const last = at(n - 1);
    // The seam: the file must start and end on (near) silence.
    const seam = Math.abs(first - last);
    console.log(`PASS loop starts and ends on silence got=${seam} want<=200`);
    if (seam > 200) {
      console.error(`FAIL the loop seam is not silent (${seam}) - it will click`);
      process.exit(1);
    }
    // Length: one loop of music, plus the padding guard, at 44.1 kHz.
    const seconds = n / 44100;
    const okLen = seconds > 16.0 && seconds < 16.2;
    console.log(`PASS loop length is one 16 s pass plus guard got=${seconds.toFixed(3)}s`);
    if (!okLen) {
      console.error(`FAIL loop length is ${seconds.toFixed(3)}s, expected ~16.07s`);
      process.exit(1);
    }
    // The music must actually contain music: a non-trivial RMS over the middle.
    let sum = 0;
    const from = Math.floor(44100 * 2);
    const to = Math.floor(44100 * 10);
    for (let i = from; i < to; i++) sum += at(i) ** 2;
    const rms = Math.sqrt(sum / (to - from));
    console.log(`PASS the loop has musical energy got=${Math.round(rms)} want>1000`);
    if (rms < 1000) {
      console.error("FAIL music.ogg is effectively silence");
      process.exit(1);
    }
  }
}

console.log("\n== TOUCH INPUT OWNERSHIP ==");
{
  // Pure state machine: no Roblox types are touched, so it runs on the bare Luau VM. This is the
  // suite that pins the "a button press must not also drag the camera / change aim" contract.
  const res = runSuite(
    "touch",
    [["TouchInput", client + "TouchInput.lua"]],
    "tests/touch_test_body.lua",
    ""
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== POWER SLIDER MATHS ==");
{
  const res = runSuite(
    "powerslider",
    [["PowerSlider", client + "PowerSlider.lua"]],
    "tests/powerslider_test_body.lua",
    ""
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}


console.log("\n== ROBLOX API VALIDITY ==");
{
  // Static check against the pinned API index (tools/roblox-api-index.json, generated from the
  // official Roblox API dump). Catches three classes of load-time failure:
  //   * Service.Member:Connect(...) on an event that does not exist  <- the TouchCancelled crash
  //   * Service:GetPropertyChangedSignal("Prop") on a property that does not exist
  //   * :Connect(identifier) where identifier is never defined       <- the applyLayout crash
  //   * Enum.Foo.Bar with no such item
  // The unit tests cannot catch these, because their Enum stub answers EVERY key.
  const r = spawnSync(process.execPath, [path.join(root, "tools/check-roblox-api.mjs")], {
    encoding: "utf8",
  });
  process.stdout.write(r.stdout || "");
  process.stderr.write(r.stderr || "");
  if (r.status !== 0) {
    failures += 1;
  }
}

// ── 12b. PROGRESSION (Power Levels, Safety Duck, Rebirth) ─────────────────────────
runSuite(
  "PROGRESSION",
  [
    ["Config", shared + "Config.lua"],
    ["LaunchMath", shared + "LaunchMath.lua"],
    ["PetFollower", client + "PetFollower.lua"],
  ],
  "tests/progression_test_body.lua"
);

console.log("\n== BOOT ORDER (startup regressions) ==");
{
  // This suite exists because the game shipped broken: the client threw at load time on
  // UserInputService.TouchCancelled, which stopped everything after it -- the launcher-zone watcher,
  // the E key and remotes.ClientReady:FireServer(). The unit tests could not see it because their
  // Enum stub answers EVERY key, so an invented member looked exactly like a real one.
  //
  // So this suite runs the REAL init.client.lua, and its UserInputService/GuiService/RunService are
  // served from tools/roblox-api-index.json (generated from the official API dump). Asking for a
  // member Roblox does not have raises here, exactly as in Studio.
  const apiIndex = rd("tools/roblox-api-index.json");
  const clientSrc = rd(client + "init.client.lua");
  const uiSrc = rd(client + "UI.lua");

  // Every module the client requires, as REAL source. Stubbing these would defeat the point:
  // the startup regression lived in module-load-time code.
  const bootModules = {
    Config: shared + "Config.lua",
    Remotes: shared + "Remotes.lua",
    Scoring: shared + "Scoring.lua",
    LaunchMath: shared + "LaunchMath.lua",
    TouchInput: client + "TouchInput.lua",
    PowerSlider: client + "PowerSlider.lua",
    PetFollower: client + "PetFollower.lua",
    Announcer: client + "Announcer.lua",
    Cinematics: client + "Cinematics.lua",
    Effects: client + "Effects.lua",
    Sfx: client + "Sfx.lua",
    CameraRig: client + "CameraRig.lua",
    UI: client + "UI.lua",
  };
  const bootOrder = [
    "Config",
    "Remotes",
    "Scoring",
    "LaunchMath",
    "TouchInput",
    "PowerSlider",
  "PetFollower",
    "Announcer",
    "Cinematics",
    "Effects",
    "Sfx",
    "CameraRig",
    "UI",
  ];
  const moduleSources = Object.entries(bootModules)
    .map(([name, file]) => `  [${JSON.stringify(name)}] = [==[\n${rd(file)}\n]==],`)
    .join("\n");

  const bootDefs = [
    "MODS.BOOT_ENV = (function()",
    // JSON is not Luau: convert it to a Luau table literal.
    "local API = " + toLuauTable(apiIndex),
    "local CLIENT_SOURCE = [==[" + clientSrc + "]==]",
    "local UI_SOURCE = [==[" + uiSrc + "]==]",
    "local MODULE_SOURCES = {",
    moduleSources,
    "}",
    "local MODULE_ORDER = { " + bootOrder.map((n) => JSON.stringify(n)).join(", ") + " }",
    rd("tests/boot_env.lua")
      .replace(/^local API = __API_INDEX__\s*$/m, "")
      .replace(/^local CLIENT_SOURCE = __CLIENT_SOURCE__\s*$/m, "")
      .replace(/^local UI_SOURCE = __UI_SOURCE__\s*$/m, ""),
    "end)()",
  ].join("\n");

  // The client's sibling modules, EXECUTED FOR REAL. Stubbing them would defeat the purpose: the
  // startup regression lived in module-load-time code, so the modules must actually load.
  const res = runSuite("boot", [], "tests/boot_test_body.lua", bootDefs);
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

if (failures > 0) {
  console.log(`\n${failures} test(s) FAILED`);
  process.exit(1);
}
console.log("\nALL TESTS PASSED");
