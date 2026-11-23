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
