# Architecture
Last updated: 2026-12-15

## File tree

`context/BUGS/2026-12-15-chat-tab-background.md` covers transparent chat tab styling.

`context/BUGS/2026-12-15-focus-world-pin.md` covers personal quest waypoints.

`context/BUGS/2026-12-15-sticky-chat-pin.md` documents native chat focus loss and the Pin regression test.
<!-- bpmn:file-tree -->
```
questsharing-retirement/
├── .gitignore                                        # Exclude caches and release output
├── bugs.txt                                          # User-provided v0.4.26 Stormwind diagnostic report
├── build_release.py                                  # Verify allowlisted Lua, assets and release notes for the install ZIP
├── CHANGELOG.md                                      # Release history
├── companion/ # Archived Windows navigation companion source; excluded from addon ZIP (tuning.py: shared tunable values, saved to navigation_tuning.json)
│   ├── menu.py # Movable topmost Tk controls, countdown Start/Stop, live feedback and optional shortcuts
│   ├── navigate.py # Snapshot capture, session/steering policy and Windows SendInput controller
│   ├── mobs.py # Soft exposure/deviation ranking and fixed small-corridor following
│   ├── setup_support.py # Cancellable Windows Ollama/model diagnosis and automatic remediation
│   ├── vision.py # Local Ollama PNG/strict JSON/scout worker; optional stopped scene estimates
│   ├── recovery.py # Opt-in bounded backup/turn/detour state machine; two attempts per Start
│   ├── tuning.py # Shared live steering parameters, validated JSON persistence and hot reload
│   ├── telemetry.py # CRC codecs, bounded marker search and cached image sampling
│   ├── StartNavigation.cmd # Windows launcher bootstraps Python+Tk via winget if missing; accepts --dry-run
│   └── README.txt # Setup, start/stop controls and native validation limits
├── context/                                          # Session continuity and live architecture
│   ├── algo-plan-2026-11-17.md                       # Planner algorithm tuning plan (streams E-opt/E-plan: stability, horizon, calibration, yards) with outcome
│   ├── architecture.md                               # Live source map and runtime diagrams
│   ├── bpmn/                                         # BPMN plugin run index + last run per process (process.json/.bpmn, diagram.mmd) (49 files, collapsed)
│   ├── BUGS/                                         # Verified bug methodology and regressions (collapsed)
│   │   ├── 2026-12-12-minimap-black-icon-margins.md # Minimap panel margin diagnosis and expandable-row verification
│   │   ├── 2026-12-06-hud-visibility-restores-stock-layout.md # Keep one custom HUD when changing visibility
│   │   ├── 2026-12-06-auto-buff-key-capture-feedback.md # Buff key capture and binding readback
│   │   ├── 2026-12-06-native-micro-menu-escapes-combat-holder.md # Stable native menu container during combat swap
│   │   ├── 2026-11-24-auto-turnin-npc-list.md # NPC-list entry to safe automatic turn-in
│   │   ├── 2026-11-24-split-release-omitted-tools.md # Missing install folders and extracted-flow regression methodology
│   │   ├── 2026-11-23-navigation-f8-bag-binding.md # Mandatory key conflict and menu/refocus methodology
│   │   ├── 2026-11-22-beta-finding-while-guiding.md # Status regression methodology
│   │   └── 2026-11-21-module-settings-stale-verification.md # Prior release report and recurrence methodology
│   │   └── 2026-11-23-companion-tuning-package-omitted.md # Clean extracted-companion dependency regression
│   ├── decisions.md                                  # Choices and rationale
│   ├── diagrams/                                     # Dated Mermaid snapshots captured during BPMN runs (flowcharts, sequence diagrams) (198 files, collapsed)
│   ├── dungeon-journal-contract.md                   # Dungeon Journal look stream contract (2026-11-20): file owners, ns.journalTheme/journalItems/page-module APIs, integration follow-ups, in-game checklist
│   ├── fix-plan-2026-11-17.md                        # Audit fix plan (streams A/B/C) with per-bug results of the fix-all run
│   ├── insights.md                                   # Timestamped findings
│   ├── predictive-quest-optimizer.md                 # Implemented algorithm, executed simulation and evidence limits
│   ├── profession-reference-research.md              # Forever guide sources, pinned recipe-data provenance and live API boundaries
│   ├── quest-narration-research.md                   # Separate local voice-acting addon proposals and verified source limits
│   ├── quest-optimization-research.md                # Prior art and proposed quest graph/route optimizer design
│   ├── quest-planner-routing-and-validation-plan.md  # SPF integration behavior, automated coverage and pending in-game checks
│   ├── renders/                                      # Dungeon Journal PNG previews from tools/render_journal.py (home, home_search, quests, quests_class, quests_chain, bosses, bosses_forever, map, route) + reference/ shots
│   │   └── index.html                                # Gallery: each render next to the Dungeon Journal reference shot
│   ├── schema.md                                     # Data structures and formats
│   ├── shortest-path-source-study.md                 # External router implementation trace; no runtime dependency
│   ├── state.md                                      # Current task and handoff
│   ├── ux-review-2026-11-19.json                     # Machine-readable UX findings (id, area, lens, severity, where, evidence, suggestion, effort, batch) fed to the ux-fix run
│   ├── ux-review-2026-11-19.md                       # Whole-addon UX review: 75 ranked findings with verifier verdicts, user stories, fix batches B1-B5
│   ├── ux-review-verdicts-2026-11-19.json            # Verifier verdicts per UX id (confirmed/partly/refuted + fix notes) used by the ux-fix builders
│   └── walkable-routing-research.md                  # Terrain-routing feasibility, provider sources and proposed integration (not implemented)
├── questidea.txt                                     # User-provided predictive quest optimizer design requirements
├── retired/ # Source archives excluded from the install ZIP
│   ├── DungeonRouteUI.lua # Former pickup route tab
│   ├── QuestSharing_Fishing/ # Former fishing module source and manifest
│   ├── QuestSharing_Beta/ # Former waypoint navigation and Windows telemetry addon
│   ├── QuestSharing_Combat/ # Former combat chat lock and aggro display addon
│   ├── QuestSharing_Dungeons/ # Former dungeon journal and loot addon
│   ├── QuestSharing_Rewards/ # Former quest reward browser addon
│   ├── QuestSharing_Bags/ # Former bag marks and bookmark controls
│   ├── QuestSharing_Cleanup/ # Former leftover quest-item review and deletion
│   ├── QuestSharing_Finder/ # Archived item-level inspection and sharing
│   ├── QuestSharing_ActionBars/ # Former custom spell bars, player HUD, and assets
│   ├── tests/ # Archived item-level and Action Bars tests
│   ├── ZoneLevels.lua # Former world-map level badges and panel
│   ├── Ping.lua # Archived quest-target ping action and button
│   ├── EquipmentUI.lua # Archived equipment browser
│   └── JournalTheme.lua # Archived dungeon journal UI helpers
├── QuestSharing/ # Core addon: settings window, saved settings, shared helpers/data, /qs commands (always loaded)
│   ├── Bindings.xml # Key bindings; keys say how to turn on Quick/Finder when those tools are not loaded
│   ├── Compat.lua # Compat.lua: one place that knows the differences between the classic and the modern quest APIs.
│   ├── Core.lua # Core.lua: settings, timers, events, chat helpers and the /qs commands.
│   ├── DataWork.lua # Cooperative guide/map database work: one small shared slice, and nothing polls when idle.
│   ├── Diagnostics.lua # Diagnostics.lua: /qs log, /qs errors and /qs doctor open one complete copyable diagnostic snapshot.
│   ├── MinimapButton.lua # Collapsible minimap shortcut row, inward layout and shared alert badge
│   ├── Modules.lua # Tool registry (ns.MODULES), which tool addons are loaded, ns.inModule/moduleOn/moduleState, /qs command gating
│   ├── OptionalUI.lua # Small shared controls for the optional tools; no dependency on client-specific dropdown templates.
│   ├── QuestCatalog.lua # Async quest snapshot, character gates, pickup pins and shared two-line quest list
│   ├── Questie.lua # Questie.lua: if the Questie addon is installed, its quest database tells us where a quest starts and which que
│   ├── QuestSharing.toc # Client metadata, optional dependencies and runtime load order
│   ├── Settings.lua # Settings.lua: plain-language settings grouped by the thing the player wants to change.
│   ├── Style.lua # Shared textured window, overlay, button and selection theme
│   ├── ThemeEdge.tga # Transparent edge strip for the weathered window rim
│   ├── ThemeGrain.tga # Original tintable artwork, bundled from the core TOC
│   ├── TravelData.lua # Static world data for map overlays and known Classic zone names
│   ├── ChatCycle.lua # Cycle native chat destinations while preserving the draft
│   └── WaypointCommand.lua # Resolve /nav chat pins and local /qs way commands and place a native map waypoint
├── QuestSharing_AutoBuffs/ # Opt-in friendly-player buff preparation and one-click casting
│   ├── AutoBuffs.lua # Learned spell families, aura checks, caster/target profiles and secure cast button
│   ├── FriendlySpells.lua # Learned target spell icons and secure casting
│   ├── BuffPicker.lua # Per-target-class icon picker and ordered alternatives
│   └── QuestSharing_AutoBuffs.toc # Optional addon metadata and core dependency
├── QuestSharing_Automation/ # Tool addon "Quest Sharing: Accept & turn in" (## Dependencies: QuestSharing)
│   ├── QuestAutomation.lua # Optional quest dialog actions. Calls happen only in response to the game's own quest events.
│   └── QuestSharing_Automation.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Bags/ # Tool addon "Quest Sharing: Bags" (## Dependencies: QuestSharing)
│   ├── BagQuestProtection.lua # Native and QuestieDB quest-item checks for vendor selling
│   ├── BagTools.lua # Opt-in vendor sales with active quest items and legacy sale exclusions protected.
│   └── QuestSharing_Bags.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Finder/ # Tool addon "Quest Sharing: Party finder" (## Dependencies: QuestSharing)
│   ├── LFGFinderUI.lua # Shared Party Finder window and tab navigation.
│   ├── LFGInvite.lua # Activity search, browse response isolation and invite rules.
│   ├── LFGPlayers.lua # Players tab rows, page navigation and Who chat input.
│   └── QuestSharing_Finder.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_ChatVisibility/ # Optional chat styling and visibility
│   ├── ChatTools.lua # Shift scroll, arrow mode and on-demand text selection
│   ├── ChatStyle.lua # Native chat backdrops, transparent tabs with active underline, channel color and restoration
│   ├── ChatVisibility.lua # Chat-edge arrow and native chat visibility snapshot
│   └── QuestSharing_ChatVisibility.toc # Optional addon load order
├── QuestSharing_DungeonPickups/ # Dungeon quest pickup and destination lists
│   ├── DungeonQuestData.lua # Classic and Forever dungeon names and known quest associations
│   ├── DungeonPickups.lua # Live pickup eligibility and alerts, cached list filters and destination search
│   └── QuestSharing_DungeonPickups.toc # Optional addon load order
├── QuestSharing_ZoneSuggestions/ # Zone rankings and quest XP breakdown
│   ├── ZoneFilters.lua # Cooperative chain/reward indexes, cached metadata and data-aware criteria
│   ├── ZoneSuggestions.lua # Filters, prerequisite stages, estimated travel and quest/mob XP
│   └── QuestSharing_ZoneSuggestions.toc # Optional addon load order
├── QuestSharing_Guide/ # Tool addon "Quest Sharing: Quest guide" (## Dependencies: QuestSharing)
│   ├── CampMap.lua # Shared camps: the Quest guide's planned kill and collect objectives, grouped into its 100-yard camps.
│   ├── QuestCalibration.lua # QuestCalibration.lua: learns how long the player really takes per kill and per quest giver visit, so the quest
│   ├── QuestGuidance.lua # Read-only guidance for the current quest-plan step; no database reads or terrain search.
│   ├── QuestOptimizer.lua # Predictive, bounded search over one zone's atomic actions. Coordinates and costs describe
│   ├── QuestPlanner.lua # QuestPlanner.lua: a prerequisite-aware, zone-local quest plan. Questie supplies facts; the player chooses the
│   ├── QuestPlannerPath.lua # Optional bridge to Shortest Path Forever, used only for the Follow arrow. The quest guide plans with
│   └── QuestSharing_Guide.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Items/ # Tool addon "Quest Sharing: Quest items & item tips" (## Dependencies: QuestSharing)
│   ├── GatherSources.lua # Gathering items (hides, leather, cloth, meat, herbs, ore...): hover one in your bags or bank to see
│   ├── ItemSources.lua # Small, optional QuestieDB hints on item tooltips: vendor categories and known mining nodes.
│   ├── QuestItems.lua # QuestItems.lua: quest items you can USE (a torch to light, a flare to throw...).
│   ├── QuestSharing_Items.toc # Addon metadata; lists this tool's files and depends on the core
│   └── SkinningData.lua # AUTO GENERATED by tools/build_skinning_data.py - do not edit.
├── QuestSharing_Maps/ # Tool addon "Quest Sharing: World map tools" (## Dependencies: QuestSharing)
│   ├── QuestSharing_Maps.toc # Addon metadata; lists this tool's files and depends on the core
│   ├── TrainerIndex.lua # Finds every class and profession trainer in QuestieDB once (a low-priority background job that runs only while
│   ├── TravelMap.lua # World map overlay: every dungeon entrance, the boat / zeppelin / tram links, and (on hover) the lines between
│   ├── VendorMap.lua # Optional QuestieDB vendor lookup on Blizzard's existing world map. Only reads QuestieDB and draws addon-owned
├── QuestSharing_Markers/ # Tool addon "Quest Sharing: Quest markers" (## Dependencies: QuestSharing)
│   ├── Highlight.lua # Highlight.lua: make quest objectives easier to find.
│   └── QuestSharing_Markers.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Quick/ # Tool addon "Quest Sharing: Quick chat ring" (## Dependencies: QuestSharing)
│   ├── QuestSharing_Quick.toc # Addon metadata; lists this tool's files and depends on the core
│   └── Quick.lua # Quick.lua: a quick-chat wheel.
├── QuestSharing_Sharing/ # Tool addon "Quest Sharing: Quest sharing & party window" (## Dependencies: QuestSharing)
│   ├── Adventure.lua # Player-triggered quest invitations: a direct chat question, plus an optional role-play editor.
│   ├── Friends.lua # Friends.lua (BETA): add the people you group with to your friends list.
│   ├── Marker.lua # Marker.lua: showing each other where you are.
│   ├── Menu.lua # Quest actions and location choices
│   ├── Panel.lua # Panel.lua: shows which party members share your quests.
│   ├── Progress.lua # Progress.lua: notices when the objectives of one of your quests are all done, tells the party
│   ├── QuestSharing_Sharing.toc # Addon metadata; lists this tool's files and depends on the core
│   ├── Share.lua # Share.lua: notice a new party, push the quests of the area one by one, read the game's replies
│   ├── Status.lua # Status.lua: what to say about a quest you click in the tracker, and the hooks that notice the click.
│   ├── Sync.lua # Sync.lua: party members who also run Quest Sharing tell each other exactly which quests they have
│   └── Team.lua # Team.lua: "Picked up [Wolves Among Us] - Anna has it too. Want to do it together?"
├── QuestSharing_SpellRanks/ # Tool addon "Quest Sharing: Spell ranks" (## Dependencies: QuestSharing)
│   ├── QuestSharing_SpellRanks.toc # Addon metadata; lists this tool's files and depends on the core
│   └── SpellRanks.lua # Upgrade placed player spells to learned ranks; never use the player's occupied cursor.
├── QuestSharing_Tracker/ # Tool addon "Quest Sharing: Quest list helper" (## Dependencies: QuestSharing)
│   ├── QuestSharing_Tracker.toc # Addon metadata; lists this tool's files and depends on the core
│   └── Track.lua # Track.lua: keeps the quest tracker (the list on the right) filled with the quests closest to you.
├── README.md                                         # User documentation
├── tests/ # Lua 5.1 mock-client regression suites
│   ├── test_release_flows.py # Extract install ZIP, load addons in game order, exercise search/selling/quest dialogs
│   ├── data/ # Generated real-data test fixtures
│   ├── harness.py # A mock of the WoW API (modern and classic quest styles) plus a loader for the real addon files,
│   ├── test_adventure.py # Quest invitation generation, preview and any-chat drafting through the real Lua modules.
│   ├── test_aggro.py # Tank aggro: my threat % as a plain number on each enemy nameplate while I fight.
│   ├── test_bags.py # Quest items marked in the bags (gold: a quest of this zone, blue: a quest elsewhere) and hiding the game's que
│   ├── test_bagtools.py # Bag helpers (bookmarks, sell gray items, arrange by topic) and the chat lock during a fight.
│   ├── test_beta_navigation.py # Beta waypoint-to-SPF lifecycle, against the real addon in Lua 5.1.
│   ├── test_boss_portrait_resolver.py # In-game boss display resolver (BossPortraitResolver.lua) and its use by the Bosses page (DungeonBossesUI.lua).
│   ├── test_box.py # Messages go into the chat box (you press Enter), because some game clients do not let addons send chat message
│   ├── test_camp_map.py # Shared camps: the Quest guide's planned camps as circles on the world map, and the camps table.
│   ├── test_classic_style.py # Installed shared theme, covered windows, control behavior and text-only art
│   ├── test_coldridge_valley.py # Golden use case: a level-1 gnome mage in Coldridge Valley (Dun Morogh), on the real Classic QuestieDB rows.
│   ├── test_data_budget.py # Optional database tools must stay idle at login and share a cooperative work budget.
│   ├── test_done.py # A quest I have finished is never shared, announced, listed or marked as something to do together.
│   ├── test_dungeon_boss_data.py # DungeonBossData.lua: the generated official boss list (tools/build_boss_data.py). No network.
│   ├── test_dungeon_journal_bosses.py # Dungeon Journal "Bosses & drops": L.bossesOf from mocked AtlasLoot / QuestieDB tables and the DungeonBossesUI
│   ├── test_dungeon_journal_bosses_ui.py # Bosses fix, stream U: the calm Bosses page (DungeonBossesUI.lua) and the T.round / T.badge options (JournalThe
│   ├── test_dungeon_journal_home.py # Dungeon Journal look, stream A: the shared theme (JournalTheme.lua) and the home card grid (DungeonHomeUI.lua)
│   ├── test_dungeon_journal_map.py # Dungeon Journal look, stream M: the Map page (client map art, 12-tile fallback, floors, zoom, no-map) and the
│   ├── test_dungeon_journal_quests.py # Dungeon Journal look, stream B: the page shell (home / dungeon page, header, tabs, lazy pages), the restyled q
│   ├── test_dungeon_lore.py # Dungeon Journal lore (round 3, stream L): tools/build_dungeon_lore.py and the generated QuestSharing/DungeonLo
│   ├── test_dungeon_quests.py # Dungeon membership, outside chains, independent filters and real quest-menu actions on both clients.
│   ├── test_dungeon_route.py # 'Get them all' route: travel graph (walk, flights, boats, hearthstone), stop order and the read-only route win
│   ├── test_emotes.py # The emote rings: while the quick chat ring is open the mouse wheel flips to rings with the game's emotes (than
│   ├── test_equipment.py # Shared equipment explorer, dungeon identity, native classification and inclusive filters.
│   ├── test_equipment_grouping.py # One result per equipment name, with every eligible source retained inline.
│   ├── test_extras.py # Error log + doctor, the invite action on the wheel, the minimap button, the release zip.
│   ├── test_features.py # Tests for addon-to-addon sync, completion announcements, the "quests in common" panel and the
│   ├── test_friends.py # Beta: add the people in your party to your friends list.      python tests/test_friends.py
│   ├── test_gather_sources.py # Gathering items: tooltip lists the three best zones for my level and faction (name · zone · chance); Ctrl+righ
│   ├── test_highlight.py # Making quest objectives easy to find: quest icons over creatures, pinning the nearest quest, the game-settings
│   ├── test_instance_focus.py # Open on the current recognized dungeon without fighting manual navigation.
│   ├── test_items.py # Quest items you can use: a tracker icon and a key for the item of your nearest quest.   python tests/test_item
│   ├── test_lfg_invite.py # Party finder: search with one click, invite solo players listed with a wanted role.
│   ├── test_lfg_players.py # Extracted ZIP player rows, client restrictions and browse/invite isolation.
│   ├── test_log.py # The debug log: every action and its outcome, errors or not, kept in QuestSharingLog (the game saves it to the
│   ├── test_look.py # The beautification round: the settings window's layout, setting the key by pressing it, the welcome, the good-
│   ├── test_loot.py # Instance loot GUI: real Lua parser, public AtlasLoot API contracts and partial QuestieDB fallback.
│   ├── test_menu.py # The right-click menu of the Party quests window, Questie's "where to get it", the key guard for the game's sou
│   ├── test_modules.py # Tool and feature switches in Settings > Tools.
│   ├── test_native_professions.py # Quest Sharing leaves the native profession windows alone.
│   ├── test_optional.py # Optional tools through the real Lua modules, with modern and classic WoW API mocks.
│   ├── test_ping.py # Pinging quest targets: one key (or the ring) pings the nearest creature your quests need with the Attack ping,
│   ├── test_planner_calibration.py # Learned pace of the quest guide and the saved guide settings.     python tests/test_planner_calibration.py
│   ├── test_planner_facts.py # Character-specific zone discovery and data contracts for predictive routing.
│   ├── test_quest_cleanup.py # Destructive bag cleanup: conservative candidates, fresh checks and explicit per-stack confirmation.
│   ├── test_quest_guidance.py # Selected quest step -> native direction HUD, own map geometry and waypoint.
│   ├── test_quest_optimizer.py # Predictive decisions and their independent probability/cost expectations.
│   ├── test_quest_planner_guide.py # Reference-led compact guide controls, current step and mini mode.
│   ├── test_quest_planner_path.py # SPF's optional Follow adapter. The quest guide never asks SPF for walking estimates to plan.
│   ├── test_quest_planner_ui.py # Quest planner panel movement, readable pickup rows, level bands, and map actions.
│   ├── test_quest_planner_zone_steps.py # Westfall-only quest plans and readable grouped travel/work instructions.
│   ├── test_zone_filters.py # Installed-package reward, chain, effort, objective and slider/picker checks
│   ├── test_quest_suggestions.py # Extracted ZIP tests for pins, alerts, shared kills and filter propagation
│   ├── test_questmap.py # How-to quest text, plus guards that retired quest symbols cannot return to either map.
│   ├── test_questsharing.py # Tests of the real addon files, run in Lua 5.1 against a mock of the WoW API, for both the modern
│   ├── test_quick.py # The quick chat wheel: key, wheel, placeholders, channels, editing, key binding.
│   ├── test_ringtest.py # The ring test (/qs quick test): every slot of every ring is run and checked against what the game really did -
│   ├── test_saved_lists.py # Saved QuestieDB ID lists (QuestSharingCache): a new session reads only the IDs a full scan kept, with the same
│   ├── test_settings.py # Everything on by default, and the settings window.     python tests/test_settings.py
│   ├── test_auto_buffs.py # Extracted-install class profiles, aura selection, combat and key binding contracts
│   ├── test_spell_ranks.py # Real Lua spell-rank updates: learned ranks, normal bar pages and guarded cursor swaps.
│   ├── test_stats.py # Shared, native item-stat conditions in both equipment explorer tabs.
│   ├── test_team.py # Playing together without spam: "picked up a quest Anna has", where the quest items were, and the budget of aut
│   ├── test_together.py # A party where several people run Quest Sharing: nobody gets the same popup twice, the party chat hears each th
│   ├── test_tracker.py # The "tracker follows you" feature: the quest tracker (list on the right) is kept filled with the quests
│   ├── test_travel_map.py # World-map overlay: dungeon entrances, boat / zeppelin / tram pins, hover lines and the nearest town per factio
│   ├── test_triggers.py # When does the addon share? Once when you join a party, once for a new member, once when you accept
│   ├── test_usability.py # Equipment workflows: direct choices, live search, scrolling, selection and recovery.
│   ├── test_ux_b1.py # UX review 2026-11-19, batch B1: Settings window, slash commands and diagnostics.
│   ├── test_ux_b2.py # UX review 2026-11-19, batch B2 (Quest guide): IDs and names, settings button, chat feedback, time limit,
│   ├── test_ux_b3.py # UX review 2026-11-19, batch B3 (party, chat and keys): the quest item, ping, party finder and quick chat keys
│   ├── test_ux_b4.py # UX review 2026-11-19, batch B4 (map and world): fishing spots, teammate spots, travel pins, zone levels, map s
│   ├── test_ux_b5.py # UX review 2026-11-19, batch B5: Adventurer's Journal wording, row markers, map buttons and README accuracy.
│   ├── test_vendor_map.py # Map-local seller discovery and search feedback through the real Lua modules.
│   ├── test_where.py # Showing each other where you are: positions on the world map, a pin where a teammate found the items,
│   ├── test_beta_path.py # Full-path cursor, replanning and54 delayed-feedback corner simulations
│   ├── test_recovery.py # Actual Lua feedback with small obstacles, long walls, guard-loss and retry caps
│   ├── test_beta_avoidance.py # Public API path/water-cost probes, cancellation and ground metadata
│   ├── test_navigation_setup.py # Dependency contracts, repair/cancellation and startup gating
│   ├── test_vision.py # Local PNG/JSON contract, async scene gating, water/drop rejection and jump guards
│   ├── test_windows_navigation.py # Lua/Python protocol, stop guards and closed-loop movement simulation
│   ├── test_telemetry_capture.py # Actual Lua packet raster location/scale/color and GDI cleanup checks
│   ├── test_zone.py # Only the quests of where you are: standing in Teldrassil, quests from Stormwind are never in the Party quests
│   └── test_zone_levels.py # Read-only map ranges from native data and verified standalone zone guides.
└── tools/                                            # Local UI emulation utilities, never shipped in the addon
    ├── build_boss_data.py                            # Regenerate QuestSharing/DungeonBossData.lua (official DungeonEncounter boss list per dungeon, npc/EJ art/display IDs; Wowhead classic pages + Forever search suggestions, cached in /tmp/bossdata; --offline byte-identical)
    ├── build_coldridge_fixture.py                    # Regenerate tests/data/coldridge_valley.lua (14 gnome-mage quests + NPCs/objects/items/XP) from a local Classic QuestieDB checkout
    ├── build_dungeon_lore.py                         # Regenerate QuestSharing/DungeonLore.lua (dungeon + boss descriptions, abilities) from wago.tools retail Journal DB2 CSVs (/tmp/ejdata) + tools/dungeon_intros.json
    ├── build_skinning_data.py                        # Regenerate QuestSharing/SkinningData.lua (creature -> skinning item + chance) from a CMaNGOS classic-db SQL dump
    ├── coldridge-network.html                        # Static view: Coldridge Valley quests -> mobs/objects -> 100-yd camps (network, map, intersection matrix), data baked in from tests/data/coldridge_valley.lua
    ├── dungeon_intros.json                           # Hand-written intros of the 9 Forever dungeons (from Wowhead Forever guides), read by build_dungeon_lore.py
    ├── lua-optimization-prompt.md                    # Lua 5.1 speed optimization prompt that applies proven (>= 20 %, benchmarked) fixes
    ├── lua-performance-review-prompt.md              # Reusable Lua 5.1 speed review prompt (hot paths, dictionaries, fewer loops, no per-loop allocs)
    ├── lua-syntax-review-prompt.md                   # Reusable Lua 5.1 syntax/bug review prompt (parse, 5.2+ leaks, globals, nil traps)
    ├── preview_camp_window.py                        # Render the real Shared camps window (harness frames, recorded anchors/colours) to an SVG/HTML preview
    ├── preview_quest_planner.py                      # Run actual Lua planner and embed its rows in the Westfall emulation
    ├── preview_search_journal.py                     # Export real Lua search rows/details to a local journal layout emulation
    ├── quest-guide-preview.html                      # Interactive compact-guide fragment template with navigation, mini mode and lock
    ├── render_journal.py                             # Dev-only preview: dump the real Dungeon quests frame tree (lupa harness) and paint it with PIL + client art/fonts -> context/renders/*.png (gallery index.html)
    └── search-journal-preview.html                   # Interactive three-tab journal layout emulation; native textures approximated
```
<!-- /bpmn:file-tree -->

