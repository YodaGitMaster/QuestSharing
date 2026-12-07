"""Exercise both suggestion tools against an installed addon ZIP."""
from test_release_flows import installed
from test_quest_planner_ui import DATA

FIXTURE = DATA + r'''
QUESTS = {}
MAP_ID, ZONE, POS = 1454, "Orgrimmar", {x=.5,y=.5}
local function get(records)
    return function(id, field) return records[id] and records[id][field] end
end
NpcDB.Get = get({
    [1]={name="City Giver", friendlyToFaction="H", spawns={[1]={{45,55}}}},
    [2]={name="Barrens Giver", friendlyToFaction="H", spawns={[2]={{50,50}}}},
    [3]={name="Barrens Gnoll", minLevel=20, maxLevel=20, spawns={[2]={{65,50}}}},
    [4]={name="Alliance Giver", friendlyToFaction="A", spawns={[2]={{55,55}}}},
})
ItemDB.Get = get({[50]={name="Rare Elixir", npcDrops={3}}})
QuestDB.Get = get({
    [96403]={name="City Prerequisite", questLevel=20, requiredLevel=10, startedBy={{1}}, finishedBy={{1}}},
    [96394]={name="Barrens Follow-up", questLevel=20, requiredLevel=10, startedBy={{2}}, finishedBy={{2}},
        preQuestGroup={96403}, objectives={{{3, required=4}}}},
    [96393]={name="Too Early", questLevel=22, requiredLevel=22, startedBy={{1}}, finishedBy={{1}}},
    [96391]={name="Done Already", questLevel=20, startedBy={{1}}, finishedBy={{1}}},
    [9200]={name="Elixir Grind", questLevel=20, startedBy={{2}}, finishedBy={{2}},
        objectives={[3]={{50, required=10}}}},
    [9201]={name="Grind Follow-up", questLevel=20, startedBy={{2}}, finishedBy={{2}}, preQuestGroup={9200}},
    [9202]={name="Kill Together One", questLevel=20, startedBy={{2}}, finishedBy={{2}},
        objectives={{{3, required=5}}}},
    [9203]={name="Kill Together Two", questLevel=20, startedBy={{2}}, finishedBy={{2}},
        objectives={{{3, required=10}}}},
    [9204]={name="Wrong Faction Pickup", questLevel=20, startedBy={{4}}, finishedBy={{4}}},
})
QuestDB.GetAllIds=function() return {96403,96394,96393,96391,9200,9201,9202,9203,9204} end
LibQuestieDB.Support.Get=function(name)
    if name == "ZoneDB" then return {private={areaIdToUiMapId={[1]=1454,[2]=1413}}} end
    if name == "QuestXP" then
        return {db={[96403]={20,50},[96394]={20,200},[96393]={22,100},[96391]={20,100},
                    [9200]={20,500},[9201]={20,400},[9202]={20,100},[9203]={20,100},[9204]={20,900}}}
    end
end
QuestieLoader.ImportModule=function(_, name)
    if name == "DropDB" then return {GetItemDroprate=function() return 10 end} end
end
UnitFactionGroup=function() return "Horde" end
UnitLevel=function() return 20 end
C_QuestLog = C_QuestLog or {}
DONE={[96391]=true}
C_QuestLog.IsQuestFlaggedCompleted=function(id) return DONE[id] == true end
C_Map.GetMapWorldSize=function() return 5000, 5000 end
C_Map.GetMapInfo=function(id)
    return ({[1454]={name="Orgrimmar", mapType=3},[1413]={name="The Barrens", mapType=3}})[id]
end
'''

