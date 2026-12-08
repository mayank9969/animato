# TEST CHECKLIST

Two kinds of checks are listed: **automated** (run right now in this repository with the
standalone Luau compiler, no Studio) and **Studio** (must be performed in Roblox Studio —
they are listed here, not claimed as executed; see `docs/VERIFICATION.md`).

## A. Automated (already run, reproducible here)

```bash
cd Ragdoll-Crash-Lab
luau tests/run.luau        # 177 assertions
tools/lint.sh              # static check of all 17 sources
python3 tools/make_place.py  # regenerates + validates RagdollCrashLab.rbxlx
```

Covered by those assertions:

| # | Check | Where |
|---|---|---|
| A1 | `100 studs + 3 crates = 350 points = 35 coins` | `tests/run.luau` scoring block |
| A2 | `180 studs + 8 pins = 1160 points = 116 coins` | same |
| A3 | Journey examples 230/23, 280/28, 1160/116 | same |
| A4 | Landing bonuses exclusive: Bronze 200, Silver 400, Gold 800, between pads = 0 | same |
| A5 | Sign + best-case run = 4680 points / 468 coins | same |
| A6 | Coins are `ceil(score/10)` (351 → 36), never rounded | same |
| A7 | Float noise does not steal a point; a real shortfall floors down | same |
| A8 | Distance is max forward progress, clamped at 0 going backwards | same |
| A9 | Malformed run stats rejected (negative, NaN, ∞, too many props, bad pad, non-number) | same |
| A10 | Upgrade costs are exactly 20/100/300, 70/175/400, 90/225/500, nil past max | same |
| A11 | Heavy Spring +15 % per tier, additive; bounce capped; friction bounded | same |
| A12 | Aim clamping (−15…+15, 10…60), NaN/non-number rejection, unit aim vector | same |
| A13 | Wallet: reward credits once per call, purchase debits, refusal leaves tier/coins intact | same |
| A14 | Temporary session cannot save; loaded session can | same |
| A15 | Corruption sanitises instead of crashing; missing data = new player (not temporary) | same |
| A16 | Personal bests only ever increase, per field | same |
| A17 | Rig: 10 parts, 9 joints, single skeleton root, one parent per child, all pivots inside their parent volume | same |
| A18 | Map: 15 crates, 10 pins in 160–220, pads at 258/284/308, sign face ≈315, lane spacing ≥ width | same |
| A19 | Headless model: default pitch hits ≥1 crate and pays ≥20 coins; ±15° yaw loses distance; maxed upgrades reach the sign | same |
| A20 | Every source parses; no unknown globals, unused locals or bad scoping | `tools/lint.sh` |
| A21 | The generated `.rbxlx` parses, every script has a `Source`, every instance has a `Name` | `tools/make_place.py` |

## B. Studio checks still required

Run these in Studio (Play Solo for one-player items, "Start Server + 2 Players" for
multiplayer and mobile tests). Record pass/fail per line.

### B1. Ten repeated launches and resets
1. Press Play, click LAUNCH (default 22°). Confirm the first crate stack is hit.
2. Press RESET the moment the result screen appears.
3. Repeat 10 times. Expected: no Buster left behind, no crate left missing, no duplicate
   coins, no growing part count (`Workspace.CrashLabYard.Lane_1:GetDescendants()` should
   settle to the same number every cycle), score never paid twice for one run.

### B2. Reset during flight
1. Launch, wait until Buster is airborne (~0.3 s), press RESET (or `R`).
2. Expected: run is finalised exactly once at the distance reached, camera returns to
   the operator view immediately, HUD returns to `READY — DRAG TO AIM`, a fresh Buster
   is in the cradle, debris and stars are gone.

### B3. Camera recovery
1. Mid-flight, press `Q`/WALK AROUND, then `R`. Expected: normal camera returns, avatar
   keeps its position, controls usable.
2. Reset the character (Studio: respawn). Expected: character is placed back on its own
   lane's OperatorPad, aim camera works, no stuck Scriptable camera.
3. Let a run time out (25 s of very low motion is hard to trigger manually — instead
   verify the 6 s auto-reset after a result).

### B4. Scoring examples in-game
1. Note the exact summary lines for a run; check them against the formula by hand:
   distance line = `floor(distance×2)`, targets line = `crates×50 + pins×100`,
   landing line = the pad name and bonus, coins line = `ceil(total/10)`.
2. Verify a run with 3 crates and no pins shows `+150` on the targets line.
3. Verify rolling into a pad after stopping elsewhere still pays the pad bonus (it does —
   the last resting position decides).

### B5. Two independent player lanes
1. Start Server + 2 Players.
2. Player 1 launches; Player 2 launches at the same time inside the same 2 s window.
3. Expected: two Busters flying in two separate lanes 80 studs apart, two independent
   cameras, two independent HUDs, no cross scoring (`LaneIndex` mismatch).
4. Player 2 presses RESET while Player 1 is mid-flight. Expected: only lane 2 resets.
5. Player 1 leaves. Expected: `Lane_1` is destroyed, lane index 1 becomes free for the
   next player.

### B6. Mobile UI
1. Studio → Test → **Device** → iPhone / small Android profile.
2. Expected: LAUNCH is at least ~85 px tall, the aim panel buttons are ~60 px tall
   (UIScale clamps to 0.62 minimum), all panels reachable, no overlap with the top bar.
3. Touch-drag on the world aims the cannon; held ◀ ▶ and PITCH buttons change the aim
   continuously; the trajectory dots update live.

### B7. Save failure / temporary session
1. In Studio, turn **off** Game Settings → Security → Enable Studio Access to API
   Services, then Play.
2. Expected: HUD shows `TEMPORARY SESSION — SAVES DISABLED`, the server warns in Output,
   gameplay and rewards still work.
3. Play a run, buy nothing affordable, leave and rejoin. Expected: no data is written,
   existing saved data (if any) is untouched.
4. Turn API access back on, Play, earn coins, leave, rejoin. Expected: coins, tiers and
   bests return.

### B8. Art / readability
1. From the operator spawn, all four zones and the sign text are legible.
2. Upgrading Heavy Spring tier 1 turns the spring neon-orange; tier 2/3 add two
   cylinders; Greased Bearings adds the hopper; Superball Rubber recolours Buster's limb
   bands (needs a reset to rebuild the cradle dummy).
3. Sign text reads `CERTIFIED UNBREAKABLE*` / `*Under normal conditions.`

### B9. Sign and cosmetic
1. With max Heavy Spring (325+ coins spent) aim ~25–35° and break the sign.
2. Expected: planks fly, `SIGN BROKEN +1500` popup, `GOLDEN HARDHAT UNLOCKED!` toast,
   hardhat appears on the next Buster, saved flag survives rejoin.
3. Break it again in a later run: score is paid again, no second hardhat grant.

### B10. Performance / leaks
1. In Studio's Performance stats, run 5 launches back-to-back; part count should stay
   bounded (debris capped at 36 per lane, effects capped at 30).
2. Nothing should keep growing in `Debris` or `Effects` folders after resets.
3. Leave the game idle for 3 minutes: no errors in Output, autosave messages absent
   unless the save failed.
