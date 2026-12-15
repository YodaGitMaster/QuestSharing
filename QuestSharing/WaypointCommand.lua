-- Manual waypoints share the native map pin used by quest pickups.
local _, ns = ...
ns.inModule(nil)

local C, U = ns.compat, ns.optionalUI
local lower = strlower or string.lower
local MAP_ROOTS = {946, 947, 1414, 1415}
local USAGE = "Usage: /nav 42.15, 31,50 or /nav The Barrens 49.0 94.9. Use /qs way for a local pin."

local function zoneKey(name)
    return (lower(name):gsub("%s+", " "):gsub("^the ", ""))
end

local function findMap(zone)
    if not C_Map then return end
    local id = tonumber(zone:match("^%d+$"))
    if id then
        local info = U.call(C_Map.GetMapInfo, id)
        return info and id, info and info.name
    end

    local key = zoneKey(zone)
    local current = U.call(C_Map.GetBestMapForUnit, "player")
    local map, name, ambiguous
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    for _, root in ipairs(MAP_ROOTS) do
        for _, info in ipairs(U.call(C_Map.GetMapChildrenInfo, root, zoneType, true) or {}) do
            if info.name and zoneKey(info.name) == key then
                if info.mapID == current then return current, info.name end
                if map and map ~= info.mapID then ambiguous = true end
                map, name = info.mapID, info.name
            end
        end
        if ambiguous then return nil, "More than one map matches " .. zone .. ". Use its numeric map ID." end
        if map then return map, name end
    end

    -- Known Classic zone names also work on clients with an incomplete map hierarchy.
    for _, town in ipairs(ns.travelData.towns) do
        if zoneKey(town.zone) == key then
            local info = U.call(C_Map.GetMapInfo, town.map)
            if info and info.name and zoneKey(info.name) == key then return town.map, info.name end
        end
    end
end

local function sharePin(box)
    if not box or not box.GetAttribute then return false end
    local kind = box:GetAttribute("chatType")
    local link = U.call(C_Map.GetUserWaypointHyperlink)
    if not kind or kind == "" or not link or link == "" then return false end
    local target
    if kind == "WHISPER" or kind == "BN_WHISPER" then
        target = box:GetAttribute("tellTarget")
        if not target or target == "" then return false end
        if kind == "BN_WHISPER" then
            local id = tonumber(target) or U.call(BNet_GetBNetIDAccount, target)
            local whisper = C_BattleNet and C_BattleNet.SendWhisper or BNSendWhisper
            return id and whisper and pcall(whisper, id, link)
        end
    elseif kind == "CHANNEL" then
        local channel = box:GetAttribute("channelTarget")
        target = U.call(box.GetChannelTarget, box) or tonumber(channel) or U.call(GetChannelName, channel)
        if not target or target <= 0 then return false end
    elseif kind == "COMMUNITIES_CHANNEL" then
        local club, stream = box:GetAttribute("clubId"), box:GetAttribute("streamId")
        return club and stream and C_Club and pcall(C_Club.SendMessage, club, stream, link)
    end
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    return pcall(send, link, kind, box and box.languageID, target)
end

function ns.shareQuestPin(point, prefix, captured)
    local link
    if C.setWaypoint(point.map, point.x / 100, point.y / 100) then
        link = U.call(C_Map.GetUserWaypointHyperlink)
    else
        ns.print("WoW could not place the world-map pin. The location is still available in chat.")
    end
    if not link or link == "" then
        -- Drafts still work when map placement is paused. Questie uses percentages,
        -- whereas worldmap links store hundredths of a percent.
        link = string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s]|h|r", point.map,
            math.floor(point.x * 100 + 0.5), math.floor(point.y * 100 + 0.5),
            MAP_PIN_HYPERLINK or "Map Pin Location")
    end
    -- Hidden chat immediately closes an editor opened by the game.
    local chat = ns.chatVisibility
    if chat and chat.isHidden and chat.isHidden() then chat.show() end
    if not ns.appendChatDraft(prefix .. link, captured) then
        ns.print("Could not open chat for the quest pin.")
    end
end

local function placePin(message, share, box)
    local input = (message or ""):match("^%s*(.-)%s*$")
    -- A comma before whitespace separates coordinates. Remaining commas are decimals.
    input = input:gsub(",%s+", " ")
    if not input:find("%s") and select(2, input:gsub(",", "")) == 1 then
        input = input:gsub(",", " ")
    end
    local zone, x, y = (" " .. input):match("^(.-)%s+([%d.,]+)%s+([%d.,]+)$")
    if not zone then ns.print(USAGE); return end
    zone = zone:gsub("^%s+", "")
    x, y = tonumber((x:gsub(",", "."))), tonumber((y:gsub(",", ".")))
    if not x or not y then ns.print(USAGE); return end
    if x > 100 or y > 100 then ns.print("Waypoint coordinates must be between 0 and 100."); return end

    local map, name
    if zone == "" then
        map = C_Map and U.call(C_Map.GetBestMapForUnit, "player")
        name = (C_Map and map and U.call(C_Map.GetMapInfo, map) or {}).name or "the current zone"
        if not map then ns.print("Could not determine the current zone."); return end
    else
        map, name = findMap(zone)
        if not map then ns.print(name or ("Could not find the zone " .. zone .. ".")); return end
    end
    if not C.setWaypoint(map, x / 100, y / 100) then
        ns.print("The game could not place a waypoint in " .. (name or zone) .. ".")
    elseif share and not sharePin(box or U.call(ChatEdit_GetActiveWindow)) then
        ns.print("Pin placed, but the link could not be sent to the selected chat.")
    else
        ns.print(string.format("Waypoint set in %s at %g, %g.", name or zone, x, y))
    end
end

function ns.waypointCommand(message)
    placePin(message, false)
end

function ns.navCommand(message, editBox)
    placePin(message, true, editBox)
end

-- Other addons can own the short alias, so the namespaced command is always available.
ns.on("PLAYER_LOGIN", function()
    for key, value in pairs(_G) do
        if type(key) == "string" and key:match("^SLASH_.+%d+$")
            and type(value) == "string" and lower(value) == "/nav" then return end
    end
    SLASH_QUESTSHARINGNAV1 = "/nav"
    SlashCmdList.QUESTSHARINGNAV = ns.navCommand
end)