Bug methodology: `context/BUGS/2026-12-06-zone-suggestions-xp-and-kill-count.md` records the current XP exclusion and count-filter regression checks.

## Flowchart

```mermaid
flowchart LR
    Target[Selected friendly unit] --> Spells[FriendlySpells.lua]
    Spells --> Cast[Secure spell icon]
    Dungeon[DungeonPickups.lua] --> Alert[MinimapButton.lua main and dungeon badges]
    Bucket[MinimapButton.lua main button] --> Row[Collapsible six-shortcut row]
    Chat[ChatVisibility.lua] --> Input[Chat frames and independently shown edit boxes]
```

The v0.4.51 install ZIP is available without authentication in the public `YodaGitMaster/QuestSharing` repository.

```mermaid
flowchart LR
    Entry[Finder minimap / Settings / Core commands] --> Finder[LFGFinderUI.lua]
    Finder --> Players[LFGPlayers.lua]
    Finder --> Invite[LFGInvite.lua]
    Players --> Invite
    Invite --> LFG[C_LFGList]
    Players --> Who[ChatFrameUtil.OpenChat or ChatFrame_OpenChat]
```

```mermaid
flowchart LR
    Settings[Settings.lua: Keep the Party quests window open during combat] --> Core[Core.lua: ns.setSetting panelCombat]
    Core --> Panel[Panel.lua: syncPanelVisibility]
    Combat[Combat transitions] --> Panel
    Migration[Core.lua: restoreRetiredActionBarSettings] --> Native[Native extra-bar visibility settings]
```


