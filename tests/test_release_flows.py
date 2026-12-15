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


def test_chat_picker_uses_channel_names_and_handles_empty_cycle(style):
    with installed(style, """
        TRADE_ID=2
        function GetChannelList() return TRADE_ID,"Trade",false end
    """) as g:
        g.run("""
            for i,row in ipairs(NS.settingRows) do
                if row.toggleOption then NS.settingsClick(i,"LeftButton") end
            end
            local picker=assert(QuestSharingFilterChoices)
            local function toggle(key)
                for _,b in ipairs(picker.children) do
                    if b.option and b.option.value==key then
                        b.scripts.OnClick(b)
                        assert(picker:IsShown())
                        return
                    end
                end
                error("Missing "..key)
            end
            toggle("channel:Trade")
            TRADE_ID=4
            local b=CreateFrame("EditBox")
            b:SetAttribute("chatType","YELL")
            b:SetText("draft")
            function b:UpdateHeader() end
            assert(ChatEdit_CustomTabPressed(b) and b:GetAttribute("chatType")=="SAY")
            toggle("YELL"); toggle("SAY")
            assert(not ChatEdit_CustomTabPressed(b) and b:GetText()=="draft")
            toggle("channel:Trade")
            assert(ChatEdit_CustomTabPressed(b) and b:GetAttribute("channelTarget")==4)
            NS.resetSettings()
            assert(not NS.db.chatTabSkip)
        """)


def test_chat_shortcuts_restore_and_copy_only_clicked_text(style):
    with installed(style, """
        ChatFrame1=CreateFrame("Frame","ChatFrame1",UIParent)
        function ChatFrame1:IsMouseOver() return true end
        function ChatFrame1:GetEffectiveScale() return 2 end
        function ChatFrame1:ScrollToTop() self.pos="top" end
        function ChatFrame1:ScrollToBottom() self.pos="bottom" end
        local line=ChatFrame1:CreateFontString()
        function line:GetTop() return 275 end
        function line:GetBottom() return 260 end
        function line:GetAlpha() return 1 end
        line:SetText("|cff123456Bob|r: |Hitem:123|h[Flower]|h hello")
        ChatFrame1.visibleLines={line}
        function ChatFrame1:GetRegions() return line end
        ChatFrame1EditBox=CreateFrame("EditBox","ChatFrame1EditBox",UIParent)
        ChatFrame1EditBox.alt=true
        function ChatFrame1EditBox:GetAltArrowKeyMode() return self.alt end
        function ChatFrame1EditBox:SetAltArrowKeyMode(v) self.alt=v end
    """) as g:
        g.advance(1)
        g.run("""
            local f=ChatFrame1
            assert(not ChatFrame1EditBox.alt and #f.posthooks.OnMouseWheel==1)
            local wheel=f.posthooks.OnMouseWheel[1]
            wheel(f,1); assert(not f.pos)
            SHIFT=true; wheel(f,1); assert(f.pos=="top")
            wheel(f,-1); assert(f.pos=="bottom")
            NS.setSetting("chatFastScroll",false)
            wheel(f,1); assert(f.pos=="bottom")
            NS.setSetting("chatArrows",false); assert(ChatFrame1EditBox.alt)
            NS.setSetting("chatArrows",true); assert(not ChatFrame1EditBox.alt)
            SHIFT=false; CTRL=true
            ACTIVE_BOX=ChatFrame1EditBox
            ACTIVE_BOX:SetText("private draft")
        """)
        g.fire("GLOBAL_MOUSE_DOWN","LeftButton")
        g.run('assert(not QuestSharingChatCopy and ACTIVE_BOX:GetText()=="private draft"); ACTIVE_BOX=nil')
        for fallback in (False, True):
            if fallback:
                g.run('ChatFrame1.visibleLines=nil')
            g.fire("GLOBAL_MOUSE_DOWN","LeftButton")
            g.run("""
                assert(QuestSharingChatCopy:IsShown())
                for _,c in ipairs(QuestSharingChatCopy.children) do if c.kind=="EditBox" then COPY_EDIT=c end end
                assert(COPY_EDIT:GetText()=="Bob: [Flower] hello")
                COPY_EDIT.scripts.OnEscapePressed()
                assert(not QuestSharingChatCopy:IsShown())
            """)
        g.run('NS.setSetting("enabled",false); assert(ChatFrame1EditBox.alt)')
        g.fire("GLOBAL_MOUSE_DOWN","LeftButton")
        g.run("assert(not QuestSharingChatCopy:IsShown())")


