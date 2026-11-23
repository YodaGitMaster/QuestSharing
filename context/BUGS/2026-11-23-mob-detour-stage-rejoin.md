# 2026-11-23 — Mob detour stage and rejoin lifecycle

**Status**: solved
**Severity**: medium
**Tags**: BetaMobPath mobs.Lane premature rejoin plan changed near goal stage flags offset

## Symptom
- Development collision/motion fixtures stopped instead of completing the small enemy detour: “Enemy detour path changed; stopped to avoid an unchecked shortcut”.
- Expected: complete entry, parallel offset past pack, then checked rejoin inside the small corridor.

## Reproduction
- Actual Lua/API/wire simulation with NPC at10,0, player0,0, goal20,0, selected right lane.
- Initial implementation returned near x5.3,y-1.66 before reaching final offset; another failure occurred x16.05,y-0.53 near the rejoin.

## Root cause
- Entry and final offset shared a distance field without a stage bit: companion treated near-entry as final arrival and cut back too early.
- Planner's new-plan minimum remaining-distance guard also destroyed an already valid plan approaching its rejoin. A changed enemy set behind the player could similarly invalidate a used lane.
- Trap category: state/lifecycle; boundary semantics.

## Methodology (reusable)
1. Couple real Lua cursor/probes/packet encoding with the external motion policy; test completion and corridor bounds, not only side selection.
2. Log position, stage, plan ID and route cross-track on failure.
3. Carry explicit entry/final stage metadata and keep validated plan ownership through the return; apply creation guards only when creating a plan.
4. Treat enemy observations separately from already validated terrain path lifetime; new observations do not erase a used return corridor.

## Fix
- BetaMobPath.lua emits per-side final-offset bits and retains used plans through rejoin; mobs.Lane returns only after final stage.
- tests/test_mobs.py: entry-stage regression, 18 full offset/rejoin scenarios including 0/100/200ms feedback delay, invalidation/guard tests.
- Commit0d7ae04; published v0.4.40 assets downloaded and matched tagged source.

## Verification
- Both sides at2.5/7/14yd/s complete: max route offset~2.47yd, closest fixtureNPC~2.2-2.5yd; fixed corridor and return respected.
- Native WoW/model recognition remains unverified and aggro is not simulated/certified.

## If it shows up again
- Inspect stage bits before changing steering; distinguish new-plan eligibility from continuing ownership near the destination.
