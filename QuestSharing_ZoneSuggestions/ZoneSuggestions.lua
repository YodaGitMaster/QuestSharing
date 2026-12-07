local ns = QuestSharingNS
ns.inModule("zoneSuggestions")
local A, Q, U, W = ns.questCatalog, ns.questie, ns.optionalUI, ns.dataWork
local Z = {}
ns.zoneSuggestions = Z
local view, selected, results, dirty = nil, nil, nil, true
local owner = "zoneSuggestions"
local catalogVersion

local function worldPoint(point)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local continent, pos = U.call(C_Map.GetWorldPosFromMapPos, point.map, CreateVector2D(point.x / 100, point.y / 100))
    if not continent or not pos then return end
    local x, y
    if pos.GetXY then x, y = U.call(pos.GetXY, pos) else x, y = pos.x, pos.y end
    if type(x) == "number" and type(y) == "number" then return continent, x, y end
end

local function distance(a, b, sizes)
    if a.map ~= b.map then
        local aContinent, ax, ay = worldPoint(a)
        local bContinent, bx, by = worldPoint(b)
        if aContinent and aContinent == bContinent then return math.sqrt((ax - bx)^2 + (ay - by)^2) end
        return nil
    end
    if a.x == b.x and a.y == b.y then return 0 end
    local size = sizes[a.map]
    if size == nil then
        local w, h = U.call(C_Map and C_Map.GetMapWorldSize, a.map)
        size = type(w) == "number" and type(h) == "number" and w > 0 and h > 0 and {w, h} or false
        sizes[a.map] = size
    end
    if not size then return nil end
    return math.sqrt(((a.x - b.x) * size[1])^2 + ((a.y - b.y) * size[2])^2) / 100
end

local function nearest(from, points, sizes)
    local best, yards
    for _, p in ipairs(points) do
        local d = A.validPoint(p) and distance(from, p, sizes)
        if d and (not yards or d < yards) then best, yards = p, d end
    end
    return best, yards
end

