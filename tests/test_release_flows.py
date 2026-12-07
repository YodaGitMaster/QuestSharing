"""Exercise installed ZIP bytes and addon load order, rather than the full source tree."""
import pathlib
import sys
import tempfile
import zipfile
from contextlib import contextmanager

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))
import build_release
import harness
from test_bagtools import WORLD
from test_vendor_map import SETUP, pins, suggestions, type_query


@contextmanager
def installed(style, pre="", saved=""):
    with tempfile.TemporaryDirectory() as directory:
        root = pathlib.Path(directory)
        _, archive, _, _, _ = build_release.build(out=root / "dist", policy=False)
        with zipfile.ZipFile(archive) as package:
            package.extractall(root / "AddOns")
        original = harness.ROOT
        try:
            harness.ROOT = root / "AddOns"
            g = harness.Game(style, pre, tools=[])
            g.run('QuestSharingDB = { near=false, panel=false, dbVersion=3, ' + saved + ' }')
            g.fire("ADDON_LOADED", "QuestSharing")
            tools = [a for a in harness.TOOL_ADDONS if (harness.ROOT / a).is_dir()]
            for addon in harness.load_order(tools)[1:]:
                g.load_addon(addon)
                g.fire("ADDON_LOADED", addon)
            g.fire("PLAYER_LOGIN")
            g.fire("PLAYER_ENTERING_WORLD")
            yield g
            assert g.eval("#(NS.db.errors or {})") == 0, "installed addon logged Lua errors"
        finally:
            harness.ROOT = original


def test_zip_preserves_every_tool_after_splitting(style):
    with installed(style) as g:
        missing = [m.addon for m in g.eval("NS.MODULES").values() if not g.eval("NS.moduleOn")(m.id)]
        assert missing == [], "tools lost from the install ZIP: " + ", ".join(missing)


def test_installed_map_search_has_suggestions_and_seller_results(style):
    with installed(style, SETUP, "vendorSearch=true") as g:
        assert g.eval("NS.vendorMap") is not None, "map search missing from installed ZIP"
        g.run("WorldMapFrame:Show(); NS.vendorMap.refresh()")
        g.advance(2)
        type_query(g, "general")
        row = next(r for r in suggestions(g) if r.suggestion.value == "General Goods")
        row.scripts.OnClick(row)
        g.advance(3)
        assert sorted(p.result.vendor.id for p in pins(g)) == [1, 1, 2]


def test_installed_autosell_preserves_saved_opt_in_and_item_protections(style):
    with installed(style, WORLD, "autoSellGray=true, bookmarks={ [5]=true }") as g:
        assert g.eval("NS.bagTools") is not None, "autosell missing from installed ZIP"
        g.fire("MERCHANT_SHOW")
        g.advance(3)
        assert list(g.eval("SOLD").values()) == [1], "keep bookmarks, quest items and items without a price"
        assert g.eval("NS.db.autoSellGray") is True


DIALOG = """
    ACTIONS = {}
    READY, CHOICES, COST = true, 0, 0
    function AcceptQuest() ACTIONS[#ACTIONS+1] = "accept" end
    function IsQuestCompletable() return READY end
    function CompleteQuest() ACTIONS[#ACTIONS+1] = "progress" end
    function GetNumQuestChoices() return CHOICES end
    function GetQuestMoneyToGet() return COST end
    function GetQuestReward(choice) ACTIONS[#ACTIONS+1] = "reward:" .. choice end
"""


def test_installed_quest_dialog_actions_preserve_saved_opt_ins(style):
    with installed(style, DIALOG, "autoAcceptQuests=true, autoCompleteQuests=true") as g:
        g.fire("QUEST_DETAIL")
        g.fire("QUEST_PROGRESS")
        g.fire("QUEST_COMPLETE")
        g.run("CHOICES=1")
        g.fire("QUEST_COMPLETE")
        assert list(g.eval("ACTIONS").values()) == ["accept", "progress", "reward:0", "reward:1"]


def test_installed_quest_dialogs_leave_decisions_and_disabled_actions_to_player(style):
    with installed(style, DIALOG, "autoCompleteQuests=true") as g:
        g.fire("QUEST_DETAIL")  # auto-accept is independently off
        for setup in ("CHOICES=2; COST=0", "CHOICES=0; COST=1"):
            g.run(setup)
            g.fire("QUEST_COMPLETE")
        g.run("READY=false")
        g.fire("QUEST_PROGRESS")
        g.run("NS.db.autoCompleteQuests=false; READY=true; CHOICES=0; COST=0")
        g.fire("QUEST_PROGRESS")
        g.fire("QUEST_COMPLETE")
        assert list(g.eval("ACTIONS").values()) == []


