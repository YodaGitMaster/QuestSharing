# Architecture
Last updated: 2026-11-26

## File tree
<!-- bpmn:file-tree -->
```
cutpdf/
├── .gitignore                                        # Exclude caches and release output
├── bugs.txt                                          # User-provided v0.4.26 Stormwind diagnostic report
├── build_release.py                                  # Allowlist build + verify of the install ZIP and release notes (--check, --force)
├── CHANGELOG.md                                      # Release history
├── companion/ # Separate Windows download; excluded from addon ZIP (tuning.py: shared tunable values, saved to navigation_tuning.json)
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
│   ├── BUGS/                                         # Verified bug methodology and regressions (62 files, collapsed)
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
├── QuestSharing/ # Core addon: settings window, saved settings, shared helpers/data, /qs commands (always loaded)
│   ├── Bindings.xml # Key bindings; keys say how to turn on Quick/Finder when those tools are not loaded
│   ├── Compat.lua # Compat.lua: one place that knows the differences between the classic and the modern quest APIs.
│   ├── Core.lua # Core.lua: settings, timers, events, chat helpers and the /qs commands.
│   ├── DataWork.lua # Cooperative guide/map database work: one small shared slice, and nothing polls when idle.
│   ├── Diagnostics.lua # Diagnostics.lua: /qs log, /qs errors and /qs doctor open one complete copyable diagnostic snapshot.
│   ├── EquipmentUI.lua # One explorer shared by quest rewards, dungeon drops and dungeon quests.
│   ├── JournalTheme.lua # Dungeon Journal look: palette and small builders. Client textures only (paths or FileDataIDs), no bundled medi
│   ├── MinimapButton.lua # MinimapButton.lua: a small button on the minimap.
│   ├── Modules.lua # Tool registry (ns.MODULES), which tool addons are loaded, ns.inModule/moduleOn/moduleState, /qs command gating
│   ├── OptionalUI.lua # Small shared controls for the optional tools; no dependency on client-specific dropdown templates.
│   ├── Questie.lua # Questie.lua: if the Questie addon is installed, its quest database tells us where a quest starts and which que
│   ├── QuestSharing.toc # Client metadata, optional dependencies and runtime load order
│   ├── Settings.lua # Settings.lua: plain-language settings grouped by the thing the player wants to change.
│   ├── Style.lua # Style.lua: one classic WoW menu look for every window of the addon (settings, Party quests, reports).
│   └── TravelData.lua # Static world data for the map overlay (TravelMap.lua): dungeon entrances, boat / zeppelin / tram links and the
├── QuestSharing_Automation/ # Tool addon "Quest Sharing: Accept & turn in" (## Dependencies: QuestSharing)
│   ├── QuestAutomation.lua # Optional quest dialog actions. Calls happen only in response to the game's own quest events.
│   └── QuestSharing_Automation.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Bags/ # Tool addon "Quest Sharing: Bags" (## Dependencies: QuestSharing)
│   ├── Bags.lua # Bags.lua: quest items marked in your bags, so you only carry what this zone needs.
│   ├── BagTools.lua # BagTools.lua: three small helpers for your bags, each with its own switch in Settings > Bags.
│   └── QuestSharing_Bags.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Beta/ # Tool addon "Quest Sharing: Beta waypoint navigation" (## Dependencies: QuestSharing)
│   ├── BetaAvoidance.lua # Bounded public-API local detour/cost probes and cancellation
│   ├── BetaMobPath.lua # Short public-API offset/parallel/rejoin corridors for enemy preference
│   ├── BetaNavigation.lua # BetaNavigation.lua: opt-in walking guidance to the game's user waypoint.
│   ├── BetaPath.lua # Strict full-walk cursor; one-yard bend advancement, independent of arrow
│   ├── BetaTelemetry.lua # Opt-in 472x8 v4 palette/CRC16 strip with live SPF steering feedback for Windows companion
│   ├── BetaThreat.lua # Hostile NPC observations without protected nameplate measurements
│   └── QuestSharing_Beta.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Cleanup/ # Tool addon "Quest Sharing: Bag cleanup" (## Dependencies: QuestSharing)
│   ├── QuestCleanup.lua # On-demand bag cleanup. Absence from the quest log is a review candidate, never proof an item is useless.
│   └── QuestSharing_Cleanup.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Combat/ # Tool addon "Quest Sharing: Fight tools" (## Dependencies: QuestSharing)
│   ├── Aggro.lua # Aggro.lua: for tanks (aggroPlates). While you fight, every enemy nameplate shows your share of its aggro as a
│   ├── ChatLock.lua # ChatLock.lua: while you are in a fight the chat box cannot be opened (chatLock). A box that is already open is
│   └── QuestSharing_Combat.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Dungeons/ # Tool addon "Quest Sharing: Dungeon journal & loot" (## Dependencies: QuestSharing)
│   ├── BossPortraitResolver.lua # Finds a boss's creature display ID in the game client: one hidden PlayerModel (1x1, alpha 0, on UIParent, made
│   ├── DungeonBossData.lua # Official boss list per dungeon, in fight order (Blizzard DungeonEncounter, WoW Forever client 1.60.1.70959).
│   ├── DungeonBossesUI.lua # Dungeon Journal look: the "Bosses & drops" page of one dungeon (data from ns.loot.bossesOf).
│   ├── DungeonHomeUI.lua # Dungeon Journal look: the home page. A search box, Alliance/Horde crest filters and a full-width 2-column grid
│   ├── DungeonLore.lua # Dungeon and boss lore from Blizzard's Encounter Journal. GENERATED by tools/build_dungeon_lore.py: do not edit
│   ├── DungeonMapUI.lua # Dungeon Journal look: the Map page. The client's own dungeon map art (C_Map art layers, else the 12 classic
│   ├── DungeonQuestData.lua # Generated: quests of every WoW Forever dungeon, from Wowhead's guide "Every Dungeon Quest in WoW Forever"
│   ├── DungeonQuests.lua # Explicit-open quest catalogue. Dungeon association follows quest locations, not reward equipment or pickup zon
│   ├── DungeonRoute.lua # "Get them all": the shortest route to pick up every open quest of one dungeon, across zones and continents.
│   ├── DungeonRouteUI.lua # Dungeon Journal look: the Route page ("get them all"): summary, notes, numbered steps with icons and times
│   ├── JournalItems.lua # Item buttons and item tooltips for the Dungeon Journal look: full game tooltip on hover, Shift compares,
│   ├── Loot.lua # On-demand instance loot search. AtlasLoot supplies encounter tables; QuestieDB is a labelled partial fallback.
│   └── QuestSharing_Dungeons.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Finder/ # Tool addon "Quest Sharing: Party finder & item level" (## Dependencies: QuestSharing)
│   ├── ItemLevel.lua # ItemLevel.lua: the average item level of players, as far as the game lets an addon know it.
│   ├── LFGFinderUI.lua # LFGFinderUI.lua: the small picker the minimap spyglass opens.
│   ├── LFGInvite.lua # LFGInvite.lua: find players who list themselves in the game's party finder and invite the roles you want.
│   └── QuestSharing_Finder.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Fishing/ # Tool addon "Quest Sharing: Fishing" (## Dependencies: QuestSharing)
│   ├── Fishing.lua # Water-specific notes belong to the user. AnglerAtlas is read at runtime for a separate zone overview;
│   └── QuestSharing_Fishing.toc # Addon metadata; lists this tool's files and depends on the core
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
│   └── ZoneLevels.lua # Read-only map information: own click-through labels, never Blizzard map pins or map navigation.
├── QuestSharing_Markers/ # Tool addon "Quest Sharing: Quest markers & pings" (## Dependencies: QuestSharing)
│   ├── Highlight.lua # Highlight.lua: make quest objectives easier to find.
│   ├── Ping.lua # Ping.lua: one key (or a click on the ring) pings the nearest creature one of your quests needs with the game's
│   └── QuestSharing_Markers.toc # Addon metadata; lists this tool's files and depends on the core
├── QuestSharing_Quick/ # Tool addon "Quest Sharing: Quick chat ring" (## Dependencies: QuestSharing)
│   ├── QuestSharing_Quick.toc # Addon metadata; lists this tool's files and depends on the core
│   └── Quick.lua # Quick.lua: a quick-chat wheel.
├── QuestSharing_Rewards/ # Tool addon "Quest Sharing: Quest reward browser" (## Dependencies: QuestSharing)
│   ├── QuestSharing_Rewards.toc # Addon metadata; lists this tool's files and depends on the core
│   └── Rewards.lua # A local, on-demand catalogue of quest reward equipment. QuestieDB owns reward links and quest restrictions;
├── QuestSharing_Sharing/ # Tool addon "Quest Sharing: Quest sharing & party window" (## Dependencies: QuestSharing)
│   ├── Adventure.lua # Player-triggered quest invitations: a direct chat question, plus an optional role-play editor.
│   ├── Friends.lua # Friends.lua (BETA): add the people you group with to your friends list.
│   ├── Marker.lua # Marker.lua: showing each other where you are.
│   ├── Menu.lua # Menu.lua: the small menu a right click on a quest in the Party quests window opens.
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
│   ├── test_classic_style.py # Classic WoW menu look: every addon window is opaque stone inside the gold dialog border, buttons use the red p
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
│   ├── test_item_level.py # Item levels of other players (inspect nearby, Quest Sharing users answer) and the party finder filters.
│   ├── test_items.py # Quest items you can use: a tracker icon and a key for the item of your nearest quest.   python tests/test_item
│   ├── test_lfg_invite.py # Party finder: search with one click, invite solo players listed with a wanted role.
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
│   ├── test_questmap.py # How-to quest text, plus guards that retired quest symbols cannot return to either map.
│   ├── test_questsharing.py # Tests of the real addon files, run in Lua 5.1 against a mock of the WoW API, for both the modern
│   ├── test_quick.py # The quick chat wheel: key, wheel, placeholders, channels, editing, key binding.
│   ├── test_ringtest.py # The ring test (/qs quick test): every slot of every ring is run and checked against what the game really did -
│   ├── test_saved_lists.py # Saved QuestieDB ID lists (QuestSharingCache): a new session reads only the IDs a full scan kept, with the same
│   ├── test_settings.py # Everything on by default, and the settings window.     python tests/test_settings.py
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

## Flowchart

### Install package coverage (v0.4.46)
```mermaid
flowchart LR
    Builder[build_release.py: addon_dirs / plan] --> Zip[Core + all 17 tool folders]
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
    AddOns[Game AddOns list: player ticks tools] --> Core[QuestSharing core: Core, Modules, Settings, Diagnostics, MinimapButton, Questie, EquipmentUI, shared data]
    Core -->|sets global QuestSharingNS| NS((ns table))
    Core -->|Dependencies: QuestSharing| Tools[17 QuestSharing_Tool addons]
    Tools -->|local ADDON, ns = QuestSharing, QuestSharingNS| NS
    Tools -->|ns.inModule id marks tool loaded| Reg[ns.moduleOn / moduleState]
    Reg --> Gate[Gates: /qs commands, Settings rows and buttons, minimap shortcuts, Bindings.xml, Diagnostics lines]
    Core --> DB[(QuestSharingDB saved variables: core only)]
    Tools -->|ns.whenLoaded| DB
    Core -.->|optional tool-to-tool links guarded with if ns.x| Tools