```mermaid
flowchart LR
    Controls[MinimapButton.lua / Settings.lua / Core.lua commands] --> D[DungeonPickups.lua]
    Controls --> Z[ZoneSuggestions.lua]
    Controls --> F[ZoneFilters.lua: data-aware criteria]
    F --> Native[Cached native quest rewards and item metadata]
    Z --> F
    Search[Dungeon Quests search and status controls] --> Filter[DungeonPickups.lua: matchingRows]
    D --> Filter
    Filter --> C[QuestCatalog.lua: snapshot and two-line quest list]
    Z --> C
    C --> S[Style.lua: shared textured window shell]
    Z --> Filter[evaluate: known XP, include item drops, kill cap]
    Filter --> Rank[rank: reachable prerequisite waves]
    C --> Q[Questie.lua / installed Forever QuestieDB]
    C --> W[DataWork.lua]
    D --> A[DungeonQuestData.lua]
    D --> P[Compat.lua setWaypoint]
    Z --> P
```


### Install package coverage (v0.4.51)
```mermaid
flowchart LR
    Builder[build_release.py: addon_dirs / plan] --> Zip[Core + 15 tool folders]
    Zip --> Install[Interface/AddOns]
    Install --> Maps[QuestSharing_Maps: VendorMap.lua search]
    Install --> Bags[QuestSharing_Bags: BagTools.lua autosell]
    Install --> Auto[QuestSharing_Automation: QuestAutomation.lua]
    NPC[GOSSIP_SHOW / QUEST_GREETING: completed NPC quests] --> Auto
    Auto --> Dialog[SelectActiveQuest: then existing QUEST_PROGRESS and QUEST_COMPLETE guards]
    Zip --> Test[tests/test_release_flows.py: extracted bytes and game load order]
```

### Addon modules: core + one addon per tool (2026-11-23, Modules.lua)
```mermaid
flowchart LR
    AddOns[Game AddOns list: player ticks tools] --> Core[QuestSharing core: Core, Modules, Settings, Diagnostics, MinimapButton, Questie, shared data]
    Core -->|sets global QuestSharingNS| NS((ns table))
    Core -->|Dependencies: QuestSharing| Tools[15 QuestSharing_Tool addons]
    Tools -->|local ADDON, ns = QuestSharing, QuestSharingNS| NS
    Tools -->|ns.inModule id marks tool loaded| Reg[ns.moduleOn / moduleState]
    Reg --> Gate[Gates: /qs commands, Settings rows and buttons, minimap shortcuts, Bindings.xml, Diagnostics lines]
    Core --> DB[(QuestSharingDB saved variables: core only)]
    Tools -->|ns.whenLoaded| DB
    Core -.->|optional tool-to-tool links guarded with if ns.x| Tools
```

```mermaid
flowchart LR
    Tune --> Session
    Console[Optional console shortcuts] --> Session
    Session --> Countdown[5-second refocus countdown]
    Countdown --> Policy[Controller: calibrated turn / stride / observe; 1.5 s pause on transient guidance loss; focus and live-data guards]
    Policy --> Recovery[recovery.py: opt-in missing-progress recovery]
    Recovery --> Windows[Windows keyboard input]
    Policy --> Windows
    Session --> Setup[setup_support.py: SetupChecker diagnosis and repair]
    Setup --> Install[Windows winget Ollama and local model pull]
    Setup --> Warm[vision.warm_up: load model once, keep_alive 30m]
    Setup --> Countdown[Session: 5 second countdown only after success]
    Session --> Scout[vision.py: local Ollama scene estimate, captured only after 2 at-rest packets]
    Scout --> Ollama[127.0.0.1 Ollama qwen2.5vl:3b]
    Ollama --> Scout
    Scout --> MobChoice[mobs.py: route/left/right exposure and deviation preference]
    MobChoice --> MobLane[Fixed entry / parallel / rejoin corridor]
    MobLane --> Windows
    Scout --> Recovery
```

```mermaid
flowchart LR
    Input --> Position
```

```mermaid
flowchart LR
    SPF --> Display[SPF map / minimap / arrow]
```

