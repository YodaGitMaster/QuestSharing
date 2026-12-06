"""Zone filter controls and data semantics against the installed package."""
from test_quest_suggestions import FIXTURE
from test_release_flows import installed

DATA = r'''
NATIVE={
 [9202]={money=250,cost=0,elite=false,group=1,tag=0,currencies={},
  fixed={{101,2,true}},choices={{102,1,true},{103,1,false}}},
 [9203]={money=0,cost=100,elite=true,group=5,tag=81,currencies={{currencyID=7}},
  fixed={{104,1,false},{105,1,true}},choices={}},
}
ITEMS={
 [101]={name="Good Sword",quality=2,required=1,slot="INVTYPE_WEAPON",price=100,class=2,sub=7,quests={9202}},
 [102]={name="Potion",quality=1,required=1,slot="",price=200,class=0,sub=0,quests={9202}},
 [103]={name="Recipe",quality=1,required=1,slot="",price=500,class=9,sub=0,quests={9202}},
 [104]={name="Epic Head",quality=4,required=1,slot="INVTYPE_HEAD",price=10,class=4,sub=4,quests={9203}},
 [105]={name="Common Feet",quality=1,required=1,slot="INVTYPE_FEET",price=10,class=4,sub=1,quests={9203}},
}
local original=ItemDB.Get
ItemDB.Get=function(id,key)
 local item=ITEMS[id]
 if item then return key=="questRewards" and item.quests or item[key] end
 return original(id,key)
end
ItemDB.GetAllIds=function() return {50,101,102,103,104,105} end
function HaveQuestRewardData(id) return NATIVE[id]~=nil end
function GetQuestLogRewardMoney(id) return NATIVE[id].money end
function GetNumQuestLogRewards(id) return #NATIVE[id].fixed end
function GetNumQuestLogChoices(id) return #NATIVE[id].choices end
local function reward(row)
 local item=ITEMS[row[1]]
 return item.name,1,row[2],item.quality,row[3],row[1]
end
function GetQuestLogRewardInfo(index,id) return reward(NATIVE[id].fixed[index]) end
function GetQuestLogChoiceInfo(index,id) return reward(NATIVE[id].choices[index]) end
C_QuestLog.GetRequiredMoney=function(id) return NATIVE[id].cost end
C_QuestLog.IsEliteQuest=function(id) return NATIVE[id].elite end
C_QuestLog.GetSuggestedGroupSize=function(id) return NATIVE[id].group end
C_QuestLog.GetQuestTagInfo=function(id) return {tagID=NATIVE[id].tag} end
C_QuestInfoSystem={GetQuestRewardCurrencies=function(id) return NATIVE[id].currencies end}
function GetItemInfo(id)
 local item=ITEMS[id]
 if item then return item.name,"item:"..id,item.quality,1,item.required,"","",1,item.slot,1,item.price,item.class,item.sub end
end
C_Item=C_Item or {}; C_Item.GetItemInfo=GetItemInfo
'''
START = r'''
RECORDS=NS.questCatalog.get(); ME=NS.questCatalog.character()
function RANK(extra)
 local found={}
 for _,zone in ipairs(NS.zoneSuggestions.rank(RECORDS,ME,{
   maxFarm=0,maxKills=0,maxTravel=0,includeDrops=true,extra=extra or {}})) do
   for _,row in ipairs(zone.rows) do found[row.q.id]=row end
 end
 return found
end
'''

def game(style):
    return installed(style, FIXTURE+DATA, "minimap=true")


def start(g):
    g.run('QuestSharingZoneSuggestionsButton.scripts.OnClick(QuestSharingZoneSuggestionsButton)')
    g.advance(4)
    g.run(START)


def test_money_vendor_costs_and_unknown_policy(style):
    with game(style) as g:
        start(g)
        g.run('''
            assert(RANK({minMoney=2})[9202])
            assert(not RANK({minMoney=3})[9202])
            assert(not RANK({minMoney=1})[9200],"uncached is unknown, not a reward value")
            local partial=RANK({minMoney=1,allowUnknown=true})[9200]
            assert(partial and partial.filterUnknown["coin reward"])
            assert(not RANK({minMoney=1,allowUnknown=true})[9203],"known zero never passes a minimum")
            assert(RANK({minVendor=7})[9202].vendor==700,"fixed sum plus best choice, never sum alternatives")
            assert(not RANK({minVendor=8})[9202])
            assert(RANK({noMoney=true})[9202] and not RANK({noMoney=true})[9203])
            NATIVE[9202].cost=nil
            assert(not RANK({noMoney=true})[9202])
        ''')