def test_chat_style_tracks_native_windows_and_restores_art(style):
    with installed(style, """
        ChatFrame1 = CreateFrame("Frame", "ChatFrame1", UIParent)
        ChatFrame1Tab = CreateFrame("Button", "ChatFrame1Tab", UIParent)
        ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        function ChatFrame1EditBox:UpdateHeader() end
        function ChatFrame1EditBox:SetAttribute(k,v)
            self[k]=v
            for _, hook in ipairs(self.posthooks and self.posthooks.OnAttributeChanged or {}) do hook(self,k,v) end
        end
        function ChatFrame1EditBox:GetAttribute(k) return self[k] end
        ChatFrame1EditBox:SetAttribute("chatType","SAY")
        ChatFrame1EditBox:SetText("keep this draft")
        function art(owner)
            local t=owner:CreateTexture()
            function t:GetTexture() return self.texture end
            t:SetTexture("native")
            return t
        end
        ChatFrame1Background=art(ChatFrame1)
        ChatFrame1TabSelectedMiddle=art(ChatFrame1Tab)
        ChatFrame1Tab.Middle=art(ChatFrame1Tab)
        ChatFrame1Tab.ActiveMiddle=art(ChatFrame1Tab)
        ChatFrame1Tab.HighlightMiddle=art(ChatFrame1Tab)
        ChatFrame1Tab.glow=art(ChatFrame1Tab)
        ChatFrame1EditBoxMid=art(ChatFrame1EditBox)
        ChatTypeInfo={CHANNEL4={r=.3,g=.7,b=.8}}
    """) as g:
        g.advance(1)
        g.run("""
            local history, tab, input = ChatFrame1.children[2], ChatFrame1Tab.children[6], ChatFrame1EditBox.children[2]
            assert(history.stone.tile.texture:find("ThemeGrain"))
            assert(tab.edge:IsShown())
            assert(#tab.children==1 and tab.children[1]==tab.edge, "unwanted tab background or border")
            assert(not ChatFrame1Tab.Middle.texture and not ChatFrame1Tab.ActiveMiddle.texture)
            assert(ChatFrame1Tab.HighlightMiddle.texture=="native" and ChatFrame1Tab.glow.texture=="native")
            ChatFrame1.posthooks.OnHide[1](); assert(not tab.edge:IsShown())
            ChatFrame1.posthooks.OnShow[1](); assert(tab.edge:IsShown())
            assert(not ChatFrame1Background.texture and not ChatFrame1TabSelectedMiddle.texture and not ChatFrame1EditBoxMid.texture)
            local b=ChatFrame1EditBox
            assert(ChatEdit_CustomTabPressed(b) and b.chatType=="YELL" and input.marker.vertex[2]==.25)
            b:SetAttribute("channelTarget",4); b:SetAttribute("chatType","CHANNEL")
            assert(input.marker.vertex[2]==.7 and b:GetText()=="keep this draft")
            NS.setSetting("enabled",false)
            assert(not history:IsShown() and not tab:IsShown() and not input:IsShown())
            assert(ChatFrame1Tab.Middle.texture=="native" and ChatFrame1Tab.ActiveMiddle.texture=="native")
            assert(ChatFrame1Background.texture=="native" and ChatFrame1TabSelectedMiddle.texture=="native" and ChatFrame1EditBoxMid.texture=="native")
            NS.setSetting("enabled",true)
            assert(not ChatFrame1Tab.Middle.texture and not ChatFrame1Tab.ActiveMiddle.texture and #tab.children==1)
            assert(history:IsShown() and not ChatFrame1Background.texture and #b.children==2)
            ChatFrame3=CreateFrame("Frame","ChatFrame3",UIParent)
        """)
        g.fire("UPDATE_CHAT_WINDOWS")
        g.advance(1)
        g.run("assert(ChatFrame3.children[1].stone and #ChatFrame1.children==2)")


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
            for _, hook in ipairs(ChatFrame1EditBox.posthooks.OnShow) do hook(ChatFrame1EditBox) end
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