```

```mermaid
flowchart LR
    Menu[companion/menu.py: Start / Stop / Diagnostic / Copy diagnostic / Tuning] --> Session[navigate.py: Session]
    Menu --> Tune[tuning.py: T sliders <-> navigation_tuning.json]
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
    Session --> Feedback[Menu status / next-turn feedback / Copy diagnostics]
```

```mermaid
flowchart LR
    Guidance[SPF Guidance.waypoints + JourneyState] --> Cursor[BetaPath.lua: one-yard bend cursor]
    Cursor --> Telemetry[BetaTelemetry.lua]
    Probes[BetaAvoidance.lua: public WalkPath left/right + water cost comparisons] --> Telemetry
    NPCs[BetaThreat.lua: hostile NPC observations] --> MobMap[BetaMobPath.lua: fixed offset corridor]
    Cursor --> MobMap
    MobMap --> Telemetry
    NPCs --> Telemetry
    Position[UnitPosition + GetPlayerFacing] --> Telemetry
    CombatSetting[Core.lua betaStopInCombat; Settings.lua checkbox] --> Telemetry
    Telemetry --> Strip[Opt-in pixel strip: live direction / distance / progress]
    Strip --> Win[companion/navigate.py: focused WoW snapshot]
    Win --> Decode[companion/telemetry.py: marker search + CRC16]
    Decode --> Win
    Win --> Input[Windows SendInput: W/A/D; S only during opt-in recovery]
    Input --> Position