NPC_LISTS = DIALOG + """
    SELECTED_QUESTS = {}
    NPC_READY = true
    function OpenCompletedQuest(id)
        SELECTED_QUESTS[#SELECTED_QUESTS+1] = id
        FIRE("QUEST_PROGRESS")
        FIRE("QUEST_COMPLETE")
    end
    C_GossipInfo = {
        GetActiveQuests=function() return {
            {questID=111, isComplete=false}, {questID=222, isComplete=NPC_READY},
            {questID=333, isComplete=true}
        } end,
        SelectActiveQuest=OpenCompletedQuest
    }
    function GetNumActiveQuests() return 3 end
    function GetActiveTitle(i) return "Quest "..i, i==2 and NPC_READY or i==3 end
    function SelectActiveQuest(i) OpenCompletedQuest(i) end
    function GetNumGossipActiveQuests() return 3 end
    function GetGossipActiveQuests()
        return "Unfinished",10,false,false, "Ready",10,false,NPC_READY, "Also ready",10,false,true
    end
    function SelectGossipActiveQuest(i) OpenCompletedQuest(i) end
"""


def test_installed_turnin_starts_at_npc_list_and_uses_correct_id_or_index(style):
    for event, api, expected in (("GOSSIP_SHOW", "modern", 222),
                                 ("GOSSIP_SHOW", "legacy", 2),
                                 ("QUEST_GREETING", "greeting", 2)):
        with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
            if api == "legacy":
                g.run("C_GossipInfo=nil")
            g.fire(event)
            assert list(g.eval("SELECTED_QUESTS").values()) == [expected], (event, api)
            assert list(g.eval("ACTIONS").values()) == ["progress", "reward:0"], (event, api)


def test_installed_npc_selection_keeps_reward_and_payment_decisions_manual(style):
    for setup in ("CHOICES=2", "COST=10"):
        with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
            g.run(setup)
            g.fire("GOSSIP_SHOW")
            assert list(g.eval("SELECTED_QUESTS").values()) == [222]
            assert list(g.eval("ACTIONS").values()) == ["progress"]


def test_installed_npc_selection_respects_disabled_combat_blocked_and_incomplete(style):
    for setup in ("NS.db.autoCompleteQuests=false", "NS.db.enabled=false",
                  "InCombatLockdown=function() return true end", "NS.blockedFeatures.questComplete=true",
                  "C_GossipInfo.GetActiveQuests=function() return {{questID=222,isComplete=false}} end; GetNumActiveQuests=function() return 0 end"):
        with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
            g.run(setup)
            g.fire("GOSSIP_SHOW")
            g.fire("QUEST_GREETING")
            assert list(g.eval("SELECTED_QUESTS").values()) == [], setup
            assert list(g.eval("ACTIONS").values()) == [], setup


def test_installed_npc_list_compatibility_and_bad_data(style):
    with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
        g.run('''
            C_GossipInfo=nil
            function GetGossipActiveQuests()
                return "Unfinished",10,nil,false,nil,nil, "Ready",10,nil,1,nil,nil,
                       "Also ready",10,nil,true,nil,nil
            end
        ''')
        g.fire("GOSSIP_SHOW")
        assert list(g.eval("SELECTED_QUESTS").values()) == [2], "six-field legacy tuples retain nils"
    for setup in (
        "C_GossipInfo.GetActiveQuests=function() error('not ready') end",
        "C_GossipInfo.GetActiveQuests=function() return nil end",
        "C_GossipInfo.GetActiveQuests=function() return {{questID='222',isComplete=true},{questID=222,isComplete=0},{isComplete=true}} end",
        "C_GossipInfo=nil; GetGossipActiveQuests=nil; GetActiveTitle=nil",
        "C_GossipInfo=nil; GetNumGossipActiveQuests=function() return 2 end; GetGossipActiveQuests=function() return 'wrong shape' end",
    ):
        with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
            g.run(setup)
            g.fire("GOSSIP_SHOW")
            assert list(g.eval("SELECTED_QUESTS").values()) == [], setup


def test_installed_npc_selects_next_ready_quest_on_next_list_event(style):
    with installed(style, NPC_LISTS, "autoCompleteQuests=true") as g:
        g.fire("GOSSIP_SHOW")
        g.run("NPC_READY=false")
        g.fire("GOSSIP_SHOW")
        assert list(g.eval("SELECTED_QUESTS").values()) == [222, 333]
        assert list(g.eval("ACTIONS").values()) == ["progress", "reward:0", "progress", "reward:0"]


