# 2026-11-23 — Enemy check while walking disarms ("scene estimate is stale")

**Status**: solved (simulation); native unverified
**Severity**: high
**Tags**: navigate.py Session.tick _scan _at_rest mob_recovery survey stale pose "scene estimate is stale or position changed" "Recovery 1/2" Ollama slow model AI assistance avoid_mobs few steps stop

## Symptom
- Observed (sim): AI mode disarms after 42–84 yd with `Recovery 1/2: scene estimate is stale or position changed; stopped`. Model >10 s or a model error also disarmed, even standing still.
- Expected: optional enemy check never ends the run; keep the yellow route when unsure.
- Where: `companion/navigate.py` Controller mob trigger, Session scan/result handling; `companion/recovery.py` survey.

## Reproduction
- `/tmp/qs_repro/r1_mob_scan.py`: real Lua telemetry + real Session, player 7 yd/s, display delay 150 ms, new nameplate at t=9 s. Zero delay → no stop (latency is the trigger).

## Root cause
- Survey started while W was held; capture used the packet read before the stop. That packet is 0.7–1.4 yd behind where the player stops. Result check compared it to the post-stop pose (>0.3 yd) → hard stop. The generic 10 s stale check also ran before the soft mob branch.
- Trap category: async feedback latency; type vs runtime (soft feature routed into hard-stop path).

## Methodology (reusable)
1. Existing tests passed because they used constant poses or bypassed Session result checks. Build a closed loop: real Lua packets, kinematics, display delay queue, model time on the sim clock.
2. Toggle delay to 0: symptom vanished → latency, not logic of the model.
3. Prototype the fix by gating `_scan` (first attempt hooked too late: the scan fires in the same tick the survey starts).
4. Pattern: release keys, capture only after 2 fresh packets with flag 4 clear; route optional-feature failures to a soft outcome; keep one explicit hard-stop flag for real hazards.

## Fix
- Files: companion/navigate.py (`_at_rest`, soft `_mob_step`, capture failure soft for mob), companion/recovery.py (`kind` label, `hard_stop`), tests/test_mobs.py (+4 tests, async test timing).
- Workaround? no.

## Verification
- R1 rerun: all cases finish 90 yd; every capture flag 4 clear. test_mobs 13/13 incl. delays 0/.1/.2, 12 s model, model error, hazard still stops.

## If it shows up again
- Copy diagnostic: "Last navigation stop" now says "Enemy check:" vs "Recovery n/2:". Check "Model time". If captures never happen: "did not come to rest" means flag 4 keeps toggling (knockback, falling, mount drift).
