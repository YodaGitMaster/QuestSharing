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