def test_retired_features_are_absent_from_clean_install(style):
    saved = ("autoSortBags=true, fishingMap=true, fishingWaters={[1]={name='saved'}}, "
             "chatLock=true, aggroPlates=true, betaWaypointNavigation=true, betaControlTelemetry=true")
    with installed(style, WORLD, saved) as g:
        assert len(list(g.eval("NS.MODULES").values())) == 15
        for module in ("combat", "dungeons", "rewards", "beta", "professions", "actionBars"):
            assert g.eval(f"NS.moduleById.{module}") is None
        for api in ("aggro", "chatLock", "dungeonQuests", "loot", "rewards", "betaNavigation",
                    "betaTelemetry", "equipmentUI", "fishing", "bagTools.sort"):
            assert g.eval(f"NS.{api}") is None
        for cmd in ("sort on", "fishing on", "dungeonquests", "dungeons", "loot", "bossdump",
                    "rewards", "chatlock on", "aggro on", "actionbars"):
            g.run("PRINTED = {}")
            g.run(f'SlashCmdList.QUESTSHARING("{cmd}")')
            assert any("has been retired" in line for line in g.printed()), cmd
        assert g.eval("QuestSharingDungeonButton") is None
        assert g.eval("NS.questPlanner.open") is not None
        assert g.eval("NS.lfgInvite.scan") is not None
        for key in ("autoSortBags", "fishingMap", "chatLock", "aggroPlates", "betaWaypointNavigation",
                    "betaControlTelemetry"):
            assert g.eval("NS.settingPath")(key) == "Settings", key
        assert g.eval("NS.db.fishingMap") is None
        assert g.eval("NS.db.fishingWaters[1].name") == "saved"


def test_quest_ping_retirement_keeps_markers_and_other_ring_slots(style):
    pre = WORLD + """
        SetBinding("G", "CLICK QuestSharingPingButton:LeftButton")
        SetBinding("SHIFT-G", "CLICK QuestSharingPingButton:LeftButton")
        SetBinding("H", "QUESTSHARING_QUICKCHAT")
    """
    saved = """ping=true,
        quickItems={"@ping", {text="Keep me"}, {text="@ping attack", label="Ping"}},
        quickPages={{title="Custom", items={{text="@ping"}, {text="Keep me too"}}}}
    """
    with installed(style, pre, saved) as g:
        assert g.eval('NS.moduleOn("markers")') is True
        assert g.eval("QuestSharingPingButton") is None
        assert g.eval("NS.settingPath")("ping") == "Settings"
        assert g.eval('GetBindingAction("G")') == ""
        assert g.eval('GetBindingAction("SHIFT-G")') == ""
        assert g.eval('GetBindingAction("H")') == "QUESTSHARING_QUICKCHAT"
        assert g.eval("SAVED_BINDINGS") == 1
        for cmd in ("ping", "pingkey G", "pingobjects on"):
            g.run("PRINTED = {}")
            g.run(f'SlashCmdList.QUESTSHARING("{cmd}")')
            assert any("has been retired" in line for line in g.printed()), cmd
        g.run("""
            local pages = NS.quickPageList()
            assert(#pages[1].items == 1 and pages[1].items[1].text == "Keep me")
            assert(#pages[2].items == 1 and pages[2].items[1].text == "Keep me too")
            NS.quickAdd("@ping", "Ping", 1)
            NS.quickEdit(1, "@ping attack", 2)
            assert(#pages[1].items == 1 and pages[2].items[1].text == "Keep me too")
        """)


