# 2026-12-15 — Focus missing world pin
**Status**: solved in mocks
**Severity**: medium
**Tags**: Menu.lua focusQuest SUPER WAYPOINT
## Symptom
- Focus it on my map tracked quest 100 but left WAYPOINT nil.
## Reproduction
- Click Focus on Wolves Among Us with Questie coordinates.
## Root cause
- API mismatch. Quest supertracking alone does not set a native user waypoint.
## Methodology (reusable)
- Assert the native waypoint separately from tracking. Resolve unfinished targets or turn-in, reuse validated Questie pin coordinates and normalize percentages once.
## Fix
- QuestSharing_Sharing/Menu.lua, README.md, tests/test_release_flows.py. Local. Tracking fallback when coordinates unavailable.
## Verification
- Regression failed before change and passes on both styles, including no chat side effects. Installed 58/58.
## If it shows up again
- Check area mapping, unfinished targets and CanSetUserWaypointOnMap.