CHAT_INPUT = """
    ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
    local b = ChatFrame1EditBox
    b:SetAttribute("chatType","SAY")
    b:SetAttribute("stickyType","SAY")
    b:SetText("")
    function b:UpdateHeader() end
    function b:HasFocus() return ACTIVE_BOX==self end
    function ChatFrame_OpenChat(text)
        ACTIVE_BOX=b
        b:SetAttribute("chatType",b:GetAttribute("stickyType"))
        b:SetText(text)
        b:UpdateHeader()
    end
    function closeInput()
        ACTIVE_BOX=nil
        b:SetText("")
        b:SetAttribute("chatType",b:GetAttribute("stickyType"))
    end
"""


def test_mana_bar_chat_draft(style):
    layout = 'PlayerFrameManaBar=BAR' if style=='classic' else """
        PlayerFrame={PlayerFrameContent={PlayerFrameContentMain={ManaBarArea={ManaBar=BAR}}}}
    """
    with installed(style, CHAT_INPUT + """
        BAR=CreateFrame("StatusBar")
        BAR:Show()
        function BAR:IsMouseOver() return OVER end
        function GetMouseFoci() return {FOCUS or BAR} end
        function UnitPowerType() return POWER end
        function UnitPower(unit,kind) assert(unit=="player" and kind==0); return MANA end
        function UnitPowerMax() return MAXIMUM end
        OVER,POWER,MANA,MAXIMUM=true,0,319,1000
    """ + layout) as g:
        def click(button="LeftButton", after=""):
            g.fire("GLOBAL_MOUSE_DOWN",button)
            if after: g.run(after)
            g.fire("GLOBAL_MOUSE_UP",button)
        g.join_party(["Anna"])
        g.run('SENT={}; ChatFrame_OpenChat("Hold on"); ACTIVE_BOX:SetAttribute("chatType","PARTY"); ACTIVE_BOX:UpdateHeader()')
        click(after="closeInput()")
        g.run("""
            assert(ACTIVE_BOX:GetAttribute("chatType")=="PARTY")
            assert(ACTIVE_BOX:GetText()=="Hold on Wait, my mana is at 32%." and #SENT==0)
            closeInput()
        """)
        click("RightButton")
        click(after="OVER=false")
        for setup in ["OVER=true; POWER=1", "POWER=0; SHIFT=true", "SHIFT=false; FOCUS=UIParent",
                      "FOCUS=nil; MAXIMUM=0", "MAXIMUM=1000; BAR:Hide()"]:
            g.run(setup)
            click()
            assert g.eval("ACTIVE_BOX==nil and #SENT==0")
        g.run("BAR:Show(); MANA=0")
        click()
        assert g.eval('ACTIVE_BOX:GetText()=="Wait, my mana is at 0%." and #SENT==0')