```mermaid
flowchart TD
    TOC[QuestSharing.toc] --> Compat[Compat.lua: ns.compat]
    TOC --> Core[Core.lua: events, settings, timers]
    Core --> Modules[Modules.lua: ns.MODULES, ns.moduleOn gate on ns.on / ns.after / slash / entry points]
    Modules --> SettingsTools[Settings.lua General > Tools: module_<id> switches, Reload]
    Core --> Diagnostics[Diagnostics.lua: log / errors / doctor combined snapshot]
    Settings --> Diagnostics
    Diagnostics --> DiagnosticStore[QuestSharingLog and QuestSharingDB.errors: bounded saved records]
    Diagnostics --> Report[QuestSharingReport: issue overview, full details, Copy all, Refresh and Clear records]
    Core --> Share[Share.lua: quest offers; ns.shareBusy true while a round offers quests]
    Share -->|ns.shareBusy: Share button reads Stop -> ns.stopShare| PanelWin[Panel.lua: Party quests window; close x -> ns.closePanel sets db.panel=false]
    Core --> BagTools[BagTools.lua: sell grays at vendor]
    BagTools --> BagProtection[BagQuestProtection.lua: identify protected quest items]
    Core --> DataWork[DataWork.lua: shared optional database work budget + onPurge/purge registry + saved ID lists in QuestSharingCache (W.saved/W.save); W.fighting for combat status]
    Core --> Sync[Sync.lua: party addon messages]
    DB[Optional QuestieDB] --> Q[Questie.lua: ns.questie]
    Q -->|Q.me, Q.questGate, Q.npcFriendly: one cheap read per id before any big table| Gate[Scoped reads: planner, Dungeon quests, map search]
    Settings --> Planner[QuestPlanner.lua: optional local quest plan]
    Core --> Planner
    Planner --> Diagnostics
    Planner --> Guidance[QuestGuidance.lua: arrow, distance, numbered stops above map pins and straight connections]
    Planner -->|P.campView: planned objectives' spawns in 100-yd camps| CampMap[CampMap.lua: shared-camp circles on WorldMapFrame + Shared camps window: network, map, matrix]
    Settings -->|campMap switch, Camps table button| CampMap
    Guidance --> MapAPI
    Planner -->|quest-plan normal, quest-improve idle priority| DataWork
    Planner --> Q
    Planner --> Compat
    Compat --> Inventory[Carried bags and live level/XP snapshot]
    Compat --> CharacterAPI[C_Reputation / GetFactionInfoByID / C_SkillInfo: referenced factions and skills]
    Planner --> Levels[GetQuestDifficultyColor: optional explicit green-yellow filter]
    Planner --> Optimizer[QuestOptimizer.lua: seeded route, bounded beam, site choice, or-opt/2-opt local search]
    Planner --> Calib[QuestCalibration.lua: learned kill and quest giver seconds, plannerCalibration in the saved variables]
    Settings --> GuideTab[Settings > Quest guide tab: goal, minutes, IDs, scope, camps, pace, report] --> Planner
    Optimizer --> DataWork
    Planner --> MapAPI[C_Map ancestry-validated zone projection, known place names and user waypoint]
    Planner --> Style[Style.lua: opaque compact guide, current/upcoming rows, navigation and mini mode]
    Planner --> Preview[tools/preview_quest_planner.py: real Lua rows to browser emulation]
    Preview --> PreviewTemplate[tools/quest-guide-preview.html: interactive reference-led guide]
    Planner -->|Follow button only| Path[QuestPlannerPath.lua: optional SPF Follow bridge]
    Path --> SPF[Optional ShortestPathForever.API: Navigate only, never used for planning]
    Path -. unsupported or missing .-> Planner
    Share --> API[WoW APIs via Compat.lua]
    Sync --> API
    Settings[Settings.lua: sidebar categories + search box] --> Tools[Extra tools: utility cards]
    Settings --> Search[ns.settingsResults: matches across all tabs, grouped Page > Section]
    Settings --> Browser[Browser DB: lookup cards]
    Browser --> ItemSources[ItemSources.lua: item tooltip source hints]
    Browser --> VendorMap[VendorMap.lua: item/vendor search and map pins]
    VendorMap -->|pointOnMap, continentPoint| TravelMap[TravelMap.lua: dungeon, boat, zeppelin pins + hover lines + nearest town per faction; every pin is a Button, click sets a waypoint]
    TravelMap --> Waypoint
    TravelData[TravelData.lua: static entrances, stops, routes, towns] --> TravelMap
    VendorMap -->|pointOnMap| GatherSources[GatherSources.lua: gathering-item tooltip top-3 zones + Ctrl+right-click map marks]
    SkinningData[SkinningData.lua: generated skinning table, CMaNGOS] --> GatherSources
    GatherSources --> DataWork
    GatherSources --> Q
    GatherSources --> Waypoint
    GatherSources --> ExistingMap
    TrainerIndex[TrainerIndex.lua: background scan of Questie trainers; known professions + class] --> TravelMap
    TrainerIndex --> Q
    TrainerIndex --> DataWork
    TravelMap --> ExistingMap
    Tools --> Ranks[SpellRanks.lua: opt-in action-bar rank updates]
    Core --> Ranks
    Ranks --> SpellBook[WoW learned player spell book]
    Ranks --> ActionSlots[WoW normal action slots, out of combat and cursor clear]
    Settings --> QuestAutomation[QuestAutomation.lua: optional event-driven quest actions]
    Core --> QuestAutomation
    QuestAutomation --> QuestAPI[WoW GOSSIP_SHOW / QUEST_GREETING selection then QUEST_DETAIL / QUEST_PROGRESS / QUEST_COMPLETE]
    ItemSources --> Q
    VendorMap --> DataWork
    VendorMap --> Q
    VendorMap --> ExistingMap[WorldMapFrame and C_Map]
    VendorMap --> Waypoint[Compat.lua: user waypoint]
    Settings --> DataWork
    Route --> TravelData[TravelData.lua: flight towns, boat/zeppelin/tram stops + ride seconds, dungeon entrances]
    QuestMenu[Menu.lua: Ask in chat to do this quest] --> Adventure[Adventure.lua: question and prepare]
    Adventure --> Composer[Optional editor: Extra tools or qs adventure]
    Core --> Adventure
    Settings --> Adventure
    Adventure --> Compat[Compat.lua: quest log and links]
    Adventure --> Chat[Existing chat draft or ChatFrame_OpenChat]
```

UX fix round 2026-11-19 (run r-20261119-104206-0145): shared key warnings, teammate-spot waypoint guard, second-click actions.
```mermaid
flowchart TD
    QuestItems[QuestItems.lua: ns.setItemKey] --> KeyHelp[Quick.lua: ns.keyRefused, ns.keyUsedToDo, ns.keyActionWords]
    LFGKey[LFGInvite.lua: party finder key] --> KeyHelp
    QuickKey[Quick.lua: quick chat key] --> KeyHelp
    KeyHelp -->|protected check BEFORE unbinding the old key| Bindings[SetBinding / GetBindingAction]
    MarkerHook[Marker.lua: hooksecurefunc C_Map.SetUserWaypoint records own waypoint time] --> PeerSpot[Marker.lua: ns.onPeerSpot]
    PeerSpot -->|own waypoint < 5 min old| Link[Chat line with zone + addon link Set waypoint via EventRegistry SetItemRef]
    PeerSpot -->|else| Waypoint2[ns.compat.setWaypoint]
    SettingsAction[Settings.lua action rows with confirm: Reset settings, Clear errors, Clear logs] -->|first click arms 5 s: Click again to ...| SettingsAction
    ReportClear[Diagnostics.lua report: Clear records] -->|same second-click rule| ReportClear
    Toggle[Core.lua ns.setSetting / slash on-off] --> Line[ns.settingLine: label + state + ns.settingPath]
    Toggle -->|chat/announce/pickup on while mode ~= send| SendNote[one warning line; rows greyed via inactiveNote]
```

Dungeon Journal look (2026-11-20, runs r-20261120-102551-f86e + round 2 r-20261120-111056-9c21 + round 3 r-20261120-114959-1c34): the Dungeon quests page is a shell with a home view and a dungeon view. Inspired by the Dungeon Journal addon, but no code or media from it. Only client textures are used.
```mermaid
flowchart TD
    LoreGen[tools/build_dungeon_lore.py: wago.tools retail DB2 CSVs, cached /tmp/ejdata, + D.names] -->|generates offline| Lore[DungeonLore.lua: ns.dungeonLore L.dungeons by area, L.bosses by L.norm name; L.dungeon / L.boss]
    Header --> Lore
    Header --> Content[window.content 1000x560 at TOPLEFT 16,-140; modulePage builds each page lazily, safely via xpcall]
    QuestsPage --> Items[JournalItems.lua: I.button / I.attach item tooltips, compare, chat link, dress-up, Drops from boss line]
    QuestsPage -->|Plan route| RoutePage
    QuestsPage -->|Share button: shareLine, repaint on GROUP_ROSTER_UPDATE / QUEST_LOG_UPDATE| Game[WoW quest share]
    BossGen[tools/build_boss_data.py: DungeonEncounter 1.60.1.70959 + Wowhead classic pages / Forever suggestions, cached /tmp/bossdata] -->|generates offline| BossData[DungeonBossData.lua: ns.dungeonBossData B.bosses by area, B.list]
    RoutePage --> Route[DungeonRoute.lua]
```

Shared Quest Sharing theme
```mermaid
flowchart TD
    TOC[QuestSharing.toc: texture manifest] --> Grain[ThemeGrain.tga]
    TOC --> Edge[ThemeEdge.tga]
    Grain --> Style[Style.lua]
    Edge --> Style
    Style --> Window[S.window: textured translucent shell, weathered rim, title and drag behavior]
    Style --> Button[S.button and S.skinButton: text controls with underline and press feedback]
    Style --> Panel[S.panel and S.rim: opaque panel and overlay treatment]
    Window --> Windows[Settings, quest lists, Party windows, invitations and guide]
    Panel --> Overlays[Minimap, VendorMap, QuestGuidance legend and reports]
    Button --> Controls[Window controls, chat toggle and secure Auto Buffs button]
```

```mermaid
flowchart LR
    Settings[Settings.lua: Auto Buffs] --> B[AutoBuffs.lua]
    Settings --> Picker[BuffPicker.lua learned spell icons]
    Picker --> B
    B --> Bind[WoW binding readback]
    Core[Core.lua: setSetting] --> B
    Spellbook[Learned spellbook] --> B
    Auras[C_UnitAuras / UnitBuff: target] --> B
    B --> Button[QuestSharingAutoBuffButton: secure macro]
    Click[Player click or bound key] --> Button
    Button --> Cast[WoW: one friendly target buff outside combat]
```

Manual waypoints

```mermaid
flowchart LR
    Focus[Menu.lua focusQuest] --> Step[Questie.lua targets or turnIn] --> Personal[Compat.lua setWaypoint]
    RowPin[Panel.lua Pin] --> Choices[Menu.lua openQuestPins]
    Choices --> Coords[Questie.lua starter, targets, turnIn]
    Choices --> SendPin[WaypointCommand.lua shareQuestPin]
    SendPin --> Personal
    SendPin --> Reveal[ChatVisibility.lua show if hidden]
    Slash["/nav or /qs nav or local /qs way"] --> CMD[WaypointCommand.lua]
    CMD --> Lookup[C_Map.GetMapChildrenInfo and TravelData.lua]
    Lookup --> Pin[Compat.lua setWaypoint]
    Pin --> Game[C_Map.SetUserWaypoint]
    Game --> Share[sharePin to selected chat for nav]
```

```mermaid
flowchart LR
    Mana[Player mana bar click] --> Read[ChatCycle.lua hoveredManaBar and UnitPower] --> Draft
    AutoPin[Track.lua evaluatePin] --> FocusCheck[C_SuperTrack user waypoint or active destination]
    SendPin -->|Native link or coordinate fallback| Draft[ChatCycle.lua appendChatDraft] --> Editor[Native chat input]
    Tab[ChatEdit_CustomTabPressed] --> Cycle[ChatCycle.lua]
    Cycle --> Sticky[stickyType and session destination] --> Draft
    Cycle --> Dest[destinations]
    Dest --> Box[Native chat header]
```

