-- Data-aware Zone Suggestions filters. Missing metadata stays unknown, never zero.
local ADDON, ns = "QuestSharing", QuestSharingNS
ns.inModule("zoneSuggestions")
local F, Q, U = {}, ns.questie, ns.optionalUI
ns.zoneFilters = F
local indexed, graph, itemQuests, itemChoices, factionChoices, dungeonQuests
local function call(fn, ...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m end
end
local function number(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge and n or nil
end
local function get(id, field) return Q.get("quest", id, field) end
local function option(value,label) return {value=value,label=label} end
local function sortOptions(rows)
    table.sort(rows,function(a,b) return a.label<b.label end)
    table.insert(rows,1,option(0,"Any")); return rows
end
function F.prepare(records, checkpoint)
    if indexed==records then return end
    local links, rewards, items, factions, factionSet, dungeons = {}, {}, {}, {}, {}, {}
    local dungeonData=ns.dungeonQuestData
    if dungeonData then
        for _,ids in pairs(dungeonData.quests) do for _,id in ipairs(ids) do dungeons[id]=true end end
    end
    for id in pairs(records) do links[id]={before=false,after=false} end
    local function edge(parent,child)
        parent=tonumber(parent)
        if not parent or parent==0 then return end
        parent=math.abs(parent)
        if links[child] then links[child].before=true end
        if links[parent] then links[parent].after=true end
    end
    for id,q in pairs(records) do
        for _,parent in ipairs(q.beforeAny or {}) do edge(parent,id) end
        for _,parent in ipairs(q.beforeAll or {}) do edge(parent,id) end
        edge(q.parentQuest,id); edge(q.availableStartingWith,id)
        for _,child in ipairs(get(id,"childQuests") or {}) do edge(id,child) end
        for faction in pairs(q.reputationReward or {}) do factionSet[faction]=true end
        if checkpoint then checkpoint() end
    end
    if Q.canEnumerate("item") then
        for _,id in ipairs(Q.ids("item") or {}) do
            local used=false
            for _,quest in ipairs(Q.get("item",id,"questRewards") or {}) do
                if records[quest] then
                    rewards[quest]=rewards[quest] or {}; rewards[quest][#rewards[quest]+1]=id; used=true
                end
            end
            if used then items[#items+1]=option(id,Q.get("item",id,"name") or ("Item "..id)) end
            if checkpoint then checkpoint() end
        end
    end
    for faction in pairs(factionSet) do
        local info=call(C_Reputation and C_Reputation.GetFactionDataByID,faction)
        factions[#factions+1]=option(faction,info and info.name or call(GetFactionInfoByID,faction) or ("Faction "..faction))
    end
    -- Publish atomically: cancelling a cooperative calculation cannot cache half an index.
    indexed,graph,itemQuests,itemChoices,factionChoices,dungeonQuests=records,links,rewards,sortOptions(items),sortOptions(factions),dungeons
end
function F.options(kind)
    return kind=="item" and (itemChoices or {option(0,"Any — open rankings to load items")})
        or (factionChoices or {option(0,"Any — open rankings to load factions")})
end
function F.reset() indexed,graph,itemQuests,itemChoices,factionChoices,dungeonQuests=nil,nil,nil,nil,nil,nil end

local function itemInfo(id)
    local fn=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name,_,quality,_,required,_,_,_,slot,_,price,class,sub
    if fn then
        local ok
        ok,name,_,quality,_,required,_,_,_,slot,_,price,class,sub=pcall(fn,id)
        if not ok then name=nil end
    end
    return {id=id,name=name or Q.get("item",id,"name"), quality=number(quality),required=number(required),
        slot=slot,price=number(price),class=number(class) or number(Q.get("item",id,"class")),
        sub=number(sub) or number(Q.get("item",id,"subClass"))}
end
local function cached(id) return call(HaveQuestRewardData,id)==true end
function F.metadata(q)
    local m={items={},itemsKnown=false}
    local ready=cached(q.id)
    if ready then
        m.money=number(call(GetQuestLogRewardMoney,q.id))
        m.cost=number(call(C_QuestLog and C_QuestLog.GetRequiredMoney,q.id))
        m.elite=call(C_QuestLog and C_QuestLog.IsEliteQuest,q.id)
        m.group=number(call(C_QuestLog and C_QuestLog.GetSuggestedGroupSize,q.id))
        if m.group==0 then m.group=1 end
        local tag=call(C_QuestLog and C_QuestLog.GetQuestTagInfo,q.id)
        local tags=Enum and Enum.QuestTag or {}
        if tag and type(tag.tagID)=="number" then
            m.dungeon=tag.tagID==(tags.Dungeon or 81) or tag.tagID==(tags.Raid or 62)
        end
        local fixed=number(call(GetNumQuestLogRewards,q.id))
        local choices=number(call(GetNumQuestLogChoices,q.id))
        if fixed and choices then
            m.itemsKnown=true
            local guaranteed,best,pricesKnown=0,0,true
            local function read(count,fn,isChoice)
                for i=1,count do
                    local name,_,qty,_,usable,id=call(fn,i,q.id)
                    if not id then
                        local link=call(GetQuestLogItemLink,isChoice and "choice" or "reward",i,q.id)
                        id=type(link)=="string" and tonumber(link:match("item:(%d+)")) or nil
                    end
                    if not id then m.itemsKnown=false; pricesKnown=false
                    else
                        local item=itemInfo(id); item.usable=usable; item.quantity=number(qty)
                        m.items[#m.items+1]=item
                        if not item.price or not item.quantity then pricesKnown=false
                        elseif isChoice then best=math.max(best,item.price*item.quantity)
                        else guaranteed=guaranteed+item.price*item.quantity end
                    end
                end
            end
            read(fixed,GetQuestLogRewardInfo,false); read(choices,GetQuestLogChoiceInfo,true)
            if pricesKnown then m.vendor=guaranteed+best end
        end
        local currencies=call(C_QuestInfoSystem and C_QuestInfoSystem.GetQuestRewardCurrencies,q.id)
        if type(currencies)=="table" then m.currency=#currencies>0 end
    end
    -- The inverse links establish positive reward matches, but do not establish
    -- that an unlinked quest has no rewards or which reward choices are exclusive.
    if #m.items==0 then
        for _,id in ipairs((itemQuests or {})[q.id] or {}) do m.items[#m.items+1]=itemInfo(id) end
    end
    local dungeons=ns.dungeonQuestData
    if (dungeonQuests or {})[q.id] or (dungeons and dungeons.names[q.area]) then m.dungeon=true end
    return m
end
local armor={WARRIOR=4,PALADIN=4,HUNTER=3,SHAMAN=3,ROGUE=2,DRUID=2,PRIEST=1,MAGE=1,WARLOCK=1}
local shields={WARRIOR=true,PALADIN=true,SHAMAN=true}
local weapons={WARRIOR={0,1,2,3,4,5,6,7,8,10,13,15,16,18,20},PALADIN={0,1,4,5,6,7,8,20},HUNTER={0,1,2,3,6,7,8,10,13,15,18,20},
    ROGUE={2,3,4,7,13,15,16,18,20},PRIEST={4,10,15,19,20},MAGE={7,10,15,19,20},WARLOCK={7,10,15,19,20},SHAMAN={0,1,4,5,10,13,15,20},DRUID={4,5,10,15,20}}
local function usable(item,me)
    if item.usable~=nil then return item.usable end
    if not item.required or not item.class or not item.sub or not item.slot then return nil end
    if item.required>me.level then return false end
    local _,class=call(UnitClass,"player")
    if item.class==2 then
        if not weapons[class] then return nil end
        for _,sub in ipairs(weapons[class]) do if item.sub==sub then return true end end
        return false
    elseif item.class==4 then
        if item.sub==6 then return shields[class]==true end
        if item.sub==0 then return true end
        local cap=armor[class]; if not cap then return nil end
        if me.level<40 and (class=="WARRIOR" or class=="PALADIN" or class=="HUNTER" or class=="SHAMAN") then cap=cap-1 end
        if item.sub>=7 then return ({[7]="PALADIN",[8]="DRUID",[9]="SHAMAN"})[item.sub]==class end
        return item.sub>=1 and item.sub<=cap
    end
    return false
end
local function rowUnknown(row,key) row.unknown=true; row.filterUnknown=row.filterUnknown or {}; row.filterUnknown[key]=true end
function F.accept(q,row,me,f)
    f=f or {}
    local function check(value,match,key)
        if value==nil then rowUnknown(row,key); return f.allowUnknown==true end
        return match(value)
    end
    local function minimum(value,limit,key)
        return not limit or limit<=0 or check(value,function(n) return n>=limit end,key)
    end
    local function maximum(value,limit,key)
        return not limit or limit<=0 or check(value,function(n) return n<=limit end,key)
    end
    if not minimum(row.xp,f.minXP,"quest XP") or (f.hideZero and row.xp==0) then return false end
    local link=(graph or {})[q.id] or {before=false,after=false}
    local chain=link.before or link.after
    row.chain=chain and (not link.before and "Chain start" or (not link.after and "Chain end" or "Chain step")) or "Standalone"
    if f.chain=="standalone" and chain or f.chain=="chain" and not chain then return false end
    if f.position=="start" and (link.before or not link.after)
        or f.position=="middle" and not (link.before and link.after)
        or f.position=="end" and (not link.before or link.after) then return false end
    local req=ns.questCatalog.requirements(q,me)
    if f.ready and not me.active[q.id] and req then return false end
    if f.prereqs=="with" and not link.before or f.prereqs=="without" and link.before then return false end
    if f.repeatability=="repeatable" and not q.repeatable then return false end
    if f.repeatability~="all" and f.repeatability~="repeatable" and q.repeatable then return false end
    if not minimum(q.level>0 and q.level or nil,f.minLevel,"quest level")
        or not maximum(q.level>0 and q.level or nil,f.maxLevel,"quest level") then return false end
    if not maximum(#q.targets,f.maxObjectives,"objectives") then return false end
    local kinds,hasItems,hasPurchased,purchaseUnknown={},false,false,false
    for _,t in ipairs(q.targets) do
        if t.kind=="kill" then kinds.kill=true
        elseif t.kind=="loot" then
            hasItems=true
            local object=false
            for _,src in ipairs(t.sources) do if src.kind=="object" then object=true end end
            kinds[object and "gather" or "loot"]=true
            local vendors=Q.get("item",t.itemID,"vendors")
            if #t.sources==0 then
                if type(vendors)=="table" and #vendors>0 then hasPurchased=true else purchaseUnknown=true end
            end
        elseif t.kind=="object" then kinds.gather=true
        elseif t.kind=="explore" then kinds.explore=true
        else kinds.other=true end
    end
    for _,id in ipairs(get(q.id,"requiredSourceItems") or {}) do
        local drops,objects,vendors=Q.get("item",id,"npcDrops"),Q.get("item",id,"objectDrops"),Q.get("item",id,"vendors")
        local farmable=(type(drops)=="table" and #drops>0) or (type(objects)=="table" and #objects>0)
        if not farmable then
            if type(vendors)=="table" and #vendors>0 then hasPurchased=true else purchaseUnknown=true end
        end
    end
    if #q.targets==0 then kinds.delivery=true end
    for _,kind in ipairs({"kill","loot","gather","delivery","explore","other"}) do
        if kinds[kind] and f["include_"..kind]==false then return false end
    end
    if f.noPurchased and purchaseUnknown and not check(nil,function(v)return v end,"purchase requirements") then return false end
    if f.noPurchased and hasPurchased or f.noItems and (hasItems or next(get(q.id,"requiredSourceItems") or {})) then return false end
    local durationUnknown=row.objectiveUnknown or row.mobXPUnknown
    local killSeconds=ns.questCalibration and ns.questCalibration.killSeconds() or 10
    local interactionSeconds=ns.questCalibration and ns.questCalibration.interactionSeconds() or 3
    local count=0
    for _,work in pairs(row.work) do
        local n=work.kill; for _,kills in pairs(work.loot) do n=math.max(n,kills) end
        count=count+n
    end
    -- Unknown interaction/event duration is not free. Deliveries have travel and
    -- two interactions; combat/object gathering needs measured or known counts.
    for _,t in ipairs(q.targets) do
        if t.kind~="kill" and t.kind~="loot" then durationUnknown=true end
        if t.kind=="loot" then
            for _,source in ipairs(t.sources) do if source.kind=="object" then durationUnknown=true end end
        end
    end
    if row.travel and not durationUnknown then
        row.minutes=row.travel+(count*killSeconds+2*interactionSeconds)/60
        if row.minutes>0 and row.mobXP~=nil then row.xpPerMinute=(row.xp+row.mobXP)/row.minutes end
    end
    if not maximum(row.minutes,f.maxMinutes,"completion time") or not minimum(row.xpPerMinute,f.minRate,"XP per minute") then return false end
    local needMeta=(f.minMoney or 0)>0 or (f.minVendor or 0)>0 or f.rewardType and f.rewardType~="any"
        or f.itemType and f.itemType~="any" or (f.itemID or 0)>0 or f.slot and f.slot~="any" or (f.quality or 0)>0 or f.usable
        or f.noMoney or f.noElite or f.noDungeon or (f.maxGroup or 0)>0
    if needMeta then
        local m=F.metadata(q); row.money=m.money; row.vendor=m.vendor
        if not minimum(m.money,f.minMoney and f.minMoney*100,"coin reward") or not minimum(m.vendor,f.minVendor and f.minVendor*100,"vendor reward value") then return false end
        if f.noMoney and not check(m.cost,function(v)return v==0 end,"required money") then return false end
        if f.noElite and not check(m.elite,function(v) return not v end,"elite status") then return false end
        if f.noDungeon and not check(m.dungeon,function(v) return not v end,"dungeon status") then return false end
        if not maximum(m.group,f.maxGroup,"group size") then return false end
        if f.rewardType=="currency" and not check(m.currency,function(v) return v end,"currency rewards") then return false end
        if f.rewardType=="none" then
            local empty
            if m.itemsKnown and m.currency~=nil then empty=#m.items==0 and m.currency==false end
            if not check(empty,function(v)return v end,"no item/currency rewards") then return false end
        end
        local itemFilter=f.rewardType=="items" or f.itemType and f.itemType~="any" or (f.itemID or 0)>0
            or f.slot and f.slot~="any" or (f.quality or 0)>0 or f.usable
        if itemFilter then
            local found,unknown=false,not m.itemsKnown
            for _,item in ipairs(m.items) do
                local match,missing=true,false
                local function criterion(value,fn)
                    if value==nil then missing=true elseif not fn(value) then match=false end
                end
                if (f.itemID or 0)>0 and item.id~=f.itemID then match=false end
                if f.itemType and f.itemType~="any" then
                    criterion(item.class,function(c) return f.itemType=="equipment" and (c==2 or c==4)
                        or f.itemType=="consumable" and c==0 or f.itemType=="recipe" and c==9 end)
                end
                if f.slot and f.slot~="any" then criterion(item.slot,function(v)return v==f.slot end) end
                if (f.quality or 0)>0 then criterion(item.quality,function(v)return v>=f.quality end) end
                if f.usable then
                    criterion(item.class,function(v)return v==2 or v==4 end)
                    criterion(usable(item,me),function(v)return v end)
                end
                if match and not missing then found=true end
                if match and missing then unknown=true end
            end
            if not found then
                local value=false
                if unknown then value=nil end
                if not check(value,function(v)return v end,"reward items") then return false end
            end
        end
    end
    local rep=0
    for faction,value in pairs(q.reputationReward or {}) do
        if (f.faction or 0)==0 or faction==f.faction then rep=rep+math.max(0,value) end
    end
    if (f.faction or 0)>0 and rep==0 or not minimum(rep,f.minRep,"reputation gain") then return false end
    return true
end

local saved={minXP="MinXP",hideZero="HideZero",minRate="MinRate",minMoney="MinMoney",minVendor="MinVendor",
    rewardType="RewardType",itemType="ItemType",itemID="ItemID",slot="Slot",quality="Quality",usable="Usable",
    chain="Chain",position="Position",ready="Ready",prereqs="Prereqs",repeatability="Repeatability",
    minLevel="MinLevel",maxLevel="MaxLevel",noElite="NoElite",noDungeon="NoDungeon",maxGroup="MaxGroup",
    maxObjectives="MaxObjectives",maxMinutes="MaxMinutes",noMoney="NoMoney",noPurchased="NoPurchased",noItems="NoItems",
    faction="Faction",minRep="MinRep",allowUnknown="AllowUnknown"}
function F.settings()
    local out={}
    for key,suffix in pairs(saved) do out[key]=ns.db["zoneFilter"..suffix] end
    for _,kind in ipairs({"kill","loot","gather","delivery","explore","other"}) do
        out["include_"..kind]=ns.db["zoneFilterObjective_"..kind]
    end
    return out
end

ns.dataWork.onPurge("Zone filters",F.reset)
