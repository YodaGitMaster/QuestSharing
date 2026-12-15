# 2026-12-15 — Party chat resets to Say and Pin loses chat
**Status**: map placement and draft verified in mocks, live warning unconfirmed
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

## Addendum 2026-12-15 — solo Pin with no chat
- User confirmed Pin then location, before Enter. No chat and “you are not in a party”. Other actions reproduce the warning but were excluded. Their exploratory edits were removed.
- Prior mocks missed asynchronous text application. Replayed Forever ChatFrameUtil.OpenChat and ChatFrameEditBoxMixin.OnUpdate from Gethe/wow-ui-source with test frames. The public 0.4.53 draft shrank from 106 bytes to zero. The empty string was queued over SetText. This does not prove the cause of the party warning.
- ChatCycle.lua now opens with nil for modern clients. WaypointCommand.lua formats the solo worldmap hyperlink directly. See decisions. Tests simulate the queued update and check exact pickup, objective and turn-in links, zero waypoint calls and no sends.
- 0.4.54 ZIP replay kept all 133 bytes. 64 installed checks and 4 theme checks passed. Verify actual warning, link and chat in WoW.

## Addendum 2026-12-15 — Pin paused
- Status: fixed two reproduced cases in mocks, live correlation pending. Tags: Track.lua, WaypointCommand.lua, pin: paused for 10 seconds, blockedFeatures.waypoint.
- Simulate SetUserWaypoint clearing SUPER. The tracker classified nil or zero as a user-selected quest and later replaced the active waypoint. Check actual non-quest focus before manual selection logic. Resume normal ranking when cleared. A real different quest still triggers the configured pause.
- Block native waypoint placement while grouped. Old shareQuestPin stopped before opening chat. Reuse the existing coordinate link if a native link is unavailable. Never retry blocked placement.
- 25 highlight tests and 66 installed checks passed. Rechecked 8 pin cases on the output/pin-recovery package. Confirm the live pause wording before attributing every Pin failure to this path.

## Addendum 2026-12-15 — Solo map missing and chat hidden
- Previous group guard skipped solo map placement by design. Chat Visibility could close the new input immediately. Reproduced both with failing assertions before changing code.
- WaypointCommand.lua attempts placement regardless of group, uses coordinate fallback when unavailable and restores hidden chat. Panel.lua tooltip explains Enter. Cover both native links and exact correspondence of rendered link coordinates to the waypoint.
- 10 packaged checks on both styles passed. Forever editor update replay retained 106 bytes. Confirm native map appearance in WoW.
