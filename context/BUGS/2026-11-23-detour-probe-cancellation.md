# 2026-11-23 — Cancel detour probes when guidance becomes unusable

**Status**: solved
**Severity**: medium
**Tags**: BetaAvoidance BetaTelemetry WalkPath cancellation generation route ownership async jobs

## Symptom
- During v0.4.39 development, pending probe jobs survived loss of the route owner; unusable telemetry correctly stopped movement but skipped probe cancellation.
- Expected: release pending owned queries immediately and prevent old answers authorizing a later route.

## Reproduction
- Start ten deferred WalkPath probes, replace CURRENT with OtherGuide, then emit a real Lua telemetry packet.
- Before fix: packet unusable, CANCELLED=0; expected10. Failing regression reproduced before editing.

## Root cause
- Early-return branches in BetaTelemetry.sample returned before BetaAvoidance.sample could see changed ownership and reset its generation.
- Trap category: scope/lifecycle; resource leak.

## Methodology (reusable)
1. Test consumer safety and producer cleanup independently: a blocked packet does not prove async jobs were cancelled.
2. Start deferred callbacks, trigger the lifecycle exit, assert cancellations before delivering stale answers.
3. Centralize unusable-guidance cleanup and invalidate generations before invoking external cancel functions.

## Fix
- BetaAvoidance.pause cancels owned jobs and sets status; BetaTelemetry unusable exits and caught guidance errors use it.
- Tests: tests/test_beta_avoidance.py owner loss plus exception cleanup, movement/token changes and stale callbacks.
- Included in v0.4.39, source/tag ef35b024dbe93862562e6e4472fcf69c49d2abcc; publication/source-byte verification in context/state.md.

## Verification
- All probe contract tests and27controller/telemetry cases pass; base full79suite run plus targeted final reruns recorded in state.
- Native WoW/model validation remains separate from this Lua lifecycle regression.

## If it shows up again
- Audit every early exit before async-owner validation; check both immediate cancellation counts and late callback rejection.
