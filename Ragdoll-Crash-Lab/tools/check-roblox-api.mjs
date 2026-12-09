#!/usr/bin/env node
// Static check: every Roblox service member and Enum item the game references must exist in the
// real Roblox API.
//
// WHY THIS EXISTS. The Stage-5 build shipped `UserInputService.TouchCancelled:Connect(...)`, which
// is not a member of UserInputService. It threw at load time, and because that line sat ~170 lines
// before the end of the client script, it silently killed the launcher-zone watcher, the E key and
// the ClientReady handshake. The unit tests could not catch it: their stub was
//     Enum = setmetatable({}, {__index = ... })
// which answers EVERY key with a plausible-looking string, so a misspelt or invented member is
// indistinguishable from a real one. That is the "permissive mock" failure mode: a stub that
// accepts everything cannot disprove a guess.
//
// The fix is to check against the actual engine surface instead. `tools/roblox-api-index.json` is
// generated from the official Roblox API dump and pinned in the repo, so the check runs offline and
// deterministically.
//
// This is a deliberately NARROW check. It validates the two constructs that can fail at load time
// and break the whole script:
//   * `Service.Member:Connect(...)`      -- an event that does not exist
//   * `Service:GetPropertyChangedSignal("X")` -- a property that does not exist
//   * `Enum.Foo.Bar`                     -- an enum item that does not exist
// A broader "every dot is a member" rule would flag locals that merely share a service's name, so
// it would need a real type checker to avoid false positives. Narrow and airtight beats broad and
// noisy: these three patterns are exactly the classes of bug that took the game down.

import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";

const ROOT = join(import.meta.dirname, "..");
const INDEX = JSON.parse(readFileSync(join(ROOT, "tools/roblox-api-index.json"), "utf8"));

function walk(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p, out);
    else if (name.endsWith(".lua")) out.push(p);
  }
  return out;
}

const files = walk(join(ROOT, "src"));
const problems = [];

// Comments are stripped before matching. A comment is allowed to NAME a broken API -- the fix for
// TouchCancelled documents the bad call on purpose, and that must not be reported as a violation.
function stripComments(src) {
  return src
    .replace(/--\[\[[\s\S]*?\]\]/g, "")
    .split("\n")
    .map((line) => {
      const i = line.indexOf("--");
      return i === -1 ? line : line.slice(0, i);
    })
    .join("\n");
}

const services = INDEX.services;
const enums = INDEX.enums;

for (const file of files) {
  const rel = relative(ROOT, file);
  const src = stripComments(readFileSync(file, "utf8"));
  const lines = src.split("\n");

  lines.forEach((line, n) => {
    const where = `${rel}:${n + 1}`;

    // Service.Member:Connect(...)   -- an event
    for (const m of line.matchAll(/\b([A-Z]\w+)\.(\w+)\s*:\s*Connect\b/g)) {
      const [, svc, member] = m;
      if (!services[svc]) continue;
      if (!services[svc].includes(member)) {
        problems.push(`${where}  ${svc}.${member} is not a member of ${svc} (event does not exist)`);
      }
    }

    // Service:GetPropertyChangedSignal("Prop")
    for (const m of line.matchAll(/\b([A-Z]\w+)\s*:\s*GetPropertyChangedSignal\(\s*"(\w+)"/g)) {
      const [, svc, prop] = m;
      if (!services[svc]) continue;
      if (!services[svc].includes(prop)) {
        problems.push(
          `${where}  ${svc}:GetPropertyChangedSignal("${prop}") -- ${prop} is not a property of ${svc}`
        );
      }
    }

    // Enum.Name.Item
    for (const m of line.matchAll(/Enum\.(\w+)\.(\w+)/g)) {
      const [, en, item] = m;
      if (!enums[en]) {
        problems.push(`${where}  Enum.${en} is not a real Enum`);
      } else if (!enums[en].includes(item)) {
        problems.push(`${where}  Enum.${en}.${item} -- no such item`);
      }
    }
  });

  // `:Connect(identifier)` where `identifier` is never defined in the file.
  //
  // This is the applyLayout bug: UI.lua connected a bare name that had been renamed during a
  // refactor to applyLayoutNow. Because the old name was not a local, it resolved to a nil GLOBAL,
  // and :Connect(nil) throws "Passed value is not a function". The call was wrapped in a pcall, so
  // it failed silently at runtime and the layout hook was dead for a whole release.
  //
  // A name that is genuinely defined in the file is fine. A name that is neither local nor global --
  // neither declared nor assigned anywhere in the file -- cannot be anything but nil.
  const defined = new Set();
  for (const m of src.matchAll(/local\s+function\s+(\w+)/g)) defined.add(m[1]);
  for (const m of src.matchAll(/local\s+(\w+)/g)) defined.add(m[1]);
  for (const m of src.matchAll(/function\s+([\w.]+)\s*\(/g)) defined.add(m[1].split(".").pop());
  // names assigned without `local` are globals, and may legitimately be set later in the file
  for (const m of src.matchAll(/^\s*(\w+)\s*=\s*(?:function|\{|\()/gm)) defined.add(m[1]);
  for (const m of src.matchAll(/\b(\w+)\s*=\s*function/g)) defined.add(m[1]);
  // parameters and loop variables can also be functions passed to Connect
  for (const m of src.matchAll(/function\s*\(([^)]*)\)/g)) {
    for (const p of m[1].split(",")) {
      const name = p.trim();
      if (/^\w+$/.test(name)) defined.add(name);
    }
  }
  for (const m of src.matchAll(/\bfor\s+(\w+)(?:\s*,\s*(\w+))?\s+in\b/g)) {
    defined.add(m[1]);
    if (m[2]) defined.add(m[2]);
  }

  lines.forEach((line, n) => {
    for (const m of line.matchAll(/:\s*Connect\(\s*([A-Za-z_]\w*)\s*\)/g)) {
      const name = m[1];
      if (!defined.has(name)) {
        problems.push(
          `${rel}:${n + 1}  :Connect(${name}) -- '${name}' is never defined in this file, so it is nil ` +
            `(a stale name from a refactor?)`
        );
      }
    }
  });
}

const unique = [...new Set(problems)];

if (unique.length === 0) {
  console.log(`ROBLOX API CHECK PASSED - ${files.length} source files, no invalid members or enum items`);
  process.exit(0);
}

console.error(`ROBLOX API CHECK FAILED - ${unique.length} invalid reference(s):\n`);
for (const p of unique) console.error("  " + p);
console.error(
  "\nThese fail at LOAD time in Roblox and stop the rest of the script from running." +
    "\nCheck the name against the API dump; do not guess a replacement."
);
process.exit(1);