def test_sticky_chat_and_closed_pin(style):
    with installed(style, CHAT_INPUT + WAY_MAPS) as g:
        g.run("""
            local b=ChatFrame1EditBox
            GROUP.members={"Anna"}
            ChatFrame_OpenChat("")
            assert(ChatEdit_CustomTabPressed(b) and b:GetAttribute("chatType")=="PARTY")
            closeInput()
            ChatFrame_OpenChat("")
            assert(b:GetAttribute("chatType")=="PARTY", "Party reverted to Say")
            b:SetAttribute("chatType","WHISPER")
            b:SetAttribute("tellTarget","Anna-Realm")
            b:UpdateHeader()
            closeInput()
            GROUP.members={}
            b:SetAttribute("tellTarget",nil)
            SENT={}
            function C_Map.GetUserWaypointHyperlink() return "|Hworldmap:1413|h[Map Pin]|h" end
            local function pin() NS.shareQuestPin({map=1413,x=20,y=30},"Meet here. ") end
            pin()
            assert(ACTIVE_BOX==b and b:GetAttribute("chatType")=="WHISPER")
            assert(b:GetAttribute("tellTarget")=="Anna-Realm" and b:GetText():find("Meet here"))
            b:SetText(string.rep("x",250))
            pin()
            assert(#b:GetText()==250 and #SENT==0)
            b:SetText("/g draft")
            pin()
            assert(b:GetText()=="/g draft" and #SENT==0)
            b:SetAttribute("chatType","CHANNEL")
            b:SetAttribute("channelTarget",4)
            b:UpdateHeader()
            closeInput()
            b:SetAttribute("channelTarget",nil)
            pin()
            assert(b:GetAttribute("chatType")=="CHANNEL" and b:GetAttribute("channelTarget")==4)
            assert(#SENT==0)
        """)


def quest_pin_setup():
    from test_menu import QUESTIE_12
    return CHAT_INPUT + QUESTIE_12 + """
        LibQuestieDB = {Support={Get=function(name)
            if name=="ZoneDB" then return {private={areaIdToUiMapId={[12]=1429}}} end
        end}}
        QUESTIE_QUESTS[100].objectives = {{{6},{823}}}
        QUESTIE_QUESTS[100].finishedBy = {{823}}
        function C_Map.GetUserWaypointHyperlink()
            return "|Hworldmap:" .. WAYPOINT.map .. ":pin|h[Map Pin]|h"
        end
    """


def test_closed_solo_pin_survives_native_chat_update(style):
    from test_menu import row
    with installed(style, quest_pin_setup(), saved="panelSolo=true") as g:
        g.slash("panel on")
        g.advance(2)
        g.eval("function(r) PIN_ROW=r end")(row(g,"Wolves Among Us"))
        g.run("""
            local b=ChatFrame1EditBox
            local queued
            ChatFrameUtil = {OpenChat=function(text)
                ACTIVE_BOX=b
                queued=text
                return b
            end}
            local calls=0
            local set=C_Map.SetUserWaypoint
            C_Map.SetUserWaypoint=function(point) calls=calls+1; set(point) end
            C_Map.GetUserWaypointHyperlink=nil
            PRINTED,SENT,PUSHED={},{},{}
            for i,coords in ipairs({"4892:4161","4010:8020","4817:4294","4817:4294"}) do
                local button=PIN_ROW.pin
                button.scripts.OnMouseDown(button,"LeftButton")
                button.scripts.OnClick(button,"LeftButton")
                local menu,lines=NS._questMenu()
                lines[i].scripts.OnClick(lines[i],"LeftButton")
                -- OpenChat queues non-nil text for the editor's next OnUpdate.
                if queued then b:SetText(queued) end
                assert(ACTIVE_BOX==b and b:GetText()~="", "empty pin after native update")
                assert(calls==i and WAYPOINT and WAYPOINT.map==1429,"missing solo world-map pin")
                local xy=string.format("%d:%d",math.floor(WAYPOINT.x*10000+.5),math.floor(WAYPOINT.y*10000+.5))
                assert(xy==coords and b:GetText():find("|Hworldmap:1429:"..xy.."|h",1,true),b:GetText())
                assert(b:GetAttribute("chatType")=="SAY" and #b:GetText()<=255)
                closeInput()
            end
            assert(calls==4 and #SENT==0 and #PUSHED==0 and #PRINTED==0)
        """)