def test_dungeon_pickups_update_alert_and_pin(style):
    with installed(style, FIXTURE + "\nfunction PlaySound() PICKUP_SOUND=(PICKUP_SOUND or 0)+1 end", "dungeonArrivalAlerts=true, dungeonPickupSound=true, minimap=true") as g:
        g.run('QuestSharingDungeonPickupsButton.scripts.OnClick(QuestSharingDungeonPickupsButton)')
        g.advance(4)
        g.run('''
            function FIND_ROW(window, title, metric)
                for _, child in ipairs(window.children) do
                    if child.shown and child.data and child.data.title == title
                        and (not metric or child.data.metric == metric) then return child end
                end
            end
            function FIND_BUTTON(window, text)
                for _, child in ipairs(window.children) do
                    if child.kind == "Button" and child.shown then
                        for _, region in ipairs(child.children or {}) do
                            if region.text == text then return child end
                        end
                    end
                end
            end
            local window = QuestSharingDungeonPickups
            local pickup = assert(FIND_ROW(window, "City Prerequisite", "Can take"))
            assert(FIND_ROW(window, "Done Already", "Completed"))
            assert(FIND_ROW(window, "Too Early", "Locked"))
            local destinations = assert(FIND_BUTTON(window, "Where to go"))
            destinations.scripts.OnClick(destinations)
            local suggested = assert(FIND_ROW(window, "City Prerequisite", "Can take"))
            assert(suggested.detail.text:find("Orgrimmar  ·  The Hall of Thanes", 1, true))
            assert(suggested.title.text == "City Prerequisite" and suggested.metric.text:find("Can take", 1, true))
            assert(destinations.edge:IsShown())
            assert(not FIND_ROW(window, "Too Early", "Locked"))
            assert(not FIND_ROW(window, "Barrens Follow-up"))
            local localZone = assert(FIND_BUTTON(window, "Current zone"))
            localZone.scripts.OnClick(localZone)
            pickup.scripts.OnClick(pickup)
            assert(WAYPOINT.map==1454 and WAYPOINT.x==.45 and WAYPOINT.y==.55)
        ''')
        g.run('''
            local window = QuestSharingDungeonPickups
            local search = QuestSharingDungeonPickupSearch
            local nativeSetText = search.SetText
            function search:SetText(text)
                nativeSetText(self, text)
                self.scripts.OnTextChanged(self)
            end
            local function click(text)
                local button = assert(FIND_BUTTON(window, text))
                button.scripts.OnClick(button)
            end
            search:SetText("hall GIVER")
            click("Locked")
            assert(FIND_ROW(window, "Too Early", "Locked"))
            assert(not FIND_ROW(window, "Done Already") and not FIND_ROW(window, "City Prerequisite"))
            assert(QuestSharingDungeonPickupsButton.badge:IsShown())
            search:SetText("No such quest")
            assert(not FIND_ROW(window, "Too Early"))
            click("Where to go")
            assert(not FIND_BUTTON(window, "Locked"))
            search:SetText("Orgrimmar prerequisite")
            assert(FIND_ROW(window, "City Prerequisite", "Can take"))
            click("Current zone")
            assert(not FIND_ROW(window, "City Prerequisite"), "current-zone status filter is restored")
            click("Clear filters")
            assert(search:GetText() == "" and FIND_ROW(window, "City Prerequisite"))
            assert(FIND_ROW(window, "Too Early") and FIND_ROW(window, "Done Already"))
        ''')
        assert sum("available in Orgrimmar" in line for line in g.printed()) == 1
        assert g.eval("QuestSharingDungeonPickupsButton.badge:IsShown()")
        assert g.eval("PICKUP_SOUND") == 1
        g.run('MAP_ID = 1413')
        g.fire("ZONE_CHANGED_NEW_AREA")
        g.advance(2)
        assert g.eval('FIND_ROW(QuestSharingDungeonPickups, "Barrens Follow-up", "Locked")')
        assert not any("available in The Barrens" in line for line in g.printed())
        assert not g.eval("QuestSharingDungeonPickupsButton.badge:IsShown()")
        assert g.eval("PICKUP_SOUND") == 1
        g.run('DONE[96403]=true; MAP_ID=1454')
        g.fire("ZONE_CHANGED_NEW_AREA")
        g.advance(1)
        g.run('MAP_ID=1413')
        g.fire("ZONE_CHANGED_NEW_AREA")
        g.advance(1)
        assert g.eval('FIND_ROW(QuestSharingDungeonPickups, "Barrens Follow-up", "Can take")')
        assert any("available in The Barrens" in line for line in g.printed())

def visible_zone_metrics(g):
    rows = g.eval("QuestSharingZoneSuggestions.children")
    return [row.metric.text for row in rows.values() if row.shown and row.metric]


def test_zone_xp_filters_chains_and_shared_kills(style):
    with installed(style, FIXTURE, "minimap=true") as g:
        g.run('QuestSharingZoneSuggestionsButton.scripts.OnClick(QuestSharingZoneSuggestionsButton)')
        g.advance(4)
        g.run('''
            local records = NS.questCatalog.get()
            local function rank(maxFarm, maxKills, maxTravel)
                local list = NS.zoneSuggestions.rank(records, NS.questCatalog.character(), {
                    maxFarm=maxFarm,maxKills=maxKills,maxTravel=maxTravel,
                })
                return list[1]
            end
            local all = rank(0,0,0)
            assert(all.map==1413 and all.questXP==1300 and all.mobXP==15080, all.mobXP)
            local filtered=rank(50,0,0)
            assert(filtered.map==1413 and filtered.questXP==400 and filtered.mobXP==2030, filtered.mobXP)
            assert(rank(50,0,0).questXP==400)
            assert(rank(50,5,0).mobXP==1305)
            assert(rank(50,0,1).map==1454)
            assert(NS.settingPath("zoneMaxFarm"):find("Zone Suggestions",1,true))
            for i, row in ipairs(NS.settingRows) do
                if row.key == "zoneMaxFarm" then
                    NS.settingsSlider(i, 99999)
                    assert(NS.db.zoneMaxFarm==10000)
                    NS.settingsSlider(i, 50)
                    assert(NS.db.zoneMaxFarm==50)
                end
            end
        ''')
        g.advance(2)
        assert g.eval("QuestSharingZoneSuggestions:IsShown()")
        assert any("2430 XP" in metric for metric in visible_zone_metrics(g))

