# 2026-12-06 — Zone Suggestions unknown XP and percentage filter

**Status**: solved
**Severity**: medium
**Tags**: ZoneSuggestions.lua quest XP unknown zoneMinDrop zoneMaxFarm

## Symptom
- Observed: quests labelled "quest XP unknown" remained in zone rankings; Minimum drop chance (%) used a percentage rather than a kill count.
- Expected: exclude unknown reward XP; control item-drop farming with maximum estimated kills.
- Environment: local 0.4.48, installed-addon modern/classic mocks; live WoW unverified.

## Reproduction
- Remove XP from fixture quest 9200; rank with otherwise permissive filters. Quest still appears.
- Set legacy minDrop=99 for a 10%-drop quest requiring 10 items; the percentage filter rejects it despite maxFarm=100.

## Root cause
- Missing XP was marked incomplete after filtering, never rejected. A separate minimum-rate threshold duplicated the existing estimated farming-kill control in different units.
- Trap category: falsy/null trap; scope of validation.

## Methodology (reusable)
1. Trace Settings -> filters -> evaluate -> prerequisite reachability -> ranking.
2. Add an extracted-package failing regression with nil reward XP and permissive thresholds; avoid masking the symptom with another filter.
3. Require known XP before accepting a candidate, retaining zero as valid.
4. Reuse the existing count threshold and remove the rate threshold; never convert saved percentage values into kill counts.

## Fix
- Runtime: QuestSharing_ZoneSuggestions/ZoneSuggestions.lua, QuestSharing/Settings.lua, QuestSharing/Core.lua.
- Tests: tests/test_quest_suggestions.py; README and CHANGELOG updated.
- Workaround: no. Commit/publication: none.

## Verification
- Suggestions 6/6 and extracted-install release flows 32/32 pass on modern/classic mocks.
- Covers nil vs zero XP, dependent prerequisites, count boundary 100 vs 99, zero disabling the limit, legacy percentages ignored, direct kill quests unaffected.

## If it shows up again
- Verify installed ZIP version; check missing XP filtering occurs before pending/reachable insertion and saved legacy minDrop never affects evaluation.

---
## Addendum 2026-12-06 — Missing include/exclude choice
- What happened: user clarified that a checkbox to add/remove quests requiring item drops was missing after the earlier percentage-filter replacement.
- Why the previous fix did not hold: interpreted the request as only a numeric kill-limit change; omitted independent inclusion/exclusion of mob-drop quests.
- New approach + methodology: add a failing extracted-package test for includeDrops=false before editing runtime. Add zoneIncludeDrops=true default, boolean Settings/Tools switch, invalidation and early remaining-objective filter before prerequisite reachability. Classify by NPC/object sources, not numeric drop rate, so unknown-rate mob drops are excluded too; keep direct kills, object alternatives and completed objectives.
- Result / new status: solved locally; suggestions 8/8 pass on modern/classic mocks. Live WoW unverified. Numeric maximum farming kills remains separate.