def test_solo_pin_reopens_hidden_chat_and_uses_native_link(style):
    from test_menu import row
    with installed(style, quest_pin_setup()+"""
        ChatFrame1=CreateFrame("Frame","ChatFrame1",UIParent)
        function ChatFrame1:GetCenter() return 140,155 end
        function C_Map.GetUserWaypointHyperlink()
            assert(WAYPOINT.map==1429 and math.abs(WAYPOINT.x-.4892)<1e-7)
            return "|Hworldmap:1429:4892:4161|h[Native Pin]|h"
        end
    """,saved="panelSolo=true") as g:
        g.slash("panel on")
        g.advance(2)
        g.eval("function(r) PIN_ROW=r end")(row(g,"Wolves Among Us"))
        g.run("""
            SENT={}
            NS.chatVisibility.toggle()
            assert(NS.chatVisibility.isHidden())
            PIN_ROW.pin.scripts.OnClick(PIN_ROW.pin,"LeftButton")
            NS.questMenuPick(1)
            assert(not NS.chatVisibility.isHidden(), "chat still hidden")
            assert(ACTIVE_BOX:GetText():find("[Native Pin]",1,true) and #SENT==0)
        """)


def test_solo_quest_pin_after_group_exit(style):
    from test_menu import row
    with installed(style, quest_pin_setup(), saved="panelSolo=true") as g:
        g.slash("panel on")
        g.advance(2)
        def pick(expected):
            r = row(g, "Wolves Among Us")
            g.eval("""function(r,expected)
                SENT={}
                local b=r.pin
                b.scripts.OnMouseDown(b,"LeftButton")
                b.scripts.OnClick(b,"LeftButton")
                NS.questMenuPick(1)
                assert(ACTIVE_BOX and ACTIVE_BOX:GetAttribute("chatType")==expected, "unavailable chat selected")
                assert(ACTIVE_BOX:GetText():find("pick up") and ACTIVE_BOX:GetText():find("|Hworldmap:1429"))
                assert(#SENT==0 and ACTIVE_BOX:GetAttribute("stickyType")==expected)
                closeInput()
            end""")(r,expected)
        pick("SAY")
        for kind in ("PARTY","RAID","INSTANCE_CHAT","GUILD"):
            g.join_party(["Anna"])
            g.run(f'ChatFrame_OpenChat(""); ACTIVE_BOX:SetAttribute("chatType","{kind}"); ACTIVE_BOX:UpdateHeader(); closeInput()')
            g.leave_party()
            g.advance(2)
            pick("GUILD" if kind=="GUILD" else "SAY")


def test_pin_draft_survives_paused_waypoints_and_tracking(style):
    from test_menu import row
    with installed(style, quest_pin_setup()) as g:
        g.slash("auto off")
        g.join_party(["Anna"])
        g.set_dist(q100=400,q101=900,q102=2500,q200=10000)
        g.slash("near on")
        g.slash("panel on")
        g.advance(12)
        g.eval("function(r) PIN_ROW=r end")(row(g,"Wolves Among Us"))
        g.run("""
            PRINTED,SENT={},{}
            NS.blockedFeatures.waypoint=true
            local count=0
            function C_Map.SetUserWaypoint(p)
                count=count+1
                WAYPOINT=p
                SUPER=nil
            end
            if C_SuperTrack then
                function C_SuperTrack.IsSuperTrackingUserWaypoint() return WAYPOINT~=nil and not SUPER end
            end
            local function pick()
                local b=PIN_ROW.pin
                b.scripts.OnClick(b,"LeftButton")
                NS.questMenuPick(1)
                assert(ACTIVE_BOX and ACTIVE_BOX:GetText():find("|Hworldmap:1429"), "missing chat draft")
                assert(ACTIVE_BOX:GetAttribute("chatType")=="PARTY" and #SENT==0)
                closeInput()
            end
            pick()
            assert(count==0 and NS.blockedFeatures.waypoint)
            NS.blockedFeatures.waypoint=nil
            C_Map.GetUserWaypointHyperlink=nil
            pick()
            assert(count==1 and WAYPOINT.map==1429)
        """)
        g.advance(16)
        assert g.eval("NS.pauseCounts.pin==0 and #SENT==0")
        if style=="modern": assert g.eval("SUPER==nil")


