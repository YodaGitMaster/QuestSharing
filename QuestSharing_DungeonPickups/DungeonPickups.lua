local ns = QuestSharingNS
ns.inModule("dungeonPickups")
local A, Q, U, S = ns.questCatalog, ns.questie, ns.optionalUI, ns.style
local D, data = {}, ns.dungeonQuestData
ns.dungeonPickups = D
local view, catalogVersion, memberships, lastAlertZone
local destinations, status = false, nil
local query = {}
local STATUS_FILTERS = {
    {"All"}, {"Available", "Can take"}, {"In progress", "In progress"},
    {"Locked", "Locked"}, {"Completed", "Completed"},
}
local lower = strlower or string.lower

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

local function matchingRows(rows, zone, requiredStatus)
    local matches = {}
    local zoneName = A.mapName(zone)
    for _, row in ipairs(rows or {}) do
        if not requiredStatus or row.status == requiredStatus then
            local source = row.pickup.source
            local item = source.startsFrom and (source.startsFrom.name or "Quest-start item")
            local giver = source.name or "Pickup"
            local where = item and (item .. " from " .. giver) or giver
            local text = lower(table.concat({row.quest.name, row.dungeon, zoneName, where}, " "))
            local matched = true
            for _, word in ipairs(query) do
                if not text:find(word, 1, true) then matched = false; break end
            end
            if matched then
                matches[#matches + 1] = {row = row, where = where}
            end
        end
    end
    return matches
end

local function draw()
    if not view.frame:IsShown() then return end
    S.selectButton(view.localMode, not destinations)
    S.selectButton(view.destinationMode, destinations)
    for i, filter in ipairs(STATUS_FILTERS) do
        local button = view.statusButtons[i]
        button:SetShown(not destinations)
        S.selectButton(button, filter[2] == status)
    end
    if not view.groups then A.draw(view, view.message or "", {}); return end
    local zone, selected = view.zone, {}
    if destinations then
        for map, rows in pairs(view.groups) do
            local matches = matchingRows(rows, map, "Can take")
            if #matches > 0 then
                local seen, count = {}, 0
                for _, match in ipairs(matches) do
                    local id = match.row.quest.id
                    if not seen[id] then seen[id], count = true, count + 1 end
                end
                selected[#selected + 1] = {map = map, matches = matches, count = count}
            end
        end
        table.sort(selected, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.map < b.map
        end)
    else
        selected[1] = {map = zone, matches = matchingRows(view.groups[zone], zone, status)}
    end
    local display = {}
    for _, group in ipairs(selected) do
        table.sort(group.matches, function(a, b)
            local x, y = a.row, b.row
            if x.dungeon ~= y.dungeon then return x.dungeon < y.dungeon end
            if x.quest.name ~= y.quest.name then return x.quest.name < y.quest.name end
            return x.quest.id < y.quest.id
        end)
        local prefix = destinations and A.mapName(group.map) .. "  ·  " or ""
        for _, match in ipairs(group.matches) do
            local row = match.row
            local pickup = row.pickup
            display[#display + 1] = {
                title = row.quest.name,
                metric = row.status,
                detail = prefix .. row.dungeon .. "  ·  " .. match.where .. (row.reason and "  ·  " .. row.reason or ""),
                action = "Click to pin this pickup",
                click = function() A.pin(pickup) end,
            }
        end
    end
    local title = destinations and "Available pickups by destination" or A.mapName(zone)
    local filtered = #query > 0 or (not destinations and status ~= nil)
    local summary = #display == 0 and (filtered and "No matches. Try clearing the filters." or "No known pickups.")
        or string.format("%d %s", #display, #display == 1 and "result" or "results")
    A.draw(view, title .. "  ·  " .. summary, display)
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
        if visible then
            view.groups, view.message = nil, message
            draw()
        end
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
    if visible then
        view.zone, view.groups = zone, groups
        draw()
    end
end

function D.open()
    if not ns.db.enabled then ns.print("Switch Quest Sharing on in Settings first."); return end
    if not view then
        view = A.window("QuestSharingDungeonPickups", "Dungeon Quests", draw, 68)
        if not view then return end
        local function mode(label, x, value)
            local b = A.control(view.frame, label, 126, function() destinations = value; view.page = 1; D.refresh() end)
            b:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -47)
            return b
        end
        view.localMode = mode("Current zone", 20, false)
        view.destinationMode = mode("Where to go", 152, true)
        local refresh = A.control(view.frame, "Refresh data", 108, function() A.reset(); D.refresh() end)
        refresh:SetPoint("TOPRIGHT", view.frame, "TOPRIGHT", -20, -47)
        local search = CreateFrame("EditBox", "QuestSharingDungeonPickupSearch", view.frame)
        search:SetWidth(600); search:SetHeight(27)
        search:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 20, -79)
        S.inset(search)
        search:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
        search:SetAutoFocus(false); search:SetMaxLetters(100)
        if search.SetTextInsets then search:SetTextInsets(10, 8, 0, 0) end
        local hint = U.text(search, S.GREY .. "Search quest, dungeon, zone, or quest giver|r", 10, 7)
        local function refilter(self)
            query = {}
            for word in lower(self:GetText() or ""):gmatch("%S+") do query[#query + 1] = word end
            hint:SetShown(#query == 0 and self:GetText() == "")
            view.page = 1
            draw()
        end
        search:SetScript("OnTextChanged", refilter)
        search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local clear = A.control(view.frame, "Clear filters", 90, function()
            status = nil
            if search:GetText() == "" then refilter(search) else search:SetText("") end
            search:ClearFocus()
        end)
        clear:SetPoint("TOPRIGHT", view.frame, "TOPRIGHT", -20, -80)
        view.statusButtons = {}
        for i, filter in ipairs(STATUS_FILTERS) do
            local b = A.control(view.frame, filter[1], 96, function()
                status = filter[2]
                view.page = 1
                draw()
            end)
            b:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 20 + (i - 1) * 101, -113)
            view.statusButtons[i] = b
        end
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
