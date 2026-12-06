-- Shared quest records and character eligibility for the two suggestion tools.
local _, ns = ...
ns.inModule(nil)
local Q, U, C, W = ns.questie, ns.optionalUI, ns.compat, ns.dataWork
local A = {}
ns.questCatalog = A
local owner = "questSuggestionsCatalog"
local records, state, version

function A.mapInfo(map)
    return map and C_Map and U.call(C_Map.GetMapInfo, map)
end

function A.zone(map)
    local info = A.mapInfo(map)
    for _ = 1, 8 do
        if not info or not info.mapType or info.mapType <= 3 then return map end
        if not info.parentMapID or info.parentMapID == 0 then return map end
        map = info.parentMapID
        info = A.mapInfo(map)
    end
    return map
end

function A.mapName(map)
    local info = A.mapInfo(map)
    return info and info.name or ("Map " .. tostring(map))
end

function A.validPoint(point)
    return point.map and type(point.x) == "number" and type(point.y) == "number"
        and point.x >= 0 and point.x <= 100 and point.y >= 0 and point.y <= 100
end

function A.pickups(quest, faction)
    local points = {}
    for _, source in ipairs(quest.starters) do
        if source.kind ~= "npc" or source.startsFrom or Q.npcFriendly(source.id, faction) then
            for _, point in ipairs(source.spawns) do
                if A.validPoint(point) then points[#points + 1] = {point = point, source = source, zone = A.zone(point.map)} end
            end
        end
    end
    return points
end

function A.character()
    local me = Q.me()
    me.level = me.level or 1
    me.active, me.completed, me.reputation, me.items = C.entryMap(), {}, {}, {}
    return me
end

function A.starterBlock(pickup, me)
    local item = pickup.source.startsFrom
    if not item then return nil end
    if me.items[item.id] == nil then
        local get = (C_Item and C_Item.GetItemCount) or GetItemCount
        me.items[item.id] = tonumber((U.call(get, item.id))) or 0
    end
    if me.items[item.id] <= 0 then return "Requires " .. (item.name or ("quest-start item " .. item.id)) end
end

function A.completed(me, id)
    if me.completed[id] == nil then me.completed[id] = Q.questComplete(id) == true end
    return me.completed[id]
end

function A.requirements(q, me, planned)
    local function met(id)
        if type(id) ~= "number" then return false end
        if id < 0 then return me.active[-id] ~= nil end
        return A.completed(me, id) or (planned and planned[id])
    end
    if #q.beforeAny > 0 then
        local names, found = {}
        for _, id in ipairs(q.beforeAny) do
            if met(id) then found = true; break end
            local numeric = tonumber(id)
            names[#names + 1] = (numeric and Q.get("quest", math.abs(numeric), "name")) or tostring(id)
        end
        if not found then return "Requires " .. table.concat(names, " or ") end
    end
    for _, id in ipairs(q.beforeAll) do
        if not met(id) then return "Requires " .. (Q.get("quest", math.abs(tonumber(id) or 0), "name") or tostring(id)) end
    end
    for _, id in ipairs({q.parentQuest or 0, q.availableStartingWith or 0}) do
        if id ~= 0 and not (me.active[id] or met(id)) then
            return "Requires " .. (Q.get("quest", id, "name") or tostring(id))
        end
    end
end

function A.characterBlock(q, me)
    if me.level < q.requiredLevel then return "Requires level " .. q.requiredLevel end
    if q.requiredMaxLevel and me.level > q.requiredMaxLevel then return "Above maximum level" end
    local _, reason = Q.futureCharacterGate(q.id, true)
    if reason then return reason end
    for _, key in ipairs({"requiredMinRep", "requiredMaxRep"}) do
        local rule = q[key]
        if rule then
            local faction = rule[1]
            if me.reputation[faction] == nil then
                me.reputation[faction] = C.plannerReputation({[faction] = true})[faction] or false
            end
            local value = me.reputation[faction]
            if value == false then return "Reputation could not be verified" end
            if (key == "requiredMinRep" and value < rule[2])
                or (key == "requiredMaxRep" and value >= rule[2]) then return "Reputation requirement" end
        end
    end
    if q.availableUntilCompleted and A.completed(me, q.availableUntilCompleted) then return "Quest no longer available" end
    for _, id in ipairs(q.exclusiveTo) do
        if type(id) == "number" and id > 0 and (me.active[id] or A.completed(me, id)) then
            return "Another choice in this quest chain was taken"
        end
    end
end

function A.status(q, me)
    if A.completed(me, q.id) then return "Completed" end
    if me.active[q.id] then return "In progress" end
    local reason = A.characterBlock(q, me) or A.requirements(q, me)
    if reason then return "Locked", reason end
    local code, detail = Q.questBlockReason(q.id)
    if (code and code ~= "ready") or Q.questDoable(q.id) == false then
        return "Locked", detail or "Questie reports a requirement"
    end
    return "Can take"
end

function A.get()
    if records then return records, nil, version end
    if not Q.canEnumerate("quest") then return nil, "Install the Forever edition of QuestieDB to read quest data." end
    if state == "failed" then return nil, "Could not read quests. Try Refresh." end
    if not W.busy(owner) then
        W.start(owner, function()
            local all, cache = {}, {}
            local ids = Q.ids("quest")
            if type(ids) ~= "table" or not next(ids) then error("QuestieDB returned no quest IDs") end
            for _, id in ipairs(ids) do
                local q = Q.plannerQuest(id, cache)
                if q then
                    q.area = tonumber((Q.get("quest", id, "zoneOrSort")))
                    all[id] = q
                end
                W.checkpoint()
            end
            records, version = all, (version or 0) + 1
        end, nil, function(ok)
            state = not ok and "failed" or nil
            if ns.dungeonPickups then ns.dungeonPickups.refresh() end
            if ns.zoneSuggestions then ns.zoneSuggestions.refresh() end
        end)
    end
    return nil, "Reading QuestieDB…"
end

function A.reset()
    W.cancel(owner)
    records, state = nil, nil
end
W.onPurge("Quest suggestions", A.reset)

function A.pin(pickup)
    local p = pickup and pickup.point
    if p and C.setWaypoint(p.map, p.x / 100, p.y / 100) then U.mapHint(p.map)
    elseif p then ns.print(string.format("%s — %s %.1f, %.1f", pickup.source.name or "Pickup", A.mapName(p.map), p.x, p.y)) end
end

function A.window(name, title, update)
    local f = U.window(name, 720, 510, title)
    if not f then return end
    local view = {frame = f, page = 1, rows = {}}
    view.header = U.text(f, "", 18, 69, 680)
    for i = 1, 11 do
        local row = ns.style.button(f, "", 680, function()
            local data = view.rows[(view.page - 1) * 11 + i]
            if data and data.click then data.click() end
        end)
        row:SetHeight(28)
        row.label:SetWidth(658)
        row.label:SetJustifyH("LEFT")
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -101 - (i - 1) * 32)
        view[i] = row
    end
    local prev = ns.style.button(f, "Previous", 90, function() view.page = math.max(1, view.page - 1); update() end)
    prev:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 17)
    local nextPage = ns.style.button(f, "Next", 90, function()
        view.page = math.min(math.max(1, math.ceil(#view.rows / 11)), view.page + 1)
        update()
    end)
    nextPage:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    view.count = U.text(f, "", 225, 475, 380)
    return view
end

function A.draw(view, header, rows)
    view.rows = rows
    local pages = math.max(1, math.ceil(#rows / 11))
    view.page = math.min(view.page, pages)
    view.header:SetText(header)
    view.count:SetText(string.format("Page %d / %d", view.page, pages))
    for i = 1, 11 do
        local row = rows[(view.page - 1) * 11 + i]
        if row then
            view[i]:SetLabel(row.label)
            view[i]:Show()
        else view[i]:Hide() end
    end
end