def test_item_category_slot_quality_usable_and_specific_item(style):
    with game(style) as g:
        start(g)
        g.run('''
            assert(RANK({itemType="equipment",quality=2,usable=true,slot="INVTYPE_WEAPON"})[9202])
            assert(RANK({itemType="recipe"})[9202])
            assert(RANK({itemType="consumable"})[9202])
            assert(RANK({itemID=102})[9202] and not RANK({itemID=102})[9203])
            assert(not RANK({quality=3,usable=true})[9203],"all criteria must match the same item")
            assert(RANK({rewardType="currency"})[9203] and not RANK({rewardType="currency"})[9202])
            assert(not RANK({rewardType="none",allowUnknown=true})[9202],"known item rewards are not unknown")
            NATIVE[9202].fixed={}; NATIVE[9202].choices={}
            assert(not RANK({rewardType="none"})[9202],"positive inverse reward evidence conflicts with native empty data")
        ''')


def test_chain_reverse_links_positions_ready_and_repeatable_once(style):
    with game(style) as g:
        start(g)
        g.run('''
            assert(RANK()[96403].chain=="Chain start" and RANK()[96394].chain=="Chain end")
            assert(RANK({chain="standalone"})[9202] and not RANK({chain="standalone"})[96403])
            assert(RANK({chain="chain"})[96403] and RANK({chain="chain"})[96394])
            assert(not RANK({ready=true})[96394] and RANK({ready=true})[96403])
            DONE[96403]=true; ME=NS.questCatalog.character()
            assert(RANK({position="end"})[96394])
            RECORDS[9202].repeatable=true
            assert(not RANK()[9202] and RANK({repeatability="all"})[9202])
            local repeatable=RANK({repeatability="repeatable"})
            assert(repeatable[9202] and not repeatable[9203])
        ''')


def test_objective_types_difficulty_levels_and_item_costs(style):
    with game(style) as g:
        start(g)
        g.run('''
            assert(not RANK({include_kill=false})[9202] and RANK({include_kill=false})[9200])
            assert(not RANK({include_loot=false})[9200] and RANK({include_loot=false})[9202])
            assert(not RANK({include_delivery=false})[96403])
            assert(not RANK({minLevel=21})[9202] and not RANK({maxLevel=19})[9202])
            assert(RANK({noElite=true})[9202] and not RANK({noElite=true})[9203])
            assert(RANK({noDungeon=true})[9202] and not RANK({noDungeon=true})[9203])
            assert(RANK({maxGroup=1})[9202] and not RANK({maxGroup=1})[9203])
            assert(not RANK({noItems=true})[9200] and RANK({noItems=true})[9202])
        ''')


def test_xp_time_reputation_and_unknown_objective_estimates(style):
    with game(style) as g:
        start(g)
        g.run('''
            assert(not RANK({minXP=101})[9202])
            RECORDS[9202].xp=0
            assert(RANK()[9202] and not RANK({hideZero=true})[9202])
            RECORDS[9202].xp=100
            local row=RANK()[9202]
            assert(row.minutes>0 and row.xpPerMinute>0)
            assert(RANK({minRate=row.xpPerMinute})[9202])
            assert(not RANK({minRate=row.xpPerMinute+1})[9202])
            assert(not RANK({maxMinutes=0.01})[9202])
            RECORDS[9202].targets[1].required=nil
            assert(not RANK({minRate=1})[9202],"unknown objective counts are not free time")
            RECORDS[9202].targets[1].required=5
            RECORDS[9202].reputationReward={[10]=250,[20]=50}
            assert(RANK({minRep=300})[9202] and not RANK({minRep=301})[9202])
            assert(RANK({faction=10,minRep=250})[9202] and not RANK({faction=10,minRep=251})[9202])
            assert(not RANK({faction=30})[9202])
        ''')