def test_party_quest_pin_menu(style):
    from test_menu import row
    with installed(style, quest_pin_setup()) as g:
        g.join_party(["Anna"])
        g.advance(3)
        g.slash("panel on")
        g.advance(1)
        g.eval("function(r) PIN_ROW = r end")(row(g, "Wolves Among Us"))
        g.run("""
            SENT = {}
            local e = PIN_ROW.entry
            PIN_ROW.scripts.OnClick(PIN_ROW, "RightButton")
            NS.questMenuPick(7)
            assert(WAYPOINT and WAYPOINT.map==1429 and math.abs(WAYPOINT.x-.401)<1e-7, "missing objective pin")
            assert(not ACTIVE_BOX and #SENT==0)
            assert(NS.focusQuest({questID=100,index=e.index,title=e.title,complete=true}))
            assert(math.abs(WAYPOINT.x-.4817)<1e-7 and not ACTIVE_BOX and #SENT==0)
            local function pick(i)
                local b = PIN_ROW.pin
                for _, hook in ipairs(b.posthooks.OnEnter) do hook(b) end
                if i == 2 then closeInput() end
                b.scripts.OnMouseDown(b, "LeftButton")
                closeInput()
                b.scripts.OnClick(b, "LeftButton")
                local menu, lines = NS._questMenu()
                assert(menu:IsShown() and menu.entry.questID == 100)
                lines[i].scripts.OnClick(lines[i], "LeftButton")
                assert(#SENT==0 and ACTIVE_BOX==ChatFrame1EditBox)
                local msg=ACTIVE_BOX:GetText()
                assert(msg:find("Wolves Among Us") and msg:find("|Hworldmap:1429") and #msg<=255)
                return msg
            end
            assert(pick(1):find("pick up") and ACTIVE_BOX:GetAttribute("chatType")=="PARTY")
            assert(math.abs(WAYPOINT.x-.4892)<1e-7)
            ACTIVE_BOX:SetAttribute("chatType","GUILD")
            ACTIVE_BOX:UpdateHeader()
            ACTIVE_BOX:SetText("Come here")
            assert(pick(2):find("^Come here .*Kobold Vermin") and ACTIVE_BOX:GetAttribute("chatType")=="GUILD")
            assert(math.abs(WAYPOINT.y-.802)<1e-7)
            closeInput()
            assert(pick(3):find("Deputy Willem") and ACTIVE_BOX:GetAttribute("chatType")=="GUILD")
            closeInput()
            assert(pick(4):find("turn in") and math.abs(WAYPOINT.x-.4817)<1e-7)
            QUESTIE_NPCS[197].spawns = {[12]={{-1,-1}}}
            local previous = WAYPOINT
            NS.openQuestPins(PIN_ROW.entry)
            NS.questMenuPick(1)
            assert(#SENT==0 and WAYPOINT==previous)
        """)


def test_nav_shares_only_to_selected_destination(style):
    with installed(style, WAY_MAPS + '\nSLASH_PATHFINDER1 = "/way"') as g:
        g.run("""
            assert(SLASH_PATHFINDER1 == "/way" and SLASH_QUESTSHARINGNAV1 == "/nav")
            MAP_ID = 1413
            local box = {chatType="PARTY", GetAttribute=function(self,k) return self[k] end}
            local link = "|Hworldmap:1413:4215:3150|h[Map Pin]|h"
            function C_Map.GetUserWaypointHyperlink()
                assert(WAYPOINT.map == 1413 and math.abs(WAYPOINT.x-.4215)<1e-8 and WAYPOINT.y==.315)
                return link
            end
            SENT = {}
            local nav = SlashCmdList.QUESTSHARINGNAV
            nav("42.15, 31,50", box)
            assert(#SENT==1 and SENT[1].msg==link and SENT[1].channel=="PARTY")
            box.chatType, box.channelTarget = "CHANNEL", "Trade"
            function box:GetChannelTarget() return 4 end
            SlashCmdList.QUESTSHARING("nav 42,15 31.50", box)
            assert(#SENT==2 and SENT[2].channel=="CHANNEL" and SENT[2].target==4)
            box.chatType, box.tellTarget = "WHISPER", "Player-Realm"
            nav("42.15,31.50", box)
            assert(#SENT==3 and SENT[3].target=="Player-Realm")
            box.tellTarget = nil
            nav("42.15, 31,50", box)
            nav("42.15, 31,50")
            box.chatType = "GUILD"
            nav("101, 30", box)
            BLOCK_MAP = 1413
            nav("42.15, 31,50", box)
            BLOCK_MAP = nil
            C_Map.GetUserWaypointHyperlink = nil
            nav("00.00, 00,00", box)
            assert(#SENT==3 and WAYPOINT.x==0 and WAYPOINT.y==0)
        """)