```

```mermaid
flowchart LR
    CoreSettings[Core.lua: betaWaypointNavigation] --> Beta[BetaNavigation.lua]
    SettingsBeta[Settings.lua: Beta] --> CoreSettings
    NativePin[C_Map.GetUserWaypoint] --> Beta
    Beta --> SPF[SPF API NavigateRoute: walking]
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
    Core --> BagTools[BagTools.lua: Space bookmarks, sell grays at vendor, arrange bags: packed or rows per group, merge stacks]
    Bags[Bags.lua: ns.bagEachSlot, bagItemFor] --> BagTools
    Core --> ChatLock[ChatLock.lua: closes the chat box in combat]
    Core --> Aggro[Aggro.lua: aggroPlates, plain threat % number over each enemy nameplate in a fight; A.status() diagnosis]
    Aggro -->|ns.getCVar/ns.setCVar, ns.markerFor| Highlight[Highlight.lua]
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
    DungeonQuests --> JournalRender[tools/render_journal.py: dev-only PNG preview of the Dungeon Journal pages from the real Lua frame tree; client art via wago.tools by FileDataID, cached in /tmp; output context/renders/*.png]
    Planner -->|Follow button only| Path[QuestPlannerPath.lua: optional SPF Follow bridge]
    Path --> SPF[Optional ShortestPathForever.API: Navigate only, never used for planning]
    Path -. unsupported or missing .-> Planner
    Share --> API[WoW APIs via Compat.lua]
    Sync --> API
    Settings[Settings.lua: sidebar categories + search box] --> Tools[Extra tools: utility cards]
    Settings --> Search[ns.settingsResults: matches across all tabs, grouped Page > Section]
    Settings --> Browser[Browser DB: lookup cards]
    Tools --> Fishing[Fishing.lua: water notes]
    Tools --> Cleanup[QuestCleanup.lua: review leftovers on demand]
    Core --> Cleanup
    Cleanup --> Q
    Cleanup --> Compat
    Cleanup --> BagAPI[Carried bags and explicit cursor item deletion]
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
    Browser --> Rewards[Rewards.lua: reward browser; R.markGiver = Mark quest giver waypoint]
    Rewards --> Waypoint
    OptionalUI[OptionalUI.lua] --> Equipment[EquipmentUI.lua: shared WoW-style journal; equipment tabs Rare+ only]
    Equipment --> NativeJournalArt[Built-in dialog, QuestBG, Quickslot2 and red button textures]
    Equipment --> Parchment[Scoped dark-ink scrollable detail pages]
    Equipment --> Rewards
    Equipment --> Loot
    Rewards --> Group[EquipmentUI.groupItems: filter first, one row per name]
    Loot --> Group
    Group --> Inline[Single inline detail pane: every matching source and version]
    Equipment --> StatAPI[WoW GetItemStats: lazy link cache, invalidated on item events]
    Tools --> Ranks[SpellRanks.lua: opt-in action-bar rank updates]
    Core --> Ranks
    Ranks --> SpellBook[WoW learned player spell book]
    Ranks --> ActionSlots[WoW normal action slots, out of combat and cursor clear]
    Settings --> ZoneLevels[ZoneLevels.lua: zone questing ranges]
    Core --> ZoneLevels
    Settings --> QuestAutomation[QuestAutomation.lua: optional event-driven quest actions]
    Core --> QuestAutomation
    QuestAutomation --> QuestAPI[WoW GOSSIP_SHOW / QUEST_GREETING selection then QUEST_DETAIL / QUEST_PROGRESS / QUEST_COMPLETE]
    ZoneLevels --> NativeMap[C_Map level ranges, zone bounds and hover info]
    ZoneLevels --> ZoneGuides[Local UI-map guides and labelled known-quest spans; fallback only]
    ZoneLevels --> MapLabels[Own click-through map labels and panel]
    OptionalUI --> Fishing
    OptionalUI --> Rewards
    Fishing --> Waters[(QuestSharingDB.fishingWaters)]
    Atlas[Optional AnglerAtlas] --> Fishing
    Rewards --> Q
    ItemSources --> Q
    VendorMap --> DataWork
    VendorMap --> Q
    VendorMap --> ExistingMap[WorldMapFrame and C_Map]
    VendorMap --> Waypoint[Compat.lua: user waypoint]
    Rewards --> Items[WoW item info and comparison tooltips]
    Browser --> Loot[Loot.lua: instance drop search]
    Browser --> DungeonQuests[DungeonQuests.lua: dungeon quest catalogue, kept for the session; D.purge via DataWork.purge]
    Settings --> DataWork
    DungeonQuests --> Equipment
    DungeonQuests --> Q
    DungeonQuests --> Loot
    DungeonQuests --> QuestXP[QuestieDB QuestXP support: base experience]
    DungeonQuests --> RewardLinks[QuestieDB Item.questRewards: first-hover reward index]
    DungeonQuests --> DataWork
    DungeonQuests --> Menu[Menu.lua: quest and pickup actions]
    DungeonQuests --> Route[DungeonRoute.lua: get-them-all route; TAXIMAP_OPENED learns flight paths]
    Route --> TravelData[TravelData.lua: flight towns, boat/zeppelin/tram stops + ride seconds, dungeon entrances]
    Loot --> AtlasLoot[Optional AtlasLoot encounter tables]
    Loot --> Q
    Loot --> Items
    Loot --> Location[WoW GetInstanceInfo and localized subzone names]
    Loot --> Rewards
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
    Ping[Ping.lua: ping key] --> KeyHelp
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
    DQ[DungeonQuests.lua: shell, D.summaries / D.openDungeon / D.home / D.openBoss / D.openQuest / D.questsForNpc, applyView; window.filterBar one row + window.filterPanel popover, hidden on home] --> Home[DungeonHomeUI.lua: H.build/H.refresh, only home search + clear button, crest filters, 2-col grid H.cardWidth ~488px, card hover tooltip with lore]
    DQ --> Header[dungeon view: < Dungeons, LFG icon, name, LV, entrance pin, muted lore line, T.tab Map/Bosses/Quests/Route]
    LoreGen[tools/build_dungeon_lore.py: wago.tools retail DB2 CSVs, cached /tmp/ejdata, + D.names] -->|generates offline| Lore[DungeonLore.lua: ns.dungeonLore L.dungeons by area, L.bosses by L.norm name; L.dungeon / L.boss]
    Home --> Lore
    Header --> Lore
    Bosses --> Lore
    Bosses -->|B.neededFor: D.questsForNpc npcID, view.area; click -> D.openQuest| DQ
    Header --> Content[window.content 1000x560 at TOPLEFT 16,-140; modulePage builds each page lazily, safely via xpcall]
    Content --> QuestsPage[questsPage: DungeonQuests list + renderPanel, items 3 columns, More details fit rule]
    Content --> Bosses[DungeonBossesUI.lua: boss rows + loot rows; right panel description, Abilities, Needed for, facts]
    Content --> MapPage[DungeonMapUI.lua: floors, tiles, zoom, entrance pin]
    Content --> RoutePage[DungeonRouteUI.lua: route steps via D.routePlan / D.routeStepText / D.minutes / D.pinPlace]
    Home --> Theme[JournalTheme.lua: T.C palette, panel/parchment/button/tab/pill/crest/badge/tick/round, T.cardArt, T.lfgIcon, T.glow/classIcon/dungeonIcon/chainIcon, T.hasFile]
    Header --> Theme
    Bosses --> Theme
    QuestsPage --> Theme
    QuestsPage --> Items[JournalItems.lua: I.button / I.attach item tooltips, compare, chat link, dress-up, Drops from boss line]
    Bosses --> Items
    Items -->|click item a boss here drops: setOpener| DQ
    QuestsPage -->|Plan route| RoutePage
    QuestsPage -->|Share button: shareLine, repaint on GROUP_ROSTER_UPDATE / QUEST_LOG_UPDATE| Game[WoW quest share]
    Bosses -->|L.bossesOf name, done, area| Loot[Loot.lua: AtlasLoot encounter tables, else QuestieDB scan in background + bossWaiters; officialRows: official list = only rows, drops attach items]
    BossGen[tools/build_boss_data.py: DungeonEncounter 1.60.1.70959 + Wowhead classic pages / Forever suggestions, cached /tmp/bossdata] -->|generates offline| BossData[DungeonBossData.lua: ns.dungeonBossData B.bosses by area, B.list]
    Loot --> BossData
    Bosses -->|B.portrait: ejFile, by-name EJ art classic areas only, displayID, else R.displayFor / R.request, else skull| Resolver[BossPortraitResolver.lua: hidden PlayerModel SetCreature -> GetDisplayInfo, FIFO max 12, paused in combat / loading]
    Resolver --> BossCache[(QuestSharingDB.bossDisplays npcID -> displayID; /qs bossdump)]
    MapPage --> CMap[C_Map map group + art layers, else WorldMap folder tiles; local CLASSIC table of 19 dungeons]
    RoutePage --> Route[DungeonRoute.lua]
```

Shared classic menu look (2026-11-17): every window and panel draws through `Style.lua`.
```mermaid
flowchart TD
    Style[Style.lua] --> Frame[S.frame / S.window: opaque S.stone inside UI-DialogBox-Border; dialog 32px + title plate, hud 16px]
    Style --> Button[S.button: plain-texture UI-Panel-Button Up/Down/Highlight art, gold label, white on hover]
    Style --> Panel[S.panel = S.stone + S.rim; S.inset = recessed black box + bronze rim]
    Frame --> Windows[Settings, OptionalUI U.window journal/fishing/cleanup/adventure, Diagnostics report, Panel, Menu, QuestPlanner guide, Fishing overview]
    Panel --> Overlays[VendorMap search, ZoneLevels panel/labels, QuestGuidance legend, U.box / Settings edit boxes]
    Button --> Journal[EquipmentUI E.button / E.listButton reuse S.button art]
```

## Sequence diagrams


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
    participant Units as BetaThreat.lua
    participant Map as BetaMobPath.lua
    participant Wire as BetaTelemetry.lua
    participant Controller
    participant AI as Local Scout
    Units->>Wire: Hostile NPC observation/encounter token
    Map->>Wire: Checked entry/parallel/rejoin targets + stage/plan
    Wire->>Controller: v4 pixels (check only when hostile nameplates seen; re-check after 8 yd progress)
    Controller->>Controller: Release keys; wait for 2 fresh at-rest packets
    Controller->>AI: Capture with the at-rest pose
    AI-->>Controller: Relative enemy scores + terrain estimates
    alt Stale / slow / error / capture failure
        Controller->>Controller: Skip check; keep yellow route (soft)
    else Confident forward hazard, no checked side
        Controller->>Controller: Hard stop (Recovery.hard_stop)
    else Center gap or marginal improvement
        Controller->>Controller: Keep yellow route; accept possible engagement
    else Clearly better small checked side
        Controller->>Controller: Follow fixed lane, <=2.75yd cross-track
        Controller->>Controller: Explicit rejoin, preserve original destination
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
    participant User
    participant Lua as BetaTelemetry.lua
    participant Win as navigate.py
    participant Game as Windows / WoW
    User->>Lua: Enable route + controller strip
    Lua->>Lua: Read measured own SPF leg and full waypoints
    Lua->>Lua: BetaPath selects strict bend; read position and facing
    Lua->>Lua: Apply optional combat stop and required other blocks
    Lua-->>Win: 10 Hz palette pixels with sequence and CRC16
    Win->>Win: Capture top-left 1024x192, locate/cache marker and validate CRC
    User->>Win: Start countdown then refocus (or optional shortcut)
    Win->>Win: Require two live packets and valid guidance
    Win->>Game: Hold/release forward and turn keys
    Game-->>Lua: Updated position/facing
    User->>Win: Stop/Escape/close, or focus/data/progress lost
    Win->>Game: Release owned keys and disarm
```

```mermaid
sequenceDiagram
    participant Player
    participant Beta as BetaNavigation.lua
    participant SPF as ShortestPathForever.API
    Player->>Beta: Enable Settings > Beta and set waypoint
    Beta->>Beta: Validate pin; wait through combat/loading
    Beta->>SPF: NavigateRoute(QuestSharingBetaWaypoint, stop, walking)
    SPF-->>Player: Walking route and direction arrow
    Beta->>SPF: Read Ended / JourneyState every 0.5 seconds
    Player->>Beta: Change/clear pin or disable
    Beta->>SPF: Cancel only Beta owner; submit changed pin if enabled
```
```mermaid
sequenceDiagram
    participant Player
    participant MB as MinimapButton.lua: QuestSharingFinderButton / key QUESTSHARING_LFGSCAN
    participant L as LFGInvite.lua: ns.lfgInvite
    participant API as C_LFGList
    participant IL as ItemLevel.lua
    participant Them as Listed player's Quest Sharing
    Player->>MB: left click -> LFGFinderUI.lua picker; Find (hardware event)
    MB->>L: scan()
    L->>API: HasActiveEntryInfo / GetActiveEntryInfo().activityIDs (not listed -> stop)
    L->>L: freeSpots() (leader/solo, < 5 incl. pending invites)
    L->>API: Search(categoryID of my 1st activity, 0, 0, nil, false, nil, my activityIDs)
    API-->>L: LFG_LIST_SEARCH_RESULTS_RECEIVED
    L->>API: GetFilteredSearchResults / GetSearchResultInfo / GetSearchResultPlayerInfo(id,1)
    L->>L: matches(): shares one of my activityIDs, numMembers==1, lfgRoles in lfgHealer/lfgTank/lfgDps + class not in lfgClassOff, sorted level desc, level in lfgMinLevel..lfgMaxLevel, not invited/skipped < 300 s
    L->>IL: ItemLevel.lua known(name)
    alt unknown and lfgMinIlvl > 0 and lfgAskIlvl
        IL->>Them: QSILVL "Q" whisper (+ "Q:name" to party)
        Them-->>IL: "M:33" / "S:name:33:age" (or nothing within 2 s -> lfgUnknown)
    end
    L->>Player: C.invite(name) or skip + chat line "(healer, ilvl 33)"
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
    participant User
    participant D as DungeonQuests.lua
    participant Work as DataWork.lua
    participant Q as Questie.lua / QuestieDB
    participant Menu as Menu.lua
    participant Game as Compat.lua waypoint
    User->>D: Open Dungeon quests / qs dungeons
    D->>Work: Start visible-only cooperative scan (8ms foreground budget per 100ms)
    Work->>Q: Quest categories, restrictions and source locations
    Q-->>Work: Records, prerequisites and explicit follow-ups
    Work->>D: Associate dungeons, outdoor chains and bidirectional chain links; ready catalogue
    User->>D: Select dungeon, faction, class and level
    D->>D: Show independent chain status, task type and pickup/turn-in lines
    User->>D: Hover quest
    D->>Q: Read QuestXP base row; cached pickup and turn-in sources
    D->>Work: First hover only: enumerate item reward links in small slices
    Work-->>D: Per-quest reward item IDs
    D-->>User: Refresh active tooltip with XP and all known item rewards
    User->>D: Right-click quest
    D->>Menu: Usual actions plus two pickup actions
    User->>Menu: Show pickup on map
    Menu->>D: Resolve mapped pickup source
    D->>Game: Native waypoint when coordinates supported
    D-->>User: Pickup coordinates; open map manually with M
    Game->>D: QUEST_LOG_UPDATE (debounced 0.2 s) -> D.refresh(true)
    alt Our menu open (menu.entry == menuEntry) and its quest still listed with same log membership
        D->>D: Keep menu, copy index/complete/title from C.findEntry into menuEntry
    else Quest left results or was abandoned/accepted
        D->>Menu: closeQuestMenu()
    end
    Note over D,Menu: D.refresh() without argument (filters, search, buttons), D.go, f.suspend, D.scan still close the menu. Other windows' menus untouched
    Note over Work: Combat and close/Esc/tab switch pause the scan (reopen resumes); master disable and Refresh data cancel it
```
### Dungeon Journal: home -> dungeon page -> tabs (2026-11-20)
```mermaid
sequenceDiagram
    participant User
    participant D as DungeonQuests.lua shell
    participant H as DungeonHomeUI.lua
    participant P as Page module (Bosses / Map / Route)
    participant L as Loot.lua
    User->>D: Open Dungeon quests (filters.dungeon = 0)
    D->>H: first time: H.build(homeView, 1000, 636, onOpen, {completed, inLog, search})
    D->>H: H.refresh(D.summaries()) on every list render (so also when the scan finishes); hide boxes anchored to H._frame().bar
    User->>H: Click a card
    H->>D: onOpen(area) -> D.openDungeon(area, "quests")
    D->>D: applyView: header (name, LV from summaryOf, T.lfgIcon), tabs SetSelected, questsPage shown
    User->>D: Click tab Map / Bosses / Route
    D->>P: modulePage(key): build(page, 1000, 560) once, then show(area, name); old tab hide()
    P->>L: Bosses only: L.bossesOf(name, done, area)
    L-->>P: list now (AtlasLoot) or done(list, source, reason) after the background scan
    User->>D: Click a reward/drop item (JournalItems opener)
    D->>D: D.dropSource(id) -> boss of this dungeon? else pendingOpen while boss list LOADING (cleared on quest/tab change, item leave)
    D->>P: D.openBoss(boss): openDungeon(area,"bosses") then B.select(boss) (view.want kept only while loading)
    User->>P: Bosses: click a "Needed for" quest
    P->>D: D.openQuest(id): in list? else All quests (filters reset, keep dungeon); still loading -> wantQuest, opens after the scan
    D->>D: openDungeon(area,"quests"), select the quest on its page
    User->>D: Plan route (Quests page) -> D.openDungeon(area,"route")
    User->>D: < Dungeons -> D.home(): hide module, levelError cleared, home view again
```

### Forever boss portraits: in-game display resolver (2026-11-21, BossPortraitResolver.lua)
```mermaid
sequenceDiagram
    participant UI as DungeonBossesUI.lua B.portrait
    participant R as BossPortraitResolver.lua
    participant M as hidden PlayerModel (1x1, alpha 0, UIParent, lazy)
    participant DB as QuestSharingDB.bossDisplays
    UI->>UI: no ejFile, no by-name EJ art (area < 16000 only), no boss.displayID
    UI->>R: R.displayFor(npcID)
    R->>DB: bossDisplays[npcID]
    alt cached
        R-->>UI: displayID -> staged display portrait
    else unknown
        UI->>R: ask(): R.request(npcID, done) once per page (view.asked), shows the muted skull
        R->>R: FIFO queue (max 12), one lookup at a time; pump() skips while InCombatLockdown or loading
        R->>M: c.before = GetDisplayInfo(); ClearModel(); SetCreature(npcID)
        alt OnModelLoaded (c.loaded) or 0.2 s timer read, up to 5 tries
            M-->>R: GetDisplayInfo() > 0 (equal to previous / before only after OnModelLoaded)
            R->>DB: bossDisplays[npcID] = displayID
            R-->>UI: done(displayID): same view.token -> repaintNpc(row + header)
        else 5 tries without a value
            R->>R: failed[npcID] = true (this session; skull stays)
        end
    end
    Note over R,M: PLAYER_REGEN_DISABLED / PLAYER_LEAVING_WORLD: interrupt(), active lookup back to the queue front; PLAYER_REGEN_ENABLED / PLAYER_ENTERING_WORLD: pump()
    Note over UI,R: B.show of another area and B.hide call R.clear() (queued lookups + callbacks dropped)
    Note over R: /qs bossdump prints sorted npcID=displayID lines + session misses
```

```mermaid
sequenceDiagram
    participant User
    participant D as DungeonQuests.lua
    participant R as DungeonRoute.lua
    participant T as TravelData.lua
    participant Game as WoW client
    User->>D: Choose dungeon, click "Plan route to get them all"
    D->>D: routeTargets: open + takeable quests, talk-only lead-ins (with unlocks), "do first", later
    D->>R: plan(targets, {start = player pos, finish = entrance, assumeAllFlights})
    R->>Game: GetWorldPosFromMapPos (yards), GetBindLocation, hearthstone count/cooldown
    R->>T: towns (known flights per ns.db.knownFlights), docks + routes
    R->>R: Dijkstra legs (walk, fly, boat/zeppelin/tram) per stop; nearest-eligible order; or-opt + 2-opt; hearth on best leg
    R-->>D: steps (grouped by NPC), totalSeconds, unknown, notes
    D-->>User: Read-only route window; click a step = native waypoint
    Game-->>R: TAXIMAP_OPENED -> learnFlights() saves known nodes
```

```mermaid
sequenceDiagram
    participant Player
    participant Tool as QuestCleanup.lua
    participant Quest as Compat.lua + Questie.lua
    participant Bags as WoW bag/cursor APIs
    Player->>Tool: Extra tools Review items or /qs cleanup
    Tool->>Quest: Snapshot all current quests and required/source/special items
    Tool->>Bags: Read carried bag stacks and native quest flags
    Tool->>Quest: Check item class, startQuest, relatedQuests
    Tool-->>Player: Possible leftovers, count and bag slot
    Player->>Tool: Review stack, then Delete stack
    Tool->>Quest: Recheck current quest requirements
    Tool->>Bags: Recheck same slot, item, link, count and empty readable cursor
    Tool->>Bags: Pick up reviewed stack; verify cursor identity
    Tool->>Quest: Recheck after synchronous pickup callbacks
    Tool->>Bags: Verify cursor again; DeleteCursorItem
    Tool-->>Player: Rescan or explain client refusal
    Note over Tool: Bag/quest/combat events invalidate review; no background scans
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
    participant User
    participant Map as Existing world map
    participant Levels as ZoneLevels.lua
    participant Data as C_Map
    User->>Map: Open or navigate map normally
    Levels->>Map: Read shown map, canvas and normalized cursor
    Levels->>Data: Read outdoor zone levels and child-zone rectangles
    alt Native range missing, zero or invalid
        Levels->>Levels: Use verified UI-map guide or labelled known-quest span; cities/sanctuary have role labels
        Note over Levels: Do not cache fallback; unknown future areas remain unknown
    else Valid native range
        Levels->>Levels: Cache native range; prefer over guide
    end
    Levels->>Map: Draw own click-through range badges and information panel
    Note over Levels,Map: Never opens, navigates or refreshes Blizzard map/pins
    User->>Map: Hover or view another zone
    Levels->>Data: Read hovered zone and its range
    Levels->>Map: Update own text only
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
    Core->>Saved: Once-only zoneLevels opt-in migration, then preserve later choices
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
    participant Fishing as Fishing.lua
    participant Saved as QuestSharingDB.fishingWaters
    participant Map as World map canvas
    User->>Map: Open map with M, Alt-click water
    Map->>Fishing: OnMouseDown with normalized coordinates
    Fishing->>User: Water editor with selected coordinates
    User->>Fishing: Save name, skill, fish and notes
    Fishing->>Saved: Validate and store WaterNote
    Fishing->>Map: Draw own overlay frames for this map
    Note over Fishing,Map: Never opens or redraws Blizzard's map
```

```mermaid
sequenceDiagram
    participant User
    participant Rewards as Rewards.lua
    participant Items as QuestieDB ItemDB
    participant Q as Questie.lua
    participant Game as WoW item APIs
    User->>Rewards: Open shared EquipmentUI quest tab
    Rewards->>Items: GetAllIds; read 100 items per timer batch
    Items-->>Rewards: Equipment and questRewards links
    Rewards->>Q: Read quest level, class/race masks and starter
    Rewards->>Game: Get item details for eligible rewards
    Rewards->>Rewards: Group filtered equipment by name; collect every eligible quest route
    Rewards->>User: Paginated unique equipment names
    Game-->>Rewards: GET_ITEM_INFO_RECEIVED
    Rewards->>User: Debounced refresh of cached item details
    User->>Rewards: Hover item / click quest
    Rewards->>Game: Item and equipped comparison tooltip
    Rewards->>User: All matching quest starters/prerequisites inline; map directions use first route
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
    participant Loot as Loot.lua
    participant Atlas as AtlasLoot ItemDB
    participant Questie as Questie.lua
    participant Game as WoW item APIs
    User->>Loot: Open instance drops
    Loot->>Game: Read current party-instance ID, name and subzone
    Loot->>Atlas: Read installed Classic/Forever dungeon tables; reject raids/world bosses
    alt Compatible AtlasLoot data available
        Atlas-->>Loot: Instances, encounters, difficulties and item IDs
    else No compatible encounter catalogue
        Loot->>Questie: Enumerate item drops from instance NPC/object spawns
        Note over Loot,Questie: Label coverage as partial
    end
    Loot->>Loot: Index up to 100 rows per timer batch
    Loot->>Loot: After indexing, select recognized current dungeon and reveal its navigation page
    Note over User,Loot: Manual location/search changes cancel pending focus; later refreshes preserve browsing
    Loot->>Game: Load up to 10 item details per timer batch (Rewards.itemInfo)
    User->>Loot: Filter dungeon, encounter or item/boss text; shared type/slot/level filters
    Loot->>Loot: Require recognized equipment slot and native quality 3+; hide unknown items
    Loot->>Loot: Group filtered names; combine each supplier's difficulty labels
    Loot->>User: One equipment row per name; all suppliers and versions inline
    Game-->>Loot: GET_ITEM_INFO_RECEIVED
    Loot->>User: Debounced equipment classification and name refresh
```

```mermaid
sequenceDiagram
    participant User
    participant E as EquipmentUI.lua
    participant Page as Rewards.lua / Loot.lua
    User->>E: Open quest or dungeon tab
    E->>Page: Hide old page and suspend pending work
    E->>Page: Show selected child in same host
    User->>E: Apply type, slot, inclusive level range or up to three stat minimums
    User->>E: Search dropdown choices / type live query / scroll results
    E->>Page: Debounced search or direct filter selection; keep quality 3+
    Page->>E: matches native item metadata
    E->>E: Read cached native stat table only for active conditions; require all minimums
    Page->>E: groupItems(filtered sources) by normalized name
    E->>Page: Sort unique equipment; preserve selected name if visible
    User->>Page: Select item card
    Page->>E: Update inline route/source pane
    User->>E: Close explorer
    E->>Page: Cancel unfinished timers and hide child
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
    participant Win as DungeonQuests / Rewards / Loot / VendorMap / TrainerIndex / QuestPlanner
    participant W as DataWork.lua
    participant Disk as QuestSharingCache (SavedVariables)
    participant Q as Questie.lua -> QuestieDB
    Win->>W: saved(name, scope)
    W->>Disk: stamp == build + addon/Questie/QuestieDB versions? (once per session; mismatch wipes)
    alt saved list
        W-->>Win: ID list
        Win->>Q: read only those records
    else none / Refresh data
        Win->>Q: ids(kind) full enumeration + reads
        Win->>W: save(name, scope, kept IDs)
    end
    Note over Win: hide pauses the scan; reopen continues; Purge (W.purge) frees memory and sets QuestSharingCache=nil
```

## Class diagram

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
    class BetaPath { +target() +reset() }
    class BetaTelemetry { +packet() +settingChanged() }
    BetaTelemetry --> BetaPath : full-walk cursor
    class Frame { +sequence +flags +error +distance +protocol +context +route_token +enemy_token +mob_plan +cross_track +mob_polar_targets }
    class Scout { +request() +poll() +cancel() +generation }
    class Assessment { +camera_forward +sides +enemy +jumpable +clear() +enemy_risk() }
    Scout --> Assessment : strict local JSON
    class Lane { +side +plan +route +stage +target() }
    class Choice { +side +reason }
    Lane --> Frame : source-probed targets
    Choice --> Assessment : estimated exposure
    class Recovery { +phase +attempts +vision_mode +jump_enabled +provide_scene() +start() +step() +cancel() +reset() }
    Recovery --> Assessment : estimates plus mapped candidate bits
    class Controller { +step() +stop() +armed +unstuck_enabled +pulse_until +observe_until +pulse_keys }
    Controller --> Recovery : opt-in after two seconds without position progress
    class Windows { +read() +apply() +hotkeys() +window() }
    BetaTelemetry --> Frame : encoded pixels
    class Image { +width +height +bgra }
    Windows --> Image : atomic GDI capture
    Image --> Frame : telemetry.locate_strip
    Controller --> Frame : consumes
    Windows --> Controller : live feedback
```

```mermaid
classDiagram
    class BetaNavigation {
        settingChanged()
        retry()
        status()
    }
    class NativeWaypoint {
        uiMapID
        position
    }
    class SPFStop {
        map
        x
        y
        title
    }
    BetaNavigation --> NativeWaypoint : validates
    BetaNavigation --> SPFStop : submits walking journey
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
        zoneLevels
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
    class CleanupStack {
        bag
        slot
        id
        count
        link
        name
        quest
    }
    Namespace --> CleanupStack : questCleanup results and pending review, session only
    class Settings {
        debug_default_true
        diagnosticsDefaultMigrated
        dbVersion
        betaStopInCombat
        betaVisionProbes
        enabled
        bagMarks
        fishingMap
        autoSpellRanks
        zoneLevels
        autoAcceptQuests
        autoCompleteQuests
        questPlanner
        zoneLevelsOptInMigrated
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