```mermaid
flowchart LR
    V[ChatVisibility.lua] --> C[ChatStyle.lua]
    V --> T[ChatTools.lua] --> N
    Settings[Settings.lua] --> Picker[ChatCycle.lua] --> D[(QuestSharingDB)]
    C --> S[Style.lua]
    C --> N[Native history, tabs and edit boxes]
```

## Sequence diagrams

```mermaid
sequenceDiagram
    Track.lua->>C_SuperTrack: Read quest ID and active destination
    alt Personal waypoint or another non-quest destination
        Track.lua->>Track.lua: Leave the arrow alone
    else Different quest selected
        Track.lua->>Track.lua: Respect manual pause
    else No destination
        Track.lua->>Track.lua: Evaluate nearest quest normally
    end
```

```mermaid
sequenceDiagram
    WoW->>ChatCycle.lua: GLOBAL_MOUSE_DOWN on player mana bar
    ChatCycle.lua->>ChatCycle.lua: captureChatDraft
    WoW->>ChatCycle.lua: GLOBAL_MOUSE_UP on same bar
    ChatCycle.lua->>WoW: UnitPower and UnitPowerMax
    ChatCycle.lua->>ChatCycle.lua: appendChatDraft with rounded percentage
```

```mermaid
sequenceDiagram
    Player->>Menu.lua: Focus it on my map
    Menu.lua->>Questie.lua: Find current step
    alt Coordinates available
        Menu.lua->>Compat.lua: setWaypoint
    else Tracking supported
        Menu.lua->>WoW: SetSuperTrackedQuestID
    end
```

```mermaid
sequenceDiagram
    Settings.lua->>ChatCycle.lua: toggleChatTab by type or channel name
    ChatCycle.lua->>QuestSharingDB: Update exclusions for next Tab
    ChatVisibility.lua->>ChatTools.lua: syncTools on login or setting changes
    ChatTools.lua->>ChatFrame: Apply arrow mode and hook wheel once
    ChatFrame->>ChatTools.lua: Ctrl + click while editor closed
    ChatTools.lua->>QuestSharingChatCopy: Select clicked text for manual copy
```

```mermaid
sequenceDiagram
    Panel.lua->>Menu.lua: openQuestPins for current row
    Menu.lua->>Questie.lua: Resolve pickup, objectives and turn-in
    Menu.lua->>WaypointCommand.lua: Selected point and sentence
    WaypointCommand.lua->>Compat.lua: setWaypoint for solo and grouped players
    opt No native link
        WaypointCommand.lua->>WaypointCommand.lua: Format worldmap link from point
    end
    opt Chat hidden
        WaypointCommand.lua->>ChatVisibility.lua: show
    end
    WaypointCommand.lua->>ChatCycle.lua: appendChatDraft with captured chat and draft
    ChatCycle.lua->>ChatCycle.lua: Resolve unavailable group to Say when solo
    ChatCycle.lua->>WoW: Restore destination and editable text
    Player->>WoW: Enter sends
```

```mermaid
sequenceDiagram
    participant V as ChatVisibility.lua
    participant S as ChatStyle.lua
    participant W as Native chat
    V->>S: syncStyle on login, window update or master toggle
    S->>W: Attach or reuse panels, restore textures when disabled
    W-->>S: Selection and destination changes update accents
```

```mermaid
sequenceDiagram
    participant Box as ChatFrameEditBox
    participant Cycle as ChatCycle.lua
    Box->>Cycle: Tab after autocomplete
    Cycle->>Cycle: Check prior handler, draft and live membership
    Cycle-->>Box: Set destination and refresh header, or defer to WoW
```

```mermaid
sequenceDiagram
    participant User
    participant Main as MinimapButton.lua main button
    participant Row as Six shortcut buttons
    User->>Main: Left click
    Main->>Main: Toggle session expanded state
    Main->>Row: Show horizontal row toward screen centre
    User->>Row: Click Settings or a tool
    Row->>Row: Run existing tool action
    User->>Main: Left click again
    Main->>Row: Hide shortcuts
```


```mermaid
sequenceDiagram
    participant Player
    participant Command as WaypointCommand.lua
    participant Game as WoW Map API
    Player->>Command: /nav The Barrens 49.0 94.9
    Command->>Game: Look up the zone map ID
    Game-->>Command: Zone map
    Command->>Game: Compat.setWaypoint with normalized map coordinates
    Command->>Game: On nav success send GetUserWaypointHyperlink to selected chat
    Command-->>Player: Show map confirmation or error
```


```mermaid
sequenceDiagram
    participant Player
    participant Dungeon as DungeonPickups.lua
    participant Minimap as MinimapButton.lua
    Player->>Dungeon: Open or enable login watching
    Dungeon->>Dungeon: Count available local pickups
    Dungeon->>Minimap: Update badge and alert on availability
```

```mermaid
sequenceDiagram
    participant Player
    participant Settings as Settings.lua / BuffPicker.lua
    participant Buffs as AutoBuffs.lua
    participant Game as WoW key bindings
    Player->>Settings: Set key and press a new key
    Settings->>Buffs: setAutoBuffKey
    Buffs->>Game: Request and verify binding
    Game-->>Buffs: Binding readback
    Buffs-->>Settings: Report outcome and preserve old key on refusal
    Player->>Settings: Select learned buff icons for a target class
    Settings->>Buffs: Store primary and ordered alternative spell IDs
```




```mermaid
sequenceDiagram
    participant Game as WoW events or Settings
    participant Tool as DungeonPickups.lua / ZoneSuggestions.lua
    participant Catalog as QuestCatalog.lua
    participant Provider as Forever QuestieDB
    Game->>Tool: Open, update character state or change filters
    Tool->>Catalog: Get snapshot
    Catalog->>Provider: Enumerate quest IDs and project records in DataWork slices
    Catalog-->>Tool: Notify when snapshot is ready
    Tool->>Tool: Build reverse chain and reward-item indexes cooperatively
    Tool->>Tool: Apply XP, reward, chain, objective, difficulty, cost and effort filters
    Tool->>Tool: Exclude unknown reward XP; apply item-drop checkbox and kill-count limits
    Tool->>Tool: Build pickup rows or rank reachable prerequisite waves
    Game->>Tool: Search or choose a dungeon quest status
    Tool->>Tool: Filter the cached dungeon pickups
    Tool->>Catalog: Draw titled rows with details and status or XP
    Game->>Tool: Click a quest
    Tool->>Catalog: Set a map waypoint at the pickup
```


```mermaid
sequenceDiagram
    participant Login as Core.lua
    participant Bindings as WoW bindings
    participant Quick as Quick.lua
    Login->>Bindings: Clear saved keys for removed ping button
    Quick->>Quick: Drop legacy @ping slots when reading saved rings
```



### Addon load order with separate tool addons (2026-11-23)
```mermaid
sequenceDiagram
    participant WoW
    participant Core as QuestSharing (core)
    participant Tool as QuestSharing_Tool (each, alphabetical)
    WoW->>Core: run files (Compat, Core sets QuestSharingNS, Modules, ..., Settings)
    WoW->>Core: SavedVariables loaded, ADDON_LOADED(QuestSharing)
    Core->>Core: ns.db = QuestSharingDB, ns.loaded = true, forgetModuleSwitches, run whenLoaded list
    WoW->>Tool: run files (ns = QuestSharingNS, ns.inModule marks tool loaded)
    Tool->>Core: ns.on / ns.after / ns.whenLoaded (runs at once, ns.loaded is true)
    WoW->>Tool: ADDON_LOADED(QuestSharing_Tool)
    WoW->>Core: PLAYER_LOGIN, PLAYER_ENTERING_WORLD (handlers of loaded tools run)
    Note over Core,Tool: Tool absent: ns.moduleOn false; commands, rows, buttons, keys say how to turn it on
```

```mermaid
stateDiagram-v2
    %% navigate.Controller arming states (2026-11-23)
    [*] --> Disarmed
    Disarmed --> Steering : Start + 5 s countdown + 2 live packets
    Steering --> Paused : unusable packet with transient code 10-17 (not during an enemy lane)
    Paused --> Steering : usable guidance within 1.5 s
    Paused --> Disarmed : still unusable after 1.5 s
    Steering --> Disarmed : codes 1-9 / flag 2 / no code (older addon), focus loss, Escape, stale telemetry, stuck watchdog (timers shifted, not reset, by pauses)
    Steering --> Survey : stuck recovery or enemy check
    Survey --> Steering : scene result / soft enemy-check failure
    Survey --> Disarmed : stuck-recovery failure or confident hazard
```

```mermaid
sequenceDiagram
    participant Menu as menu.NavigationMenu
    participant Session as navigate.Session
    participant Setup as setup_support.SetupChecker
    participant Local as Ollama / winget
    Menu->>Session: Start or Diagnostic
    Session->>Setup: asynchronous diagnosis (keys released)
    Setup->>Local: model list and vision capability checks
    opt Dependencies missing
        Setup->>Local: install Ollama, start local server, pull shared model
    end
    Setup-->>Session: dependency result, separate from live game checks
    alt Start requested and successful
        Session->>Session: 5 second countdown, then live route/focus guards
    else Diagnostic or failure/cancellation
        Session->>Session: remain stopped
    end
```





```mermaid
sequenceDiagram
    participant User
    participant Menu as NavigationMenu
    participant Session
    participant Scout
    participant Ollama as Local Ollama
    participant Recovery
    User->>Menu: Preview or opt into camera-confirmed vision recovery
    Menu->>Menu: Hide to keep scene unobscured
    Session->>Scout: Released keys + captured frame + route/pose snapshot
    Scout->>Ollama: PNG over loopback; strict JSON schema
    Ollama-->>Scout: Scene estimates (no keyboard commands)
    Scout-->>Session: Generation-tagged estimate
    Session->>Session: Reject stale/changed pose, route, guards or camera
    Session->>Recovery: Fresh estimate + mapped candidate bits
    Recovery->>Recovery: Bounded jump/landing or chosen-side detour
```


```mermaid
sequenceDiagram
    participant Menu as NavigationMenu
    participant Controller
    participant Recovery
    participant Game as Windows / WoW
    Menu->>Controller: Enable Try to get unstuck, then Start
    Controller->>Recovery: Two seconds forward intent without position progress
    Recovery->>Game: Short S backup; release and observe
    Game-->>Recovery: Valid position/distance feedback
    Recovery->>Game: Turn aside; short detour pulses
    Recovery-->>Controller: Resume route; at most two attempts per Start
    Controller->>Game: Release keys on failed recovery or any stop guard
```


```mermaid
sequenceDiagram
    participant User
    participant Menu as menu.py
    participant Session as navigate.py Session
    participant WoW
    User->>Menu: Click Start in 5 seconds
    Menu->>Session: Release keys; queue explicit countdown
    User->>WoW: Click / Alt-Tab back before countdown ends
    Session->>Session: Require focused WoW and live valid telemetry
    Session->>WoW: Steering through existing Controller
    User->>Menu: Stop / close (or Escape)
    Menu->>Session: Cancel pending start and release keys
```




```mermaid
sequenceDiagram
    participant Player
    participant MB as MinimapButton.lua: QuestSharingFinderButton / key QUESTSHARING_LFGSCAN
    participant L as LFGInvite.lua: ns.lfgInvite
    participant API as C_LFGList
    Player->>MB: Click Find or press the search binding
    MB->>L: scan()
    L->>API: Search activities in the current listing
    API-->>L: LFG_LIST_SEARCH_RESULTS_RECEIVED
    L->>API: Read solo listings and player area when supplied
    L->>L: Filter roles, classes and levels and rank by configured preference
    L->>Player: Invite matches for open roles and show the listing area
```

