# 2026-11-24 — Split release omitted existing tools

**Status**: solved (local package; native installation pending)
**Severity**: high
**Tags**: build_release.py EXCLUDED splitting modular missing search VendorMap.lua Maps autosell BagTools.lua Bags v0.4.44 v0.4.45

## Symptom
- Observed: "after the splitting, many things dont work, search is not anymore there, autosell is not working well autocomplete quest either".
- Expected: splitting into independently selectable addons preserves the tools in the install download.
- Where: build_release.py; omitted QuestSharing_Maps and QuestSharing_Bags, among seven omitted folders.
- Environment: published v0.4.44/v0.4.45 modular layout; Lua 5.1 modern/classic mocks, no native WoW client.
- Quest autocomplete meaning/exact reproduction remains pending; this report solves the proven packaging defect only.

## Reproduction
- Build and extract the unmodified v0.4.45 addon ZIP into an empty directory.
- Load core, fire its ADDON_LOADED with saved settings, then load only folders in the ZIP, followed by login events.
- Missing: Items, Bags, Combat, Maps, Dungeons, Rewards, Fishing. NS.vendorMap and NS.bagTools are nil even with their feature settings on.
- New tests/test_release_flows.py before fix: six manifest/search/sell failures, four safe quest-dialog passes across both client styles.

## Root cause
- build_release.py EXCLUDED silently removes seven existing tool folders. Source-tree tests load all tools; the old package test explicitly expected the omissions, so both could pass with missing installed features.
- Trap category: env/config and scope/lifecycle — installed artifact differs from the source-tree runtime used in most tests.

## Methodology (reusable)
1. Read continuity and earlier autosell report; distinguish a disabled opt-in from missing implementation in the installed artifact.
2. Trace tool registry to TOC to package builder to extracted ZIP; compare source tools with actual shipped folders.
3. Reproduce user flows against extracted bytes in game addon load order with preexisting saved settings; source-only checks cannot detect packaging omissions.
4. Test quest acceptance/turn-in separately rather than attributing every symptom to the first confirmed cause: Automation ships and tested safe paths already pass.
5. Restore full modular packaging and assert complete coverage, keeping the TOC allowlist and all existing item/reward protections.

## Fix
- Files changed: build_release.py, tests/test_extras.py, tests/test_release_flows.py, README.md, CHANGELOG.md, all 18 version-only TOCs, continuity notes.
- Every runtime Lua file is byte-identical to v0.4.45 source; no navigation/companion runtime changes.
- Commit / PR: uncommitted codex/fix-split-regressions, /tmp/questsharing-split-regressions (base a513dff).
- Workaround? no. Local 0.4.46 candidate, not pushed/published.

## Verification
- Full run: 83/83 suites pass. After candidate version bump: release-flow 10/10, package/extras 46/46, modules 17/17 pass.
- Installed search: suggestions and seller pins; installed autosell: saved opt-in honored, bookmarks/quest items/no-price items retained.
- Quest dialog tests: saved opt-ins honored, 0/1-choice rewards claimed; multiple choices, money costs, incomplete and disabled actions left to player. Reported native failure remains unverified.
- 71 Lua 5.1 files and 8 Python companion files compile; git diff --check passes.
- dist/QuestSharing-0.4.46.zip: 18 folders, 90 files, SHA256 9334700cd6146f11370fb732fa80d4d38c2ad1d1b02806900fa7df1858707452; CRC, each TOC version and every source byte verified.
- Full logs: /tmp/questsharing-split-tests.log and /tmp/questsharing-split-tests.json.

## If it shows up again
- Inspect the installed ZIP before changing feature logic: are the owning folders and their TOC-listed files present and enabled?
- Install all 18 folders, enable desired tools in AddOns/Settings > Tools, reload; preserve QuestSharingDB saved settings.
- For quest autocomplete still failing, clarify automatic turn-in vs typed suggestions; obtain exact steps and /qs doctor report. Do not remove reward-choice/money/combat guards without a reproduction.

## Addendum 2026-11-24 — Automatic turn-in clarified
- User confirms automatic NPC turn-in. Separate event-entry gap reproduced and fixed; see 2026-11-24-auto-turnin-npc-list.md. Original packaging diagnosis remains valid.
- Updated0.4.46candidate in dist/turnin-fix includes both fixes (SHA256177be9c4424d8a752526a0306207cdb8a39310b30d3fa353ff3f8a8e863db237); earlier packaging-only ZIP preserved.83suites/20installed-flow checks pass; native game behavior pending.

## Addendum 2026-11-24 — World-map search still missing report
- User repeats world-map search is missing; no confirmation corrected0.4.46candidate was installed, so do not mark the packaging fix regressed.
- Rechecked delivered dist/turnin-fix/QuestSharing-0.4.46.zip: QuestSharing_Maps.toc plus all four map Lua files present; CRC passes; hash still177be9c4424d8a752526a0306207cdb8a39310b30d3fa353ff3f8a8e863db237.
- Published0.4.45doesnotcontainMaps. Install all candidate folders into Interface/AddOns, enable Quest Sharing: World map tools and restart WoW to discover newly added folders. Search toggle: Settings > Items & dungeons > Show the search box on the world map (vendorSearch).
- No additional runtime change or publication; if absent after verified full install, check loaded module/toggle/doctor rather than assuming another omitted-file cause.
