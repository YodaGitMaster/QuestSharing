-- Explicit-open quest catalogue. Dungeon association follows quest locations, not reward equipment or pickup zone.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("dungeons")          -- Modules.lua: marks this tool's addon as loaded
-- The right-click quest menu is the Sharing tool's (Menu.lua, QuestSharing_Sharing): it may not be loaded.
local function closeQuestMenu() if ns.closeQuestMenu then ns.closeQuestMenu() end end
local D, Q, E, U, S, C = {}, ns.questie, ns.equipmentUI, ns.optionalUI, ns.style, ns.compat
ns.dungeonQuests = D
local window, filters, records, results, places = nil, nil, {}, {}, {}
local ready, loading, page, progress, total = false, false, 1, 0, 0
local selected, message, generation = nil, "Open to read dungeon quests.", 0
local filterError
-- Whole-catalogue quest links from the last scan: chainPrev[id][before]=required, chainNext[id][after]=required.
-- "required" = the later quest cannot be taken without the earlier one (so finishing it proves the earlier one is done).
local chainPrev, chainNext = {}, {}
local chainLead = {} -- chainLead[after][before]=true: an optional lead-in (breadcrumb) that only points you to `after`
local depthOf = {} -- result id -> nesting level in the list
local pageStarts = {1} -- first result index of each page: a chain that fits on one page is never split
local refreshPending=false
local focusTarget -- the dungeon you stood in when the window opened; chosen once the list is read (no tie: no choice)
local redraw=false -- a filter changed: the details are drawn again even if the same quest stays selected
-- What the last scan read: its faction, class and level filters. Quests outside them were skipped by one cheap read each,
-- so a filter that widens past this needs a new scan (D.refresh), and one that narrows does not.
local scope
local menuEntry, menuQuest -- what D.menu last opened, to tell our right-click menu from other windows' menus
local PAGE, OWNER, REWARDS_OWNER = 8, "dungeonQuests", "dungeonQuestRewards" -- 8 rows of 48 px on the quests page
local FOREGROUND_MS = 8 -- the player is waiting on this visible list; it reads ~18 fields per quest
local rewardIndex, rewardsReady, rewardsLoading = {}, false, false
local hovered, showHover
local paint
local entranceOf -- defined with the route below; the dungeon header pins it
local bossLists = {} -- area -> {byItem={[itemID]=boss name}} from ns.loot.bossesOf, or LOADING; read on item hover / click
local LOADING = {}
local pendingOpen -- {area, id}: an item clicked while its dungeon's boss list was loading; dropped on quest / tab change or leaving the item
local wantQuest -- a quest D.openQuest asked for while its filter reset rescans; opened when the scan ends
-- Memory: the catalogue is read once and kept for the session; only Settings "Purge" (D.purge) or switching the addon
-- off (D.close) frees it. A paused scan still holds its tables, so the jobs go too.
local function release()
    ns.dataWork.keep(OWNER)
    generation=generation+1
    ns.dataWork.cancel(OWNER);ns.dataWork.cancel(REWARDS_OWNER)
    records,results,places={}, {}, {}
    chainPrev,chainNext,depthOf,chainLead={}, {}, {}, {}
    rewardIndex,rewardsReady,rewardsLoading={},false,false
    bossLists={}
    ready,loading,progress,total,selected,hovered,scope=false,false,0,0,nil,nil,nil
    if window then for _,row in ipairs(window.rows or {}) do row.result=nil end end
end
local function number(v) return tonumber(v) or 0 end
local function enums() return type(LibQuestieDB)=="table" and LibQuestieDB.Enum or {} end
local function areaName(area)
    return U.call(C_Map and C_Map.GetAreaInfo,area) or U.call(GetAreaInfo,area)
        or (ns.dungeonQuestData and ns.dungeonQuestData.names[area]) or ("Dungeon area "..area)
end
local function defaults(mine)
    local _,class=U.call(UnitClass,"player")
    return {dungeon=0,faction=mine and U.call(UnitFactionGroup,"player") or "All factions",
        class=mine and class or "All classes",level=math.max(1,number(U.call(UnitLevel,"player"))),
        allLevels=not mine,hideCompleted=false,hideLog=false,text=""}
