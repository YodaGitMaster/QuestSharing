# 2026-11-23 — Navigation remediation instruction overwritten by idle polling

**Status**: solved
**Severity**: medium
**Tags**: navigate.py Session tick diagnostic remediation message idle Ready

## Symptom
- Observed: AI Start missing Beta probe setting stops, but its instruction is replaced by "Ready: use Start" on the next idle poll.
- Expected: instruction remains readable until another action changes it.
- Where: companion/navigate.py Session.tick; development candidate0.4.41.

## Reproduction
- Use healthy dependency fixture, AI camera confirmed, telemetry context12 (probes off); Start and tick through the5s countdown plus one idle poll.
- No movement is sent, but the second poll loses the corrective message.

## Root cause
- Session copied the policy's idle-ready text unconditionally, replacing explicit diagnostic/stop state each50ms.
- Trap category: scope/lifecycle; state ownership.

## Methodology (reusable)
1. Test the poll AFTER a failure, not just the failure return.
2. Separate background feedback sampling from user-facing action status ownership.
3. Preserve explicit status while idle; active/toggle/countdown policies may still update it.

## Fix
- companion/navigate.py preserves idle diagnostic/stop instructions while continuing to sample feedback.
- tests/test_navigation_setup.py includes countdown failure followed by extra idlepoll.
- Commit49a745d; v0.4.41 published, both downloaded assets matched taggedsource.

## Verification
- Setup15, vision9 and controller27 regression cases pass, including no movement when missing probes.
- NativeTk main layout/diagnostic lifecycle checked; Windows installer execution remains unverified.

## If it shows up again
- Trace who owns the visible status across the next idlepoll; do not suppress active movement guard messages.

---
## Addendum 2026-11-23 — new variant: model pass hides missing game prerequisites
- User reported few steps then stopped and "diagnostic missing ai requirement -- but from diagnostic say all good"; full native report not supplied, actual stop cause remains unknown.
- Reproduced a reporting contradiction with healthy model fixture and telemetry context12 (Beta probes OFF): top-level "Setup passed" despite missing required game setting. A second fixture reproduced loss of the prior navigation guard reason after Diagnostic replaces current action status.
- Previous fix correctly preserved status during idle polling; it did not distinguish dependency health from game requirements or preserve a history entry across an explicit diagnostic action.
- Method: assert healthy-model diagnostics with missing game flags; assert a real armed->stopped transition, rerun dependency check, then inspect last-stop snapshot. Add game checks from CURRENT packet, never claim readiness using cached feedback; preserve stop evidence independently of current action.
- Candidate0.4.42 fix: separate dependency/game results and last_navigation_stop snapshot.19 setup tests and six affected runtime/build suites pass; nativeTk distinctresults/missingrequirement/laststop/noarm pass. Also reproduced inference error text being discarded while always suggesting a model install; retain the actual inference error without misclassifying every failure as missing dependencies. Native few-steps symptom is NOT established as solved.

- Publication: source/tag63dab10 v0.4.42, README-onlydistributionb98f1c8; both downloaded assets match tested/taggedbytes/CRC and Latest/notes. Reporting contradiction solved; native user movementstop remains unconfirmed pending report.
