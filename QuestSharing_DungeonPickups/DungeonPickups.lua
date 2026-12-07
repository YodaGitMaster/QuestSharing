local ns = QuestSharingNS
ns.inModule("dungeonPickups")
local A, Q, U = ns.questCatalog, ns.questie, ns.optionalUI
local D, data = {}, ns.dungeonQuestData
ns.dungeonPickups = D
local view, catalogVersion, memberships, lastAlertZone
local destinations = false

local function index(records)
    local byID = {}
    local aliases = {[16558]=16544,[16559]=16544,[16560]=16544,[16562]=16544,
        [16612]=16611,[16614]=16611,[16615]=16611,[16617]=16611,
        [16877]=16732,[16878]=16732,[16879]=16732,[16880]=16732,
        [17803]=1584,[17804]=1583,[16985]=16667,[17780]=16842}
    for area, entry in pairs(Q.dungeonList() or {}) do
        if data.names[area] and type(entry) == "table" and type(entry[2]) == "table" then
            for _, alt in ipairs(entry[2]) do if not data.names[alt] then aliases[alt] = area end end
        end
    end
    local function dungeon(area) return data.names[area] and area or aliases[area] end
    local function add(id, area)
        local list = byID[id] or {}
        if list[area] then return end
        byID[id], list[area] = list, true
        local q = records[id]
        if not q then return end
        for _, parents in ipairs({q.beforeAll, q.beforeAny, {q.parentQuest or 0, q.availableStartingWith or 0}}) do
            for _, pid in ipairs(parents) do if type(pid) == "number" and pid ~= 0 then add(math.abs(pid), area) end end
        end
    end
    for area, ids in pairs(data.quests) do for _, id in ipairs(ids) do add(id, area) end end
    for id, q in pairs(records) do
        local category = dungeon(q.area)
        if category then add(id, category) end
        for _, sources in ipairs({q.starters, q.turnIns}) do
            for _, source in ipairs(sources) do
                for _, p in ipairs(source.spawns) do
                    local area = dungeon(p.area)
                    if area then add(id, area) end
                end
            end
        end
        for _, target in ipairs(q.targets) do
            local areas, outside = {}, false
            for _, p in ipairs(target.points) do
                local area = dungeon(p.area)
                if area then areas[area] = true else outside = true end
            end
            if target.kind ~= "loot" or not outside then
                for area in pairs(areas) do add(id, area) end
            end
        end
    end
    return byID
end

function D.collect(records, areasByID, me, onlyZone)
    local byZone = {}
    for id, areas in pairs(areasByID) do
        local q = records[id]
        if q then
            local status, reason = A.status(q, me)
            local zones = {}
            for _, p in ipairs(A.pickups(q, me.faction)) do
                local existing = zones[p.zone]
                if (not onlyZone or p.zone == onlyZone) and (not existing or (existing.source.startsFrom and not p.source.startsFrom)) then zones[p.zone] = p end
            end
            for zone, p in pairs(zones) do
                local rows = byZone[zone] or {}
                local localStatus, localReason = status, reason
                if status == "Can take" then
                    localReason = A.starterBlock(p, me)
                    if localReason then localStatus = "Locked" end
                end
                for area in pairs(areas) do
                    rows[#rows + 1] = {quest = q, status = localStatus, reason = localReason, pickup = p, dungeon = data.names[area]}
                end
                byZone[zone] = rows
            end
        end
    end
    return byZone
end

local function readyCount(rows)
    local ids, count = {}, 0
    for _, row in ipairs(rows or {}) do
        local id = row.quest.id
        if row.status == "Can take" and not ids[id] then ids[id], count = true, count + 1 end
    end
    return count
end

function D.refresh()
    if not ns.db.enabled then
        if view then view.frame:Hide() end
        ns.dungeonMinimapAlert(0)
        lastAlertZone = nil
        return
    end
    local visible = view and view.frame:IsShown()
    local watch = ns.db.dungeonArrivalAlerts or (ns.db.minimap and (view or ns.db.dungeonMinimapAlerts))
    if not visible and not watch then return end
    local zone = A.zone(C_Map and U.call(C_Map.GetBestMapForUnit, "player"))
    local records, message, version = A.get()
    if not records then
        ns.dungeonMinimapAlert(0)
        if visible then A.draw(view, message, {}) end
        return
    end
    if catalogVersion ~= version then memberships, catalogVersion = index(records), version end
    local onlyZone
    if not (visible and destinations) then onlyZone = zone or false end
    local groups = (onlyZone == false) and {} or D.collect(records, memberships, A.character(), onlyZone)
    local localRows = groups[zone] or {}
    local count = readyCount(localRows)
    local attention = count > 0 and lastAlertZone ~= zone
    lastAlertZone = count > 0 and zone or nil
    ns.dungeonMinimapAlert(count, attention)
    if attention and ns.db.dungeonPickupSound and PlaySound then
        U.call(PlaySound, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end
    if attention and ns.db.dungeonArrivalAlerts then
        ns.print(string.format("%d dungeon quest pickup(s) available in %s. /qs dungeonpickups", count, A.mapName(zone)))
    end
    if not visible then return end
    local display = {}
    local selected = {}
    if destinations then
        for map, rows in pairs(groups) do
            local count = readyCount(rows)
            if count > 0 then selected[#selected + 1] = {map = map, count = count, rows = rows} end
        end
        table.sort(selected, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.map < b.map
        end)
    else
        selected[1] = {map = zone, rows = localRows}
    end
    for _, group in ipairs(selected) do
        table.sort(group.rows, function(a, b)
            if a.dungeon ~= b.dungeon then return a.dungeon < b.dungeon end
            if a.quest.name ~= b.quest.name then return a.quest.name < b.quest.name end
            return a.quest.id < b.quest.id
        end)
        for _, row in ipairs(group.rows) do
            if not destinations or row.status == "Can take" then
                local p = row.pickup
                local where = p.source.name or "Pickup"
                if p.source.startsFrom then where = (p.source.startsFrom.name or "Quest-start item") .. " from " .. where end
                display[#display + 1] = {
                    label = (destinations and A.mapName(group.map) .. " · " or "") .. row.dungeon .. " · "
                        .. row.quest.name .. " · " .. row.status .. (row.reason and " (" .. row.reason .. ")" or "")
                        .. " · " .. where,
                    click = function() A.pin(p) end,
                }
            end
        end
    end
    local title = destinations and "Destinations with pickups you can take now" or A.mapName(zone)
    A.draw(view, title .. (#display == 0 and " — No known matching pickups." or " — Click a pickup to pin it."), display)
end

function D.open()
    if not ns.db.enabled then ns.print("Switch Quest Sharing on in Settings first."); return end
    if not view then
        view = A.window("QuestSharingDungeonPickups", "Dungeon Quests", D.refresh)
        if not view then return end
        local function mode(label, x, value)
            local b = ns.style.button(view.frame, label, 160, function() destinations = value; view.page = 1; D.refresh() end)
            b:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -39)
        end
        mode("Current zone", 18, false)
        mode("Where to go", 188, true)
        local refresh = ns.style.button(view.frame, "Refresh data", 120, function() A.reset(); D.refresh() end)
        refresh:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 360, -39)
    end
    view.frame:Show()
    D.refresh()
end

local queued
local function schedule()
    if queued then return end
    queued = ns.after(0.3, function() queued = nil; D.refresh() end)
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS",
    "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "UPDATE_FACTION", "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED"}) do
    ns.on(event, schedule)
end