def test_ui_no_text_inputs_sliders_pickers_and_invalidation(style):
    with game(style) as g:
        start(g)
        g.run('''
            NS.toggleSettings(true,"zoneSuggestions")
            local rows=0; local sliderIndex,pickerIndex
            for i,row in ipairs(NS.settingRows) do
                if row.tab=="zoneSuggestions" then
                    rows=rows+1
                    assert(row.kind~="text","Zone Suggestions must have no typed values")
                    if row.key=="zoneFilterMinMoney" then sliderIndex=i end
                    if row.key=="zoneFilterChain" then pickerIndex=i end
                end
            end
            assert(rows>40 and sliderIndex and pickerIndex)
            NS.settingsSlider(sliderIndex,250.3); assert(NS.db.zoneFilterMinMoney==250)
            NS.settingsSlider(sliderIndex,-10); assert(NS.db.zoneFilterMinMoney==0)
            NS.settingsClick(pickerIndex,"LeftButton"); assert(NS.db.zoneFilterChain=="standalone")
            NS.settingsClick(pickerIndex,"RightButton"); assert(NS.db.zoneFilterChain=="any")
            NS.openSettingPicker(pickerIndex)
            local choices=assert(QuestSharingFilterChoices)
            assert(choices:IsShown() and choices.point[1]=="CENTER")
            local picked=false
            for _,child in ipairs(choices.children) do
                if child.option and child.option.value=="standalone" then
                    child.scripts.OnClick(child,"LeftButton"); picked=true; break
                end
            end
            assert(picked and NS.db.zoneFilterChain=="standalone" and not choices:IsShown())
            NS.setSetting("zoneFilterChain","any")
            local window=NS._settingsWindow()
            local slider
            for _,row in ipairs(window.rows) do
                if row.index==sliderIndex then slider=row.slider end
                assert(not (row.edit and row.edit:IsShown()),"no visible edit boxes on filter rows")
            end
            assert(slider); slider:SetValue(3); assert(NS.db.zoneFilterMinMoney==3)
            local items=NS.zoneFilters.options("item")
            local found=false
            for _,item in ipairs(items) do if item.value==101 then found=true end end
            assert(found)
            NS.resetSettings(); assert(NS.db.zoneFilterMinMoney==0 and NS.db.zoneFilterChain=="any")
        ''')
        g.advance(2)


def test_inverse_rewards_and_cache_refresh_are_not_fabricated(style):
    with game(style) as g:
        start(g)
        g.run('''
            NATIVE[9202]=nil
            assert(RANK({itemID=101})[9202],"inverse links prove a positive item match")
            assert(not RANK({minVendor=1})[9202],"inverse links do not prove quantities or exclusive choices")
            NATIVE[9200]={money=500,cost=0,elite=false,group=0,tag=0,currencies={},fixed={},choices={}}
            assert(RANK({minMoney=5})[9200],"newly cached native values are read on refresh")
            assert(RANK({maxGroup=1})[9200],"native zero group size means solo")
            NS.zoneFilters.reset()
            local checkpoints=0
            local ok=pcall(function()
                NS.zoneFilters.prepare(RECORDS,function() checkpoints=checkpoints+1; if checkpoints==2 then error("cancel") end end)
            end)
            assert(not ok)
            assert(#NS.zoneFilters.options("item")==1,"never publish a partially built index")
            NS.zoneFilters.prepare(RECORDS)
            assert(#NS.zoneFilters.options("item")>1)
        ''')


def test_object_gathering_and_unknown_durations(style):
    with game(style) as g:
        start(g)
        g.run('''
            local target=RECORDS[9200].targets[1]
            target.sources[#target.sources+1]={kind="object",id=900}
            assert(RANK()[9200] and not RANK({include_gather=false})[9200])
            assert(not RANK({minRate=1})[9200],"object gathering has unknown work time")
            assert(RANK({minRate=1,allowUnknown=true})[9200].filterUnknown["XP per minute"])
            target.kind="event"
            assert(not RANK({include_other=false})[9200])
        ''')


if __name__ == "__main__":
    count=0
    for style in ("modern","classic"):
        for test in (test_money_vendor_costs_and_unknown_policy,
                     test_item_category_slot_quality_usable_and_specific_item,
                     test_chain_reverse_links_positions_ready_and_repeatable_once,
                     test_objective_types_difficulty_levels_and_item_costs,
                     test_xp_time_reputation_and_unknown_objective_estimates,
                     test_ui_no_text_inputs_sliders_pickers_and_invalidation,
                     test_inverse_rewards_and_cache_refresh_are_not_fabricated,
                     test_object_gathering_and_unknown_durations):
            test(style); count+=1
    print(f"Zone filters: {count} passed")