def test_waypoint_alias_pins_named_zones_and_preserves_pin_for_invalid_input(style):
    with installed(style, WAY_MAPS) as g:
        g.run('''
            assert(SLASH_QUESTSHARINGNAV1 == "/nav")
            SlashCmdList.QUESTSHARINGNAV("The Barrens 49.0 94.9")
            assert(WAYPOINT.map == 1413 and WAYPOINT.x == .49 and math.abs(WAYPOINT.y - .949) < 1e-9)
            local previous = WAYPOINT
            for _, input in ipairs({"The Barrens 101 40", "The Barrens -1 40", "The Barrens 49.",
                "Imaginary Zone 40 50", "The Barrens 20 94..9"}) do
                SlashCmdList.QUESTSHARINGNAV(input)
                assert(WAYPOINT == previous, input)
            end
            BLOCK_MAP = 9999
            SlashCmdList.QUESTSHARINGNAV("New Forever Zone 40 50")
            assert(WAYPOINT == previous)
            BLOCK_MAP = nil
            DUPLICATE = true
            SlashCmdList.QUESTSHARINGNAV("The Barrens 40 50")
            assert(WAYPOINT == previous)
            SlashCmdList.QUESTSHARINGNAV("9413 0 100")
            assert(WAYPOINT.map == 9413 and WAYPOINT.x == 0 and WAYPOINT.y == 1)
        ''')
        g.slash("way NEW FOREVER ZONE 12.5 75")
        assert g.eval("WAYPOINT.map == 9999 and WAYPOINT.x == .125 and WAYPOINT.y == .75")


def test_waypoint_namespaced_command_preserves_another_addons_short_alias(style):
    pre = WAY_MAPS + '\nSLASH_OTHERWAY1 = "/nav"'
    with installed(style, pre) as g:
        assert g.eval("SLASH_QUESTSHARINGNAV1") is None
        g.run("C_Map.GetMapChildrenInfo = nil")
        g.slash("way Barrens 49 94.9")
        assert g.eval("WAYPOINT.map == 1413")

def test_minimap_bucket_starts_closed_and_toggles_horizontal_row(style):
    with installed(style, saved="minimap=true") as g:
        g.run("""
            local main = NS._minimapButton()
            assert(main:IsShown() and not main.stone)
            assert(#NS._minimapShortcuts() == 6)
            for _, b in ipairs(NS._minimapShortcuts()) do
                assert(not b:IsShown() and not b.stone)
                assert(b.icon:GetWidth() == 20 and b.icon:GetHeight() == 20)
            end
            main.scripts.OnClick(main, "LeftButton")
            for _, b in ipairs(NS._minimapShortcuts()) do
                assert(b:IsShown() and b.point[2] == main and b.point[5] == 0)
                assert(math.abs(b.point[4]) == b.slot * 32)
            end
            NS.syncMinimapButton()
            assert(QuestSharingSettingsButton:IsShown())
            local shortcut = QuestSharingSettingsButton
            local originalCursor = GetCursorPosition
            GetCursorPosition = function() return 900, 450 end
            main.scripts.OnDragStart(main)
            main.scripts.OnUpdate(main)
            local angle = NS.db.minimapAngle
            GetCursorPosition = function() return 900 + shortcut.rowOffset, 450 end
            shortcut.scripts.OnDragStart(shortcut)
            shortcut.scripts.OnUpdate(shortcut)
            assert(math.abs(NS.db.minimapAngle - angle) < 0.0001)
            main.scripts.OnDragStop(main)
            shortcut.scripts.OnDragStop(shortcut)
            GetCursorPosition = originalCursor
            main.scripts.OnClick(main, "LeftButton")
            for _, b in ipairs(NS._minimapShortcuts()) do assert(not b:IsShown()) end
        """)


