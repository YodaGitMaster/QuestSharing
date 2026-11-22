# 2026-11-22 — Beta says Finding while SPF already guides

**Status**: solved
**Severity**: low
**Tags**: BetaNavigation.lua JourneyState pending replanning measured Finding walking route

## Symptom
- Observed: “Finding a walking route to your waypoint...” remains despite the user seeing a route and arrow.
- Expected: Following once the current walking leg is measured; retain Finding for initial/preview work.
- Environment: Quest Sharing0.4.31, SPF1.45.x; provider1.45.2 ZIP inspected.

## Reproduction
- Accepted own route; JourneyState returns pending=true, preview=false, settling=false and current leg measured=true.
- New regression fails before patch and passes after it; preview/settling/wrong-leg controls remain Finding.

## Root cause
- Beta assumed pending means no usable route. SPF APIStops.State combines pending with replanning, so usable measured guidance can coexist with background work.
- Trap category: type vs runtime mismatch (status semantics).

## Methodology (reusable)
1. Ask whether a real route/arrow exists to distinguish failed calculation from misleading status.
2. Inspect released provider state implementation, rather than assuming a boolean's meaning.
3. Reproduce legal overlapping states with a failing test, and test disconfirming preview/unmeasured/current-index cases.
4. Classify usable current guidance separately from background processing.

## Fix
- BetaNavigation.lua status conditional only; current measured walk + no preview/initial settling permits Following despite pending.
- No planner, routing or arrow behavior changed by the status patch; separate Windows steering requested by user.
- Workaround: no.

## Verification
- Beta lifecycle13/13, Windows protocol/policy13/13 including background refinement; full74-suite run plus extras45/45 rerun pass; details in state.md.

| Wanted | Done | Match |
|---|---|---|
| Correct status while real route guides | Recognize measured current leg | Yes |
| Initial/preview route stays Finding | Explicit negative tests | Yes |

| Quality check | Result |
|---|---|
| Planned status diff only | Pass |
| Original reproduced symptom fixed | Pass |
| Preview/settling/current index preserved | Pass |
| No routing refactor | Pass |

## If it shows up again
- Read measured current leg, preview/settling and pending independently; distinguish background replanning from absent geometry.
