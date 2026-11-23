# 2026-11-23 — One 100 ms guidance blip disarms permanently; stop reason unknown

**Status**: solved (simulation); native SPF trigger unverified
**Severity**: high
**Tags**: navigate.py Controller.step "No usable walking guidance, or game paused" BetaTelemetry.lua unusable context reason code settling preview measured owner GUIDANCE_GRACE paused

## Symptom
- Observed (sim): `No usable walking guidance, or game paused; controller disarmed` after 22.7 yd from one 100 ms SPF settling / unmeasured-leg / edit-box packet. Report showed flags=0 context=0: no way to tell which guard fired.
- Expected: short gaps pause and resume; every stop names its cause.

## Reproduction
- `/tmp/qs_repro/r2_transient.py`: CONTROL_SETTLING / CONTROL_UNMEASURED / CONTROL_TYPING true for one 0.1 s sample mid-walk.

## Root cause
- Controller disarmed on any single packet without flag 1. Lua `unusable()` collapsed 15 different guards into flags 0/2 with context 0.
- Trap category: race/transient state treated as terminal; lost diagnostic information at a boundary.

## Methodology (reusable)
1. Enumerate every early return in the producer (BetaTelemetry.sample) and give each a code; reuse an unused field (context byte is meaningless when flag 1 is clear) so the wire stays compatible.
2. Split reasons into player/game decisions (hard) vs provider/position transients (pause). Keys release on the first bad packet either way.
3. Reset motion-derived state (lastX) across gaps so the first good packet is not compared with pre-gap data.

## Fix
- Files: QuestSharing/BetaTelemetry.lua (codes 1-17), companion/navigate.py (`GUIDANCE_REASONS`, `transient_guidance_loss`, `_pause`, game_checks), companion/menu.py (PAUSED), tests/test_windows_navigation.py.
- Workaround? no (policy choice logged in decisions.md, Q1 default).

## Verification
- R2 rerun: settling/unmeasured blips resume to 89.6/90 yd; typing stops with "a WoW text box has keyboard focus". Tests: Lua codes for 11 cases, pause→resume, 1.8 s gap disarms, hard reasons immediate.

## If it shows up again
- Read the reason text in "Last navigation stop". If it is 7 (owner) repeatedly mid-route, SPF may re-own on replans: consider moving 7 to the transient set.

---
## Addendum 2026-11-23 — independent review, before release
- What happened: reviewer reproduced that `_pause` cleared `progress_at`/`turn_at`; a stuck player with 0.3 s settling gaps every 1.4 s stayed armed 30 s holding W (no gaps: disarm at 6.1 s).
- Also: context 0 (older v4 addon) and v1/v2 packets were treated as transient; a pause during an enemy lane dropped the lane and steered straight back; an abandoned survey left the vision worker busy.
- New approach: watchdogs survive the pause and shift by its length (`_resume`); only explicit codes 10-17 pause; pause during a lane disarms (same rule as `Lane.target`); Session cancels the scout when no survey is active and defers capture while it is busy. AI Start with unusable guidance now shows the real reason.
- Result: regression tests added (periodic gaps disarm in <20 s with and without unstuck; old-addon frames stop at once; lane pause stops; worker released). Status unchanged: solved (simulation).

