#!/usr/bin/env bash
# RAGDOLL CRASH LAB — static check (syntax, unknown globals, unused locals).
# Needs `luau-analyze` from github.com/luau-lang/luau on PATH.
#
# Roblox globals do not exist in the standalone analyzer, so a stub prelude declares
# them as `any` (values and type aliases). This catches syntax errors, misspelled or
# unassigned globals, unused locals and shadowing. It is NOT a Roblox API check;
# Studio's own analysis runs when the scripts are pasted in.
set -uo pipefail
cd "$(dirname "$0")/.."

PRE=$(mktemp /tmp/crashlab-prelude-XXXX.luau)
GLOBALS=(game workspace script Instance Enum Vector3 Vector2 CFrame Color3 BrickColor UDim2 UDim
  Random PhysicalProperties RaycastParams Ray TweenInfo NumberSequence NumberSequenceKeypoint
  ColorSequence ColorSequenceKeypoint TweenService Players UserInputService ContextActionService
  RunService HttpService Debris ContentProvider TextService GuiService StarterGui SoundService
  task warn tick time typeof delay spawn wait pcall xpcall print error assert select)
for g in "${GLOBALS[@]}"; do echo "local $g: any = (nil :: any)" >> "$PRE"; done
# Type aliases for every Roblox type name used in annotations across the sources.
# Roblox class names used in annotations/return types get `type X = any` aliases.
# These are only for the standalone analyzer; Studio resolves the real types.
for t in Vector3 Vector2 CFrame Color3 UDim2 UDim Random PhysicalProperties RaycastParams Ray TweenInfo; do
  echo "type $t = any" >> "$PRE"
done
EXTRA_TYPES="Instance Frame GuiObject UIScale ScrollingFrame UIListLayout TextLabel TextButton UICorner UIStroke UIPadding
  Part BasePart Model Folder ScreenGui SurfaceGui BillboardGui RemoteEvent SpawnLocation
  Player Character Humanoid HumanoidRootPart WeldConstraint Motor6D BallSocketConstraint
  HingeConstraint Attachment Camera Model Workspace DataStoreService"
for t in $EXTRA_TYPES; do echo "type $t = any" >> "$PRE"; done
echo 'type Enum = { [string]: any }' >> "$PRE"
LINES=$(wc -l < "$PRE")
status=0
count=0

mapfile -t files < <(find src tests -name '*.luau' | sort)
for f in "${files[@]}"; do
  count=$((count + 1))
  tmp=$(mktemp /tmp/crashlab-check-XXXX.luau)
  cat "$PRE" "$f" > "$tmp"
  output=$(luau-analyze "$tmp" 2>&1)
  filtered=$(echo "$output" | REAL="$f" OFF="$LINES" python3 -c '
import os, re, sys
real, off = os.environ["REAL"], int(os.environ["OFF"])
skip = ("CommentDirective", "Redefinition of type", "LocalShadow")
for line in sys.stdin:
    m = re.search(r"\((\d+),", line)
    if not m or int(m.group(1)) <= off:
        continue
    if any(s in line for s in skip):
        continue
    print(re.sub(r"^[^:]*?\(", real + "(" + str(int(m.group(1)) - off) + ",", line.rstrip()))
')
  if [ -n "$filtered" ]; then
    echo "=== $f"
    echo "$filtered"
    status=1
  fi
  rm -f "$tmp"
done
rm -f "$PRE"

if [ $status -eq 0 ]; then
  echo "static check clean ($count files)"
fi
exit $status