def test_chat_visibility_toggle_keeps_untoggled_windows_closed(style):
    pre = """
        ChatFrame1 = CreateFrame("Frame", "ChatFrame1", UIParent)
        function ChatFrame1:GetCenter() return 140, 155 end
        ChatFrame2 = CreateFrame("Frame", "ChatFrame2", UIParent)
        ChatFrame2:Hide()
        ChatFrame1Tab = CreateFrame("Frame", "ChatFrame1Tab", UIParent)
        ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        ChatFrame2.editBox = CreateFrame("EditBox", nil, UIParent)
        GeneralDockManager = CreateFrame("Frame", "GeneralDockManager", UIParent)
    """
    with installed(style, pre, "minimap=true") as g:
        g.advance(1)
        g.run("""
            local button = assert(QuestSharingChatEdgeButton)
            assert(button:IsShown() and button.point[2] == ChatFrame1 and button:GetText() == "<")
            button.scripts.OnClick(button)
            assert(button:IsShown() and button.point[2] == UIParent and button.point[3] == "BOTTOMLEFT")
            assert(button.point[5] == 155 and button:GetText() == ">")
            assert(NS.chatVisibility.isHidden())
            assert(not ChatFrame1:IsShown() and not ChatFrame1Tab:IsShown() and not GeneralDockManager:IsShown())
            assert(not ChatFrame1EditBox:IsShown() and not ChatFrame2.editBox:IsShown())
            ChatFrame1EditBox:Show()
            ChatFrame1EditBox.posthooks.OnShow[1](ChatFrame1EditBox)
            assert(not ChatFrame1EditBox:IsShown())
            SlashCmdList.QUESTSHARING("hidechat")
            assert(ChatFrame1:IsShown() and ChatFrame1Tab:IsShown() and GeneralDockManager:IsShown())
            assert(not ChatFrame2:IsShown())
            assert(not NS.chatVisibility.isHidden())
            assert(button:IsShown() and button.point[2] == ChatFrame1 and button:GetText() == "<")
            QuestSharingChatVisibilityButton.scripts.OnClick(QuestSharingChatVisibilityButton)
            button.scripts.OnClick(button)
            assert(ChatFrame1:IsShown() and not ChatFrame2:IsShown())
            for i, row in ipairs(NS.settingRows) do
                if row.tab == "chatVisibility" and row.kind == "action" then NS.settingsAction(i) end
            end
            assert(not ChatFrame1:IsShown())
            NS.setSetting("enabled", false)
            assert(ChatFrame1:IsShown() and not ChatFrame2:IsShown() and not button:IsShown())
            NS.setSetting("enabled", true)
            assert(button:IsShown() and button.point[2] == ChatFrame1)
        """)


def test_retired_bag_features_are_absent(style):
    with installed(style, WORLD, "bagMarks=true, bagBookmarks=true") as g:
        assert g.eval("NS.moduleById.cleanup") is None
        assert g.eval("NS.questCleanup") is None
        assert g.eval("NS.refreshBagMarks") is None
        assert g.eval("NS.bagTools.toggleBookmark") is None
        assert g.eval("NS.settingPath")("bagMarks") == "Settings"
        assert g.eval("NS.settingPath")("bagBookmarks") == "Settings"
        for cmd in ("bagmarks on", "bookmarks list", "cleanup"):
            g.run("PRINTED = {}")
            g.slash(cmd)
            assert any("has been retired" in line for line in g.printed()), cmd


def test_autosell_protects_questiedb_objective_ids_without_bag_marks(style):
    pre = WORLD + """
        QuestDB = {Get=function(id, key)
            if key == "objectives" then return {[3]={{5}}} end
        end}
    """
    with installed(style, pre, "autoSellGray=true") as g:
        g.fire("MERCHANT_SHOW")
        g.advance(3)
        assert list(g.eval("SOLD").values()) == [1]


def test_zone_level_overlay_absent_with_existing_opt_in(style):
    with installed(style, SETUP, "zoneLevels=true, travelMap=true, vendorSearch=true") as g:
        assert g.eval("NS.zoneLevels") is None
        assert g.eval("NS.settingPath")("zoneLevels") == "Settings"
        assert g.eval("NS.zoneSuggestions.open") is not None
        assert g.eval("NS.vendorMap.refresh") is not None
        assert g.eval("NS.travelMap") is not None
        g.run("PRINTED = {}")
        g.slash("map")
        assert not any("zone questing level ranges" in line.lower() for line in g.printed())


def test_party_quests_combat_preference_from_settings(style):
    with installed(style, WORLD, "panel=true, panelSolo=true") as g:
        g.advance(2)
        g.run('''
            assert(QuestSharingPanel:IsShown())
            IN_COMBAT=true
            FIRE("PLAYER_REGEN_DISABLED")
            assert(not QuestSharingPanel:IsShown())
            local setting
            for i, row in ipairs(NS.settingRows) do
                if row.label=="Keep the Party quests window open during combat" then setting=i end
            end
            NS.settingsClick(assert(setting))
            assert(QuestSharingPanel:IsShown() and not NS.db.panelCombat)
            FIRE("GROUP_ROSTER_UPDATE")
        ''')
        g.advance(2)
        g.run('''
            assert(QuestSharingPanel:IsShown())
            IN_COMBAT=false
            FIRE("PLAYER_REGEN_ENABLED")
            IN_COMBAT=true
            FIRE("PLAYER_REGEN_DISABLED")
            assert(QuestSharingPanel:IsShown())
        ''')