local function travel(q, pickup, sizes, faction)
    local from, total = pickup.point, 0
    for _, target in ipairs(q.targets) do
        local nextPoint, yards = nearest(from, target.points, sizes)
        if not nextPoint then return nil end
        from, total = nextPoint, total + yards
    end
    local finish = {}
    for _, source in ipairs(q.turnIns) do
        if source.kind ~= "npc" or Q.npcFriendly(source.id, faction) then
            for _, p in ipairs(source.spawns) do finish[#finish + 1] = p end
        end
    end
    local _, yards = nearest(from, finish, sizes)
    if yards then return (total + yards) / 7 / 60 end
end

local function grayLevel(level)
    if level <= 5 then return 0 end
    if level <= 39 then return level - 5 - math.floor(level / 10) end
    return level - 1 - math.floor(level / 5)
end

local function mobXP(id, level, cache)
    if cache[id] ~= nil then return cache[id] or nil end
    local cap = tonumber((U.call(GetMaxPlayerLevel)))
    if cap and cap > 0 and level >= cap then cache[id] = 0; return 0 end
    local low, high = tonumber((Q.get("npc", id, "minLevel"))), tonumber((Q.get("npc", id, "maxLevel")))
    local mob = low and math.floor((low + (high or low)) / 2)
    if not mob or mob < 1 then cache[id] = false; return nil end
    local base = 5 * level + 45
    if mob <= grayLevel(level) then base = 0
    elseif mob >= level then base = base * (1 + 0.05 * math.min(mob - level, 4))
    else base = (5 * mob + 45) * (1 - (level - mob) / (level - grayLevel(level))) end
    cache[id] = math.max(0, math.floor(base + 0.5))
    return cache[id]
end

local function rewardXP(q, level)
    if not q.xp then return nil end
    local cap = tonumber((U.call(GetMaxPlayerLevel)))
    if cap and cap > 0 and level >= cap then return 0 end
    if q.level <= 0 then return q.xp end
    local over = math.max(0, level - q.level - 5)
    local rate = over >= 5 and 0.1 or 1 - over * 0.2
    return math.floor(q.xp * rate + 0.5)
end

local function remaining(target, progress, active)
    if active and active.complete then return 0 end
    if target.name then
        local name = target.name:lower()
        for _, objective in ipairs(progress) do
            if objective.name:lower():find(name, 1, true) then
                if objective.finished then return 0 end
                if objective.need and objective.have then return math.max(0, objective.need - objective.have) end
            end
        end
    end
    return target.required
end

local function evaluate(q, pickup, filters, me, sizes)
    if q.xp == nil then return nil end
    local work, killCount, farmCount, unknown = {}, 0, 0, false
    local active = me.active[q.id]
    local progress = active and not active.complete and ns.compat.objectives(active) or {}
    for _, t in ipairs(q.targets) do
        local need = remaining(t, progress, active)
        if need ~= 0 and (t.kind == "kill" or t.kind == "loot") then
            local sourceID, rate, hasObject, hasMob
            for _, source in ipairs(t.sources) do
                if source.kind == "npc" then
                    hasMob = true
                    local r = t.kind == "kill" and 1 or (t.dropRates and t.dropRates[source.id])
                    if r and r > 0 and (not rate or r > rate or (r == rate and source.id < sourceID)) then
                        sourceID, rate = source.id, r
                    end
                elseif source.kind == "object" then hasObject = true end
            end
            if t.kind == "loot" and hasMob and not hasObject and filters.includeDrops == false then return nil end
            if t.kind == "kill" then
                if need then killCount = killCount + need end
            end
            if t.kind == "loot" and hasObject then
                -- A known non-mob source avoids a required mob grind.
            elseif sourceID and need then
                local kills = math.ceil(need / rate)
                if t.kind == "loot" then
                    farmCount = farmCount + kills
                end
                local mob = work[sourceID] or {kill = 0, loot = {}}
                work[sourceID] = mob
                if t.kind == "kill" then mob.kill = math.max(mob.kill, kills)
                else mob.loot[t.itemID] = math.max(mob.loot[t.itemID] or 0, kills) end
            else
                unknown = true
            end
        end
    end
    if (filters.maxKills > 0 and killCount > filters.maxKills)
        or (filters.maxFarm > 0 and farmCount > filters.maxFarm)
        or (unknown and filters.excludeUnknown) then return nil end
    local minutes = travel(q, pickup, sizes, me.faction)
    if filters.maxTravel > 0 and (not minutes or minutes > filters.maxTravel) then return nil end
    return {q = q, pickup = pickup, work = work, xp = rewardXP(q, me.level),
        unknown = unknown or minutes == nil, objectiveUnknown=unknown,
        travel = minutes, killCount = killCount, farmCount = farmCount}
end

function Z.rank(records, me, filters, checkpoint)
    local pending, sizes, xpByMob, conflicts = {}, {}, {}, {}
    local extra = filters.extra or {}
    ns.zoneFilters.prepare(records, checkpoint)
    for id, q in pairs(records) do
        if not A.completed(me, id) and (not q.repeatable or extra.repeatability == "all" or extra.repeatability == "repeatable") and (me.active[id] or not A.characterBlock(q, me)) then
            local code = not me.active[id] and Q.questBlockReason(id)
            local chainGate = code == "all" or code == "any" or code == "parent"
            if me.active[id] or code == "ready" or (chainGate and A.requirements(q, me))
                or (code == nil and (Q.questDoable(id) ~= false or A.requirements(q, me))) then
                for _, p in ipairs(A.pickups(q, me.faction)) do
                    local record = (me.active[id] or not A.starterBlock(p, me)) and evaluate(q, p, filters, me, sizes)
                    if record then
                        local xp,totalKnown=0,true
                        for npc,work in pairs(record.work) do
                            local count=work.kill
                            for _,kills in pairs(work.loot) do count=math.max(count,kills) end
                            local value=mobXP(npc,me.level,xpByMob)
                            if value==nil then totalKnown=false else xp=xp+count*value end
                        end
                        record.mobXP=totalKnown and xp or nil
                        record.mobXPUnknown=not totalKnown
                        if ns.zoneFilters.accept(q,record,me,extra) then pending[id] = record; break end
                    end
                end
            end
        end
        if pending[id] then
            for _, other in ipairs(q.exclusiveTo) do
                if type(other) == "number" and other > 0 then
                    conflicts[id] = conflicts[id] or {}
                    conflicts[other] = conflicts[other] or {}
                    conflicts[id][other], conflicts[other][id] = true, true
                end
            end
        end
        if checkpoint then checkpoint() end
    end

    local reachable, zones = {}, {}
    local ids = W.sortedKeys(pending)
    while true do
        local ready, choices = {}, {}
        for _, id in ipairs(ids) do
            local row = pending[id]
            if row and (me.active[id] or not A.requirements(row.q, me, reachable)) then
                local allowed = true
                for excluded in pairs(conflicts[id] or {}) do
                    if reachable[excluded] or choices[excluded] then allowed = false; break end
                end
                if allowed then ready[#ready + 1], choices[id] = row, true end
            end
            if checkpoint then checkpoint() end
        end
        if #ready == 0 then break end
        local wave = {}
        for _, row in ipairs(ready) do
            local q, map = row.q, row.pickup.zone
            row.stage = me.active[q.id] and "In progress"
                or (A.requirements(q, me) and "After prerequisites" or "Can take")
            reachable[q.id], pending[q.id] = true, nil
            local zone = zones[map] or {map = map, questXP = 0, mobXP = 0, rows = {}, incomplete = 0}
            zones[map] = zone
            zone.rows[#zone.rows + 1] = row
            zone.questXP = zone.questXP + (row.xp or 0)
            local shared = wave[map] or {}
            wave[map] = shared
            for npc, work in pairs(row.work) do
                local combined = shared[npc] or {kill = 0, loot = {}}
                shared[npc] = combined
                combined.kill = math.max(combined.kill, work.kill)
                for item, count in pairs(work.loot) do
                    combined.loot[item] = (combined.loot[item] or 0) + count
                end
                if mobXP(npc, me.level, xpByMob) == nil then row.unknown = true end
            end
            if row.unknown then zone.incomplete = zone.incomplete + 1 end
        end
        for map, work in pairs(wave) do
            for npc, combined in pairs(work) do
                local count = combined.kill
                for _, itemKills in pairs(combined.loot) do count = math.max(count, itemKills) end
                zones[map].mobXP = zones[map].mobXP + count * (mobXP(npc, me.level, xpByMob) or 0)
            end
        end
    end
    local ranked = {}
    for _, z in pairs(zones) do
        z.total = z.questXP + z.mobXP
        ranked[#ranked + 1] = z
    end
    table.sort(ranked, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.map < b.map
    end)
    return ranked
end

local function filters()
    local d = ns.db
    return {includeDrops = d.zoneIncludeDrops, maxFarm = d.zoneMaxFarm, maxKills = d.zoneMaxKills,
        maxTravel = d.zoneMaxTravel, excludeUnknown = d.zoneExcludeUnknown, extra = ns.zoneFilters.settings()}
end

local function show()
    local rows, title = {}, "Zones ranked by estimated XP"
    for _, zone in ipairs(results or {}) do
        if selected == zone.map then
            title = string.format("%s · %d XP (%d quest + %d mob)", A.mapName(zone.map), zone.total, zone.questXP, zone.mobXP)
            for _, row in ipairs(zone.rows) do
                rows[#rows + 1] = {
                    title = row.q.name,
                    metric = row.xp .. " quest XP",
                    detail = row.stage
                        .. (row.chain and " · " .. row.chain or "")
                        .. (row.minutes and string.format(" · ~%.1f min", row.minutes) or "")
                        .. (row.money and string.format(" · %.2f silver", row.money/100) or "")
                        .. (row.farmCount > 0 and string.format(" · ~%d item-drop kills", row.farmCount) or "")
                        .. (row.killCount > 0 and string.format(" · %d required kills", row.killCount) or "")
                        .. (row.travel and string.format(" · %.1f min travel", row.travel) or " · travel unknown")
                        .. (row.filterUnknown and (" · unknown: " .. table.concat(W.sortedKeys(row.filterUnknown), ", ")) or "")
                        .. (row.unknown and " · incomplete estimate" or ""),
                    action = "Click to pin this pickup",
                    click = function() A.pin(row.pickup) end,
                }
            end
            break
        elseif not selected then
            rows[#rows + 1] = {
                title = A.mapName(zone.map),
                metric = string.format("%d XP", zone.total),
                detail = string.format("%d quest XP  ·  %d mob XP  ·  %d quests%s",
                    zone.questXP, zone.mobXP, #zone.rows, zone.incomplete > 0 and "  ·  Partial estimate" or ""),
                action = "Click to see quests in this zone",
                click = function() selected = zone.map; view.page = 1; show() end,
            }
        end
    end
    if #rows == 0 then title = "No known quests match your filters and character." end
    ns.style.selectButton(view.rankings, not selected)
    A.draw(view, title, rows)
end

function Z.refresh()
    if not view or not view.frame:IsShown() then return end
    if not ns.db.enabled then view.frame:Hide(); return end
    local records, message, version = A.get()
    if not records then A.draw(view, message, {}); return end
    if catalogVersion ~= version then
        catalogVersion, dirty = version, true
        W.cancel(owner)
    end
    if dirty and not W.busy(owner) then
        dirty = false
        A.draw(view, "Calculating quest and mob XP…", {})
        W.start(owner, function()
            results = Z.rank(records, A.character(), filters(), W.checkpoint)
        end, nil, function(ok)
            if not view.frame:IsShown() then return end
            if not ok then A.draw(view, "Could not calculate zone XP. Try Refresh data.", {})
            elseif dirty then Z.refresh() else show() end
        end)
    elseif not W.busy(owner) then show() end
end

function Z.invalidate()
    dirty = true
    W.cancel(owner)
    Z.refresh()
end

function Z.open()
    if not ns.db.enabled then ns.print("Switch Quest Sharing on in Settings first."); return end
    if not view then
        view = A.window("QuestSharingZoneSuggestions", "Zone Suggestions", Z.refresh)
        if not view then return end
        local function button(label, x, action)
            local b = A.control(view.frame, label, 120, action)
            b:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -47)
            return b
        end
        view.rankings = button("Zone rankings", 20, function() selected = nil; view.page = 1; Z.refresh() end)
        ns.style.selectButton(view.rankings, not selected)
        button("Quest filters", 146, function() ns.toggleSettings(true, "zoneSuggestions") end)
        local refresh = A.control(view.frame, "Refresh data", 108, function() A.reset(); Z.invalidate() end)
        refresh:SetPoint("TOPRIGHT", view.frame, "TOPRIGHT", -20, -47)
        view.frame:SetScript("OnHide", function() W.cancel(owner); dirty = true end)
    end
    view.frame:Show()
    Z.refresh()
end

local queued
local function schedule()
    if not view or not view.frame:IsShown() or queued then return end
    queued = ns.after(0.4, function() queued = nil; Z.invalidate() end)
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP",
    "UPDATE_FACTION", "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "QUEST_DATA_LOAD_RESULT"}) do ns.on(event, schedule) end