def test_minimap_bucket_hides_row_and_keeps_alert_and_settings_access(style):
    with installed(style, saved="minimap=true") as g:
        g.run("""
            local main = NS._minimapButton()
            NS.dungeonMinimapAlert(2, true)
            assert(main.badge:IsShown() and QuestSharingDungeonPickupsButton.badge:IsShown())
            main.scripts.OnClick(main, "LeftButton")
            QuestSharingSettingsButton.scripts.OnClick(QuestSharingSettingsButton)
            assert(QuestSharingSettings:IsShown())
            NS.db.minimap = false; NS.syncMinimapButton()
            assert(not main:IsShown())
            for _, b in ipairs(NS._minimapShortcuts()) do assert(not b:IsShown()) end
            NS.db.minimap = true; NS.syncMinimapButton()
            assert(main:IsShown() and not QuestSharingSettingsButton:IsShown())
            NS.dungeonMinimapAlert(0, false)
            assert(not main.badge:IsShown() and not QuestSharingDungeonPickupsButton.badge:IsShown())
            Minimap.GetCenter = function() return -100, 400 end
            NS.syncMinimapButton()
            assert(QuestSharingSettingsButton.point[4] > 0)
            Minimap.GetCenter = function() return 5000, 400 end
            NS.syncMinimapButton()
            assert(QuestSharingSettingsButton.point[4] < 0)
        """)


def test_chat_cycle_keeps_draft_and_refreshes_membership(style):
    with installed(style, """
        function ChatEdit_CustomTabPressed(box) return box.claimed end
        function IsInGuild() return GUILD_MEMBER end
        function GetChannelList() return 1,"General",false, 2,"Trade",true, 4,"LookingForGroup",false end
        function GetChannelName(name) if name == "General" then return 1 end end
    """) as g:
        g.run("""
            local draft = "Meet at |Hitem:123|h[Item]|h  "
            local b = {chatType="SAY", text=draft, cursor=5, updates=0}
            function b:GetText() return self.text end
            function b:GetAttribute(k) return self[k] end
            function b:SetAttribute(k,v) self[k]=v end
            function b:UpdateHeader() self.updates=self.updates+1 end
            local function tab(kind,id)
                local before = b.updates
                assert(ChatEdit_CustomTabPressed(b))
                assert(b.chatType == kind and (not id or id == b.channelTarget), b.chatType)
                assert(b.text == draft and b.cursor == 5 and b.updates == before+1)
            end
            tab("YELL"); tab("CHANNEL",1)
            b.channelTarget = "General"
            tab("CHANNEL",4); tab("SAY")
            SHIFT=true; tab("CHANNEL",4); tab("CHANNEL",1)
            GUILD_MEMBER=true; INSTANCE_GROUP=true
            tab("YELL"); tab("GUILD"); tab("INSTANCE_CHAT")
            SHIFT=false; INSTANCE_GROUP=false; GUILD_MEMBER=false
            tab("SAY")
            LE_PARTY_CATEGORY_HOME=1; GROUP.members={"Bob"}; RAID=true
            tab("PARTY"); tab("RAID")
            GROUP.members={}; RAID=false
            ChatEdit_UpdateHeader=b.UpdateHeader; b.UpdateHeader=nil
            tab("SAY")
            b.text="/na"; assert(not ChatEdit_CustomTabPressed(b))
            b.text=draft; b.chatType="WHISPER"; assert(not ChatEdit_CustomTabPressed(b))
            b.chatType="SAY"; b.claimed=true
            assert(ChatEdit_CustomTabPressed(b) and b.chatType=="SAY")
            b.claimed=false; NS.db.enabled=false
            assert(not ChatEdit_CustomTabPressed(b) and b.chatType=="SAY")
        """)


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