def test_restore_native_extra_bars_on_action_bar_retirement(style):
    setup = WORLD + """
        IN_COMBAT=true
        NATIVE_BARS={PROXY_SHOW_ACTIONBAR_2=true, PROXY_SHOW_ACTIONBAR_3=false}
        Settings={
            GetValue=function(key) return NATIVE_BARS[key] end,
            SetValue=function(key,value) assert(not IN_COMBAT); NATIVE_BARS[key]=value end,
        }
    """
    saved = "actionBarsEnabled=true, actionBar2Rows=2, actionBarsNativeVisibility={[2]=false,[3]=true}"
    with installed(style, setup, saved) as g:
        g.run('''
            assert(not NS.moduleOn("actionBars") and not NS.actionBars)
            assert(NS.db.actionBarsEnabled==nil and NS.db.actionBar2Rows==nil)
            assert(NS.db.actionBarsNativeVisibility and NATIVE_BARS.PROXY_SHOW_ACTIONBAR_2)
            IN_COMBAT=false
            FIRE("PLAYER_REGEN_ENABLED")
            assert(NATIVE_BARS.PROXY_SHOW_ACTIONBAR_2==false and NATIVE_BARS.PROXY_SHOW_ACTIONBAR_3==true)
            assert(not NS.db.actionBarsNativeVisibility)
        ''')



WAY_MAPS = """
    local maps = {
        [1413] = {mapID=1413, name="The Barrens", mapType=3},
        [9413] = {mapID=9413, name="The Barrens", mapType=3},
        [9999] = {mapID=9999, name="New Forever Zone", mapType=3},
    }
    function C_Map.GetMapChildrenInfo(root, mapType, recursive)
        assert(mapType==3 and recursive)
        if root ~= 946 then return {} end
        if DUPLICATE then return {maps[1413], maps[9413], maps[9999]} end
        return {maps[1413], maps[9999]}
    end
    function C_Map.GetMapInfo(id) return maps[id] end
    function C_Map.CanSetUserWaypointOnMap(id) return id ~= BLOCK_MAP end
"""


def test_waypoint_alias_pins_named_zones_and_preserves_pin_for_invalid_input(style):
    with installed(style, WAY_MAPS) as g:
        g.run('''
            assert(SLASH_QUESTSHARINGWAY1 == "/way")
            SlashCmdList.QUESTSHARINGWAY("The Barrens 49.0 94.9")
            assert(WAYPOINT.map == 1413 and WAYPOINT.x == .49 and math.abs(WAYPOINT.y - .949) < 1e-9)
            local previous = WAYPOINT
            for _, input in ipairs({"The Barrens 101 40", "The Barrens -1 40", "The Barrens 49.",
                "Imaginary Zone 40 50", "The Barrens 20 94..9"}) do
                SlashCmdList.QUESTSHARINGWAY(input)
                assert(WAYPOINT == previous, input)
            end
            BLOCK_MAP = 9999
            SlashCmdList.QUESTSHARINGWAY("New Forever Zone 40 50")
            assert(WAYPOINT == previous)
            BLOCK_MAP = nil
            DUPLICATE = true
            SlashCmdList.QUESTSHARINGWAY("The Barrens 40 50")
            assert(WAYPOINT == previous)
            SlashCmdList.QUESTSHARINGWAY("9413 0 100")
            assert(WAYPOINT.map == 9413 and WAYPOINT.x == 0 and WAYPOINT.y == 1)
        ''')
        g.slash("way NEW FOREVER ZONE 12.5 75")
        assert g.eval("WAYPOINT.map == 9999 and WAYPOINT.x == .125 and WAYPOINT.y == .75")


def test_waypoint_namespaced_command_preserves_another_addons_short_alias(style):
    pre = WAY_MAPS + '\nSLASH_OTHERWAY1 = "/way"'
    with installed(style, pre) as g:
        assert g.eval("SLASH_QUESTSHARINGWAY1") is None
        g.run("C_Map.GetMapChildrenInfo = nil")
        g.slash("way Barrens 49 94.9")
        assert g.eval("WAYPOINT.map == 1413")

if __name__ == "__main__":
    passed = failed = 0
    for name, test in list(globals().items()):
        if not name.startswith("test_") or not callable(test):
            continue
        for style in ("modern", "classic"):
            try:
                test(style)
                passed += 1
            except Exception as error:
                failed += 1
                print(f"FAIL {name} [{style}]: {error}")
    print(f"Release flows: {passed} passed, {failed} failed")
    sys.exit(bool(failed))