end
local function shown() return window and ns.db.enabled and E.visible(OWNER) end
local function completed(id)
    return U.call((C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted,id)==true
end
local function inLog(id) return C.findEntry(id)~=nil end -- taken: in the quest log right now
local function finished(id,seen)
    if completed(id) then return true,false end
    seen=seen or {}
    if seen[id] then return false end
    seen[id]=true
    -- A later step that needs this one is done -> this one was done too (or can no longer be taken).
    -- Every quest this one leads to is done (even if each only needs "any one of" several earlier quests, and this is
    -- just one of those): nothing is left for it to unlock, so it is pointless to go and take it.
    -- "Done" for the quest it leads to also counts when you already took it: the game stops offering a lead-in then.
    local count,everyDone=0,true
    for after,required in pairs(chainNext[id] or {}) do
        count=count+1
        if inLog(after) or finished(after,seen) then
            if required then return true,true end
        else everyDone=false end
    end
    if count>0 and everyDone then return true,true end
    return false
end
local function playerLevel() return tonumber(U.call(UnitLevel,"player")) end
-- Can my character take it now: level reached (and not above a level cap), and not a quest for the other faction.
local function canTake(r)
    local level=playerLevel()
    if level and (r.required>level or (r.max>0 and level>r.max)) then return false end
    local mask=enums().factionRaceMasks and enums().factionRaceMasks[U.call(UnitFactionGroup,"player") or ""]
    if mask and r.races~=0 and not ns.maskOverlaps(r.races,mask) then return false,"faction" end
    local _,class=U.call(UnitClass,"player")
    local classMask=class and enums().classKeys and enums().classKeys[class]
    if classMask and r.classes~=0 and not ns.maskOverlaps(r.classes,classMask) then return false,"class" end
    return true
end
-- ===== Keyword colours: every kind of keyword has its own colour, on parchment (KW) and on the dark list (KW_ROW) =====
local KW={npc="|cff006666",place="|cff8a4000",num="|cff8a1a6a",quest="|cff8a0c0c",item="|cff6a4a00",dungeon="|cff1a2a6a",
    done="|cff0d6e0d",log="|cff8a5a00",bad="|cff9a1a1a"}
local KW_ROW={npc="|cffffffff",place="|cffffc080",num="|cffff9ad8",dungeon="|cffa0c0ff"}
local KW_ROUTE={npc="|cffffffff",place="|cffffc080",num="|cffff9ad8",quest="|cffffd100",item="|cff9fe6ff"} -- the route window (dark stone)
local ROUTE_RIDE=false
local function kw(kind,text,palette) return (palette or KW)[kind]..tostring(text).."|r" end
local function escape(text) return (string.gsub(text,"[%^%$%(%)%%%.%[%]%*%+%-%?]","%%%0")) end
-- Colour numbers, then known names, inside plain text (never inside existing colour codes: numbers go first).
local function highlight(text,names,palette)
    palette=palette or KW
    text=string.gsub(text,"%d[%d,%.]*",function(n)
        local tail=string.match(n,"[,%.]+$") or "" -- "10." at the end of a sentence: the dot is not part of the number
        return palette.num..string.sub(n,1,#n-#tail).."|r"..tail
    end)
    local seen={}
    for _,pair in ipairs(names or {}) do
        local name,kind=pair[1],pair[2]
        local inside=false
        for done in pairs(seen) do if type(name)=="string" and string.find(done,name,1,true) then inside=true;break end end
        if type(name)=="string" and #name>2 and not inside and palette[kind] then
            seen[name]=true
            text=string.gsub(text,escape(name),palette[kind]..name.."|r")
        end
    end
    return text
end
-- "NPC — Zone 12.3, 45.6" with the NPC and the place in their colours.
local function placeText(p,palette)
    palette=palette or KW
    if not p then return "unknown" end
    local source=p.source
    local who=source.startsFrom and ("item "..kw("item",source.startsFrom.name or source.startsFrom.id,palette.item and palette or KW).." from "..kw("npc",source.name or "?",palette))
        or kw("npc",source.name or "unknown",palette)
    return who,(p.point and kw("place",Q.where(p.point),palette) or "location unknown")
end
local function bold(t,color)
    if t.SetShadowColor then t:SetShadowColor(color[1],color[2],color[3],1) end
    if t.SetShadowOffset then t:SetShadowOffset(1,0) end
end

local function classChoices()
    local list={{value="All classes",label="All classes"}}
    local keys={}
    for key,mask in pairs(enums().classKeys or {}) do
        if type(mask)=="number" and mask>0 and not string.find(key,"ALL",1,true) and key~="NONE" then keys[#keys+1]=key end
    end
    table.sort(keys)
    for _,key in ipairs(keys) do
        list[#list+1]={value=key,label=(LOCALIZED_CLASS_NAMES_MALE or {})[key] or key}
    end
    return list
end
local function currentDungeon()
    local name,kind
    if type(GetInstanceInfo)=="function" then
        local ok,n,k=pcall(GetInstanceInfo)
        if ok then name,kind=n,k end
    end
    local inside,instanceType=U.call(IsInInstance)
    if inside==false or (kind or instanceType)~="party" then return end
    local subzone=U.call(GetSubZoneText)
    name=type(name)=="string" and name~="" and name or U.call(GetRealZoneText)
    return {name=name,subzone=type(subzone)=="string" and subzone~="" and subzone or nil}
end
-- Same rule as Instance drops: the best name match wins, and a tie chooses nothing.
local function focusCurrentDungeon()
    local target=focusTarget
    focusTarget=nil
    if not target then return end
    local best,score,tied=nil,0,false
    for area,place in pairs(places) do
        local rank=(place.name==target.subzone and 20 or 0)+(place.name==target.name and 10 or 0)
        if rank>score then best,score,tied=area,rank,false elseif rank>0 and rank==score then tied=true end
    end
    if best and not tied then filters.dungeon,page=best,1 end
end

local function covers(done,f)
    if done.faction~="All factions" and f.faction~=done.faction then return false end
    if done.class~="All classes" and f.class~=done.class then return false end
    return done.allLevels or (not f.allLevels and f.level<=done.level)
end

function D.search(f)
    filters=f or filters or defaults()
    results={};pageStarts={1}
    local mask=enums().factionRaceMasks and enums().factionRaceMasks[filters.faction]
    local class=enums().classKeys and enums().classKeys[filters.class]
    filterError=nil
    if (filters.faction~="All factions" and not mask) or (filters.class~="All classes" and not class) then
        filterError="This QuestieDB cannot filter by class or faction. Install or update QuestieDB (see /qs questie), or use All quests."
        return results
    end
    local needle=string.lower(filters.text or "")
    for _,r in pairs(records) do
        if (filters.dungeon==0 or r.dungeons[filters.dungeon])
            and (filters.allLevels or (r.required<=filters.level and (r.max==0 or filters.level<=r.max)))
            and (filters.class=="All classes" or r.classes==0 or (class and ns.maskOverlaps(r.classes,class)))
            and (filters.faction=="All factions" or r.races==0 or (mask and ns.maskOverlaps(r.races,mask)))
            and (not filters.hideCompleted or not finished(r.id))
            and (not filters.hideLog or not inLog(r.id))
            and (needle=="" or string.find(string.lower(r.name.." "..r.id.." "..r.dungeonText),needle,1,true)) then
            results[#results+1]=r
        end
    end
    table.sort(results,function(a,b)
        if filters.dungeon==0 and a.dungeonText~=b.dungeonText then return a.dungeonText<b.dungeonText end
        if a.level~=b.level then return a.level<b.level end
        if a.name~=b.name then return a.name<b.name end
        return a.id<b.id
    end)
    -- Nest chains: a step directly follows the earlier step it needs, one level deeper (only steps that are listed).
    local inList={};for _,r in ipairs(results) do inList[r.id]=r end
    local ordered,placed={},{}
    depthOf={}
    local function place(r,depth)
        if placed[r.id] then return end
        placed[r.id]=true;depthOf[r.id]=depth;ordered[#ordered+1]=r
        local kids={}
        for after in pairs(chainNext[r.id] or {}) do if inList[after] then kids[#kids+1]=inList[after] end end
        table.sort(kids,function(a,b) if a.level~=b.level then return a.level<b.level end;return a.id<b.id end)
        for _,kid in ipairs(kids) do place(kid,depth+1) end
    end
    for _,r in ipairs(results) do
        local top=true
        for before in pairs(chainPrev[r.id] or {}) do if inList[before] then top=false;break end end
        if top then place(r,0) end
    end
    for _,r in ipairs(results) do place(r,0) end -- anything a loop left out
    results=ordered
    -- Pages: start a new page rather than split a chain (top step + its nested steps) that fits on one page.
    pageStarts={1}
    local count,index=0,1
    while index<=#results do
        local size=1
        while results[index+size] and (depthOf[results[index+size].id] or 0)>0 do size=size+1 end
        if count>0 and size<=PAGE and count+size>PAGE then pageStarts[#pageStarts+1]=index;count=0 end
        for k=index,index+size-1 do
            if count==PAGE then pageStarts[#pageStarts+1]=k;count=0 end
            count=count+1
        end
        index=index+size
    end
    return results
end

-- Cache only repeated source associations (bounded to 256); no item catalogue enumeration or native item reads.
local function memberships(id,read,sourceCache)
    local found={}
    local function add(area) local dungeon=ns.loot.dungeonOf(area);if dungeon then found[dungeon]=true end end
    add(read("quest",id,"zoneOrSort"))
    local function source(kind,sourceID,collect)
        local key=kind..":"..tostring(sourceID)
        local areas=sourceCache[key]
        if not areas then
            areas={outside=false,known=false}
            local spawns=read(kind,sourceID,"spawns")
            for area,points in pairs(type(spawns)=="table" and spawns or {}) do
                if type(points)=="table" and next(points) then
                    areas.known=true
                    local dungeon=ns.loot.dungeonOf(area)
                    if dungeon then areas[#areas+1]=dungeon else areas.outside=true end
                end
            end
            sourceCache.slot=(sourceCache.slot or 0)%256+1
            sourceCache.keys=sourceCache.keys or {}
            local old=sourceCache.keys[sourceCache.slot]
            if old then sourceCache[old]=nil end
            sourceCache.keys[sourceCache.slot],sourceCache[key]=key,areas
        end
        if collect~=false then for _,area in ipairs(areas) do add(area) end end
        return areas
    end
    local function sources(kind,ids,rows)
        for _,value in ipairs(type(ids)=="table" and ids or {}) do
            local sourceID=rows and type(value)=="table" and value[1] or value
            if type(sourceID)=="number" then source(kind,sourceID) end
        end
    end
    local function item(itemID,starter)
        local areas,outside={},false
        for _,kind in ipairs({"npc","object"}) do
            local ids=read("item",itemID,kind=="npc" and "npcDrops" or "objectDrops")
            for _,from in ipairs(type(ids)=="table" and ids or {}) do
                local locations=source(kind,from,false)
                if locations.outside or not locations.known then outside=true end
                for _,area in ipairs(locations) do areas[area]=true end
            end
        end
        -- Shared cloth, leather, food and crafted goods do not make every collection quest a dungeon quest.
        if starter or not outside then for area in pairs(areas) do add(area) end end
    end
    for _,field in ipairs({"startedBy","finishedBy"}) do
        local by=read("quest",id,field)
        if type(by)=="table" then
            sources("npc",by[1]);sources("object",by[2])
            for _,itemID in ipairs(type(by[3])=="table" and by[3] or {}) do item(itemID,true) end
        end
    end
    local objectives=read("quest",id,"objectives")
    if type(objectives)=="table" then
        sources("npc",objectives[1],true);sources("object",objectives[2],true)
        for _,row in ipairs(type(objectives[3])=="table" and objectives[3] or {}) do
            if type(row)=="table" and type(row[1])=="number" then item(row[1]) end
        end
        for _,row in ipairs(type(objectives[5])=="table" and objectives[5] or {}) do
            if type(row)=="table" then sources("npc",row[1]) end
        end
    end
    local trigger=read("quest",id,"triggerEnd")
    for area in pairs(type(trigger)=="table" and type(trigger[2])=="table" and trigger[2] or {}) do add(area) end
    -- Wowhead's per-dungeon quest lists (DungeonQuestData.lua): new Forever dungeons and quests Questie files outdoors
    local known=ns.dungeonQuestData and ns.dungeonQuestData.areasOf(id)
    for _,area in ipairs(known or {}) do found[area]=true end
    return found
end

-- The saved list (ns.dataWork.saved) per filter scope: the dungeon quests plus every quest linked to one of them, so a
-- scan of only those IDs builds the same records, chains and chain names as a scan of the whole catalogue.
local SAVED="dungeonQuests"
local function savedScope(f) return table.concat({tostring(f.faction),tostring(f.class),f.allLevels and "all" or tostring(f.level)},"|") end
local function linkedIDs(all)
    local keep={}
    local function each(r,fn)
        for _,list in ipairs({r.beforeAny,r.beforeAll}) do if type(list)=="table" then for _,v in ipairs(list) do fn(v) end end end
        if type(r.crumbs)=="table" then for _,v in ipairs(r.crumbs) do fn(v) end else fn(r.crumbs) end
        fn(r.next);fn(r.crumbFor);fn(r.availUntil);for _,v in ipairs(r.inferred or {}) do fn(v) end
    end
    for id,r in pairs(all) do
        if records[id] then
            keep[id]=true
            each(r,function(v) v=math.abs(number(v)); if all[v] then keep[v]=true end end)
        else
            each(r,function(v) if records[math.abs(number(v))] then keep[id]=true end end)
        end
    end
    return ns.dataWork.sortedKeys(keep)
end
function D.scan(full)
    if not shown() then return false end
    closeQuestMenu();E.dismissMenu();ns.dataWork.cancel(OWNER)
    ns.dataWork.cancel(REWARDS_OWNER)
    filters=filters or defaults(true)
    scope={faction=filters.faction,class=filters.class,level=filters.level,allLevels=filters.allLevels}
    local gate={level=not filters.allLevels and filters.level or nil,noMax=true}
    if filters.faction~="All factions" then gate.raceMask=enums().factionRaceMasks and enums().factionRaceMasks[filters.faction] end
    if filters.class~="All classes" then gate.classMask=enums().classKeys and enums().classKeys[filters.class] end
    rewardIndex,rewardsReady,rewardsLoading={},false,false
    generation=generation+1
    local token=generation
    records,results,places={}, {}, {}
    chainPrev,chainNext,depthOf,chainLead={}, {}, {}, {}
    ready,loading,progress,total,filterError=false,true,0,0,nil
    message="No dungeon quest list yet. Install or update QuestieDB (see /qs questie)."
    local key=savedScope(filters)
    ns.dataWork.start(OWNER,function()
        local saved=full~=true and ns.dataWork.saved(SAVED,key)
        local ids=saved or Q.ids("quest")
        if type(ids)~="table" then loading=false;paint();return end
        total=#ids
        local cache,all,seeds={},{},{}
        local function read(kind,id,key) local value=Q.get(kind,id,key);ns.dataWork.checkpoint();return value end
        for _,id in ipairs(ids) do
            -- Only single numbers are read until a quest passes the filters; its spawns and objectives wait for that.
            local name=not Q.questGate(id,gate) and read("quest",id,"name")
            if type(name)=="string" and name~="" then
                local r={id=id,name=name,level=number(read("quest",id,"questLevel")),
                    required=number(read("quest",id,"requiredLevel")),max=number(read("quest",id,"requiredMaxLevel")),
                    classes=number(read("quest",id,"requiredClasses")),races=number(read("quest",id,"requiredRaces")),
                    beforeAny=read("quest",id,"preQuestSingle"),beforeAll=read("quest",id,"preQuestGroup"),
                    next=read("quest",id,"nextQuestInChain"),dungeons=memberships(id,read,cache),
                    -- Other ways Questie says "this quest only leads to that one, and goes away once that one is done".
                    crumbFor=read("quest",id,"breadcrumbForQuestId"),crumbs=read("quest",id,"breadcrumbs"),
                    availUntil=read("quest",id,"availableUntilCompleted")}
                all[id]=r
                if next(r.dungeons) then seeds[#seeds+1]=r end
            end
            progress=progress+1
            if progress%100==0 then paint() end
            ns.dataWork.yield()
        end
        -- Chain membership is separate from what a step asks the player to do (a chain can include talk-only steps).
        local isPre={}
        local function link(before,after,required,lead)
            before,after=math.abs(number(before)),math.abs(number(after))
            if before==0 or after==0 or before==after then return end
            if lead then
                if not (isPre[after] and isPre[after][before]) then chainLead[after]=chainLead[after] or {};chainLead[after][before]=true end
            else
                isPre[after]=isPre[after] or {};isPre[after][before]=true
                if chainLead[after] then chainLead[after][before]=nil end
            end
            chainNext[before]=chainNext[before] or {};chainPrev[after]=chainPrev[after] or {}
            if required or chainNext[before][after]==nil then chainNext[before][after]=required==true;chainPrev[after][before]=required==true end
            if all[before] then
                all[before].chainAfter=all[before].chainAfter or {}
                all[before].chainAfter[after]=all[after] and all[after].name or ("Quest "..after)
            end
            if all[after] then
                all[after].chainBefore=all[after].chainBefore or {}
                all[after].chainBefore[before]=all[before] and all[before].name or ("Quest "..before)
            end
        end
        for _,r in pairs(all) do
            -- "any one of" several prerequisites does not prove which one was done; a single or an "all" list does.
            -- (Unrolled, no throwaway tables: this runs once per quest of the whole catalogue.)
            local anyOf,allOf=r.beforeAny,r.beforeAll
            if type(anyOf)=="table" then for _,before in ipairs(anyOf) do link(before,r.id,#anyOf==1) end end
            if type(allOf)=="table" then for _,before in ipairs(allOf) do link(before,r.id,true) end end
            -- Questie's nextQuestInChain: once the next quest is active or done this one is no longer offered. When that
            -- next quest does not list this one as a prerequisite, this one is an optional lead-in (a "go and speak to" quest).
            if number(r.next)>0 then link(r.id,r.next,true,true) end
            if number(r.crumbFor)>0 then link(r.id,r.crumbFor,true,true) end
            if type(r.crumbs)=="table" then for _,crumb in ipairs(r.crumbs) do link(crumb,r.id,true,true) end
            else link(number(r.crumbs),r.id,true,true) end
            if number(r.availUntil)>0 then link(r.id,r.availUntil,true,true) end
            ns.dataWork.yield()
        end
        -- Questie often records no link at all for a "go and speak to X" quest (e.g. "Seeking Caitlin" -> "Lost in the
        -- Thicket Things"). Infer it: a talk-only quest of a dungeon that ends at an NPC who starts a quest of the same
        -- dungeon, with no prerequisite of its own, leads to that quest.
        local function npcs(list) return type(list)=="table" and type(list[1])=="table" and list[1] or {} end
        local function filled(v) return type(v)=="table" and next(v)~=nil end
        local startsAt={}
        for _,seed in ipairs(seeds) do
            seed.starters=npcs(read("quest",seed.id,"startedBy"))
            for _,npc in ipairs(seed.starters) do startsAt[npc]=startsAt[npc] or {};table.insert(startsAt[npc],seed) end
        end
        local function sharesDungeon(a,b) for area in pairs(a.dungeons) do if b.dungeons[area] then return true end end end
        for _,seed in ipairs(seeds) do
            -- A lead-in starts a chain and is handed out by an NPC (a "return to X" step started by an item is a chain's end).
            local talkOnly=#seed.starters>0 and not chainNext[seed.id] and not chainPrev[seed.id]
            for _,key in ipairs({"triggerEnd","extraObjectives","requiredSourceItems"}) do
                if talkOnly and filled(read("quest",seed.id,key)) then talkOnly=false end
            end
            local objectives=talkOnly and read("quest",seed.id,"objectives")
            if type(objectives)=="table" then for _,part in pairs(objectives) do if filled(part) then talkOnly=false end end end
            if talkOnly and (number(read("quest",seed.id,"sourceItemId"))>0 or number(read("quest",seed.id,"specialFlags"))%4>=2) then talkOnly=false end
            if talkOnly then
                local targets,mine={}, {}
                for _,npc in ipairs(seed.starters) do mine[npc]=true end
                for _,npc in ipairs(npcs(read("quest",seed.id,"finishedBy"))) do
                    for _,t in ipairs(not mine[npc] and startsAt[npc] or {}) do
                        if t.id~=seed.id and not filled(t.beforeAny) and not filled(t.beforeAll) and not chainPrev[t.id]
                            and sharesDungeon(seed,t) and (seed.races==t.races or seed.races==0 or t.races==0) then targets[#targets+1]=t end
                    end
                end
                -- One target: finishing it proves this one is pointless. Several: only when all of them are done.
                for _,t in ipairs(targets) do link(seed.id,t.id,#targets==1,true);seed.inferred=seed.inferred or {};seed.inferred[#seed.inferred+1]=t.id end
            end
            ns.dataWork.yield()
        end
        -- Include outdoor preparation quests and explicit follow-ups, with cycle guards per dungeon.
        for _,seed in ipairs(seeds) do
            local direct={};for area in pairs(seed.dungeons) do direct[#direct+1]=area end
            for _,area in ipairs(direct) do
                local seen={}
                local function include(id,role)
                    id=math.abs(number(id))
                    local r=all[id]
                    if not r or seen[id] then return end
                    seen[id]=true
                    r.dungeons[area]=r.dungeons[area] or role
                    local anyOf,allOf=r.beforeAny,r.beforeAll
                    if type(anyOf)=="table" then for _,before in ipairs(anyOf) do include(before,"Preparation") end end
                    if type(allOf)=="table" then for _,before in ipairs(allOf) do include(before,"Preparation") end end
                    -- An optional lead-in ("go and speak to X") belongs to the quest it points to, so it is listed with it.
                    for before in pairs(chainLead[id] or {}) do include(before,"Lead-in") end
                    ns.dataWork.checkpoint()
                end
                include(seed.id,true)
                local nextID=number(seed.next)
                local followed={}
                while nextID>0 and all[nextID] and not followed[nextID] do
                    followed[nextID]=true;include(nextID,"Follow-up");nextID=number(all[nextID].next)
                end
            end
        end
        for id,r in pairs(all) do
            if next(r.dungeons) then
                local names={}
                for area in pairs(r.dungeons) do
                    places[area]=places[area] or {area=area,name=areaName(area),count=0}
                    places[area].count=places[area].count+1;names[#names+1]=places[area].name
                end
                table.sort(names);r.dungeonText=table.concat(names,", ");records[id]=r
            end
            ns.dataWork.yield()
        end
        if not saved and next(records) then ns.dataWork.save(SAVED,key,linkedIDs(all)) end
        ready,loading=true,false
        if filters.dungeon~=0 and not places[filters.dungeon] then filters.dungeon=0 end
        focusCurrentDungeon()
        D.updateControls();D.refresh()
        if wantQuest then local id=wantQuest;wantQuest=nil;D.openQuest(id,true) end
    end,shown,function(ok,err)
        if token~=generation then return end
        if not ok then loading=false;message="Could not read dungeon quests: "..tostring(err);paint() end
    end,FOREGROUND_MS)
    paint();return true
end

local function entry(r)
    return C.findEntry(r.id) or {questID=r.id,title=r.name,level=r.level,catalogue=true}
end
local function pickups(r)
    local out={}
    for _,source in ipairs(Q.plannerStarters(r.id)) do
        local points=Q.nearest(source.spawns or {},1)
        local point=points[1]
        out[#out+1]={source=source,point=point}
    end
    return out
end
local function locations(r)
    if r.locations then return r.locations end
    local list={pickups=pickups(r),turnIns={}}
    local by=Q.get("quest",r.id,"finishedBy")
    for index,kind in ipairs({"npc","object"}) do
        for _,id in ipairs(type(by)=="table" and type(by[index])=="table" and by[index] or {}) do
            list.turnIns[#list.turnIns+1]={source={kind=kind,name=Q.get(kind,id,"name") or "Unknown giver"},point=Q.nearest(Q.spawnList(kind,id),1)[1]}
        end
    end
    r.locations=list
    return list
end
local function pickupText(p)
    local source=p.source
    return (source.startsFrom and ("Item "..(source.startsFrom.name or source.startsFrom.id).." from ") or "")
        ..(source.name or "Unknown giver")..(p.point and (" — "..Q.where(p.point)) or " — location unknown")
end

local function chainLabel(r)
    if not r.chainBefore and not r.chainAfter then return "Standalone quest" end
    local role=filters.dungeon~=0 and r.dungeons[filters.dungeon]
    for _,leads in pairs(chainLead) do if leads[r.id] then return "Chain quest: optional lead-in" end end
    if role=="Preparation" then return "Chain quest: prerequisite" end
    if role=="Follow-up" then return "Chain quest: follow-up" end
    if role=="Lead-in" then return "Chain quest: optional lead-in" end
    if role==true then return "Chain quest: dungeon step" end
    return "Chain quest"
end
local function taskLabel(r)
    if r.taskLabel then return r.taskLabel,r.talkOnly end
    local actions={}
    local objectives=Q.get("quest",r.id,"objectives")
    local function has(value) return type(value)=="table" and next(value)~=nil end
    local function add(label) for _,s in ipairs(actions) do if s==label then return end end;actions[#actions+1]=label end
    for index,label in ipairs({"Defeat enemies","Use objects","Collect items","Gain reputation","Complete creature objective","Use quest spell/item"}) do
        if type(objectives)=="table" and has(objectives[index]) then add(label) end
    end
    if has(Q.get("quest",r.id,"triggerEnd")) then add("Explore / reach a location") end
    if has(Q.get("quest",r.id,"extraObjectives")) then add("Complete special objectives") end
    if has(Q.get("quest",r.id,"requiredSourceItems")) then add("Deliver required items") end
    local flags=number(Q.get("quest",r.id,"specialFlags"))
    if math.floor(flags/2)%2==1 then add("Complete event / escort") end
    local by=Q.get("quest",r.id,"startedBy")
    if number(Q.get("quest",r.id,"sourceItemId"))>0 or (type(by)=="table" and has(by[3])) then add("Deliver / use quest item") end
    if #actions==0 then
        local e=C.findEntry(r.id)
        if e and #C.objectives(e)>0 then add("Complete quest objectives") end
    end
    local turnIns=locations(r).turnIns
    if #actions>0 then r.taskLabel=table.concat(actions," + ")
    elseif turnIns[1] and turnIns[1].source.kind=="npc" then
        r.talkOnly=true;r.taskLabel="Talk only — speak to "..turnIns[1].source.name
    elseif turnIns[1] then r.taskLabel="Interact with quest object — "..turnIns[1].source.name
    else r.taskLabel="Task unknown — check quest details" end
    return r.taskLabel,r.talkOnly
end
local function chainLines(r)
    local lines={chainLabel(r)}
    for _,field in ipairs({"chainBefore","chainAfter"}) do
        local list={}
        for id,name in pairs(r[field] or {}) do list[#list+1]={id=id,name=name} end
        table.sort(list,function(a,b)return a.id<b.id end)
        if #list>0 then
            lines[#lines+1]=field=="chainBefore" and "Previous chain quests:" or "Next chain quests:"
            for _,q in ipairs(list) do lines[#lines+1]=q.name.." (quest ID "..q.id..")"..(finished(q.id) and " - done" or inLog(q.id) and " - in your quest log" or "") end
        end
    end
    return lines
end

-- A step counts as done when it is, and also when a later step that needs it is done: the giver then has nothing
-- left to offer, so there is no point travelling there. The list shows such steps ticked green and greyed out.
local GREEN,DIM="|cff0d6e0d","|cff6b4a26"
local NAME,PICK,TURN,REWARD="|cff7a0c0c","|cff0a2a8a","|cff5a1a7a","|cff6b4a00" -- panel: quest name crimson, pickup deep blue, turn-in purple
local GREYED="|cff7d7d7d"
local function baseXP(id)
    local support=type(LibQuestieDB)=="table" and LibQuestieDB.Support
    local xp=support and U.call(support.Get,"QuestXP")
    if type(xp)~="table" or type(xp.db)~="table" then
        xp=QuestieLoader and U.call(QuestieLoader.ImportModule,QuestieLoader,"QuestXP")
    end
    local row=type(xp)=="table" and type(xp.db)=="table" and xp.db[id]
    local value=type(row)=="table" and row[2]
    if type(value)=="number" and value>=0 and value<math.huge then return value end
end
-- Classic XP falloff for a quest below your level (6+ levels under: 80/60/40/20 %, then 10 %). nil when it is full.
local function xpAtMyLevel(xp,questLevel)
    local level=playerLevel()
    if not xp or not level or questLevel<=0 then return nil end
    local diff=level-questLevel
    if diff<=5 then return nil end
    local share=({[6]=0.8,[7]=0.6,[8]=0.4,[9]=0.2})[diff] or 0.1
    return math.floor(xp*share/5+0.5)*5
end
local function xpText(r)
    local xp=baseXP(r.id)
    if not xp then return nil end
    local mine=xpAtMyLevel(xp,r.level)
    return xp.." (base)"..(mine and (", about "..mine.." at your level") or "")
end
local function reputationLines(r)
    local out={}
    local rep=Q.get("quest",r.id,"reputationReward")
    for _,pair in ipairs(type(rep)=="table" and rep or {}) do
        if type(pair)=="table" and tonumber(pair[1]) and tonumber(pair[2]) then
            local name=U.call(GetFactionInfoByID,pair[1]) or ("Faction "..pair[1])
            out[#out+1]=kw("num",(pair[2]>=0 and "+" or "")..pair[2]).." reputation with "..kw("item",name)
        end
    end
    return out
end
-- Reward lines for the tooltip and the details panel (items need the reward scan; it starts on first hover/click).
local function rewardLines(r)
    local lines={}
    local xp=xpText(r)
    lines[#lines+1]=xp and ("XP: "..xp) or "XP: unknown in installed quest data"
    for _,line in ipairs(reputationLines(r)) do lines[#lines+1]=line end
    if not rewardsReady then lines[#lines+1]="Item rewards: loading…"
    elseif not rewardIndex then lines[#lines+1]="Item rewards: unavailable in installed quest data"
    elseif not rewardIndex[r.id] or #rewardIndex[r.id]==0 then lines[#lines+1]="No item rewards listed in quest data."
    else
        lines[#lines+1]="Item rewards (you may have to choose one):"
        for _,id in ipairs(rewardIndex[r.id]) do
            local name=U.call((C_Item and C_Item.GetItemInfo) or GetItemInfo,id) or Q.get("item",id,"name") or ("Item "..id)
            lines[#lines+1]="• "..name.." ("..id..")"
        end
    end
    return lines
end

local function scanRewards()
    if rewardsReady or rewardsLoading or not ready or not shown() then return end
    rewardsLoading=true;rewardIndex={}
    local token=generation
    ns.dataWork.start(REWARDS_OWNER,function()
        local ids=Q.ids("item")
        if type(ids)~="table" then
            rewardsLoading=false;rewardsReady=true;rewardIndex=nil
            if hovered then showHover(hovered) end
            return
        end
        for _,id in ipairs(ids) do
            local quests=Q.get("item",id,"questRewards")
            local seen={}
            for _,qid in ipairs(type(quests)=="table" and quests or {}) do
                if records[qid] and not seen[qid] then
                    rewardIndex[qid]=rewardIndex[qid] or {}
                    rewardIndex[qid][#rewardIndex[qid]+1]=id;seen[qid]=true
                end
            end
            ns.dataWork.yield()
        end
        for _,items in pairs(rewardIndex) do table.sort(items);ns.dataWork.yield() end
        rewardsLoading=false;rewardsReady=true
        if hovered then showHover(hovered) end
        if selected and records[selected] then window.showQuest(records[selected]) end
    end,shown,function(ok)
        if token~=generation then return end
        if not ok then
            rewardsLoading=false;rewardsReady=true;rewardIndex=nil
            if hovered then showHover(hovered) end
        end
    end)
end

function D.hoverLines(r)
    local xp=baseXP(r.id)
    local lines=chainLines(r)
    local done,implied=finished(r.id)
    if implied then lines[#lines+1]="Not needed: the next step is done or in your quest log"
    elseif done then lines[#lines+1]="Completed"
    elseif inLog(r.id) then lines[#lines+1]="In your quest log" end
    lines[#lines+1]="Task: "..taskLabel(r)
    for _,line in ipairs(rewardLines(r)) do lines[#lines+1]=line end
    local list=locations(r)
    lines[#lines+1]="Pick up:"
    if #list.pickups==0 then lines[#lines+1]="Unknown location" end
    for _,p in ipairs(list.pickups) do lines[#lines+1]=pickupText(p) end
    lines[#lines+1]="Turn in:"
    if #list.turnIns==0 then lines[#lines+1]="Unknown location" end
    for _,p in ipairs(list.turnIns) do lines[#lines+1]=pickupText(p) end
    if xp~=nil then lines[#lines+1]="Base XP is before character-level and bonus adjustments." end
    lines[#lines+1]="Left-click: full quest details. Right-click: quest actions."
    return lines
end
showHover=function(row)
    if not shown() or not row.result or not row.frame:IsShown() then return end
    U.tip(row.frame,row.result.name,D.hoverLines(row.result))
end
function D.menu(id)
    local r=records[id]
    if not r then return end
    if not (ns.questMenuItems and ns.openQuestMenu) then ns.print(ns.moduleOffText("sharing"));return end
    local e=entry(r)
    local items=ns.questMenuItems(e)
    table.insert(items,1,{text="Mark quest giver (then press M)",run=function() D.showPickup(id) end})
    table.insert(items,1,{text="Where to pick it up",run=function()
        local list=pickups(r)
        if #list==0 then ns.print(Q.whereText(id) or "Quest pickup location unknown in QuestieDB.") end
        for _,p in ipairs(list) do ns.print(pickupText(p)) end
    end})
    menuEntry,menuQuest=e,id
    ns.openQuestMenu(e,items)
end

-- ===== Details panel: built to be read in a few seconds =====
-- Status badge first, then what to do, where (click = map pin), rewards (hover items for stats), chain, and only then
-- the small print. Plain words, big type for the key facts, small type for everything else.
local INK={0.18,0.105,0.045}
local SOFT={0.38,0.27,0.13}
local BADGES={ -- text colour on parchment, strip tint, icon
    todo={"|cff6a4600",{0.90,0.66,0.12,0.40},"Interface\\GossipFrame\\AvailableQuestIcon"},
    taken={"|cff6a4600",{0.98,0.86,0.25,0.40},"Interface\\GossipFrame\\ActiveQuestIcon"},
    done={"|cff0d5e0d",{0.30,0.70,0.30,0.35},"Interface\\RaidFrame\\ReadyCheck-Ready"},
    skip={"|cff4a4a4a",{0.50,0.50,0.50,0.35},"Interface\\RaidFrame\\ReadyCheck-Ready"},
    blocked={"|cff8a1010",{0.85,0.25,0.20,0.30},"Interface\\RaidFrame\\ReadyCheck-NotReady"},
}
local function badgeOf(r)
    local _,implied=finished(r.id)
    if completed(r.id) then return "done","Done" end
    if implied then return "skip","Skip it: the next step is done or taken" end
    if inLog(r.id) then return "taken","In your quest log" end
    local level=playerLevel()
    if level and r.required>level then return "blocked","Needs level "..r.required end
    if level and r.max>0 and level>r.max then return "blocked","Only up to level "..r.max end
    local able,why=canTake(r)
    if not able then return "blocked",why=="class" and "Not for your class" or "Not for your faction" end
    return "todo","To pick up"
end
local function roleWord(r)
    local label=chainLabel(r)
    if label=="Standalone quest" then return "single quest" end
    if label=="Chain quest" then return "chain quest" end
    return (string.gsub(label,"^Chain quest: ",""))
end
local function objectiveNames(r)
    local names={}
    local list=locations(r)
    for _,group in ipairs({list.pickups,list.turnIns}) do
        for _,p in ipairs(group) do names[#names+1]={p.source.name,"npc"} end
    end
    local objectives=Q.get("quest",r.id,"objectives")
    for index,kind in ipairs({"npc","object","item"}) do
        local group=type(objectives)=="table" and objectives[index]
        for _,entry in ipairs(type(group)=="table" and group or {}) do
            local id=type(entry)=="table" and entry[1] or entry
            names[#names+1]={Q.get(kind,id,"name"),kind=="item" and "item" or "npc"}
        end
    end
    names[#names+1]={r.dungeonText,"dungeon"}
    table.sort(names,function(a,b) return #(a[1] or "")>#(b[1] or "") end) -- longest first: "Defias Overseer" before "Defias"
    return names
end
local function doText(r)
    local text=Q.get("quest",r.id,"objectivesText")
    if type(text)=="table" then
        local parts={}
        for _,line in ipairs(text) do if type(line)=="string" and line~="" then parts[#parts+1]=line end end
        text=table.concat(parts," ")
    end
    local task,talk=taskLabel(r)
    -- under the quest's own words the task kind is only shown when it adds something: "Talk only" is a guess from a
    -- quest with no objectives in the data (it reads wrong under "Bring 10 ..."), and the generic kinds repeat the text
    if type(text)=="string" and text~="" then
        if talk or task=="Complete quest objectives" or string.find(task,"^Task unknown") then return text,nil end
        return text,task
    end
    local who=talk and string.match(task,"speak to (.+)$")
    if who then return "Talk to "..who,nil end
    if string.find(task,"^Task unknown") then return "Not clear from the quest data: open the quest log or Questie for steps.",nil end
    return task,nil
end
local function pinnable(pt) return pt and pt.map and not pt.dungeon and pt.x>=0 and pt.x<=100 and pt.y>=0 and pt.y<=100 end
local function pinPlace(p)
    local pt=p and p.point
    if pinnable(pt) then
        C.setWaypoint(pt.map,pt.x/100,pt.y/100)
        ns.print("map pin: "..pickupText(p));U.mapHint(pt.map);return true
    end
    ns.print(p and pickupText(p) or "Location unknown in quest data.")
    if pt and pt.map then U.mapHint(pt.map) end
    return false
end
local function itemInfo(id)
    local get=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok,name,link,quality,_,_,_,_,_,_,icon=pcall(get or function() end,id)
    if not ok then name,link,quality,icon=nil,nil,nil,nil end
    icon=icon or U.call((C_Item and C_Item.GetItemIconByID) or GetItemIcon,id)
    return name or Q.get("item",id,"name") or ("Item "..id),link,quality,icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function fs(parent,size,color,width)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    E.font(t,size,color[1],color[2],color[3])
    if t.SetShadowColor then t:SetShadowColor(0,0,0,0) end
    t:SetJustifyH("LEFT");if width then t:SetWidth(width) end
    return t
end
local function textHeight(t,size)
    local h=t.GetStringHeight and t:GetStringHeight() or 0
    if not h or h<=0 then h=size+4 end
    return h
end
local function hoverable(b)
    b.hl=S.fill(b,"BACKGROUND",0.55,0.38,0.12,0.20);b.hl:SetAllPoints(b);b.hl:Hide()
    b:SetScript("OnLeave",function(self) self.hl:Hide();U.hideTip();if GameTooltip_HideShoppingTooltips and GameTooltip then pcall(GameTooltip_HideShoppingTooltips,GameTooltip) end end)
    b:RegisterForClicks("LeftButtonUp")
end
local function placeButton(parent,width)
    local b=CreateFrame("Button",nil,parent);b:SetWidth(width);b:SetHeight(38)
    hoverable(b)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetWidth(20);b.icon:SetHeight(20);b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-3)
    b.title=fs(b,13,INK,width-34);b.title:SetPoint("TOPLEFT",b,"TOPLEFT",28,-2);b.title:SetWordWrap(false);bold(b.title,INK)
    b.sub=fs(b,11,SOFT,width-34);b.sub:SetPoint("TOPLEFT",b,"TOPLEFT",28,-20);b.sub:SetWordWrap(false)
    b:SetScript("OnEnter",function(self)
        self.hl:Show()
        U.tip(self,self.title:GetText() or "",{pinnable(self.place and self.place.point) and "Click: put a pin on your world map (open it with M)."
            or "No map pin: inside the dungeon or location unknown."})
    end)
    b:SetScript("OnClick",function(self) if self.place then pinPlace(self.place) end end)
    return b
end
local MAX_ITEMS,MAX_REPS,MIN_MORE=6,3,40
local MORPHEUS="Fonts\\MORPHEUS.TTF"
local HEAD={0.42,0.24,0.04}
local function grouped(n) -- 2300 -> "2,300"
    local s=tostring(n)
    local out
    repeat s,out=string.gsub(s,"^(-?%d+)(%d%d%d)","%1,%2") until out==0
    return s
end
local function moneyText(copper)
    local g,s,c=math.floor(copper/10000),math.floor(copper/100)%100,copper%100
    local parts={}
    if g>0 then parts[#parts+1]=g.."g" end
    if s>0 then parts[#parts+1]=s.."s" end
    if c>0 or #parts==0 then parts[#parts+1]=c.."c" end
    return table.concat(parts," ")
end
local function setPill(p,text) p.value=text;p:SetText(text) end
-- The class tokens a class-only quest is for ({} = every class), in the filter's class order.
local function classTokens(r)
    local out={}
    if r.classes==0 then return out end
    for _,choice in ipairs(classChoices()) do
        local mask=enums().classKeys and enums().classKeys[choice.value]
        if mask and ns.maskOverlaps(r.classes,mask) then out[#out+1]={token=choice.value,label=choice.label} end
    end
    return out
end
local function classColor(token)
    local c=(CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[token]
    if type(c)~="table" or not c.r then return "|cff6b4a26" end
    return string.format("|cff%02x%02x%02x",math.floor(c.r*255+0.5),math.floor(c.g*255+0.5),math.floor(c.b*255+0.5))
end
-- The quest menu's own "Offer it to the party" line: its action and why it is off (nil = you can share it now).
local SHARE_LINE="Offer it to the party"
local function shareLine(r)
    local ok,items=pcall(ns.questMenuItems,entry(r))
    if ok and type(items)=="table" then
        for _,it in ipairs(items) do if it.text==SHARE_LINE then return it,it.why end end
    end
    return nil,"sharing is not available on this client"
end
local SHARE_ON,SHARE_OFF={.10,.34,.10,.95},{.17,.16,.15,.92}
local function paintShare(b,r)
    local line,why=shareLine(r)
    b.line,b.why=line,why
    b.shareable=line~=nil and why==nil
    local T=ns.journalTheme
    if b.bg and T.color then T.color(b.bg,b.shareable and SHARE_ON or SHARE_OFF) end
    if b.label and b.label.SetTextColor then
        if b.shareable then b.label:SetTextColor(.55,1,.55) else b.label:SetTextColor(.62,.62,.62) end
    end
end
-- The quest page on parchment: Morpheus title, status strip, Objective / Starts at / Turn in, the reward items in three
-- columns, XP / money / reputation pills, the chain neighbours and the small print.
local function buildPanel(frame,width)
    local T,IT=ns.journalTheme,ns.journalItems
    local inner=width-28
    local P={frame=frame,width=width,inner=inner,texts={}}
    P.title=fs(frame,20,{0.36,0.20,0.04},inner-200);P.title:SetWordWrap(false)
    if P.title.SetFont then P.title:SetFont(MORPHEUS,20,"") end
    P.actions=T.button(frame,"Actions",90,function() if P.quest then D.menu(P.quest.id) end end,
        "Quest actions: where to pick it up, mark the giver, share, how to do it")
    P.actions:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-14,-12)
    -- Share: green when the quest is in your log and the game lets you share it, grey with the reason otherwise
    P.share=T.button(frame,"Share",80,function(self)
        if self.shareable and self.line and self.line.run then self.line.run()
        else ns.print("cannot share this quest: "..tostring(self.why or "not available")) end
    end)
    P.share:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-110,-12)
    P.share:SetScript("OnEnter",function(self)
        U.tip(self,"Share",{self.shareable and "Click: offer this quest to your party." or ("Can't share: "..tostring(self.why or "not available"))})
    end)
    P.share:SetScript("OnLeave",U.hideTip)
    -- "WARRIOR / PALADIN ONLY" in the class colours, with the class icons (icons once JournalTheme has T.classIcon)
    P.classOnly=fs(frame,12,SOFT,inner-60);P.classOnly:SetWordWrap(false);bold(P.classOnly,{0,0,0})
    P.classIcons={}
    P.avail=fs(frame,12,SOFT,190);P.avail:SetWordWrap(false)
    P.crestA=T.crest(frame,"Alliance",20);P.crestH=T.crest(frame,"Horde",20)
    P.rule=S.fill(frame,"ARTWORK",0.48,0.35,0.16,0.55);P.rule:SetHeight(1)
    P.strip=S.fill(frame,"ARTWORK",1,1,1,1);P.strip:SetHeight(26)
    P.badgeIcon=frame:CreateTexture(nil,"OVERLAY");P.badgeIcon:SetWidth(20);P.badgeIcon:SetHeight(20)
    P.badge=fs(frame,14,INK,inner-40);P.badge:SetWordWrap(false);bold(P.badge,INK)
    P.meta=fs(frame,12,SOFT,inner)
    P.heads={}
    for _,key in ipairs({"do","start","turn","rewards","also","chain","more"}) do
        P.heads[key]=fs(frame,key=="rewards" and 15 or 13,HEAD);bold(P.heads[key],HEAD)
        P.heads[key]:SetText(({["do"]="Objective",start="Starts at",turn="Turn in",rewards="Rewards",
            also="You will also receive:",chain="Quest chain",more="More details"})[key])
    end
    if P.heads.rewards.SetFont then P.heads.rewards:SetFont(MORPHEUS,15,"") end
    P.doText=fs(frame,13,INK,inner)
    P.doKind=fs(frame,11,SOFT,inner)
    P.pickup=placeButton(frame,inner);P.pickup.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    P.turnIn=placeButton(frame,inner);P.turnIn.icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
    P.itemNote=fs(frame,12,SOFT,inner)
    P.itemMore=fs(frame,11,SOFT,inner)
    P.itemWidth=math.floor((inner-16)/3)
    P.items={}
    for i=1,MAX_ITEMS do P.items[i]=IT.button(frame,P.itemWidth,46) end
    P.xpPill=T.pill(frame,"xp","");P.moneyPill=T.pill(frame,"money","")
    P.repPills={}
    for i=1,MAX_REPS do P.repPills[i]=T.pill(frame,"rep","") end
    P.xpNote=fs(frame,11,SOFT,inner)
    P.chain=fs(frame,12,INK,inner)
    return P
end
-- Lay the page out top to bottom for quest r (or show only a message when r is nil).
local function renderPanel(P,r,message,setMore,moreScroll)
    local f=P.frame
    local all={P.title,P.actions,P.share,P.classOnly,P.avail,P.crestA,P.crestH,P.rule,P.strip,P.badgeIcon,P.badge,P.meta,P.doText,P.doKind,
        P.pickup,P.turnIn,P.itemNote,P.itemMore,P.xpPill,P.moneyPill,P.xpNote,P.chain}
    for _,h in pairs(P.heads) do all[#all+1]=h end
    for _,b in ipairs(P.items) do all[#all+1]=b end
    for _,b in ipairs(P.repPills) do all[#all+1]=b end
    for _,t in pairs(P.classIcons) do all[#all+1]=t end
    for _,w in ipairs(all) do w:Hide() end
    P.quest=r
    local y=12
    local function at(w,x,dy) w:ClearAllPoints();w:SetPoint("TOPLEFT",f,"TOPLEFT",x or 14,-y);w:Show();y=y+(dy or 0) end
    local function head(key,label) if label then P.heads[key]:SetText(label) end;y=y+6;at(P.heads[key],14,18) end
    local function text(t,value,size,gap) t:SetText(value);at(t,14,0);y=y+textHeight(t,size)+(gap or 2) end
    if not r then
        P.title:SetText("Quest details");at(P.title,14,32)
        moreScroll:ClearAllPoints();moreScroll:SetPoint("TOPLEFT",f,"TOPLEFT",16,-y);moreScroll:SetHeight(f:GetHeight()-y-14);moreScroll:Show()
        setMore(message or "");return
    end
    P.title:SetText(r.name);at(P.title,14,28);P.actions:Show()
    paintShare(P.share,r);P.share:Show()
    -- "Available from level N" and the crests of the factions that can take it
    P.avail:SetText("Available from level "..kw("num",math.max(1,r.required))..(r.max>0 and (" to "..kw("num",r.max)) or ""))
    at(P.avail,14,0)
    local x=14+(P.avail.GetStringWidth and math.min(190,P.avail:GetStringWidth() or 150) or 150)+8
    local masks=enums().factionRaceMasks or {}
    for _,pair in ipairs({{P.crestA,"Alliance"},{P.crestH,"Horde"}}) do
        local mask=masks[pair[2]]
        if r.races==0 or not mask or ns.maskOverlaps(r.races,mask) then
            pair[1]:ClearAllPoints();pair[1]:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y+3);pair[1]:Show();x=x+22
        end
    end
    y=y+22
    -- class-only quests: the classes in their colours, each with its icon
    local tokens=classTokens(r)
    if #tokens>0 then
        local T=ns.journalTheme
        x=14
        local names={}
        for i,c in ipairs(tokens) do
            names[#names+1]=classColor(c.token)..string.upper(c.label).."|r"
            if i<=4 and T.classIcon then
                local icon=P.classIcons[c.token]
                if not icon then
                    local ok,t=pcall(T.classIcon,f,16,c.token)
                    icon=ok and t or nil;P.classIcons[c.token]=icon
                end
                if icon then icon:ClearAllPoints();icon:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);icon:Show();x=x+18 end
            end
        end
        P.classOnly:SetText(table.concat(names," / ").." ONLY")
        P.classOnly:ClearAllPoints();P.classOnly:SetPoint("TOPLEFT",f,"TOPLEFT",x+(x>14 and 2 or 0),-y-2);P.classOnly:Show()
        y=y+20
    end
    P.rule:ClearAllPoints();P.rule:SetPoint("TOPLEFT",f,"TOPLEFT",14,-y);P.rule:SetPoint("TOPRIGHT",f,"TOPRIGHT",-14,-y);P.rule:Show()
    y=y+6
    local state,label=badgeOf(r)
    local b=BADGES[state]
    -- the strip is the badge tint itself: colour x vertex = tint (a white colour texture with only a vertex tint draws
    -- white where the client or a renderer ignores the vertex colour)
    P.strip:SetVertexColor(1,1,1,1)
    if ns.journalTheme.color then ns.journalTheme.color(P.strip,b[2])
    elseif P.strip.SetColorTexture then P.strip:SetColorTexture(b[2][1],b[2][2],b[2][3],b[2][4]) end
    P.strip.tint=b[2]
    P.strip:ClearAllPoints();P.strip:SetPoint("TOPLEFT",f,"TOPLEFT",8,-y);P.strip:SetPoint("TOPRIGHT",f,"TOPRIGHT",-8,-y);P.strip:Show()
    x=16
    if b[3] then P.badgeIcon:SetTexture(b[3]);P.badgeIcon:ClearAllPoints();P.badgeIcon:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y-3);P.badgeIcon:Show();x=x+24 end
    P.badge:SetText(b[1]..label.."|r");P.badge:ClearAllPoints();P.badge:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y-6);P.badge:Show()
    y=y+30
    local req=r.required>1 and (" · needs "..kw("num",r.required.."+")) or ""
    text(P.meta,kw("dungeon",r.dungeonText).." · level "..kw("num",r.level)..req.." · "..roleWord(r),12,2)
    -- what to do
    head("do")
    local what,kind=doText(r)
    text(P.doText,highlight(what,objectiveNames(r)),13,0)
    if kind then text(P.doKind,kind,11,0) end
    -- starts at / turn in, each a click-to-pin button
    local list=locations(r)
    for _,pair in ipairs({{"start",P.pickup,list.pickups,"Pick up from "},{"turn",P.turnIn,list.turnIns,"Hand in to "}}) do
        local key,button,places,verb=pair[1],pair[2],pair[3],pair[4]
        head(key)
        local place=places[1]
        button.place=place
        if place then
            local who,where=placeText(place)
            button.title:SetText(verb..who)
            local pt=place.point
            button.sub:SetText(where..(pinnable(pt) and "" or (pt and pt.dungeon and " · inside the dungeon" or ""))
                ..(#places>1 and (" · +"..(#places-1).." more place"..(#places>2 and "s" or "")) or ""))
        else
            button.title:SetText(verb.."unknown")
            button.sub:SetText(verb=="Pick up from " and (Q.whereText(r.id) or "not in quest data") or "not in quest data")
        end
        at(button,10,38)
    end
    -- reward items: three columns of item buttons (hover: full tooltip, Shift: compare)
    local ids=rewardsReady and rewardIndex and rewardIndex[r.id] or {}
    head("rewards",#ids>1 and "Choose one reward" or #ids==1 and "Reward" or "Rewards")
    if not rewardsReady then text(P.itemNote,"Items: loading…",12,2)
    elseif not rewardIndex then text(P.itemNote,"Items: not in the installed quest data",12,2)
    elseif #ids==0 then text(P.itemNote,"No item rewards",12,2)
    else
        local count=math.min(#ids,MAX_ITEMS)
        for i=1,count do
            local button=P.items[i]
            button:SetItem(ids[i])
            local col=(i-1)%3
            button:ClearAllPoints();button:SetPoint("TOPLEFT",f,"TOPLEFT",14+col*(P.itemWidth+8),-y);button:Show()
            if col==2 or i==count then y=y+50 end
        end
        if #ids>MAX_ITEMS then text(P.itemMore,"+"..(#ids-MAX_ITEMS).." more items (see details)",11,2) end
    end
    -- XP, money and reputation pills
    head("also",#ids>0 and "You will also receive:" or "You will receive:")
    local px=14
    local function pill(p,value)
        setPill(p,value)
        if px>14 and px+p:GetWidth()>P.width-14 then px=14;y=y+32 end
        p:ClearAllPoints();p:SetPoint("TOPLEFT",f,"TOPLEFT",px,-y);p:Show();px=px+p:GetWidth()+8
    end
    local xp=baseXP(r.id)
    local mine=xp and xpAtMyLevel(xp,r.level)
    pill(P.xpPill,xp and (grouped(mine or xp).." XP") or "XP unknown")
    local money=tonumber((Q.get("quest",r.id,"rewardMoney")))
    if money and money>0 then pill(P.moneyPill,moneyText(money)) end
    local rep=Q.get("quest",r.id,"reputationReward")
    local reps=0
    for _,pair in ipairs(type(rep)=="table" and rep or {}) do
        if reps<MAX_REPS and type(pair)=="table" and tonumber(pair[1]) and tonumber(pair[2]) then
            reps=reps+1
            local name=U.call(GetFactionInfoByID,pair[1]) or ("Faction "..pair[1])
            pill(P.repPills[reps],(pair[2]>=0 and "+" or "")..pair[2].." "..name)
        end
    end
    y=y+32
    if mine then text(P.xpNote,"base "..xp.." XP, less at your level",11,2) end
    -- chain: plain before/next lines with their state
    local lines={}
    for _,field in ipairs({"chainBefore","chainAfter"}) do
        local ids={}
        for id in pairs(r[field] or {}) do ids[#ids+1]=id end
        table.sort(ids)
        for i,id in ipairs(ids) do
            if i>2 then lines[#lines+1]="   +"..(#ids-2).." more";break end
            local name=r[field][id]
            local state=finished(id) and (" "..kw("done","(done)")) or inLog(id) and (" "..kw("log","(in your log)")) or ""
            lines[#lines+1]=(field=="chainBefore" and "Before: " or "Next: ")..kw("quest",name)..state
        end
    end
    -- The page must stay inside its parchment: when the chain would leave the More details box too small it moves
    -- into that box; when even that leaves no room, More details is left out (Actions still has the details).
    local bottom=f:GetHeight()-12
    local more=D.detail(r)
    if #lines>0 then
        local chainText=table.concat(lines,"\n")
        P.chain:SetText(chainText)
        if y+24+textHeight(P.chain,12)+2+24+MIN_MORE<=bottom then head("chain");text(P.chain,chainText,12,2)
        else more="Quest chain\n"..chainText.."\n\n"..more end
    end
    if y+24+MIN_MORE>bottom then moreScroll:Hide();setMore("");return end
    head("more")
    moreScroll:ClearAllPoints();moreScroll:SetPoint("TOPLEFT",f,"TOPLEFT",16,-y)
    moreScroll:SetHeight(bottom-y);moreScroll:Show()
    setMore(more)
end

function D.showPickup(id)
    local r=records[id]
    if not r then return false end
    local list=pickups(r)
    for _,p in ipairs(list) do if pinnable(p.point) then return pinPlace(p) end end
    if list[1] then pinPlace(list[1]) else ns.print(Q.whereText(id) or "Quest pickup location unknown in QuestieDB.") end
    return false
end
-- The small print under MORE DETAILS: everything a tired reader does not need first.
function D.detail(r)
    local lines={}
    local factionNames={}
    for _,faction in ipairs({"Alliance","Horde"}) do
        local mask=enums().factionRaceMasks and enums().factionRaceMasks[faction]
        if r.races==0 or (mask and ns.maskOverlaps(r.races,mask)) then factionNames[#factionNames+1]=faction end
    end
    lines[#lines+1]="Faction: "..(#factionNames>0 and table.concat(factionNames," / ") or "Unknown")
    local classNames={}
    if r.classes==0 then classNames[1]="All classes"
    else
        for _,choice in ipairs(classChoices()) do
            local mask=enums().classKeys and enums().classKeys[choice.value]
            if mask and ns.maskOverlaps(r.classes,mask) then classNames[#classNames+1]=choice.label end
        end
    end
    lines[#lines+1]="Class: "..(#classNames>0 and table.concat(classNames,", ") or "Unknown")
    lines[#lines+1]="Level: "..(r.required>1 and ("needs "..r.required..(r.max>0 and ("–"..r.max) or "+")) or (r.max>0 and ("up to "..r.max) or "no level requirement"))
    lines[#lines+1]="Quest ID: "..r.id
    local before,any=Q.before(r.id)
    if #before>0 then lines[#lines+1]="Needs first ("..(any and "any one" or "all").."): "..table.concat(before,", ") end
    local list=locations(r)
    for index,p in ipairs(list.pickups) do if index>1 then lines[#lines+1]="Also picked up from: "..pickupText(p) end end
    for index,p in ipairs(list.turnIns) do if index>1 then lines[#lines+1]="Also handed in to: "..pickupText(p) end end
    if rewardsReady and rewardIndex and rewardIndex[r.id] and #rewardIndex[r.id]>MAX_ITEMS then
        for index,id in ipairs(rewardIndex[r.id]) do if index>MAX_ITEMS then lines[#lines+1]="Item: "..(itemInfo(id)) end end
    end
    local how=Q.howText(r.id,r.name)
    if how then lines[#lines+1]=how end
    -- Raw Questie link fields, so a wrong chain can be diagnosed from a screenshot: only with debug logging on.
    local raw={}
    for _,key in ipairs({"preQuestSingle","preQuestGroup","nextQuestInChain","breadcrumbForQuestId","breadcrumbs","availableUntilCompleted","exclusiveTo","parentQuest"}) do
        local v=Q.get("quest",r.id,key)
        if type(v)=="table" then local ids={};for _,x in ipairs(v) do ids[#ids+1]=tostring(x) end;v=#ids>0 and table.concat(ids,",") or nil end
        if v~=nil and v~=0 and v~="" then raw[#raw+1]=key.."="..tostring(v) end
    end
    if r.inferred then lines[#lines+1]="Chain step guessed (not linked in the quest data): you speak to the NPC who offers quest ID "..table.concat(r.inferred,", ") end
    if ns.logging() then lines[#lines+1]="Debug, quest data chain fields: "..(#raw>0 and table.concat(raw,"  ") or "none") end
    lines[#lines+1]="XP is the base value; it drops for quests 6+ levels below you. Filters do not check reputation, professions or events."
    for index,line in ipairs(lines) do
        local label,value=string.match(line,"^([^:]+:)%s(.*)$")
        if label and #label<24 then lines[index]=DIM..label.."|r "..highlight(value,{{r.dungeonText,"dungeon"}}) else lines[index]=DIM..line.."|r" end
    end
    return table.concat(lines,"\n")
end
function D.go(delta)
    local wanted=math.max(1,math.min(#pageStarts,page+delta))
    if wanted==page then return false end
    page=wanted;closeQuestMenu();paint();return true
end
-- keepMenu (quest-log events): leave an open right-click menu alone unless its quest left the results.
function D.refresh(keepMenu)
    if not shown() then return end
    local open=keepMenu and menuEntry and ns.questMenuEntry and ns.questMenuEntry()==menuEntry and menuQuest
    if not keepMenu then closeQuestMenu();redraw=true end
    if ready and scope and not covers(scope,filters) then D.scan();return end
    D.search()
    if open then
        local kept=false
        for _,r in ipairs(results) do if r.id==open then kept=true;break end end
        -- The menu's actions hold menuEntry. On classic they act on its quest-log index, which moves when quests
        -- above it are added or removed: refresh it in place, and close if the quest joined or left the log.
        local live=C.findEntry(open)
        if kept and (live==nil)~=(menuEntry.catalogue==true) then kept=false end
        if not kept then closeQuestMenu()
        elseif live then menuEntry.index,menuEntry.complete,menuEntry.title=live.index,live.complete,live.title end
    end
    paint()
end
-- ===== Page shell: a home (dungeon cards) and a dungeon page (header, tabs Map / Bosses / Quests / Route) =====
local TABS={{key="map",label="Map",icon="Interface\\Icons\\Ability_Spy"},
    {key="bosses",label="Bosses",icon="Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"},
    {key="quests",label="Quests",icon="Interface\\GossipFrame\\AvailableQuestIcon"},
    {key="route",label="Route",icon="Interface\\Icons\\Ability_Mount_Gryphon_01"}}
local MODULES={map="dungeonMapUI",bosses="dungeonBossesUI",route="dungeonRouteUI"} -- the other pages, built lazily
local CONTENT_W,CONTENT_H=1000,560
local ROW_W,ROW_H,ROW_GAP,INDENT=296,48,6,14
local HIDE_X={548,748} -- the two hide check boxes in the dungeon page's filter row (between All quests and Refresh data)
local function report(err) local h=geterrorhandler and geterrorhandler();if h then h(err) end;return err end
local function safely(fn,...) -- another stream's page must not break the shell
    if type(fn)~="function" then return end
    local args={...}
    local n=select("#",...)
    xpcall(function() fn(unpack(args,1,n)) end,report)
end
-- What a dungeon card needs: its quests, how many are left to take, done, and which factions can take them.
-- The counts follow Hide completed / Hide quests in my log and the home's own crest filter; a dungeon left with no
-- quest is not listed. The crests (alliance / horde) say who can take its quests at all.
-- homeFaction(): the faction of the home's crest buttons (H._frame().faction), or nil for both. Never the quest page's
-- faction filter: that one is hidden on the home, so counting by it would change the cards with no visible reason.
local function homeFaction()
    local H=ns.dungeonHomeUI
    local ok,home=pcall(function() return H and H._frame and H._frame() end)
    local f=ok and type(home)=="table" and home.faction
    if f=="Alliance" or f=="Horde" then return f end -- the hidden faction filter of the quest page is not used here
end
function D.summaries()
    if not ready then return {} end
    local by={}
    local masks=enums().factionRaceMasks or {}
    local function forFaction(r,faction) local m=masks[faction];return r.races==0 or not m or ns.maskOverlaps(r.races,m) end
    local faction=homeFaction()
    local hideDone,hideLog=filters and filters.hideCompleted,filters and filters.hideLog
    for id,r in pairs(records) do
        local done=finished(id)
        local taken=inLog(id)
        local open=not done and not taken and canTake(r)
        local counted=not (hideDone and done) and not (hideLog and taken) and (not faction or forFaction(r,faction))
        for area,role in pairs(r.dungeons) do
            local s=by[area]
            if not s then
                s={area=area,name=places[area] and places[area].name or areaName(area),total=0,open=0,done=0,alliance=false,horde=false,quests={}}
                by[area]=s
            end
            if forFaction(r,"Alliance") then s.alliance=true end
            if forFaction(r,"Horde") then s.horde=true end
            if counted then
                s.total=s.total+1
                if r.name then s.quests[#s.quests+1]=r.name end -- the home search also matches quest titles
                if done then s.done=s.done+1 elseif open then s.open=s.open+1 end
            end
            if r.level>0 then
                -- the dungeon's own quests give its level range; outdoor preparation only when it has none
                local k=role==true and "direct" or "any"
                s[k.."Min"]=math.min(s[k.."Min"] or r.level,r.level);s[k.."Max"]=math.max(s[k.."Max"] or r.level,r.level)
            end
        end
    end
    local list={}
    for _,s in pairs(by) do
        s.minLevel,s.maxLevel=s.directMin or s.anyMin,s.directMax or s.anyMax
        s.directMin,s.directMax,s.anyMin,s.anyMax=nil,nil,nil,nil
        if s.total>0 then list[#list+1]=s end
    end
    table.sort(list,function(a,b)
        if (a.minLevel or 0)~=(b.minLevel or 0) then return (a.minLevel or 0)<(b.minLevel or 0) end
        if a.name~=b.name then return a.name<b.name end
        return a.area<b.area
    end)
    return list
end
-- The quests of a dungeon (default: the open one) that ask you to kill this NPC: kill objectives and kill-credit
-- objectives. For the Bosses page's "Needed for" list. Each row: {id, name, level, state, label} (state / label as the
-- quest page's status strip: todo, taken, done, skip, blocked), sorted by level then name.
function D.questsForNpc(npcID,area)
    npcID=tonumber(npcID);area=tonumber(area) or (filters and filters.dungeon) or 0
    if not ready or not npcID or area==0 then return {} end
    local function kills(id)
        local objectives=Q.get("quest",id,"objectives")
        if type(objectives)~="table" then return false end
        for _,row in ipairs(type(objectives[1])=="table" and objectives[1] or {}) do
            if (type(row)=="table" and row[1] or row)==npcID then return true end
        end
        for _,row in ipairs(type(objectives[5])=="table" and objectives[5] or {}) do
            if type(row)=="table" then
                if row[2]==npcID then return true end
                for _,id2 in ipairs(type(row[1])=="table" and row[1] or {}) do if id2==npcID then return true end end
            end
        end
        return false
    end
    local out={}
    for id,r in pairs(records) do
        if r.dungeons[area]~=nil and kills(id) then
            local state,label=badgeOf(r)
            out[#out+1]={id=id,name=r.name,level=r.level,state=state,label=label}
        end
    end
    table.sort(out,function(a,b)
        if a.level~=b.level then return a.level<b.level end
        if a.name~=b.name then return tostring(a.name)<tostring(b.name) end
        return a.id<b.id
    end)
    return out
end
-- One dungeon's LV range, read straight from its records (same rule as D.summaries, without building every card).
local function summaryOf(area)
    if not ready then return end
    local direct,any={},{}
    for _,r in pairs(records) do
        local role=r.dungeons[area]
        if role~=nil and r.level>0 then
            local k=role==true and direct or any
            k.min=math.min(k.min or r.level,r.level);k.max=math.max(k.max or r.level,r.level)
        end
    end
    local s={area=area,minLevel=direct.min or any.min,maxLevel=direct.max or any.max}
    return s
end
local function hideModule(key)
    local p=key and MODULES[key] and window.pages[key]
    if not p then return end
    p:Hide();local m=ns[MODULES[key]];if m then safely(m.hide) end
end
local function modulePage(key)
    if window.pages[key] then return window.pages[key] end
    local p=CreateFrame("Frame",nil,window.content)
    p:SetPoint("TOPLEFT",window.content,"TOPLEFT",0,0);p:SetWidth(CONTENT_W);p:SetHeight(CONTENT_H);p:Hide()
    window.pages[key]=p
    local m=ns[MODULES[key]]
    if m then safely(m.build,p,CONTENT_W,CONTENT_H) end
    return p
end
local function refreshHome()
    local H=ns.dungeonHomeUI
    if not H then return end
    if not window.homeBuilt then
        window.homeBuilt=true
        -- the shell's own filters stay theirs; the home may place the two hide check boxes and use the search box
        safely(H.build,window.homeView,CONTENT_W,636,function(area) D.openDungeon(area) end,
            {completed=window.completed,inLog=window.inLog,search=window.search})
        -- the home's crest filter changes the counts: recount after its own click
        local home=H._frame and select(2,pcall(H._frame))
        for _,key in ipairs({"alliance","horde"}) do
            local b=type(home)=="table" and home[key]
            if type(b)=="table" and b.HookScript then
                b:HookScript("OnClick",function() if window and (filters.dungeon or 0)==0 then safely(H.refresh,D.summaries()) end end)
            end
        end
    end
    safely(H.refresh,D.summaries())
end
-- The two hide check boxes: on the home they sit on the right of the home's top bar, on a dungeon page in the filter bar.
local function placeHideBoxes(onHome)
    local H=ns.dungeonHomeUI
    local home=onHome and H and H._frame and H._frame()
    local bar=home and home.bar
    local f=window.frame
    window.completed:ClearAllPoints();window.inLog:ClearAllPoints()
    if bar then
        window.inLog:SetPoint("RIGHT",bar,"RIGHT",0,0)
        window.completed:SetPoint("RIGHT",window.inLog,"LEFT",-10,0)
    else
        window.completed:SetPoint("TOPLEFT",f,"TOPLEFT",HIDE_X[1],-17)
        window.inLog:SetPoint("TOPLEFT",f,"TOPLEFT",HIDE_X[2],-17)
    end
end
-- The Filters popover and its click catcher (a click anywhere else on the page closes it, so does Escape).
local function showFilters(on)
    if not (window and window.filterPanel) then return end
    for _,frame in ipairs({window.filterPanel,window.filterCatcher}) do
        if on then frame:Show() else frame:Hide() end
    end
    -- Escape is read only out of combat: there the key-propagation call is allowed, so no key is ever swallowed.
    -- Propagation is put back to "on" before the keyboard is taken and again on hide (Escape turned it off).
    local more=window.filterPanel
    local combat=InCombatLockdown and InCombatLockdown()
    if not combat and more.SetPropagateKeyboardInput then pcall(more.SetPropagateKeyboardInput,more,true) end
    if more.EnableKeyboard then more:EnableKeyboard(on and not combat or false) end
end
-- The dungeon's Encounter Journal description (ns.dungeonLore, may be missing or a stub), or nil.
local function loreOf(area,name)
    local L=ns.dungeonLore
    if not (L and type(L.dungeon)=="function") then return nil end
    local ok,entry=pcall(L.dungeon,area,name)
    local text=ok and type(entry)=="table" and entry.description
    if type(text)~="string" then return nil end
    text=string.gsub(string.gsub(text,"%s+"," "),"^ ","")
    return text~="" and text or nil
end
-- Shows the home or the dungeon page for filters.dungeon (0 = home) and the chosen tab.
local function applyView()
    if not window or not filters then return end
    local area=filters.dungeon or 0
    -- the home has its own search and crests: the quest-only filters and the count line belong to the dungeon page
    -- (the status line stays on the home only to say why there are no cards: loading, no QuestieDB, a filter error)
    if area==0 then window.filterBar:Hide() else window.filterBar:Show() end
    -- The status line only speaks when something needs saying (loading, an error, nothing found); the page range lives
    -- in the list heading, as in a journal, so the dungeon page has no legend line.
    -- "No matching quests" is about the Quests tab only; the Bosses, Map and Route pages keep a calm top
    if window.levelError or filterError or loading or not ready or (area~=0 and #results==0 and window.tab=="quests") then window.status:Show() else window.status:Hide() end
    if area==0 then
        window.dungeonView:Hide();window.homeView:Show();window.title:SetText("All dungeons")
        hideModule(window.shownTab);window.shownTab,window.shownArea=nil,nil
        pendingOpen,wantQuest=nil,nil;showFilters(false)
        refreshHome();placeHideBoxes(true)
        return
    end
    placeHideBoxes(false)
    window.homeView:Hide();window.dungeonView:Show()
    local name=places[area] and places[area].name or areaName(area)
    local s=summaryOf(area)
    window.title:SetText(name)
    window.levels:SetText(s and s.minLevel and ("LV "..s.minLevel..(s.maxLevel and s.maxLevel~=s.minLevel and ("-"..s.maxLevel) or "")) or "")
    window.icon:SetTexture(ns.journalTheme.lfgIcon(area) or "Interface\\Icons\\INV_Misc_Map_01")
    window.loreText=loreOf(area,name);window.lore:SetText(window.loreText or "")
    for _,t in ipairs(TABS) do window.tabs[t.key]:SetSelected(t.key==window.tab) end
    if window.tab=="quests" then window.questsPage:Show() else window.questsPage:Hide() end
    if window.shownTab~=window.tab or window.shownArea~=area then
        pendingOpen,wantQuest=nil,nil;showFilters(false)
        if window.shownTab~=window.tab then hideModule(window.shownTab) end
        local m=MODULES[window.tab] and ns[MODULES[window.tab]]
        if m then modulePage(window.tab):Show();safely(m.show,area,name) end
        window.shownTab,window.shownArea=window.tab,area
    end
end
function D.openDungeon(area,tab)
    area=tonumber(area) or 0
    if not window then D.open();if not window then return false end end
    if area==0 then return D.home() end
    window.tab=(tab=="map" or tab=="bosses" or tab=="route") and tab or "quests"
    focusTarget=nil
    if filters.dungeon~=area then
        filters.dungeon,page=area,1;D.updateControls();D.refresh()
    end
    applyView()
    return true
end
function D.home()
    if not window then D.open();if not window then return false end end
    window.tab="quests";focusTarget=nil;window.levelError=nil
    if filters.dungeon~=0 then filters.dungeon,page=0,1;D.updateControls();D.refresh() end
    applyView()
    return true
end
function D.current() return filters and filters.dungeon or 0 end
-- "All quests": every quest of the open dungeon (filters back to their defaults, search cleared).
local function showAllQuests()
    local dungeon=filters.dungeon;filters=defaults();filters.dungeon=dungeon
    window.level:SetText(tostring(filters.level));window.level.cancel();window.search:SetText("");window.search.cancel()
    window.levelError=nil;page=1;D.updateControls();D.refresh()
end
-- Opens the Quests tab of the open dungeon on that quest (e.g. from the Bosses page's "Needed for" list). A quest
-- hidden by a filter is reached through All quests (filters reset). False when it is still not in the list (another
-- dungeon) or when the reset started a rescan (then it opens once the list is read).
function D.openQuest(id,noReset)
    id=tonumber(id)
    local area=filters and filters.dungeon or 0
    if not window or area==0 or not id then return false end
    local function find() for i,r in ipairs(results) do if r.id==id then return i end end end
    local at=find()
    if not at and not noReset and records[id] and records[id].dungeons[area]~=nil then
        showAllQuests();at=find()
        if not at and loading then wantQuest=id;return false end
    end
    if not at then return false end
    wantQuest=nil
    for p=#pageStarts,1,-1 do if pageStarts[p]<=at then page=p;break end end
    selected=id;redraw=true
    D.openDungeon(area,"quests");paint()
    return true
end
-- Which boss of the open dungeon drops an item (ns.loot.bossesOf, asked only when you hover or click an item).
-- update() runs once a list that was still loading arrives.
local function dropsIndex(area,update)
    local got=bossLists[area]
    if got==LOADING then return nil end
    if got then return got end
    local L=ns.loot
    if not (L and L.bossesOf) or area==0 then return nil end
    local name=places[area] and places[area].name or areaName(area)
    local sync=true
    local function store(list)
        if type(list)~="table" or #list==0 then
            if bossLists[area]==LOADING then bossLists[area]=nil end -- no answer: ask again next time
            return
        end
        local by={}
        for _,boss in ipairs(list) do
            for _,item in ipairs(type(boss)=="table" and type(boss.items)=="table" and boss.items or {}) do
                local id=tonumber(type(item)=="table" and (item.itemID or item.id or item[1]) or item)
                if id and boss.name and not by[id] then by[id]=boss.name end
            end
        end
        local first=bossLists[area]~=nil and bossLists[area]~=LOADING
        bossLists[area]={byItem=by}
        if not sync and not first then
            if update then pcall(update) end
            local p=pendingOpen
            if p and p.area==area then pendingOpen=nil;if by[p.id] then D.openBoss(by[p.id]) end end
        end
    end
    bossLists[area]=LOADING
    local ok,list=pcall(L.bossesOf,name,function(l) store(l) end,area)
    sync=false
    if not ok then bossLists[area]=nil;report(list);return nil end
    if type(list)=="table" then store(list) end
    got=bossLists[area]
    return got~=LOADING and got or nil
end
function D.dropSource(id,update)
    local area=filters and filters.dungeon or 0
    local index=area~=0 and dropsIndex(area,update)
    return index and index.byItem[tonumber(id)] or nil
end
-- Opens the Bosses tab of the current dungeon with that boss chosen (when the Bosses page can select one).
function D.openBoss(boss)
    local area=filters and filters.dungeon or 0
    if area==0 or not window then return false end
    D.openDungeon(area,"bosses")
    local B=ns.dungeonBossesUI
    if B and B.select then safely(B.select,boss) end
    return true
end
if ns.journalItems and ns.journalItems.setSource then
    ns.journalItems.setSource(function(id,_,update) return D.dropSource(id,update) end)
    ns.journalItems.setOpener(function(id,_,boss)
        if not shown() then return false end
        boss=boss or D.dropSource(id)
        if boss then pendingOpen=nil;return D.openBoss(boss) end
        local area=filters and filters.dungeon or 0
        if bossLists[area]==LOADING then pendingOpen={area=area,id=tonumber(id)} end
        return false
    end)
    if ns.journalItems.setLeave then ns.journalItems.setLeave(function() pendingOpen=nil end) end
end

function D.updateControls()
    if not window then return end
    for _,control in ipairs(window.controls) do control.refresh() end
    if window.route then
        local on=ready and filters.dungeon~=0
        window.route.disabled=not on;window.route:SetAlpha(on and 1 or 0.4)
        if on and window.route.Enable then window.route:Enable() elseif not on and window.route.Disable then window.route:Disable() end
    end
    window.levelMode:SetLabel("Quest levels: "..(filters.allLevels and "all" or ("for level "..filters.level)))
end
local function selectRow(rows,chosen)
    for _,r in ipairs(rows) do
        r.selected=r==chosen
        if r.selected then r.selectedArt:Show();r.edge:Show() else r.selectedArt:Hide();r.edge:Hide() end
    end
end
local function focusRows(rows,wanted)
    local chosen,first
    for _,row in ipairs(rows) do
        if row.result and row.frame:IsShown() then
            first=first or row
            if row.result.id==wanted then chosen=row end
        end
    end
    chosen=chosen or first
    if chosen then chosen.choose(true) else selectRow(rows,nil) end
    return chosen
end
paint=function()
    if not window then return end
    hovered=nil;U.hideTip()
    page=math.max(1,math.min(page,#pageStarts))
    local first=pageStarts[page] or 1
    local last=math.min(#results,(pageStarts[page+1] or #results+1)-1)
    window.status:SetText(window.levelError or filterError or (loading and ("Reading dungeon quests: "..progress.."/"..total.." (pauses in combat)"))
        or (not ready and message) or (#results==0 and "No matching quests; broaden your filters or refresh Questie data.")
        or first.."–"..last.." of "..#results.." quests")
    window.listTitle:SetText("Quests  |  "..(#pageStarts>1 and (first.."–"..last.." of "..#results) or #results))
    E.pageButtons(window.prev,window.next,#pageStarts,page,1)
    local masks=enums().factionRaceMasks or {}
    for i,row in ipairs(window.rows) do
        local r=first+i-1<=last and results[first+i-1] or nil;row.result=r
        if r then
            local done,implied=finished(r.id)
            local taken=not done and inLog(r.id)
            local depth=math.min(depthOf[r.id] or 0,4);local indent=depth*INDENT
            local width=ROW_W-indent
            row.frame:ClearAllPoints();row.frame:SetPoint("TOPLEFT",window.list,"TOPLEFT",indent,-(i-1)*(ROW_H+ROW_GAP))
            row.frame:SetWidth(width);row.item:SetWidth(width-(taken and 112 or 84));row.from:SetWidth(width-84)
            -- a quest you cannot take yet (level too low, other faction) is not "still to take": no "!", red level
            local able=canTake(r)
            local need=math.max(1,r.required)
            row.item:SetText((depth>0 and (S.GREY.."» |r") or "")..(done and GREYED or S.GOLD)..r.name.."|r")
            if done then
                row.from:SetText(GREYED..(completed(r.id) and "Completed" or implied and "Not needed (next step done or taken)" or "Done").."|r")
            else
                local xp=baseXP(r.id)
                local level=(not able and r.required>(playerLevel() or 0)) and ("|cffff6060Needs level "..need.."|r")
                    or ("|cffccb88fAvailable from level |r"..KW_ROW.num..need.."|r")
                row.from:SetText(level..(xp and (" |cffb8a0ff· "..(xpAtMyLevel(xp,r.level) or xp).." XP|r") or ""))
            end
            if taken then row.have:Show() else row.have:Hide() end
            -- the factions that can take it, as crests on the right
            local x=-6
            for _,pair in ipairs({{row.crestH,"Horde"},{row.crestA,"Alliance"}}) do
                local mask=masks[pair[2]]
                if r.races==0 or not mask or ns.maskOverlaps(r.races,mask) then
                    pair[1]:ClearAllPoints();pair[1]:SetPoint("BOTTOMRIGHT",row.frame,"BOTTOMRIGHT",x,6);pair[1]:Show();x=x-20
                else pair[1]:Hide() end
            end
            -- class icons, the dungeon icon (picked up inside the dungeon) and the chain icon, further left
            local function place(w) w:ClearAllPoints();w:SetPoint("BOTTOMRIGHT",row.frame,"BOTTOMRIGHT",x,7);w:Show();x=x-18 end
            for _,icon in pairs(row.classIcons) do if icon then icon:Hide() end end
            local T=ns.journalTheme
            for i,c in ipairs(classTokens(r)) do
                if i>2 or not T.classIcon then break end
                local icon=row.classIcons[c.token]
                if icon==nil then
                    local ok,t=pcall(T.classIcon,row.frame,16,c.token)
                    icon=ok and t or false;row.classIcons[c.token]=icon
                end
                if icon then place(icon) end
            end
            if row.dungeonIcon then
                local inside=false
                for _,pk in ipairs(locations(r).pickups) do if pk.point and pk.point.dungeon then inside=true end end
                if inside then place(row.dungeonIcon) else row.dungeonIcon:Hide() end
            end
            if row.chain then
                if r.chainBefore or r.chainAfter then place(row.chain) else row.chain:Hide() end
            end
            row.from:SetWidth(math.min(width-84,width-36+x))
            -- done (or made pointless by a later done step): green tick and grey text, so you do not travel for it
            -- the game's own NPC marks: a yellow "?" when it is in your quest log, a yellow "!" when you can still pick it
            -- up (gold stays the selection colour); a quest you cannot take yet keeps the plain note icon
            local toTake=not done and not taken and able
            local flat=done or taken or toTake
            row.icon:SetTexture(done and "Interface\\RaidFrame\\ReadyCheck-Ready" or taken and "Interface\\GossipFrame\\ActiveQuestIcon"
                or toTake and "Interface\\GossipFrame\\AvailableQuestIcon" or "Interface\\Icons\\INV_Misc_Note_01")
            row.icon:SetTexCoord(flat and 0 or 0.06,flat and 1 or 0.94,flat and 0 or 0.06,flat and 1 or 0.94)
            row.frame:Show()
        else row.frame:Hide() end
    end
    local focused=focusRows(window.rows,selected)
    redraw=false
    if not focused then
        selected=nil;window.setDetails(loading and "Loading quests…" or "Choose a quest on the left to see its objective, giver and rewards.")
    end
    applyView()
end
-- A quest row of the left list: 296 x 48, the NPC mark, the name, "Available from level N", crests, "YOU HAVE IT".
local function questRow(parent,i)
    local T=ns.journalTheme
    local row={frame=CreateFrame("Button",nil,parent)}
    local b=row.frame
    b:SetWidth(ROW_W);b:SetHeight(ROW_H);b:SetPoint("TOPLEFT",parent,"TOPLEFT",0,-(i-1)*(ROW_H+ROW_GAP))
    T.panel(b,"row",10)
    local c=T.C.rowSelected
    row.selectedArt=S.fill(b,"BORDER",c[1],c[2],c[3],c[4] or 1);row.selectedArt:SetAllPoints(b);row.selectedArt:Hide()
    row.edge=S.fill(b,"OVERLAY",0.95,0.7,0.2,0.95);row.edge:SetWidth(3);row.edge:SetHeight(ROW_H)
    row.edge:SetPoint("TOPLEFT",b,"TOPLEFT",0,0);row.edge:Hide()
    row.icon=b:CreateTexture(nil,"ARTWORK");row.icon:SetWidth(22);row.icon:SetHeight(22);row.icon:SetPoint("LEFT",b,"LEFT",8,0)
    row.item=b:CreateFontString(nil,"OVERLAY","GameFontNormal");E.font(row.item,13,1,0.82,0)
    row.item:SetPoint("TOPLEFT",b,"TOPLEFT",36,-7);row.item:SetJustifyH("LEFT");row.item:SetWordWrap(false)
    row.from=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");E.font(row.from,11,0.93,0.84,0.66)
    row.from:SetPoint("TOPLEFT",b,"TOPLEFT",36,-27);row.from:SetJustifyH("LEFT");row.from:SetWordWrap(false)
    row.have=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");E.font(row.have,9,1,0.82,0)
    row.have:SetPoint("TOPRIGHT",b,"TOPRIGHT",-6,-6);row.have:SetText("YOU HAVE IT");row.have:Hide()
    row.crestA=T.crest(b,"Alliance",18);row.crestH=T.crest(b,"Horde",18)
    -- left of the crests: class icons (class-only quest), a dungeon icon (picked up inside), a chain icon (hover: the
    -- chain). Each only once JournalTheme has the helper.
    row.classIcons={}
    if T.dungeonIcon then local ok,t=pcall(T.dungeonIcon,b,16);row.dungeonIcon=ok and t or nil;if row.dungeonIcon then row.dungeonIcon:Hide() end end
    if T.chainIcon then
        local c=CreateFrame("Button",nil,b);c:SetWidth(16);c:SetHeight(16);c:Hide()
        local ok,t=pcall(T.chainIcon,c,16)
        if ok and t then
            if t.SetPoint then t:ClearAllPoints();t:SetPoint("CENTER",c,"CENTER",0,0) end
            c.icon=t;row.chain=c
            c:SetScript("OnEnter",function(self)
                if row.result then U.tip(self,"Quest chain",chainLines(row.result)) end
            end)
            c:SetScript("OnLeave",U.hideTip)
            c:SetScript("OnClick",function() row.choose() end)
        end
    end
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    return row
end
local function build()
    if window then return true end
    local f=E.page(OWNER)
    if not f then return false end
    local T=ns.journalTheme
    window={frame=f,rows={},controls={},pages={},tabs={},tab="quests"}
    -- Filter bar (dungeon page), one row: search, Filters (opens Level / Quest levels / Class / Faction), the two
    -- presets, the two hide boxes and Refresh data; the status line under it. The quest-only filters live on their own
    -- frame (labels included), hidden on the home.
    local bar=CreateFrame("Frame",nil,f);bar:SetAllPoints(f);window.filterBar=bar
    local more=CreateFrame("Frame",nil,bar);window.filterPanel=more
    more:SetPoint("TOPLEFT",f,"TOPLEFT",240,-44);more:SetWidth(530);more:SetHeight(58);more:Hide()
    if more.SetFrameLevel and f.GetFrameLevel then more:SetFrameLevel((f:GetFrameLevel() or 0)+30) end
    T.panel(more,"header")
    if more.EnableMouse then more:EnableMouse(true) end -- clicks on the panel do not fall through to the header
    local function choice(label,x,width,choices,key)
        local b=E.dropdown(more,label,x,25,width,choices,function() return filters[key] end,function(value)
            filters[key]=value;page=1;D.updateControls();D.refresh()
        end)
        window.controls[#window.controls+1]=b;return b
    end
    window.search,window.clearSearch=E.searchBox(bar,"Search dungeon, quest or ID",0,0,230,OWNER,function(text) filters.text=text;page=1;D.refresh() end)
    window.level=E.box(more,"Level",10,8,56,filters.level,4)
    E.liveBox(window.level,OWNER,function(text)
        local n=tonumber(text)
        if n and n>=1 and n<=1000 and n%1==0 then
            filters.level=n;filters.allLevels=false;window.levelError=nil;page=1;D.updateControls();D.refresh()
        else window.levelError="Character level must be a whole number from 1 to 1000 (Filters).";paint() end
    end)
    window.level:SetScript("OnEscapePressed",function(self)
        self:SetText(tostring(filters.level));self.cancel();window.levelError=nil;self:ClearFocus();D.refresh()
    end)
    window.levelMode=E.button(more,"Quest levels: all",140,function() filters.allLevels=not filters.allLevels;page=1;D.updateControls();D.refresh() end)
    window.levelMode:SetPoint("TOPLEFT",more,"TOPLEFT",76,-25)
    window.class=choice("Class",226,150,classChoices,"class")
    window.faction=choice("Faction",386,134,{"All factions","Alliance","Horde"},"faction")
    -- the Filters button says how many of its filters narrow the list, so a hidden filter is never a surprise
    -- a click outside the popover (tabs, header, list) closes it; the catcher sits just under the popover
    local catcher=CreateFrame("Button",nil,bar);window.filterCatcher=catcher
    catcher:SetAllPoints(f);catcher:Hide()
    if catcher.SetFrameLevel and f.GetFrameLevel then catcher:SetFrameLevel((f:GetFrameLevel() or 0)+29) end
    if catcher.RegisterForClicks then catcher:RegisterForClicks("AnyUp") end
    catcher:SetScript("OnClick",function() showFilters(false) end)
    -- Escape closes the popover; every other key goes on to the game (no key is swallowed)
    more:SetScript("OnKeyDown",function(self,key)
        local escape=key=="ESCAPE"
        if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput,self,not escape) end
        if escape then showFilters(false) end
    end)
    -- combat starts: let go of the keyboard (propagation cannot be changed in combat, so no key may be held)
    if more.RegisterEvent then
        more:RegisterEvent("PLAYER_REGEN_DISABLED")
        more:SetScript("OnEvent",function(self)
            if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput,self,true) end
            if self.EnableKeyboard then self:EnableKeyboard(false) end
        end)
    end
    window.filtersButton=E.button(bar,"Filters",100,function()
        if more:IsShown() then showFilters(false) else E.dismissMenu();showFilters(true) end
    end)
    window.filtersButton:SetPoint("TOPLEFT",f,"TOPLEFT",240,-17)
    window.filtersButton:SetScript("OnEnter",function(self)
        U.tip(self,"Filters",{"Level, Quest levels, Class and Faction.","Click: show or hide them."})
    end)
    window.filtersButton:SetScript("OnLeave",U.hideTip)
    window.filtersButton.refresh=function()
        local on=(filters.allLevels and 0 or 1)+(filters.class~="All classes" and 1 or 0)+(filters.faction~="All factions" and 1 or 0)
        window.filtersButton.active=on
        window.filtersButton:SetLabel(on>0 and ("Filters ("..on..")") or "Filters")
    end
    window.controls[#window.controls+1]=window.filtersButton
    window.mine=E.button(bar,"My character",100,function()
        local dungeon=filters.dungeon;filters=defaults(true);filters.dungeon=dungeon
        window.level:SetText(tostring(filters.level));window.level.cancel();window.search:SetText("");window.search.cancel()
        window.levelError=nil;page=1;D.updateControls();D.refresh()
    end,"Only the quests your character can take: your level, class and faction")
    window.mine:SetPoint("TOPLEFT",f,"TOPLEFT",348,-17)
    window.reset=E.button(bar,"All quests",80,showAllQuests,"Every quest of this dungeon: all levels, classes and factions")
    window.reset:SetPoint("TOPLEFT",f,"TOPLEFT",456,-17)
    window.reload=E.button(f,"Refresh data",86,function() D.scan(true) end,"Read the whole quest catalogue again")
    window.reload:SetPoint("TOPLEFT",f,"TOPLEFT",946,-17)
    local function checkbox(label,x,y,width,key)
        local b=CreateFrame("Button",nil,f)
        b:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);b:SetWidth(width);b:SetHeight(24)
        b.box,b.tick=S.checkBox(b);b.box:SetPoint("LEFT",b,"LEFT",0,0)
        b.text=E.text(b,label,28,6,width-30)
        b.refresh=function() if filters[key] then b.tick:Show() else b.tick:Hide() end end
        b:RegisterForClicks("LeftButtonUp")
        b:SetScript("OnClick",function() filters[key]=not filters[key];page=1;D.updateControls();D.refresh() end)
        window.controls[#window.controls+1]=b
        return b
    end
    window.status=E.text(f,"",0,50,610)
    window.completed=checkbox("Hide completed quests",HIDE_X[1],17,190,"hideCompleted")
    window.inLog=checkbox("Hide quests in my log",HIDE_X[2],17,180,"hideLog")
    -- Home: the dungeon cards (DungeonHomeUI.lua)
    window.homeView=CreateFrame("Frame",nil,f);window.homeView:SetPoint("TOPLEFT",f,"TOPLEFT",16,-72)
    window.homeView:SetWidth(CONTENT_W);window.homeView:SetHeight(636)
    -- Dungeon page: back button, header (round icon, name, LV, entrance pin), tabs and the 1000 x 560 content area
    local d=CreateFrame("Frame",nil,f);d:SetPoint("TOPLEFT",f,"TOPLEFT",0,-70);d:SetWidth(1032);d:SetHeight(645);d:Hide()
    window.dungeonView=d
    window.back=T.button(d,"< Dungeons",110,function() D.home() end,"Back to all dungeons")
    window.back:SetPoint("TOPLEFT",f,"TOPLEFT",16,-84)
    window.icon=d:CreateTexture(nil,"ARTWORK");window.icon:SetWidth(44);window.icon:SetHeight(44)
    window.icon:SetPoint("TOPLEFT",f,"TOPLEFT",138,-76);T.round(window.icon,d,44)
    window.title=d:CreateFontString(nil,"OVERLAY","GameFontNormalHuge");E.font(window.title,22,1,0.82,0)
    window.title:SetPoint("TOPLEFT",f,"TOPLEFT",192,-78);window.title:SetWidth(320);window.title:SetJustifyH("LEFT")
    if window.title.SetWordWrap then window.title:SetWordWrap(false) end
    window.dungeon=window.title -- the chosen dungeon's name ("All dungeons" on the home)
    window.levels=d:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");E.font(window.levels,11,0.82,0.74,0.60)
    window.levels:SetPoint("TOPLEFT",f,"TOPLEFT",193,-106);window.levels:SetJustifyH("LEFT")
    -- one muted line of the Encounter Journal description (DungeonLore.lua) under the name; hover the header for all of it
    window.lore=d:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");E.font(window.lore,11,0.70,0.63,0.50)
    window.lore:SetPoint("TOPLEFT",f,"TOPLEFT",193,-121);window.lore:SetWidth(320);window.lore:SetJustifyH("LEFT")
    if window.lore.SetWordWrap then window.lore:SetWordWrap(false) end
    window.loreHover=CreateFrame("Frame",nil,d);window.loreHover:SetPoint("TOPLEFT",f,"TOPLEFT",138,-76)
    window.loreHover:SetWidth(376);window.loreHover:SetHeight(60)
    if window.loreHover.EnableMouse then window.loreHover:EnableMouse(true) end
    window.loreHover:SetScript("OnEnter",function(self)
        if window.loreText then U.tip(self,window.title:GetText() or "",{window.loreText}) end
    end)
    window.loreHover:SetScript("OnLeave",U.hideTip)
    window.pin=CreateFrame("Button",nil,d);window.pin:SetWidth(30);window.pin:SetHeight(30)
    window.pin:SetPoint("TOPLEFT",f,"TOPLEFT",520,-84)
    window.pin.icon=window.pin:CreateTexture(nil,"ARTWORK");window.pin.icon:SetWidth(30);window.pin.icon:SetHeight(30)
    window.pin.icon:SetPoint("CENTER",window.pin,"CENTER",0,0);window.pin.icon:SetTexture("Interface\\Icons\\INV_Misc_Map02")
    T.round(window.pin.icon,window.pin,30)
    window.pin:RegisterForClicks("LeftButtonUp")
    window.pin:SetScript("OnEnter",function(self)
        local e=entranceOf(filters.dungeon)
        U.tip(self,e and e.label or "Dungeon entrance",{e and "Click: put a pin on your world map (open it with M)." or "The entrance is not in the installed data."})
    end)
    window.pin:SetScript("OnLeave",U.hideTip)
    window.pin:SetScript("OnClick",function()
        local e=entranceOf(filters.dungeon)
        if e then pinPlace({source={name=e.label},point=e.point}) else ns.print("the entrance of this dungeon is not in the installed data.") end
    end)
    for i,t in ipairs(TABS) do
        local key=t.key
        local b=T.tab(d,t.label,t.icon,110,function() D.openDungeon(filters.dungeon,key) end)
        b:SetPoint("TOPLEFT",f,"TOPLEFT",1016-(#TABS-i+1)*116+6,-84)
        window.tabs[key]=b
    end
    window.content=CreateFrame("Frame",nil,d);window.content:SetPoint("TOPLEFT",f,"TOPLEFT",16,-140)
    window.content:SetWidth(CONTENT_W);window.content:SetHeight(CONTENT_H)
    -- Quests page: the list on the left, the quest page on parchment on the right
    local q=CreateFrame("Frame",nil,window.content);q:SetPoint("TOPLEFT",window.content,"TOPLEFT",0,0)
    q:SetWidth(CONTENT_W);q:SetHeight(CONTENT_H);window.questsPage=q
    local left=CreateFrame("Frame",nil,q);left:SetPoint("TOPLEFT",q,"TOPLEFT",0,0);left:SetWidth(330);left:SetHeight(CONTENT_H)
    T.panel(left,"left");window.left=left
    window.listTitle=left:CreateFontString(nil,"OVERLAY","GameFontNormalLarge");E.font(window.listTitle,15,1,0.82,0)
    window.listTitle:SetPoint("TOPLEFT",left,"TOPLEFT",16,-16);window.listTitle:SetJustifyH("LEFT")
    for _,fac in ipairs({"Alliance","Horde"}) do
        local b=CreateFrame("Button",nil,left);b:SetWidth(32);b:SetHeight(32)
        b:SetPoint("TOPRIGHT",left,"TOPRIGHT",fac=="Alliance" and -50 or -12,-8)
        b.crest=T.crest(b,fac,28);b.crest:SetPoint("CENTER",b,"CENTER",0,0)
        b:RegisterForClicks("LeftButtonUp")
        b:SetScript("OnClick",function()
            filters.faction=filters.faction==fac and "All factions" or fac;page=1;D.updateControls();D.refresh()
        end)
        b:SetScript("OnEnter",function(self)
            U.tip(self,fac.." quests",{filters.faction==fac and "Click: show the quests of both factions." or ("Click: only quests "..fac.." can take.")})
        end)
        b:SetScript("OnLeave",U.hideTip)
        b.refresh=function() b:SetAlpha((filters.faction=="All factions" or filters.faction==fac) and 1 or 0.35) end
        window["crest"..fac]=b;window.controls[#window.controls+1]=b
    end
    window.list=CreateFrame("Frame",nil,left);window.list:SetPoint("TOPLEFT",left,"TOPLEFT",17,-48)
    window.list:SetWidth(ROW_W);window.list:SetHeight(PAGE*(ROW_H+ROW_GAP))
    E.wheel(window.list,D.go)
    for i=1,PAGE do
        local row=questRow(window.list,i);window.rows[i]=row
        row.choose=function(auto)
            local r=row.result;if not r then return end
            if auto~=true then E.dismissMenu();closeQuestMenu() end
            selectRow(window.rows,row)
            if selected~=r.id then pendingOpen=nil end
            if selected~=r.id or auto~=true or redraw then selected=r.id;window.showQuest(r) end
            -- item rewards need one pass over the item catalogue: only when the player asks (click), never on open
            if auto~=true then scanRewards() end
        end
        row.frame:SetScript("OnClick",function(_,button) row.choose();if button=="RightButton" and row.result then D.menu(row.result.id) end end)
        row.frame:SetScript("OnEnter",function()
            if row.result then hovered=row;showHover(row);scanRewards() end
        end)
        row.frame:SetScript("OnLeave",function() if hovered==row then hovered=nil end;U.hideTip() end);E.wheel(row.frame,D.go)
    end
    -- What the row marks mean, small and muted at the foot of the list (it used to sit in the status line on top).
    window.legend=left:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");E.font(window.legend,10,0.72,0.66,0.55)
    window.legend:SetPoint("BOTTOMLEFT",left,"BOTTOMLEFT",16,46);window.legend:SetWidth(300);window.legend:SetHeight(26);window.legend:SetJustifyH("LEFT")
    window.legend:SetText("!: to pick up  •  ?: in your log\ngreen tick: done / not needed  •  right-click: actions")
    window.prev=E.button(left,"Previous",76,function() D.go(-1) end);window.prev:SetPoint("BOTTOMLEFT",left,"BOTTOMLEFT",16,14)
    window.next=E.button(left,"Next",60,function() D.go(1) end);window.next:SetPoint("BOTTOMLEFT",left,"BOTTOMLEFT",98,14)
    window.route=E.button(left,"Plan route",140,function()
        if ns.dungeonRouteUI then D.openDungeon(filters.dungeon,"route") else D.planRoute() end
    end,"The shortest way to pick up every quest of this dungeon you can take now, with flights, boats and your hearthstone (opens the Route tab).")
    window.route:SetPoint("BOTTOMRIGHT",left,"BOTTOMRIGHT",-16,14)
    local detail=CreateFrame("Frame",nil,q);detail:SetPoint("TOPLEFT",q,"TOPLEFT",342,0)
    detail:SetWidth(CONTENT_W-342);detail:SetHeight(CONTENT_H)
    T.parchment(detail);detail.parchment=true
    window.detailFrame=detail
    local text,write,scroll=U.scrollText(detail,16,48,CONTENT_W-342-32,CONTENT_H-110)
    E.font(text,11,0.30,0.21,0.10)
    if text.SetShadowColor then text:SetShadowColor(0,0,0,0) end
    window.detailsText,window.moreScroll=text,scroll
    window.setMore=function(value)
        -- quest links use yellow in dark tooltips; use dark ink on this parchment instead
        write((string.gsub(string.gsub(value,"|cffffff00","|cff4b2a11"),"|cffffd100","|cff4b2a11")))
    end
    window.panel=buildPanel(detail,CONTENT_W-342)
    window.pickup=window.panel.pickup -- click: map pin at the pickup
    window.showQuest=function(r) renderPanel(window.panel,r,nil,window.setMore,window.moreScroll) end
    window.setDetails=function(message) renderPanel(window.panel,nil,message,window.setMore,window.moreScroll) end
    E.navigation(window.search,window.rows,D.go)
    -- Hiding (close, Esc, other tab) pauses both scans so reopening continues them; the read data is kept.
    f.suspend=function()
        ns.dataWork.pause(OWNER);ns.dataWork.pause(REWARDS_OWNER);closeQuestMenu()
        hovered=nil;U.hideTip();focusTarget=nil
    end
    f:SetScript("OnHide",f.suspend)
    return true
end

-- ===== "Get them all": route to pick up every open quest of the chosen dungeon (logic in DungeonRoute.lua) =====
local ROUTE_OWNER="dungeonRoute"
local routeWindow
local ROUTE_ICONS={Walk="Interface\\Icons\\Ability_Rogue_Sprint",Fly="Interface\\Icons\\Ability_Mount_Gryphon_01",
    Boat="Interface\\Icons\\INV_Misc_Anchor",Zeppelin="Interface\\Icons\\INV_Misc_Anchor",Tram="Interface\\Icons\\INV_Misc_Gear_01",
    Hearth="Interface\\Icons\\INV_Misc_Rune_01",["Pick up"]="Interface\\GossipFrame\\AvailableQuestIcon",
    ["Hand in"]="Interface\\GossipFrame\\ActiveQuestIcon",Enter="Interface\\Icons\\Spell_Arcane_PortalStormwind"}
local function minutes(seconds)
    seconds=math.max(0,math.floor((seconds or 0)+0.5))
    if seconds<60 then return seconds.." s" end
    return math.floor(seconds/60+0.5).." min"
end
-- Which quests to route for the dungeon: open ones you can take now, plus talk-only lead-ins that unlock them.
function D.routeTargets(area)
    local targets,doFirst,later={}, {}, 0
    local isLead={}
    for after,leads in pairs(chainLead) do for before in pairs(leads) do isLead[before]=isLead[before] or {};isLead[before][#isLead[before]+1]=after end end
    local leadTarget={}
    for id,r in pairs(records) do
        if r.dungeons[area] and not finished(id) and not inLog(id) and isLead[id] and canTake(r) then
            local _,talk=taskLabel(r)
            if talk then
                local list=locations(r)
                leadTarget[id]={id=id,name=r.name,kind="leadin",pickup=list.pickups[1],turnIn=list.turnIns[1],unlocks=isLead[id]}
            end
        end
    end
    for id,r in pairs(records) do
        if r.dungeons[area] and not finished(id) and not inLog(id) and not leadTarget[id] then
            if not canTake(r) then later=later+1
            else
                local missing
                for before,required in pairs(chainPrev[id] or {}) do
                    local lead=chainLead[id] and chainLead[id][before]
                    if not lead and not finished(before) and not inLog(before) and not leadTarget[before] then
                        -- "any one of": fine when another of the alternatives is done
                        local other=false
                        if not required then for alt in pairs(chainPrev[id]) do if alt~=before and finished(alt) then other=true end end end
                        if not other then missing=records[before] and records[before].name or ("quest "..before) end
                    end
                end
                if missing then doFirst[#doFirst+1]={name=r.name,needs=missing}
                else targets[#targets+1]={id=id,name=r.name,kind="pickup",pickup=locations(r).pickups[1]} end
            end
        end
    end
    for _,t in pairs(leadTarget) do targets[#targets+1]=t end
    table.sort(targets,function(a,b) return a.id<b.id end)
    table.sort(doFirst,function(a,b) return a.name<b.name end)
    return targets,doFirst,later
end
-- The dungeon's entrance: QuestieDB's own list first (it knows Forever dungeons such as the Excavation Site),
-- then the static TravelData pins.
function entranceOf(area)
    local list=Q.dungeonList()
    if type(list)=="table" then
        local entry=list[area]
        if not entry then
            for _,e in pairs(list) do
                for _,alt in ipairs(type(e)=="table" and type(e[2])=="table" and e[2] or {}) do if alt==area then entry=e end end
                if entry then break end
            end
        end
        local spot=type(entry)=="table" and type(entry[4])=="table" and entry[4][1]
        local map=type(spot)=="table" and Q.uiMapOf(spot[1])
        if map and tonumber(spot[2]) and tonumber(spot[3]) then
            return {label=(entry[1] or (places[area] and places[area].name) or "Dungeon").." entrance",point={map=map,x=spot[2],y=spot[3]}}
        end
    end
    local name=places[area] and places[area].name
    for _,d in ipairs((ns.travelData or {}).dungeons or {}) do
        local hit=d.name==name
        for _,inside in ipairs(d.inside or {}) do if inside[1]==name then hit=true end end
        if hit then return {label=d.name.." entrance",point={map=d.map,x=d.x,y=d.y}} end
    end
end
local function stepText(step)
    if (step.kind=="Pick up" or step.kind=="Hand in") and step.quests then
        return (step.kind=="Pick up" and "Pick up " or "Hand in ")..kw("num",#step.quests,KW_ROUTE).." quests "
            ..(step.kind=="Pick up" and "from " or "to ")..kw("npc",step.npc,KW_ROUTE)
    elseif step.kind=="Pick up" or step.kind=="Hand in" then
        local verb=step.kind=="Pick up" and (step.leadin and "Take the lead-in " or "Pick up ") or "Hand in "
        return verb..kw("quest",step.quest,KW_ROUTE)..(step.npc and (" — "..kw("npc",step.npc,KW_ROUTE)) or "")
    elseif step.kind=="Hearth" then return "Use your "..kw("item","Hearthstone",KW_ROUTE).." to "..kw("place",step.to,KW_ROUTE)
    elseif step.kind=="Fly" then return "Fly to "..kw("place",step.to,KW_ROUTE)
    elseif step.kind=="Enter" then return "You are there: enter the dungeon"
    elseif step.kind=="Walk" then return (ROUTE_RIDE and "Ride" or "Walk").." to "..kw(step.npc and "npc" or "place",step.to,KW_ROUTE)..(step.zone and (S.GREY.." ("..step.zone..")|r") or "")
    end
    return "Take the "..string.lower(step.kind).." to "..kw("place",step.to,KW_ROUTE)
end
local ROUTE_ROWS=40
local function buildRoute()
    if routeWindow then return routeWindow end
    local f=S.window("QuestSharingDungeonRoute",460,560,"Get them all — route","dialog")
    if not f then return nil end
    f:SetPoint("CENTER",UIParent,"CENTER",120,0);f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames,"QuestSharingDungeonRoute") end
    S.closeButton(f,function() f:Hide() end)
    f.summary=U.text(f,"",20,30,420);E.font(f.summary,13,1,0.82,0);bold(f.summary,{1,0.82,0})
    f.notes=U.text(f,"",20,50,420);E.font(f.notes,11,0.85,0.78,0.62)
    local list=CreateFrame("ScrollFrame",nil,f);list:SetPoint("TOPLEFT",f,"TOPLEFT",16,-92);list:SetWidth(428);list:SetHeight(400)
    local content=CreateFrame("Frame",nil,list);content:SetWidth(428);content:SetHeight(400);list:SetScrollChild(content)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*40)))
    end)
    f.list,f.content,f.rows=list,content,{}
    for i=1,ROUTE_ROWS do
        local b=CreateFrame("Button",nil,content);b:SetWidth(424);b:SetHeight(26)
        b:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(i-1)*27)
        b.hl=S.fill(b,"BACKGROUND",1,0.82,0,0.10);b.hl:SetAllPoints(b);b.hl:Hide()
        b.num=U.text(b,"",0,6,26);E.font(b.num,12,0.62,0.55,0.42);b.num:SetJustifyH("RIGHT")
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetWidth(20);b.icon:SetHeight(20);b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",32,-3)
        b.text=U.text(b,"",58,3,310);E.font(b.text,12,0.93,0.88,0.75);b.text:SetWordWrap(false)
        b.time=U.text(b,"",370,6,52);E.font(b.time,11,0.62,0.55,0.42);b.time:SetJustifyH("RIGHT")
        b:RegisterForClicks("LeftButtonUp")
        b:SetScript("OnEnter",function(self)
            self.hl:Show()
            local st=self.step
            if not st then return end
            local lines={}
            for _,q in ipairs(st.quests or {}) do lines[#lines+1]="• "..q end
            if st.seconds and st.seconds>=1 then lines[#lines+1]="About "..minutes(st.seconds) end
            lines[#lines+1]="Click: put a pin on your world map (open it with M)."
            U.tip(self,"Step "..self.index,lines)
        end)
        b:SetScript("OnLeave",function(self) self.hl:Hide();U.hideTip() end)
        b:SetScript("OnClick",function(self)
            local st=self.step
            if st and st.point then pinPlace({source={name=st.npc or st.to or st.quest},point=st.point}) end
        end)
        b:Hide();f.rows[i]=b
    end
    f.assume=CreateFrame("Button",nil,f);f.assume:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",18,22);f.assume:SetWidth(230);f.assume:SetHeight(24)
    f.assume.box,f.assume.tick=S.checkBox(f.assume);f.assume.box:SetPoint("LEFT",f.assume,"LEFT",0,0)
    f.assume.text=U.text(f.assume,"Assume I know all flight paths",28,6,200);E.font(f.assume.text,12,0.93,0.88,0.75)
    f.assume:RegisterForClicks("LeftButtonUp")
    f.assume:SetScript("OnClick",function() ns.setSetting("routeAllFlights",not ns.db.routeAllFlights);D.planRoute() end)
    f.refresh=E.button(f,"Refresh",90,function() D.planRoute() end);f.refresh:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-20,20)
    routeWindow=f
    return f
end
local function showRoute(f,result,area,doFirst,later)
    local name=places[area] and places[area].name or "this dungeon"
    if ns.db.routeAllFlights then f.assume.tick:Show() else f.assume.tick:Hide() end
    if not result then
        f.summary:SetText("Planning the route…");f.notes:SetText("");for _,b in ipairs(f.rows) do b:Hide() end;return
    end
    if result.noStart or result.nothing then
        f.summary:SetText(result.noStart and "Can't plan from here" or (name..": nothing left to pick up"))
        local lines={result.noStart and "Your position is unknown, for example inside a dungeon. Step outside and press Refresh."
            or "Every quest you can take here is done or already in your quest log."}
        if #doFirst>0 then lines[#lines+1]="Do these first: "..doFirst[1].name.." (needs "..doFirst[1].needs..")"..(#doFirst>1 and (" +"..(#doFirst-1).." more") or "") end
        f.notes:SetText(table.concat(lines,"\n"))
        for _,b in ipairs(f.rows) do b:Hide() end
        return
    end
    local lead=0
    for _,st in ipairs(result.steps) do if st.kind=="Pick up" and st.leadin then lead=lead+1 end end
    f.summary:SetText(name..": "..kw("num",result.quests,KW_ROUTE).." quest"..(result.quests==1 and "" or "s").." · about "
        ..kw("num",minutes(result.totalSeconds),KW_ROUTE)..(result.hearthUsed and " · uses your hearthstone" or ""))
    local notes={}
    if #doFirst>0 then
        local list={}
        for i,q in ipairs(doFirst) do if i<=4 then list[#list+1]=q.name.." (needs "..q.needs..")" end end
        notes[#notes+1]="Do these first: "..table.concat(list,", ")..(#doFirst>4 and (" +"..(#doFirst-4).." more") or "")
    end
    if #result.unknown>0 then notes[#notes+1]="Not on the map (inside the dungeon or unknown): "..table.concat(result.unknown,", ") end
    if later>0 then notes[#notes+1]=later.." more quest"..(later==1 and "" or "s").." need a higher level, another class or the other faction." end
    for _,n in ipairs(result.notes) do notes[#notes+1]=n end
    notes[#notes+1]="Times are estimates. Click a step for a map pin."
    f.notes:SetText(table.concat(notes,"\n"))
    local y=56+math.max(0,(f.notes.GetStringHeight and f.notes:GetStringHeight() or 14))
    f.list:ClearAllPoints();f.list:SetPoint("TOPLEFT",f,"TOPLEFT",16,-y);f.list:SetHeight(math.max(120,560-y-60))
    for i,b in ipairs(f.rows) do
        local st=result.steps[i]
        b.step,b.index=st,i
        if st then
            b.num:SetText(i..".");b.icon:SetTexture(ROUTE_ICONS[st.kind] or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.text:SetText(stepText(st));b.time:SetText(st.seconds and st.seconds>=1 and minutes(st.seconds) or "")
            b:Show()
        else b:Hide() end
    end
    f.content:SetHeight(math.max(400,#result.steps*27))
    if #result.steps>ROUTE_ROWS then f.notes:SetText(f.notes:GetText().."\nShowing the first "..ROUTE_ROWS.." steps.") end
end
-- Plans the route for a dungeon as the route window does; callback(result, doFirst, later[, err]) runs when it is done.
-- Used by the old window (D.planRoute) and the Route tab (DungeonRouteUI.lua).
function D.routePlan(area,assumeAll,callback,valid)
    area=tonumber(area) or (filters and filters.dungeon) or 0
    if not ready or area==0 then return false end
    local targets,doFirst,later=D.routeTargets(area)
    local map,x,y=C.playerPos()
    local options={start=map and {map=map,x=x*100,y=y*100} or nil,assumeAllFlights=assumeAll and true or false,finish=entranceOf(area),
        checkpoint=ns.dataWork.checkpoint}
    ROUTE_RIDE=(tonumber(U.call(UnitLevel,"player")) or 0)>=40
    ns.dataWork.start(ROUTE_OWNER,function()
        local result=ns.dungeonRoute.plan(targets,options)
        D._lastRoute=result
        if callback then callback(result,doFirst,later) end
    end,valid or function() return shown() or (routeWindow~=nil and routeWindow:IsShown()) end,function(ok,err)
        if not ok and callback then callback(nil,doFirst,later,tostring(err)) end
    end,FOREGROUND_MS)
    return true
end
function D.planRoute()
    local area=filters and filters.dungeon or 0
    if not ready or area==0 then ns.print("choose a dungeon first, then plan the route.");return false end
    local f=buildRoute()
    if not f then return false end
    f:Show();showRoute(f,nil,area)
    return D.routePlan(area,ns.db.routeAllFlights,function(result,doFirst,later,err)
        if err then f.summary:SetText("Could not plan the route: "..err)
        elseif f:IsShown() then showRoute(f,result,area,doFirst,later) end
    end,function() return f:IsShown() end)
end
D.entranceOf=function(area) return entranceOf(tonumber(area) or 0) end
D.routeStepText=function(step) return stepText(step) end
D.minutes=minutes
D.pinPlace=pinPlace
function D._routeWindow() return routeWindow end
local function stop()
    generation=generation+1;ns.dataWork.cancel(OWNER)
    if loading then loading,ready=false,false end
end
function D.open(text)
    if not ns.db.enabled then ns.print("switch Quest Sharing on first (/qs on)");return end
    filters=filters or defaults(true)
    if not build() then return end
    E.show(OWNER)
    if text and text~="" then filters.text=text;window.search:SetText(text);window.search.cancel() end
    focusTarget=currentDungeon()
    if ready then focusCurrentDungeon() end
    D.updateControls()
    for _,box in ipairs({window.level,window.search}) do if box.dirty then box.flush() end end
    if ready then ns.dataWork.resume(REWARDS_OWNER);D.refresh()
    elseif loading and ns.dataWork.busy(OWNER) then ns.dataWork.resume(OWNER);paint()
    else D.scan() end
end
-- Settings "Purge": free the kept catalogue; an open window reads it again at once, a closed one on its next open.
function D.purge()
    ns.dataWork.forget(SAVED);release()
    if window and shown() then D.scan();paint() end
end
ns.dataWork.onPurge("Dungeon quests",D.purge)
-- Master disable: discard the scan entirely.
function D.close() if window then E.close(OWNER);stop();release() end end
function D._window() return window end
function D._results() return results end
function D._panelText()
    local P=window and window.panel
    if not P then return "" end
    local out={}
    local function add(t) if t and t:IsShown() and t:GetText() then out[#out+1]=t:GetText() end end
    add(P.title);add(P.avail);add(P.classOnly);add(P.badge);add(P.meta);add(P.heads["do"]);add(P.doText);add(P.doKind)
    for _,pair in ipairs({{"start",P.pickup},{"turn",P.turnIn}}) do
        add(P.heads[pair[1]])
        if pair[2]:IsShown() then add(pair[2].title);add(pair[2].sub) end
    end
    add(P.heads.rewards);add(P.itemNote)
    for _,b in ipairs(P.items) do if b:IsShown() then add(b.name) end end
    add(P.itemMore);add(P.heads.also)
    for _,p in ipairs({P.xpPill,P.moneyPill,unpack(P.repPills)}) do if p:IsShown() and p.value then out[#out+1]=p.value end end
    add(P.xpNote);add(P.heads.chain);add(P.chain);add(P.heads.more)
    out[#out+1]=window.detailsText.text or ""
    return table.concat(out,"\n")
end
function D._state() return ready,loading,progress end
function D._release() release() end -- tests: free memory only (as a new session would), the saved list stays
-- the Share button follows the party and the quest log while a quest page is open
local function repaintShare()
    local P=window and window.panel
    if not (P and P.share and P.quest and shown() and window.tab=="quests") then return end
    if P.share.IsShown and not P.share:IsShown() then return end
    pcall(paintShare,P.share,P.quest)
end
ns.on("GROUP_ROSTER_UPDATE",repaintShare)
ns.on("QUEST_LOG_UPDATE",repaintShare)
ns.on("QUEST_LOG_UPDATE",function()
    if not shown() or not ready or refreshPending then return end
    refreshPending=true
    ns.after(0.2,function()
        refreshPending=false
        if shown() and ready then
            for _,r in pairs(records) do r.taskLabel,r.talkOnly=nil,nil end
            selected=nil;D.refresh(true)
        end
    end)
end)
ns.on("GET_ITEM_INFO_RECEIVED",function()
    if hovered and shown() then showHover(hovered) end
    if selected and records[selected] and shown() and window and window.showQuest then window.showQuest(records[selected]) end
end)