```mermaid
sequenceDiagram
    participant Player
    participant UI as LFGFinderUI.lua / LFGPlayers.lua
    participant Search as LFGInvite.lua
    participant API as C_LFGList
    participant Who as Native chat edit box
    Player->>UI: Open Players or click Search players
    UI->>Search: browse current listing
    Search->>API: Search activity category
    API-->>Search: LFG_LIST_SEARCH_RESULTS_RECEIVED
    Search-->>UI: Refresh named matching players and their areas
    opt Game leaves area blank
        Player->>UI: Click Who on a row
        UI->>Who: Open the /who z- command with quoted name
        Player->>Who: Press Enter to submit
    end
```
```mermaid
sequenceDiagram
    participant Player
    participant Settings as Settings.lua: Extra tools / Browser DB
    participant Feature as Selected tool module
    participant Core as Core.lua: ns.db
    Player->>Settings: Choose a category
    Settings-->>Player: Cards with purpose, requirements and controls
    Player->>Settings: Click primary action
    Settings->>Feature: settingsAction -> row.action (explicit open)
    Player->>Settings: Click persistent checkbox
    Settings->>Core: settingsClick -> setSetting(key, value)
    Settings-->>Player: Refresh card state; preserve reading position
```


```mermaid
sequenceDiagram
    participant Core as Core.lua
    participant Saved as QuestSharingDB / QuestSharingLog
    participant Report as Diagnostics.lua
    participant Player
    Core->>Saved: Enable debug once via diagnosticsDefaultMigrated; preserve later off
    Core->>Saved: Record bounded actions and errors
    Player->>Report: /qs log, /qs errors, /qs doctor or settings
    Report->>Saved: Read all retained logs and full errors
    Report->>Report: Build diagnosticOverview and diagnosticLines from same checks
    Report-->>Player: Readable overview, no selection or chat dump
    Player->>Report: Show full report / Show overview
    Report-->>Player: Switch stored views without refreshing
    Player->>Report: Copy all
    Report-->>Player: Select full snapshot including hidden technical details
    Player->>Player: Ctrl+C / Cmd+C copies everything
    Player->>Report: Refresh (explicit only)
    Report->>Saved: Read fresh snapshot and preserve current view
    Player->>Planner: /qs plan debug or Copy plan debug
    Planner->>Report: reportWindow with debugText snapshot and refresh callback
    Report-->>Player: Copy plan snapshot; hide diagnostic Clear records
    Player->>Report: Refresh planner snapshot
    Report->>Planner: Invoke stored refreshAction
```










```mermaid
sequenceDiagram
    participant Player
    participant UI as Settings.lua
    participant Saved as Core.lua: ns.setSetting
    participant Feature as Existing feature modules
    Player->>UI: Choose a sidebar category
    UI->>UI: Lay out wrapped explanations and controls in scroll body
    Player->>UI: Toggle checkbox, choose named option or press +/-
    UI->>Saved: Persist existing setting key and value
    Saved->>Feature: Apply existing setting side effects
    UI->>UI: Refresh labels and selected explanation; preserve/clamp scroll
    Note over UI: Quick chat editor shares the scroll body; category changes reset scroll
```


```mermaid
sequenceDiagram
    participant Player
    participant Planner as QuestPlanner.lua
    participant Work as DataWork.lua
    participant Path as QuestPlannerPath.lua
    participant SPF as Optional SPF API
    participant Maps as SPF map/minimap guidance
    Player->>Planner: Open plan in an outdoor zone
    Planner->>Planner: Discover zone facts and atomic prerequisite actions
    Planner->>Planner: Preserve all OR prerequisite choices and required gate kinds
    Planner->>Planner: Snapshot referenced faction points and skill-line ranks via Compat
    Planner->>Planner: questActions(): per-creature camps, real if >= min(3, largest) or near a real pooled (mixed) camp; default = nearest, up to 3 more as stop.alternatives
    Planner->>Planner: planOptions(): avoidBusyCamps() per objective (busy-narrowed stops -> forced), preferredIDs from previousPlan, preferredSites = siteMemory (same map)
    Note over Planner: travelSeconds = straight line (map world size / run speed). SPF is never asked for walking costs
    Planner->>Planner: solve(0): QuestOptimizer, no local search, then render at once
    Planner->>Planner: Keep feasible incumbent if bounded beam exhausts search checks
    opt refineNeeded (new stops/goal/scope/busy camps, no prior order, or moved >= REFINE_MOVE 0.1)
        Planner->>Work: Work.start("quest-improve", ..., priority "idle")
        Note over Work: Idle job resumes only while no other job (vendor-index, vendor-search, dungeonQuests, quest-plan) can run
        Work->>Planner: solve(IMPROVE_STEPS) or-opt/2-opt (evaluate() yields every 32 actions), then refinedPlan = inputs and render
    end
    Note over Planner: Optimizer place() picks each visit's site (travel + incremental work). A held preferredSites camp stays unless another is >=25% AND >=20 s cheaper
    Note over Planner,Path: Optimizer applies known reputation rewards at turn-in before checking later pickups
    Planner->>Planner: Each solve writes siteMemory for objective stops not in forced, reads the locked selection at the route swap, groups consecutive instructions
    Player->>Planner: Click Follow with SPF
    Planner->>Path: Path.follow(selected stop point)
    Path->>SPF: Navigate (QuestSharing-owned guidance)
    SPF->>Maps: Draw walk route and guide on both maps
    Note over Planner,SPF: Plan is identical with or without SPF. No provider keeps the native waypoint
```

```mermaid
sequenceDiagram
    participant User
    participant Settings as Settings.lua / Core.lua
    participant Ranks as SpellRanks.lua
    participant Game as WoW spell book and action bars
    User->>Settings: Enable highest learned ranks in Extra tools
    Settings->>Ranks: Debounce update; also login / learned spells / placed actions
    Ranks->>Game: Read learned player spells and existing normal bar slots
    alt Combat, temporary bar or cursor occupied
        Ranks->>Ranks: Wait for combat/cursor/bar event
    else Ready
        Ranks->>Game: Pick up higher learned rank; verify cursor; place in same spell slot
        Game-->>Ranks: Revalidate target after pickup; read back replacement and release swapped old rank
        Ranks->>User: Updated count or client limitation
    end
```

```mermaid
sequenceDiagram
    participant Game as WoW
    participant Core as Core.lua
    participant Saved as QuestSharingDB
    Game->>Core: ADDON_LOADED(addon name)
    Core->>Saved: Fill missing defaults and migrate dbVersion
    Core->>Core: ns.db = QuestSharingDB
    Core->>Core: Refresh settings if available
```

```mermaid
sequenceDiagram
    participant Game as WoW quest dialog
    participant Automation as QuestAutomation.lua
    participant Settings as Settings.lua: Accept and turn in
    Settings->>Automation: Persist independent auto-accept / auto-complete flags
    Game->>Automation: QUEST_DETAIL
    alt Auto-accept enabled and not in combat
        Automation->>Game: AcceptQuest()
    else Disabled or unsafe
        Automation->>Automation: Leave offer for the player
    end
    Game->>Automation: GOSSIP_SHOW / QUEST_GREETING
    alt Auto-complete enabled and completed quest listed
        Automation->>Game: SelectActiveQuest with quest ID or legacy index
    end
    Game->>Automation: QUEST_PROGRESS / QUEST_COMPLETE
    alt Auto-complete enabled and objectives are ready
        Automation->>Game: CompleteQuest()
        Game->>Automation: QUEST_COMPLETE
        alt 0 or 1 reward choice, no payment, APIs available
            Automation->>Game: GetQuestReward(0 or 1)
        else Multiple choices or required payment
            Automation->>Automation: Leave reward panel open for the player
        end
    end
```




```mermaid
sequenceDiagram
    participant User
    participant Menu as Menu.lua / Core.lua / Settings.lua
    participant Adventure as Adventure.lua
    participant Compat as Compat.lua
    participant Chat as WoW chat edit box
    alt Quest right-click menu
        User->>Menu: Ask in chat to do this quest (row 2)
        Menu->>Adventure: ask(clicked quest)
        Adventure->>Compat: Revalidate unfinished quest and read its link
        Adventure->>Chat: Anyone need [quest]? Wanna group up? (current channel)
    else Extra tools or qs adventure
        User->>Adventure: Open optional invitation editor
        Adventure->>User: Editable role-play invitation, wording and channel
        User->>Adventure: Prepare chat
        Adventure->>Compat: Revalidate unfinished quest
        Adventure->>Chat: Prepare in chosen channel
    end
    Note over Adventure,Chat: Reuse prepare; retain drafts and channel attributes; reject duplicates and oversize text
    User->>Chat: Press Enter to send
```





```mermaid
sequenceDiagram
    participant User
    participant Tooltip as GameTooltip
    participant Hints as ItemSources.lua
    participant DB as QuestieDB
    User->>Tooltip: Hover bag or recipe item
    Tooltip->>Hints: OnTooltipSetItem with item link
    Hints->>DB: Read Item.vendors / objectDrops and source titles
    DB-->>Hints: Vendor roles and localized object names
    Hints-->>Tooltip: Add vendor types and recognized Mining hint
```

```mermaid
sequenceDiagram
    participant User
    participant Map as Existing world map
    participant Search as VendorMap.lua
    participant Adapter as Questie.lua
    participant DB as QuestieDB
    participant Work as DataWork.lua
    Note over Search,DB: No catalogue reads on login or blank map
    Search->>Adapter: canEnumerate(npc/item): inspect methods only
    alt Missing or non-enumerable database
        Search->>Search: Cancel/reset stale index, suggestions and pins
        Search-->>User: Install/update QuestieDB, /reload, /qs questie
        Note over Search,Adapter: Preserve query; retry when provider becomes available
    else Enumerable NPC or item database
        Search-->>User: Blank-map help names QuestieDB and search scope
    end
    User->>Search: Type first character (OnTextChanged)
    Search->>Work: startIndex(): start/resume persistent vendor-index (FOREGROUND_MS 8 after typing)
    Work->>DB: Index NPC titles/flags once for NPCs friendly to my faction (npcCursor); items only when a query needs them: read each name, read vendor links only for names with the typed words (itemWords, itemRows). A seller query skips items when the provider has the vendor flag
    Note over Search,Work: Keystrokes cancel only vendor-search. vendor-index survives, only resetIndex() (disable / provider loss) cancels it
    Search->>Search: clearResults() per keystroke, keepMatching keeps still-matching suggestions visible
    Search->>Work: After 0.18 s debounce V.draw -> startSearch(): per-query vendor-search (8 ms if typed, else 2 ms)
    Work->>Work: matchVendors() on in-memory index
    Work->>DB: hydrate(): decode spawns only for uncached candidates (cache bounded at SPAWN_CACHE 2000 + current matches)
    Work-->>Search: refreshSuggestions at first local match, then each doubling
    Search-->>User: Status "Indexing N / M NPCs…" / "Finding locations: N / M matches…" until resolved
    Note over Work,DB: Combat and hidden map pause both jobs (W.fighting(): status "Search waits until the fight ends."). Map change, Clear and resetIndex drop cached spawns
    Search-->>User: Show suggestions with usable locations on the displayed map
    User->>Search: Choose suggestion, press Enter, or click search icon
    Search->>Search: Interpret vendor as all sellers; general vendor as matching seller roles
    Search->>Search: roleWords normalizes aliases/plurals/punctuation; roleMatch prefers literal matches
    Search->>Search: oneTypo fallback only when no literal/alias item or role pin is local
    Search->>Map: Draw every matching pin; retain selected role/item kind
    Search-->>User: Show displayed map, query and location count
    alt Query is empty or Clear is clicked
        Search->>Map: Hide all pins immediately
    else No matching pin on shown map but known matches exist
        Search->>User: Show zero locations, "Click Elsewhere to find the closest one." and Elsewhere button
        User->>Search: Click Elsewhere once
        Search->>Map: Set waypoint at the closest same-continent match at once (2026-11-19, UX-37)
        Search-->>User: "Waypoint set. Closest one is in <zone>: ..." or explain missing coordinates
    else No known seller link or matching title
        Search->>User: Explain database coverage and vendor-only search
    end
    User->>Map: Click map pin or Waypoint button
    Map->>DB: Use vendor map coordinates with Compat.setWaypoint
```

