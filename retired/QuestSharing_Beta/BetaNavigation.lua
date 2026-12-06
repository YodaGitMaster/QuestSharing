-- BetaNavigation.lua: opt-in walking guidance to the game's user waypoint.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("beta") -- independent of the quest guide and map modules
local N = {}
ns.betaNavigation = N

local OWNER = "QuestSharingBetaWaypoint"
local timer, seen, attempted, ownerAPI
local text = "Off. Enable navigation, then place a waypoint on the world map."

local function status(value)
    if text == value then return end
    text = value
    if ns.refreshSettings then ns.refreshSettings() end
end

function N.status() return text end

local function stopOwned()
    if ownerAPI then pcall(ownerAPI.Cancel, OWNER) end
    ownerAPI = nil
end

local function provider()
    local api = type(ShortestPathForever) == "table" and ShortestPathForever.API
    -- Walking policy arrived in v2.6; older NavigateRoute silently ignores extra arguments.
    if type(api) == "table" and api.version == 2 and type(api.minor) == "number" and api.minor >= 6
        and type(api.NavigateRoute) == "function" and type(api.Cancel) == "function" then return api end
end

local function enabled()
    return ns.db.enabled and ns.db.betaWaypointNavigation
end

local function finite(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end

local function waypoint()
    if not (C_Map and type(C_Map.GetUserWaypoint) == "function") then return nil, "unsupported" end
    local ok, point = pcall(function()
        local p = C_Map.GetUserWaypoint()
        if not p then return nil end
        local pos = p.position
        if not pos then return false end
        local x, y
        if type(pos.GetXY) == "function" then x, y = pos:GetXY() else x, y = pos.x, pos.y end
        if not (finite(p.uiMapID) and p.uiMapID > 0 and p.uiMapID % 1 == 0
            and finite(x) and x >= 0 and x <= 1 and finite(y) and y >= 0 and y <= 1) then return false end
        return { map = p.uiMapID, x = x, y = y, title = "Beta: map waypoint" }
    end)
    if not ok or point == false then return nil, "invalid" end
    return point
end

local function update()
    if not enabled() then stopOwned(); return end
    local point, why = waypoint()
    if not point then
        stopOwned()
        seen, attempted = nil, nil
        status(why == "unsupported" and "This client cannot read map waypoints."
            or why == "invalid" and "Cannot read this waypoint. Place a new point on the world map."
            or "Ready. Place a waypoint on the world map to start walking guidance.")
        return
    end
    local key = string.format("%d:%.8f:%.8f", point.map, point.x, point.y)
    if key ~= seen then stopOwned(); seen, attempted = key, nil end
    local api = provider()
    if not api then
        stopOwned(); attempted = nil
        status("Install or update Shortest Path Forever (API 2.6+) for Beta navigation.")
        return
    end
    if ownerAPI and ownerAPI ~= api then stopOwned(); attempted = nil end
    if ownerAPI then
        if type(api.Ended) == "function" then
            local ok, reason = pcall(api.Ended, OWNER)
            if ok and reason then
                ownerAPI = nil
                status(reason == "arrived" and "Arrived at your waypoint."
                    or "Navigation stopped (" .. tostring(reason) .. "). Set a new waypoint or click Navigate now.")
                return
            end
        end
        if type(api.JourneyState) == "function" then
            local ok, state = pcall(api.JourneyState)
            if ok and type(state) == "table" and state.owner == OWNER then
                if state.failure then
                    stopOwned()
                    status("No walking route (" .. tostring(state.failure) .. "). Try another waypoint.")
                else
                    local leg = type(state.legs) == "table" and state.legs[state.index or 1]
                    -- SPF can refine a route while its measured current leg already guides the player.
                    local following = not state.preview and not state.settling and type(leg) == "table"
                        and leg.mode == "walk" and leg.measured == true
                    local blocked = state.blocked
                    if blocked == "combat" and following and ns.db.betaControlTelemetry and ns.db.betaStopInCombat == false then blocked = nil end
                    status(blocked and "Navigation paused (" .. tostring(blocked) .. ")."
                        or (state.pending and not following) and "Finding a walking route to your waypoint..."
                        or "Following your waypoint. Use SPF's map route and direction arrow.")
                end
            end
        end
        return
    end
    -- Arrival, manual cancellation and another guide taking over must not restart the same pin.
    if attempted == key then return end
    if InCombatLockdown and InCombatLockdown() then
        status("Waiting until combat ends to start the waypoint route.")
        return
    end
    if type(api.JourneyState) == "function" then
        local ok, state, reason = pcall(api.JourneyState)
        if ok and not state and reason == "loading" then
            status("Waiting for Shortest Path Forever to load...")
            return
        end
    end
    local ok, accepted, reason = pcall(api.NavigateRoute, OWNER, { point }, { policy = "walking" })
    if ok and accepted == true then
        ownerAPI, attempted = api, key
        status("Finding a walking route to your waypoint...")
    elseif reason == "loading" or reason == "combat" then
        status("Waiting for Shortest Path Forever (" .. reason .. ").")
    else
        attempted = key
        status(ok and "SPF could not start navigation. Enable its Journeys, then click Navigate now."
            or "SPF could not start navigation. Update SPF, then click Navigate now.")
    end
end

local function pulse()
    timer = nil
    if not enabled() then stopOwned(); return end
    update()
    timer = ns.after(0.5, pulse)
end

function N.settingChanged()
    if timer then ns.cancel(timer); timer = nil end
    stopOwned()
    seen, attempted = nil, nil
    if enabled() then pulse()
    else status("Off. Enable navigation, then place a waypoint on the world map.") end
end

function N.retry()
    if not ns.db.enabled then return ns.print("Turn on Quest Sharing first (Settings > General).") end
    if not ns.db.betaWaypointNavigation then ns.setSetting("betaWaypointNavigation", true)
    else N.settingChanged() end
    ns.print(N.status())
end

ns.on("PLAYER_ENTERING_WORLD", function()
    if timer then update() else N.settingChanged() end
end)
ns.on("USER_WAYPOINT_UPDATED", update)
ns.on("PLAYER_REGEN_ENABLED", update)
ns.on("PLAYER_LOGOUT", stopOwned)
