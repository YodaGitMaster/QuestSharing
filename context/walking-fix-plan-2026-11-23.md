# Walking tool audit and fix plan — 2026-11-23
Status: IMPLEMENTED 2026-11-23 (uncommitted). Q1/Q2 defaults in decisions.md. Results and pending checks in state.md handoff. F4 reached 43–59% of run speed (target 70% not met without W+A/D).

## Scope and method
- Audited all of `companion/*.py` + `QuestSharing/Beta*.lua` (~2,400 lines). No installs; lupa already present.
- 9 navigation suites pass as-is, so all findings sit in paths the tests don't cover.
- Repro rig (throwaway, outside repo): `/tmp/qs_repro/common.py`, `r1_mob_scan.py`, `r2_transient.py`, `r3_bends.py`.
  - Real Lua telemetry (lupa) + real `navigate.Session`, simulated player at 7 yd/s, telemetry 10 Hz, display delay 150 ms, ticks 20 Hz.
  - `FakeScout` replaces the vision model; inference time runs on the simulated clock.

## Findings
| ID | Sev | Evidence | Symptom | Root cause / location |
|---|---|---|---|---|
| F1 | High | Reproduced | AI mode disarms after 42–84 yd: `Recovery 1/2: scene estimate is stale or position changed; stopped` | Mob survey starts while W is held (`navigate.py:122`, no at-rest check). `_scan` captures in the same tick with the pre-stop packet (`navigate.py:426-429`). Result is compared with the post-stop pose, >0.3 yd (`navigate.py:402`). Zero display delay → no stop. |
| F2 | High | Reproduced | Model slower than 10 s → disarm even standing still. Vision error in a mob survey → disarm. | Generic stale check `now-captured>10` (`navigate.py:402`) runs before the soft mob branch (`:404-414`). Error sets `scene_error` (`:398`). Mob spacing is meant to be soft. |
| F3 | High | Sim reproduced, native trigger unverified | One 100 ms blip (SPF `settling`, unmeasured leg, edit-box focus) → permanent disarm after 22.7 yd | `Controller.step` disarms on any single packet without flag 1 (`navigate.py:79`). Unusable packets carry flags=0, context=0 (`BetaTelemetry.lua:21`), so the stop report can't say why. |
| F4 | Med | Reproduced | Bendy path: 35% of run speed, ~5 W releases per bend (looks like "few steps, stop") | Turn in place for any error >0.12 rad. 25 ms W taps + 300 ms waits within 4 yd of every bend (`navigate.py:141-150`). SPF 8-yd grid → half the path in tap mode. |
| F5 | Med | Code-verified | Proactive mob scans far too often | Nameplates off → flag 16 clear → `observed` always true (`navigate.py:121`, `BetaThreat.lua:47-49`). Every bend changes `route_token` → `moved_on` (`navigate.py:118`). No game-check warning that nameplates are off. |
| F6 | Low | Measured | 50 `WalkPath` jobs / 35 s in basic mode, unused | `BetaAvoidance.lua:65` launches 10 jobs at every one-pulse stop (each turn/tap pause). |
| F7 | Low | Code-verified | Mob-scan stops labelled `Recovery 1/2` | Shared `Recovery.step` label (`recovery.py:77`). |
| F8 | Low | Unverified | First Ollama load may exceed `analyze` 30 s timeout | `vision.py:128`. Setup check never warms the model. Feeds F2. |
| F9 | Low | Unverified | Strip can be covered by the topmost menu | Menu 480x410 at +80+80 stays visible in basic mode. Screen-DC capture reads whatever covers the strip. |
| F10 | Low | Code-verified | One false "moved" after an unusable gap | `lastX` updates only on usable samples (`BetaTelemetry.lua:54,61`). |

## Fix plan (test first per step)
1. **Stop-reason codes (diagnosis first, F3).** Unusable packets put a reason code in the context byte (unused today when flag 1 is clear): disabled, combat, dead, taxi, typing, no SPF API, not owner/blocked/failure, preview, settling, leg not walk/unmeasured, bad point, map mismatch, path projection, no facing, Lua error. Companion maps code → text in status and `last_navigation_stop`. Wire format unchanged; old companion ignores it.
2. **Rest before capture (F1).** In any survey: release keys, capture only after ≥2 new sequences with flag 4 clear, and use that packet as pose. Sim prototype: all three F1 cases finish 90 yd.
3. **Soft mob failures (F2).** Handle the mob branch before the generic stale check. Stale, aged, slow or error → `finish_mob_scan("…keeping the yellow route")`. Stuck-recovery surveys keep hard stops.
4. **Grace for transient guidance loss (F3, needs Q1).** Flag 1 clear without flag 2 → keys released at once, status `Paused: <reason>`, stay armed ≤1.5 s, resume only with fresh usable packets from the same owner, else disarm with the reason. Flag 2 (combat/dead/taxi/typing), focus loss, Escape, stale telemetry: unchanged, immediate disarm.
5. **Scan frequency (F5).** `moved_on` by distance only (≥8 yd), not route token. No proactive scan when hostility is unknown. Game check says "enable enemy nameplates (V)".
6. **Smoother steering (F4).** Hold W while pulsing A/D for small errors (≤ ~0.35 rad). Tap zone from speed × latency (~2 yd), not a fixed 4 yd. Acceptance: existing 54 corner sims stay within the 1.25 yd corridor; zigzag benchmark ≥70% run speed (now 35%).
7. **Low items.** F6 probe only after ≥0.5 s at rest. F7 label "Enemy check". F8 warm-up request during setup (Ollama `keep_alive`) and log inference seconds. F9 hide/move menu if it overlaps the strip. F10 reset `lastX` on unusable samples.
8. **Verify.** 9 navigation suites + full suite run, Lua 5.1 compile, new regression tests from steps 1–6. Both components ship together. Native Windows run + Copy diagnostic still required.

- Files to change: `companion/navigate.py`, `companion/recovery.py`, `companion/vision.py`, `companion/setup_support.py`, `companion/README.txt`, `QuestSharing/BetaTelemetry.lua`, `QuestSharing/BetaAvoidance.lua`, tests `test_windows_navigation.py`, `test_mobs.py`, `test_beta_navigation.py`.
- Do NOT touch: `BetaPath.lua` cursor (corner fix), `BetaMobPath.lua` lane geometry, `BetaNavigation.lua`, `telemetry.py` codec, `menu.py` layout (except F9), `StartNavigation.cmd`.
- Risks: grace window during a real loss (mitigated: keys released at once, 1.5 s cap). Steering tuning could bring back corner cutting (guarded by 54-case corridor test). Native behaviour stays unverified on the Mac.

## Decisions needed
- Q1: Allow auto-resume within 1.5 s after a transient guidance blip (today: any blip needs a manual Start)?
- Q2: Mob scan sees a confident forward "obstacle/water/drop" with no checked side corridor → hard stop (today) or keep the yellow route?
