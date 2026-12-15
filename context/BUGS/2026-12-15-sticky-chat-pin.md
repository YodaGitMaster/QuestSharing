# 2026-12-15 — Party chat resets to Say and Pin loses chat
**Status**: solved in 0.4.53 mocks, native verification pending
**Severity**: medium
**Tags**: ChatCycle.lua WaypointCommand.lua Panel.lua Menu.lua stickyType chatType
## Symptom
- v0.4.52 printed “Select a chat before sharing a quest pin.” Party reverted to Say after closing without sending.
## Reproduction
- Tab to Party and reopen using stickyType. Separately clear the active input before choosing a pin while solo.
## Root cause
- Lifecycle. Tab changed chatType only. Pin queried the editor after focus loss.
## Methodology (reusable)
1. Compare current type with stickyType before sending. Simulate focus loss before mouse-down and before menu choice.
2. Verify the closed editor retains its destination independently of the active pointer. Test targeted chats separately.
3. Save selection at header changes and Tab. Capture the draft at the button, restore the route and append an intact hyperlink for Enter.
## Fix
- ChatCycle.lua, WaypointCommand.lua, Panel.lua, Menu.lua, tests/test_release_flows.py and README.md. Local, no workaround.
## Verification
- 58 installed checks, 4 theme, 16 zone filters. No direct quest pin sends. ZIP matches source.
## If it shows up again
- Check native focus event order, UpdateHeader, chatType and stickyType, then recipient fields and draft length.

## Addendum 2026-12-15 — recurred in solo play
- Exact "Select a chat before sharing a quest pin." reproduced from the published 0.4.52 ZIP. Earlier local fixes used the same version and were not in the public archive.
- Also reproduced stale group destinations after leaving a party. The old tests checked valid recipient retention without testing group exit.
- ChatCycle.lua resolves unavailable group routes before opening chat. Tests enter through the solo panel and compare fresh solo, group exit and Guild. Mana test now joins an actual mock party before expecting Party.
- Actual 0.4.53 ZIP tested in both harness styles. Say draft contains the quest and map links, zero sends. Version bump across all 16 manifests distinguishes the new local package.
