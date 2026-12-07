-- Manual waypoints share the native map pin used by quest pickups.
local _, ns = ...
ns.inModule(nil)

local C, U = ns.compat, ns.optionalUI
local lower = strlower or string.lower
local MAP_ROOTS = {946, 947, 1414, 1415}
local USAGE = "Usage: /way The Barrens 49.0 94.9 (or /qs way The Barrens 49.0 94.9)."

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

function ns.waypointCommand(message)
    local zone, x, y = (message or ""):match("^%s*(.-)%s+([%d.]+)%s+([%d.]+)%s*$")
    x, y = tonumber(x), tonumber(y)
    if not zone or zone == "" or not x or not y then ns.print(USAGE); return end
    if x > 100 or y > 100 then ns.print("Waypoint coordinates must be between 0 and 100."); return end

    local map, name = findMap(zone)
    if not map then ns.print(name or ("Could not find the zone " .. zone .. ".")); return end
    if C.setWaypoint(map, x / 100, y / 100) then
        ns.print(string.format("Waypoint set in %s at %g, %g. Press M and select that zone to see it.", name or zone, x, y))
    else
        ns.print("The game could not place a waypoint in " .. (name or zone) .. ".")
    end
end

-- Other addons can own the short alias, so the namespaced command is always available.
ns.on("PLAYER_LOGIN", function()
    for key, value in pairs(_G) do
        if type(key) == "string" and key:match("^SLASH_.+%d+$")
            and type(value) == "string" and lower(value) == "/way" then return end
    end
    SLASH_QUESTSHARINGWAY1 = "/way"
    SlashCmdList.QUESTSHARINGWAY = ns.waypointCommand
end)
