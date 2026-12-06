"""Check Party Finder's integrated Players tab from an extracted addon ZIP."""
from test_lfg_invite import LFG
from test_release_flows import installed

GROUP_AND_WHO = r'''
LISTED[11].player.areaName = "Westfall"
LISTED[40] = { numMembers=2, leaderName="Pair", activityIDs={101}, members={
    {name="Pair", level=19, className="Priest", areaName="Elwynn Forest"},
    {name="Peer-Remote", level=18, className="Warrior"},
} }
local solo = C_LFGList.GetSearchResultPlayerInfo
C_LFGList.GetSearchResultPlayerInfo = function(id, index)
    local members = LISTED[id] and LISTED[id].members
    if members then return members[index] end
    return solo(id, index)
end
C_LFGList.GetSearchResults = C_LFGList.GetFilteredSearchResults
C_LFGList.GetFilteredSearchResults = function() return 1, {11} end
WHO_CALLS, WHO_ROWS = {}, {}
function GetNormalizedRealmName() return "Home" end
C_FriendList = C_FriendList or {}
C_FriendList.SendWho = function(query) WHO_CALLS[#WHO_CALLS + 1] = query end
C_FriendList.SetWhoToUi = function(toggle) WHO_TO_UI = toggle end
C_FriendList.GetNumWhoResults = function() return #WHO_ROWS end
C_FriendList.GetWhoInfo = function(index) return WHO_ROWS[index] end

function PLAYER_ROW(name)
    local w = NS.lfgFinder._window()
    for _, line in ipairs(w.players.lines) do
        if line.row and line.row.name == name then return line end
    end
end
'''

def test_browse_shows_all_matching_members_in_the_finder(style):
    with installed(style, LFG + GROUP_AND_WHO, "lfgWatch=true") as g:
        g.run("""
            NS.lfgFinder.toggle(true)
            local w = NS.lfgFinder._window()
            w.playersTab.scripts.OnClick(w.playersTab)
            assert(w.players.pane:GetParent() == w.win and w.players.pane:IsShown())
            assert(not w.pane:IsShown() and #SEARCHES==1)
            assert(PLAYER_ROW("Lia").area:GetText()=="Westfall")
            assert(not PLAYER_ROW("Lia").who:IsShown())
            assert(PLAYER_ROW("Bram") and PLAYER_ROW("Kel"))
            assert(PLAYER_ROW("Pair") and PLAYER_ROW("Peer-Remote"))
            assert(not PLAYER_ROW("Ann") and not PLAYER_ROW("Old"))
        """)
        g.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 11)
        g.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        g.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 11)
        assert g.invited() == []
        g.run("C_LFGList.Search(2)")
        g.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        assert g.invited() == ["Lia"]

def test_who_is_click_only_and_matches_name_and_realm(style):
    with installed(style, LFG + GROUP_AND_WHO) as g:
        g.run("""
            NS.lfgFinder.showPlayers(false)
            assert(#WHO_CALLS==0)
            local peer = assert(PLAYER_ROW("Peer-Remote"))
            assert(peer.who:IsShown())
            peer.who.scripts.OnClick(peer.who)
            assert(WHO_CALLS[1]=='n-"peer"' and WHO_TO_UI)
            local bram = assert(PLAYER_ROW("Bram"))
            bram.who.scripts.OnClick(bram.who)
            assert(#WHO_CALLS==1)
            WHO_ROWS={{fullName="Peer-Other", area="Wrong zone"}}
        """)
        g.fire("WHO_LIST_UPDATE")
        assert g.eval('PLAYER_ROW("Peer-Remote").area:GetText()') == "Area not reported"
        assert g.eval("WHO_TO_UI") is True
        g.run('WHO_ROWS={{fullName="Peer-Remote", area="The Barrens"}}')
        g.fire("WHO_LIST_UPDATE")
        assert g.eval('PLAYER_ROW("Peer-Remote").area:GetText()') == "The Barrens · Who"
        assert g.eval('PLAYER_ROW("Peer-Remote").who:IsShown()') is False
        assert g.eval("WHO_TO_UI") is False
        g.advance(4)
        g.run("""
            C_FriendList.SendWho = function() error("restricted") end
            local bram = assert(PLAYER_ROW("Bram"))
            bram.who.scripts.OnClick(bram.who)
            assert(OPENED[#OPENED]=="/who Bram")
            assert(not WHO_TO_UI)
        """)
        assert g.invited() == []

if __name__ == "__main__":
    for style in ("modern", "classic"):
        test_browse_shows_all_matching_members_in_the_finder(style)
        test_who_is_click_only_and_matches_name_and_realm(style)
    print("Party Finder Players: 4 passed")
