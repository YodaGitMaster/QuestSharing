# 2026-11-23 — Navigation cuts route corners

**Status**: workaround
**Severity**: medium
**Tags**: BetaPath BetaTelemetry Controller SPF Guidance waypoints AdvanceGuide PASSED corner cutting obstacles W A D

## Symptom
- User reports “i feel it follow but not perfectly”; clarified “Cuts corners or hits obstacles”.
- Expected: follow measured walking-path bends closely before turning into the next segment.
- Windows user now reports following/movement; exact installed patch and physical route geometry not captured.

## Reproduction
- Execute actual SPF1.45.2 UI/Arrow.lua AdvanceGuide with player(0,0), route via(20,0) to(20,20). Its25yd PASSED radius immediately selects(20,20), skipping the corner.
- Old BetaTelemetry reads that arrow target, yielding45degree heading rather than0; old Controller emits W+A once error falls below0.65rad, taking a diagonal through the inside of the corner.
- Added failing Lua packet test for full path with early provider index; old error0.785/distance28.3 versus expected0/distance20. Missing-fullpath fallback test also failed before fix.

## Root cause
- Consumer treated human-facing arrow advancement as a precise movement cursor;25yd bend tolerance skips nearby corners. Controller also allowed forward motion while up to37degrees off bearing.
- Trap category: type vs runtime mismatch (guidance target semantics), async feedback latency.

## Methodology (reusable)
1. Distinguish zigzag/overshoot, skipped corners and stopping before changing thresholds.
2. Inspect provider target-selection code and full public data contract; reproduce its real advancement function separately from movement logic.
3. Preserve an independent cursor on the measured full walk; validate projected points, resume on nearest segment only at actual path/owner/leg change, otherwise advance bends within1yd.
4. Turn in place, pulse movements and wait for fresh feedback; an initial pulse-only candidate still oscillated under100/200ms delay, so add300ms observation periods and short forward steps near bends.
5. Couple actual Lua encoding with Python policy at10Hz telemetry/20Hz input; verify clearance plus completion, rather than just reaching the end. Test both directions, speeds and turn rates with delayed feedback.

## Fix
- QuestSharing/BetaPath.lua (new); BetaTelemetry.lua; TOC; companion/navigate.py; tests/test_beta_path.py and test_windows_navigation.py; docs/context.
- Strict1yd cursor; no arrow-only fallback; W only aligned, A/D in place;25ms forward pulse near<=4yd, turn pulse<=150ms,300ms observation; stop at0.65yd inside cursor reach radius.
- Preserve focus/CRC/stale/combat/typing/progress guards across pulse waits; Stop/lost data clears pending pulse state.
- Both addon and companion must update; older companion's2.5yd hold stops outside new1yd bend tolerance.
- Workaround: yes until real-client confirmation; cannot fix unmapped obstacles or promise physical collision clearance from XY-only path data.

## Verification
-54 end-to-end simulations (left/right x speeds3.5/7/14yd/s x turnrates pi/2/pi/1.5pi x delays0/.1/.2s) complete within1yd of route lines (asserted1.25yd corridor).
- Cursor resume, same-path preservation, owner/leg/replan/reset, empty/malformed/cross-continent/single-point paths checked.
- Controller24cases and capture8cases pass;68Lua5.1 and3Python compile. Full suite/release results in context/state.md.
- Published/source-byte verified v0.4.36 at commit a4d3efb99b8ad9ad5b955765a8d0e8830289d239; all76 suites pass, both downloadedZIPs match tested build/tagged source.
- Direct physical Windows/WoW verification unavailable; user should try a short corner after updating both downloads.

## If it shows up again
- Compare the actual full path's line with collision point; if line itself crosses obstacle, investigate provider route geometry before steering.
- Check A/D turn bindings, feedback age, movement speed and stacked floors; collect Copy diagnostics and exact corner behavior.