```mermaid
sequenceDiagram
    participant Player
    participant Entry as Settings.lua / Core.lua
    participant Planner as QuestPlanner.lua
    participant Questie as Questie.lua / QuestieDB
    participant Log as Compat.lua quest log
    participant Map as C_Map / user waypoint
    participant Style as Style.lua window
    Player->>Entry: Enable planner or open /qs plan
    Entry->>Planner: Open panel and scan
    participant Work as DataWork.lua
    Note over Entry,Questie: Saved enabled setting does not scan on login
    Player->>Planner: Change zone while guide is visible
    Planner->>Planner: Debounce event; clear old steps if map changed
    Planner->>Map: Check outdoor Zone map and city status
    alt Town, city, dungeon, continent or missing map
        Planner-->>Player: Clear plan and explain outdoor-zone requirement
    else Outdoor zone
        Planner->>Work: Start quest-plan; cancel prior generation
        alt Cached zone IDs available
            Work->>Planner: Reuse local starter IDs plus active log IDs
        else First open in zone or explicit Refresh
            Work->>Questie: Enumerate quest IDs; cache local starters for last two zones
        end
        Note over Work,Questie: Shared soft 2ms slices; cache up to 256 repeated sources per scan
        loop During scan
            Planner->>Map: Recheck player map
            alt Entered town or non-zone map
                Planner-->>Player: Stop scan and clear plan
            else Changed outdoor zone
                Planner->>Planner: Cancel old scan and restart for new zone
            else Same outdoor zone
                Planner->>Questie: zoneMembership(): zoneOrSort -> uiMapOf() is this map or a descendant
                Note over Planner,Questie: Other zones/categories: only a ready local hand-in; unmapped filing keeps location rules
                Planner->>Questie: Keep locally completable pickups and local active work/hand-ins
            end
        end
        Planner->>Log: Read active quests and objective progress
        Planner->>Questie: Read readiness, prerequisites, starters, targets and turn-ins
        Planner->>Planner: Use all acceptance levels by default; optional green/yellow filter
        Planner->>Planner: Validate source-map ancestry and coordinates before planning any action
        Planner->>Planner: targetLocation(): groupCamps() per creature and pooled per map. Real camp = >= min(3, biggest group) or near a real pooled mixed camp. Nearest first, never a lone stray
        Planner->>Planner: Keep AND/OR gates and atomic giver/work/turn-in actions
        Planner->>Planner: Keep different prerequisite depths in separate stops at the same giver/camp
        Planner->>Planner: Compare feasible schedules and shared kill/drop work
        Planner->>Map: Look up known place name at each local stop, otherwise use giver/objective name
        Planner->>Player: Show numbered Go/Take/Complete/Hand-in steps with stable quest numbers and every task
        Planner->>Player: Highlight current step and mute up to five upcoming steps
        Player->>Planner: Previous/next, mini/expanded or session lock control
        Planner->>Planner: Review step and set waypoint; never mark quest complete from navigation
        Player->>Planner: Left-click a stop
        Planner->>Map: Recheck plan map and set stop waypoint
        Player->>Planner: Right-click a stop
        Planner->>Map: Set native waypoint for the stop; player opens map normally
        Player->>Style: Drag the planner window
        Style-->>Planner: Keep the user-moved position for this session
        Planner->>Player: Size each row and scroll area for wrapped text
        alt No in-range quests; all are gray
            Planner-->>Player: Explain that this zone is too low level
        end
    end
    Player->>Planner: Accept/turn in quest or finish an objective
    Planner->>Log: Compare quest IDs and objective progress after debounce
    alt Quest list, completion flags or level changed
        Planner->>Work: Refresh eligibility from cached zone IDs plus active log IDs
    else Objective progress changed
        Planner->>Work: Rebuild stops cooperatively and preserve selected useful step
    end
    Player->>Planner: Close guide or disable master switch
    Planner->>Work: Cancel guide job; no background event scans
    Note over Planner,Map: Map distance only; terrain, caves, floors and walkable paths are not computed
```

```mermaid
sequenceDiagram
    participant Planner as QuestPlanner.showPlanRows
    participant Guide as QuestGuidance.lua
    participant Map as C_Map / GetPlayerFacing
    participant HUD as QuestSharingDirection
    participant Overlay as Own world-map overlay
    Planner->>Guide: set(route,selected,panel,selectCallback,actionCaption)
    Guide->>Map: Cache selected target world coordinates or native map dimensions
    Note over Guide,Map: Retry missing required measurements at most once per second while active
    Guide->>HUD: Show action/destination and direct distance; rotate facing-relative arrow
    loop Only while guide active, at most 10Hz
        Guide->>Map: Read player position/facing
        Guide->>HUD: Update bearing/distance; at destination keep same quest step
    end
    alt World map shown and not in combat
        Guide->>Overlay: Preserve four rectangle bounds; project verified ancestry and draw cached stop order
        Guide->>Overlay: stack() on every drawMap (cached path too): level min(9900, canvas+2000), legend +1, markers +2 (selected +3), canvas strata, write only changed values
        Note over Guide,Overlay: WorldMapFrame OnShow hook (installed once at overlay creation) also runs stack(). Pins: 14px OUTLINE text, bright border, dark face, min 32x26
        Overlay->>Guide: Hover then matching global left-button down/up
        Guide->>Planner: Select step; cycle colocated numbers
        Guide->>Overlay: Keep selected number visible and use its exact projected position
        Planner->>Map: Set native user waypoint explicitly
    else Map hidden or combat
        Guide->>Overlay: Hide overlay; no map interactions
    end
    Planner->>Guide: clear on scan, close, zone invalidation or disable
    Guide->>HUD: Hide and remove OnUpdate
    Guide->>Overlay: Hide and drop route/hover references
```

### Quest guide: what replans it (2026-11-19, QuestPlanner.lua scheduleRefresh)
```mermaid
sequenceDiagram
    participant Game
    participant P as QuestPlanner.lua
    participant Panel as QuestSharingPlannerPanel
    Game->>P: QUEST_ACCEPTED / REMOVED / TURNED_IN / PLAYER_LEVEL_UP (forced)
    P->>P: scan() same zone: old steps stay on screen until buildRoute replaces route
    Game->>P: QUEST_LOG_UPDATE / BAG_UPDATE_DELAYED / SPELLS / SKILL_LINES (not forced)
    P->>P: replan only if questLogState changed (members/structure) or rebuildProgress on objective progress
    Game->>P: UPDATE_FACTION
    P->>P: forced only if repGates() (rep requirement met/unmet of planned quests) changed
    Game->>P: ZONE_CHANGED* into mine/cave/town/dungeon (currentZone nil)
    P->>Panel: keepOutside: plan kept, "(paused: ...)"; back on plannedMap: same plan, no rebuild
    Game->>Panel: UIParent hidden (Alt+Z, cinematic) -> OnHide
    Panel->>P: session kept unless panelDismissed (close button, /qs plan hide)
    Note over P: no OnUpdate walking replan any more
```

```mermaid
sequenceDiagram
    participant User
    participant Tip as GameTooltip (TooltipDataProcessor post-call)
    participant G as GatherSources.lua
    participant Work as DataWork job gather-sources:<id>
    participant DB as QuestieDB
    participant Map as WorldMapFrame canvas
    User->>Tip: hover hide / herb / ore (bags or bank)
    Tip->>G: onTooltip(item id)
    G->>Work: load(id) once, cached
    Work->>DB: npcDrops/objectDrops, spawnList per source (checkpointed)
    Work-->>G: best creature per zone, top 3 by spawn count
    G-->>Tip: add "Where to gather" lines
    User->>G: Ctrl+right-click (GLOBAL_MOUSE_DOWN, tooltip item)
    G->>Map: item-icon pins on the shown map via pointOnMap + game waypoint
    Note over G,Map: never opens the map itself (taint); user presses M
```

### Catalogue open with saved QuestieDB ID lists (2026-11-19)


```mermaid
sequenceDiagram
    participant Player
    participant Buffs as AutoBuffs.lua
    participant Game as WoW
    Player->>Game: Select a friendly player
    Game->>Buffs: PLAYER_TARGET_CHANGED / UNIT_AURA
    Buffs->>Game: Read learned spells and target buffs outside combat
    Buffs->>Buffs: Find missing primary or ordered alternative
    Buffs->>Game: Prepare secure macro action
    Player->>Game: Click button or press bound key
    Game->>Game: Secure macro casts once, help/nodead/nocombat
    Game->>Buffs: Aura change updates next choice
    Game->>Game: Combat entry hides holder through secure driver
```

## Class diagram

```mermaid
classDiagram
    ChatCycle --> ChatDestination
    class ChatDestination {
        kind
        frame
        channelTarget
        tellTarget
        clubId
        streamId
        draft
    }
```

```mermaid
classDiagram
    class QuestSharingDB {
        table chatTabSkip
        bool chatFastScroll
        bool chatArrows
        bool chatCopy
    }
    ChatCycle --> QuestSharingDB
    ChatTools --> QuestSharingDB
```

```mermaid
classDiagram
    class QuestListView {
        page
        rows
    }
    class QuestListRow {
        title
        detail
        metric
        action
        click()
    }
    QuestListView o-- QuestListRow
```



```mermaid
classDiagram
    class LFGFinderUI {
        Invite setup tab
        Players tab
    }
    class LFGPlayers {
        page
        search message
        openWho(row)
    }
    class FinderPlayerRow {
        name
        level
        class
        area
    }
    LFGFinderUI --> LFGPlayers
    LFGPlayers --> FinderPlayerRow
```

```mermaid
classDiagram
    class QuestCatalog {
        questID to quest records
        character eligibility
    }
    class QuestRecord {
        starters
        objectives
        turnIns
        prerequisites
        baseXP
    }
    class DungeonPickup {
        dungeon
        status
        starter
    }
    class ZoneRank {
        map
        questXP
        mobXP
        totalXP
    }
    QuestCatalog --> QuestRecord
    DungeonPickup --> QuestRecord
    ZoneRank --> QuestRecord
```


```mermaid
classDiagram
    class GossipQuestUIInfo {
        number questID
        bool isComplete
    }
    class QuestAutomation {
        GOSSIP_SHOW()
        QUEST_GREETING()
        QUEST_PROGRESS()
        QUEST_COMPLETE()
    }
    QuestAutomation --> GossipQuestUIInfo : selects completed quest by ID
```
```mermaid
classDiagram
    class SetupChecker { +generation +busy +progress +log +cancel() +request() +poll() }
    class Session { +setup_pending +setup_then_start +setup_status +last_navigation_stop +game_checks() +check_setup() +start() +stop() }
    class NavigationMenu { +start() +stop() +diagnostic() +copy_diagnostics() }
    NavigationMenu --> Session
    Session --> SetupChecker
```


```mermaid
classDiagram
    class NavigationMenu { +start() +stop() +tick() +copy_diagnostics() +close() }
    class Session { +start_at +message +packet +keys +start() +stop() +tick() }
    NavigationMenu --> Session : buttons and live status
    Session --> Controller : shared steering policy
    Session --> Windows : sample and release keys
```