def test_zone_unknown_xp_and_count_filter(style):
    with installed(style, FIXTURE, "zoneMinDrop=99") as g:
        g.run("QuestSharingZoneSuggestionsButton.scripts.OnClick(QuestSharingZoneSuggestionsButton)")
        g.advance(4)
        g.run('''
            local records = NS.questCatalog.get()
            local me = NS.questCatalog.character()
            local filters = {minDrop=0,maxFarm=100,maxKills=0,maxTravel=0}
            local function rows()
                local found = {}
                for _, zone in ipairs(NS.zoneSuggestions.rank(records, me, filters)) do
                    for _, row in ipairs(zone.rows) do found[row.q.id] = row end
                end
                return found
            end
            records[9200].xp = nil
            assert(not rows()[9200], "unknown quest XP must be excluded")
            assert(not rows()[9201], "excluded prerequisite must block its follow-up")
            records[9200].xp = 0
            filters.minDrop = 99
            assert(rows()[9200], "known zero XP and exactly 100 farm kills must remain eligible")
            filters.maxFarm = 99
            assert(not rows()[9200], "100 estimated kills must exceed a limit of 99")
            assert(rows()[9202], "item-drop limit must not exclude direct kill quests")
            filters.maxFarm = 0
            assert(rows()[9200], "zero disables the item-drop kill limit")
            for _, row in ipairs(NS.settingRows) do
                assert(row.key ~= "zoneMinDrop", "retired percentage control must be absent")
            end
        ''')

def test_zone_include_item_drops_checkbox(style):
    with installed(style, FIXTURE, "minimap=true") as g:
        g.run("QuestSharingZoneSuggestionsButton.scripts.OnClick(QuestSharingZoneSuggestionsButton)")
        g.advance(4)
        g.run('''
            local records=NS.questCatalog.get()
            local me=NS.questCatalog.character()
            local filters={maxFarm=0,maxKills=0,maxTravel=0,includeDrops=false}
            local function rows()
                local found={}
                for _,zone in ipairs(NS.zoneSuggestions.rank(records,me,filters)) do
                    for _,row in ipairs(zone.rows) do found[row.q.id]=row end
                end
                return found
            end
            assert(not rows()[9200], "item-drop quest must be excluded when unchecked")
            assert(not rows()[9201], "follow-up must respect the excluded prerequisite")
            assert(rows()[9202] and rows()[9203], "direct kill quests must remain")
            filters.includeDrops=true
            assert(rows()[9200] and rows()[9201], "checking includes drops and their follow-ups")
            filters.includeDrops=false
            records[9200].targets[1].dropRates={}
            assert(not rows()[9200], "unknown drop rates must also respect the checkbox")
            local sources=records[9200].targets[1].sources
            sources[#sources+1]={kind="object",id=900}
            assert(rows()[9200], "an object source avoids required mob drops")
            sources[#sources]=nil
            me.active[9200]={complete=true}
            assert(rows()[9200], "a completed drop objective needs no additional mob drops")
            me.active[9200]=nil
            local rowIndex
            for i,row in ipairs(NS.settingRows) do
                if row.key=="zoneIncludeDrops" then rowIndex=i; assert(row.kind=="bool" and row.tab=="zoneSuggestions") end
            end
            assert(rowIndex, "Include item-drop quests checkbox must exist")
            assert(NS.db.zoneIncludeDrops==true)
            NS.settingsClick(rowIndex,"LeftButton")
            assert(NS.db.zoneIncludeDrops==false)
        ''')
        g.advance(2)
        assert not any("17530 XP" in metric for metric in visible_zone_metrics(g))
        assert any("2430 XP" in metric for metric in visible_zone_metrics(g))

def test_quest_list_pager_buttons_and_row_reuse(style):
    with installed(style, FIXTURE) as g:
        g.run('''
            local catalog = NS.questCatalog
            local view, rows, clicked
            rows = {}
            local function render() catalog.draw(view, "Test quests", rows) end
            view = catalog.window("TestQuestList", "Test quests", render)
            for i = 1, 9 do
                rows[i] = {title="Quest " .. i, detail="Pickup", metric="Can take",
                    click=function() clicked = i end}
            end
            render()
            assert(view.next:IsShown() and not view.prev:IsShown())
            view.next.scripts.OnClick()
            assert(not view.next:IsShown() and view.prev:IsShown())
            assert(view[1].title.text == "Quest 9" and not view[2]:IsShown())
            view[1].scripts.OnClick(view[1])
            assert(clicked == 9)
            table.remove(rows)
            render()
            assert(view.page == 1 and view[1].title.text == "Quest 1")
            assert(not view.next:IsShown() and not view.prev:IsShown())
        ''')

if __name__ == "__main__":
    for style in ("modern", "classic"):
        test_dungeon_pickups_update_alert_and_pin(style)
        test_zone_xp_filters_chains_and_shared_kills(style)
        test_zone_unknown_xp_and_count_filter(style)
        test_zone_include_item_drops_checkbox(style)
        test_quest_list_pager_buttons_and_row_reuse(style)
    print("Quest suggestions: 10 passed")
