# 2026-11-24 — Automatic turn-in stopped at the NPC quest list

**Status**: solved (reproduced path fixed locally; native confirmation pending)
**Severity**: medium
**Tags**: QuestAutomation.lua autoCompleteQuests questComplete GOSSIP_SHOW QUEST_GREETING SelectActiveQuest turn-in NPC quest list

## Symptom
- User confirmed "autocomplete quest" means automatically turning in completed quests when speaking to an NPC.
- Observed in reproduction: a completed quest is listed, but no quest is selected or turned in; manually opening it makes existing QUEST_PROGRESS/QUEST_COMPLETE actions succeed.
- Expected: with automatic turn-in enabled, open a completed quest from the NPC list, then finish if no reward decision or money payment is required.
- Environment: v0.4.46 local modular candidate; modern/classic Lua5.1 harness loading actual extracted ZIP. Native stopping screen still unconfirmed.

## Reproduction
- Install extracted candidate in harness, preserve autoCompleteQuests=true, expose NPC list with unfinished quest 111 and completed quests 222/333.
- Fire GOSSIP_SHOW or QUEST_GREETING: original handler set performs no action.
- Manually fire QUEST_PROGRESS then QUEST_COMPLETE: CompleteQuest and GetQuestReward(0) run.
- Four expanded test cases fail before fix; existing dialog-only checks still pass.

## Root cause
- QuestAutomation.lua registers only QUEST_DETAIL/QUEST_PROGRESS/QUEST_COMPLETE, so it never enters the flow from the NPC quest-list events. Earlier tests start after the missing selection step.
- Source history shows this gap existed before the split (v0.4.15); do not attribute the logic omission to splitting or claim every native quest symptom is established.
- Trap category: scope/lifecycle — incomplete event coverage at the actual entry point.

## Methodology (reusable)
1. Clarify the action name, then trace from the player's first action instead of starting at the already-open quest panel.
2. Disconfirm a missing module: Automation ships, loads after core, and preserves saved flags; compare pre-split code and existing working dialog tests.
3. Reproduce list and manually opened quest side by side using the same settings/data.
4. Verify native UI APIs: modern gossip selects by questID; greeting and legacy gossip select by list index. Preserve nil fields in legacy flattened tuples.
5. Add only the missing entry handlers. Select one explicitly completed active quest per event and leave progression to existing game events, retaining every reward/payment/combat/blocked/opt-in guard.

## Fix
- Runtime: QuestSharing_Automation/QuestAutomation.lua (two NPC-list handlers).
- Regression: tests/test_release_flows.py, extracted ZIP complete flows and guard/data cases; README/CHANGELOG/context updated.
- Commit / PR: uncommitted codex/fix-split-regressions; no push/release.
- Workaround? no; previous packaging-only ZIP preserved separately.

## Verification
- 83/83 complete suites pass after runtime change; release-flow suite 20/20 (modern/classic, modern/legacy gossip, greeting, 4/6-field tuple handling including nils, next-list event, malformed/unavailable data).
- Disabled master/feature, combat, blocked action and unfinished quests remain inactive. Multi-choice rewards and money costs wait for player.
- 71 Lua5.1 files compile; git diff --check passes. Only QuestAutomation.lua runtime differs from v0.4.45.
- Updated local ZIP: /tmp/questsharing-split-regressions/dist/turnin-fix/QuestSharing-0.4.46.zip, 18folders/90files, SHA256 177be9c4424d8a752526a0306207cdb8a39310b30d3fa353ff3f8a8e863db237; CRC/source bytes verified.
- Logs: /tmp/questsharing-turnin-tests.log and .json. Native game verification pending; reported stopping screen not yet supplied.

## If it shows up again
- Check QuestSharing_Automation is loaded and Settings > Accept & turn in > Turn in completed quests automatically is on.
- Identify first missing transition: NPC list, progress panel, reward panel; request /qs doctor if still failing in game.
- Do not bypass reward-choice/money checks to make a deliberately manual decision disappear.

## Primary sources
- [Forever gossip API contract](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua)
- [Native gossip quest-button selection](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Shared/GossipFrameShared.lua)
- [Native quest greeting/progress/reward UI](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua)
- [Legacy flattened gossip list](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/GossipFrame.lua)

## Addendum 2026-11-24 — Native symptom is on the reward screen
- User clarifies: "On the reward-selection screen". The NPC-list fix addresses a separate reproduced gap; it is not evidence that this reported native reward failure is fixed.
- Reward code returns without claiming when GetNumQuestChoices()>1, preserving manual selection. Six extracted-ZIP probes (two client styles ×0/1/2choices, payment0) produce reward:0/reward:1/no action as intended.
- Asked whether reward count is 2+ or only0/1; answer pending. Do not remove reward-choice protection or invent an automatic selection rule. For0/1 failure, exact quest and diagnostics are needed to reproduce actual guard/API failure. No additional runtime changes, rebuild or publication.

## Addendum 2026-11-24 — Reward pause confirmed as expected behavior
- User answers "Two or more reward choices". The native reward-screen pause matches the documented manual-choice policy; not a reproduced reward-handler bug.
- User must choose the reward and click Complete Quest. No arbitrary automatic reward selection added or requested; no further runtime/build/publication changes.
- Status: separate NPC-list gap remains fixed locally; reported reward-screen behavior explained, no additional fix required.
