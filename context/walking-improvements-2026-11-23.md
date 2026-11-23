# Walking tool — improvement suggestions (user story, polish, quality, robustness) — 2026-11-23
Status: SUGGESTIONS ONLY. Nothing implemented. Based on full read of companion/*.py + QuestSharing/Beta*.lua, offline sims, and context notes.

## User story
- As a player I set a map waypoint and want my character to walk there hands-off along a walkable path, and to stop safely and tell me why when it can't.

## Journey friction (today)
| Step | Friction |
|---|---|
| Install | 2 downloads must match (addon + 10-file companion); mismatch only shows as protocol/strip errors |
| In-game setup | 2–4 Beta switches, nameplates (V), windowed mode, A/D must be Turn (not strafe), S backward. No checklist; wrong bindings found only after "No heading progress for 6 seconds" |
| Start | Click Start, Alt-Tab back within 5 s; AI mode hides the menu |
| Walking | No in-game feedback, no sound; combat stop needs Alt-Tab + Start |
| Arrival | Reported as code 7 "route ended or another guide owns SPF" — not "Arrived" |
| Multi-leg journey | Flight/boat leg → "leg not a measured walk" → disarm after 1.5 s, no guidance what to do |
| Field bug | Copy diagnostic is a snapshot; no way to replay what happened |

## Suggestions (impact / effort)
### A. User story
- A1 Start/Stop from inside WoW (`/qs walk`, keybind, Beta button). Companion "listen" mode reacts to a start-request flag in the strip; no Alt-Tab/countdown. Needs strip v5 (v4 decoder rejects flag bit 128). High / M.
- A2 In-game walking checklist + one master switch: SPF version, needed switches, nameplates, movement bindings via `GetBindingKey("MOVEFORWARD"/"MOVEBACKWARD"/"TURNLEFT"/"TURNRIGHT"/"JUMP")` (Quick.lua already reads bindings), strip visible. New reason code 18 "movement keys not bound as expected" so Start refuses with the exact fix. High / S–M.
- A3 Journey awareness: distinct "arrived" code (from SPF `Ended`) → "Arrived" + chime. Non-walk legs → "Next leg is a flight/boat: take it, then Start"; optional auto-resume when the next measured walk starts. High / S–M.
- A4 Hands-off feedback: stdlib `winsound` cues (start / pause / stop / arrived) + optional small status pill away from the strip. High polish / S.
- A5 Optional "resume after combat" (default off): same owned route + combat ended → re-arm after N s with a beep. Med / S–M.
### B. Robustness
- B1 Session recorder + replay: opt-in JSONL of (time, decoded packet, keys, status, vision summary; no images). Replays in the existing closed-loop sim → every field report becomes a regression test. Very high / M.
- B2 Strip protocol v5 with headroom: addon/companion version byte, spare flag bits, codes for arrival/bindings/start request. Keep v1–v4 readers. v4 has no free bits today. High / M.
- B3 Lower latency → faster, safer bends: capture only the located strip rect (~500×20 px, not 2048×192 per tick); Lua pulse 20 Hz; measure real latency (key release → moved flag clears) and size the observe window from it (fixed 0.30 s today). Speed calibration's 0.1 s/sequence clock must follow the pulse rate. High / M.
- B4 Stuck recovery with AI: slow/failed scan still hard-stops; fall back to basic backup+side-step (with SPF probe match) instead. Med / S.
- B5 Right mouse in basic mode: pause while held (keys released), resume on release; keep stop in AI mode (camera alignment). Med / S.
- B6 Hard-kill safety: if Python is killed, a held key stays down in WoW until pressed again. Document "tap W" and consider never holding W > ~2 s without re-issuing. Low / S.
### C. Quality
- C1 Split navigate.py (902 lines) → steering.py (Controller), session.py, windows_input.py; one documented tuning config (0.12 rad band, 0.30 s observe, 0.65/0.55 yd, near zone, 1.5 s grace, 2 s/6 s watchdogs). Med / M (tests protect it).
- C2 Separate EnemyCheck from Recovery (now reused via `kind`/`hard_stop`). Med / S–M.
- C3 Readable formatting in mobs.py, menu.py, BetaMobPath.lua (dense `;` one-liners). Low / S.
- C4 Tests: one navigation runner with non-zero exit + per-test isolation (test_beta_path, test_beta_avoidance, test_vision, test_mobs, test_navigation_setup stop at first failure); shared `tests/navsim.py` (SimWorld/ClockScout now only in test_mobs; rig in /tmp/qs_repro); bench as speed-regression test. Med / S.
- C5 Single version source; show companion + addon versions in diagnostics (addon version needs B2). Low / S.
### D. Polish
- D1 Menu: colored state chip (STEERING / PAUSED / STOPPED / SETUP), last stop reason + one-line fix hint, model-download progress bar, player wording in main view (keep "SPF/telemetry/route token" for Diagnostic). Med / S–M.
- D2 Copy diagnostic header: versions, Windows build, DPI scale, WoW client size, strip position. Low / S.
- D3 In-game Beta status mirrors walking state; small indicator while walking. Low / S.
- D4 README → 5-step quick start + "message → fix" table. Low / S.

## Suggested order
1. B1 recorder/replay (makes native bugs reproducible) → 2. A2 checklist + bindings → 3. B2 protocol v5 → 4. A1 in-game Start/Stop + A3 arrival/journey + A4 sounds → 5. B3 latency → 6. C1/C2/C4 refactor with tests green.