```mermaid
classDiagram
    class QuestOptimizer {
        optimize(catalog, atomicStops, options)
        place(state, action) site
        improve(incumbent) best
        siteKey(point) string
        SWITCH_SHARE 0.25
        SWITCH_SECONDS 20
        YIELD_STEPS 32
    }
    class PlanOptions {
        preferredIDs
        preferredSites_stopKey_to_siteKey
        availableAfter_busy_camps
        maxImproveSteps
        checkpoint
        travelSeconds_straight_line
    }
    class PlannerSiteMemory {
        map
        sites_stopKey_to_siteKey
    }
    class RefinedPlanInputs {
        map
        origin
        stops_joined_keys
        goal_mode_budget_scope_selection_busy
    }
    QuestOptimizer --> PlanOptions
    PlannerSiteMemory --> PlanOptions : preferredSites on the same map (busy-forced stops not recorded)
    RefinedPlanInputs --> PlanOptions : refineNeeded gate, REFINE_MOVE 0.1
    class AtomicQuestAction {
        id
        questID
        kind
        point
        dependencyIDs
        objectiveEvidence
    }
    class QuestCandidate {
        gates
        requiredMinRep
        requiredMaxRep
        reputationReward
        requiredSkill
        requiredRanks
    }
    class OptimizerState {
        claimed
        finishedQuests
        inventory
        reputation
        skillRanks
    }
    class OptimizerReport {
        mode
        expectedSeconds
        expectedKills
        completedIDs
        missingIDs
        reasons
        stepNotes
        uncertainty
        searchChecks
        searchExhausted
        improveMoves
        improveSteps
        improveExhausted
        lootBounds
    }
    QuestOptimizer --> AtomicQuestAction
    QuestOptimizer --> QuestCandidate
    QuestOptimizer --> OptimizerState
    QuestOptimizer --> OptimizerReport
```


```mermaid
classDiagram
    class DiagnosticSnapshot {
        fullText
        overviewText
        showingDetails
        kind
    }
    class DiagnosticRecord {
        at
        source
        msg
        count
        detail_lines
    }
    DiagnosticSnapshot --> DiagnosticRecord : overview summaries and all full records share a fixed snapshot
```

```mermaid
classDiagram
    class DungeonQuestRecord {
        id
        name
        level
        required
        max
        classes
        races
        beforeAny
        beforeAll
        next
        dungeons
        dungeonText
        locations_pickups_and_turnIns
        chainBefore_ID_to_name
        chainAfter_ID_to_name
        taskLabel
        talkOnly
    }
    class DungeonQuestFilters {
        dungeon_areaID_or_zero
        faction
        class
        level
        allLevels
        completed
        text
    }
    class QuestCatalogueEntry {
        questID
        title
        level
        index_refreshed_in_place_on_log_update
        complete
        catalogue_true_if_absent_from_log
    }
    class DungeonMenuState {
        menuEntry
        menuQuest
    }
    DungeonQuestFilters --> DungeonQuestRecord : selects unique IDs
    DungeonQuestRecord --> DungeonQuestRecord : prerequisites and explicit followups
    DungeonQuestRecord --> QuestCatalogueEntry : menu projection
    DungeonMenuState --> QuestCatalogueEntry : same table the open menu holds
```

The addon uses Lua tables and a shared namespace; these are data relationships, not declared classes.
```mermaid
classDiagram
    class Namespace {
        compat
        defaults
        db
        known
        offered
        questie
        itemSources
        vendorMap
        adventure
        fishing
        rewards
        loot
        equipmentUI
        spellRanks
        itemSources
        vendorSearch
        questPlanner
        questCleanup
    }
    class SettingRow {
        card_optional
        title_optional
        note_optional
        toggle_optional
        action_optional
        tab
        kind
        key_optional
        label
        desc
        values_optional
        names_optional
        help_by_selected_value_optional
    }
    Namespace --> SettingRow : settingRows drives Settings.lua
    class Settings {
        debug_default_true
        diagnosticsDefaultMigrated
        dbVersion
        betaStopInCombat
        betaVisionProbes
        enabled
        fishingMap
        autoSpellRanks
        autoAcceptQuests
        autoCompleteQuests
        questPlanner
        fishingWaters
        hideTracker
    }
    class WaterNote {
        name
        map
        x_0_to_100
        y_0_to_100
        minSkill_optional
        safeSkill_optional
        fish
        notes
    }
    class VendorItemIndex {
        itemID
        localizedName
        vendorIDs
    }
    class VendorMapUI {
        bottomRightPanel
        opaqueSuggestionPopup_aboveMap
        displayedMapID
        query
        selectedKind_optional
        currentMapOnly
        searchEditBox
        searchIcon
        clearButton
        suggestions
        status
        waypoint_optional
    }
    class VendorPin {
        vendorID
        mapID
        x
        y
    }
    VendorMapUI --> VendorPin : one map view only
    class VendorLocation {
        vendorID
        categoryTitle
        spawns_area_map_x_y
    }
    VendorItemIndex --> VendorLocation : vendorIDs resolve only to known sellers
    class VendorRoleIndex {
        npcID
        localizedTitle
        isSeller
        roleWords
    }
    VendorRoleIndex --> VendorLocation : hydrate current query matches only
    class VendorSearchJobs {
        vendorIndex_persistent_indexToken
        vendorSearch_per_query_generation
        FOREGROUND_MS_8_after_typing
        npcCursor_itemCursor_resumable
    }
    class VendorSpawnCache {
        cached_npcID_true
        cachedCount
        SPAWN_CACHE_2000_plus_current
        hydrated_current_query
    }
    VendorSearchJobs --> VendorRoleIndex : vendor-index builds
    VendorSearchJobs --> VendorSpawnCache : vendor-search hydrates
    VendorSpawnCache --> VendorLocation : spawns kept across keystrokes, cleared on map change, Clear, resetIndex
    class QuestGuidance {
        route_reference
        selectedIndex
        ownerPanel
        selectCallback
        targetWorld_north_west
        mapSize_fallback
        metricWait_oneSecond
        revision
        cachedViewGeometry
    }
    class DirectionHUD {
        actionCaption
        facingRelativeRotation
        directYardsOrUnavailable
        activeOnly_OnUpdate
    }
    class QuestRouteMarker {
        groupedStepIndices
        selectedStop_optional
        ownFrame_noClickScript
        level_overlay_plus2_selected_plus3
        text_14px_OUTLINE
    }
    QuestGuidance --> DirectionHUD : selected step
    QuestGuidance --> QuestRouteMarker : grouped projected positions
    class DataWorkJob {
        owner
        thread
        valid
        paused
        finished
        budget
        idle
    }
    %% Owners: quest-plan, quest-improve (idle), vendor-index, vendor-search, dungeonQuests, dungeonQuestRewards
    class ZoneQuestCache {
        mapID
        numericQuestIDs
        lastTwoZones
    }
    class PlannerSourceCache {
        kind_id_key
        name
        spawns
        max256_perScan
    }
    DataWorkJob --> ZoneQuestCache : guide discovery and reuse
    DataWorkJob --> PlannerSourceCache : bounded repeated-source reads
    DataWorkJob --> VendorRoleIndex : on demand
    class RewardOption {
        itemID
        info
        itemLevel
        slot
        questID
        questName
        requiredLevel
        zone
        cached
    }
    class InvitationDraft {
        questID
        wording_1_to_3
        previewText
        channelInput
    }
    class LootDrop {
        itemID
        item
        instanceKey
        instanceName
        who
        difficulty
        provider
        sourceID
        kind
    }
    class EquipmentGroup {
        key_normalized_name
        representative_source_fields
        sources
        itemIDs
        versions
        routes_or_suppliers
    }
    EquipmentGroup --> RewardOption : quest sources and routes
    EquipmentGroup --> LootDrop : dungeon sources and suppliers
    class DungeonRecord {
        key
        name
        count
        instanceID_optional
        subzones_localized_names
    }
    LootDrop --> DungeonRecord : instanceKey
    class NativeItemInfo {
        name
        link
        quality
        level
        required
        slot
        kind
        sub
        texture
    }
    RewardOption --> NativeItemInfo : info
    LootDrop --> NativeItemInfo : item.info
    class EquipmentFilter {
        category
        subtype
        slot
        mode
        sort
        min_optional
        max_optional
        stats_three_conditions
    }
    class StatCondition {
        stat_optional
        min_1_to_100000
    }
    EquipmentFilter --> StatCondition : three AND conditions
    class LearnedSpellRank {
        id
        name
        rank_numeric
        index
        ambiguous_optional
    }
    Namespace --> LearnedSpellRank : spellRanks builds ephemeral highest-rank catalogue
    class ZoneLevelRange {
        id
        name
        x_normalized
        y_normalized
        min_optional
        max_optional
        source_optional
    }
    Namespace --> ZoneLevelRange : native geometry with native or verified fallback range
    Namespace --> EquipmentFilter : equipmentUI owns session filters
    Namespace --> LootDrop : loot builds an on-demand index
    Namespace --> InvitationDraft : adventure session-only composer
    Settings --> WaterNote : fishingWaters indexed by local numeric ID
    Namespace --> RewardOption : rewards builds ephemeral catalogue
    Namespace --> Settings : ns.db aliases QuestSharingDB
    class QuestCandidate {
        id
        name
        status_active_ready_future
        beforeAny_ids
        beforeAll_ids
        starterRows
        targets
        turnIns
        depth
        canFinishHere
    }
    class PlannerStop {
        id
        outingID
        phase
        kind_pickup_objective_turnin
        point_map_x_y
        quests
        tasks
        questTasks_by_questID
        destination
        deps
    }
    class QuestPlan {
        candidates
        orderedStops
        selectedStop
        plannedOutdoorMap
        loadingGeneration
        movableTrackerSidePanel
        dynamicallySizedStopRows
        guideExpanded
        guideLocked
        currentAndUpcomingWindow
        greenYellowQuestFilter
        groupedLineByLinePickups
        manualPositionForSession
        zoneStepQuestCounts
        outingClusters
        questProgressSnapshot
        waitingAt_campKey_to_expiry
        siteMemory_per_map
        refinedPlan_inputs
    }
    QuestPlan --> QuestCandidate : locally completable pickups and active local actions
    QuestPlan --> PlannerStop : derives and orders
    PlannerStop --> PlannerStop : prerequisite dependency IDs
    QuestPlan --> PlannerStop : connected outing clusters
    QuestPlan --> PlannerStop : left-click selects and marks waypoint
    QuestPlan --> PlannerStop : right-click marks location with native waypoint
```

```mermaid
classDiagram
    class AutoBuffs {
        +key(targetClass, suffix)
        +available()
        +refresh()
        +settingChanged()
    }
    class BuffFamily {
        +names group and single aura names
        +castNames single target variants
        +blessing boolean
    }
    class LearnedBuff {
        +name localized string
        +id learned spell ID
    }
    class BuffProfile {
        +Primary localized name or ID
        +Alternatives ordered comma list
    }
    AutoBuffs --> BuffProfile : caster and target class
    AutoBuffs --> LearnedBuff : chooses missing
    LearnedBuff --> BuffFamily
```

```mermaid
classDiagram
    class ZoneFilters {
        +prepare(records, checkpoint)
        +metadata(quest)
        +accept(quest, row, character, filters)
        +options(kind)
        +settings()
    }
    class QuestFilterRow {
        +xp
        +mobXP
        +minutes
        +xpPerMinute
        +chain
        +filterUnknown
    }
    class QuestRewardMetadata {
        +money copper or unknown
        +cost copper or unknown
        +vendor copper or unknown
        +itemsKnown boolean
        +items
        +elite
        +group
        +dungeon
    }
    ZoneFilters --> QuestFilterRow
    ZoneFilters --> QuestRewardMetadata
```
