-- BetaTelemetry.lua: opt-in pixel feedback for the external Windows movement controller.
local ADDON, ns = ...
ns.inModule(nil)
local T = {}
ns.betaTelemetry = T
local OWNER = "QuestSharingBetaWaypoint"
local frame, tiles, timer, seq, lastX, lastY, lastMap = nil, nil, nil, 0
local PI, TURN = math.pi, 2 * math.pi

local function finite(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end
local function active() return ns.db.enabled and ns.db.betaWaypointNavigation and ns.db.betaControlTelemetry end
local function world(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local continent, p = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if not p then return end
    local wx, wy = p:GetXY()
    if finite(wx) and finite(wy) then return wx, wy, continent end
end

local context,routeToken,enemyToken,mobData=0,0,0,{}
local function unusable(flags) ns.betaMobPath.reset(); ns.betaAvoidance.pause("Waiting for usable own walking guidance."); return flags or 0,0,0 end
local function sample()
    context,routeToken,enemyToken,mobData=0,0,0,{}
    if not active() then return unusable() end
    local stopInCombat = ns.db.betaStopInCombat ~= false
    if (stopInCombat and InCombatLockdown and InCombatLockdown()) or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
        or (UnitOnTaxi and UnitOnTaxi("player")) or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then return unusable(2) end
    local api = type(ShortestPathForever) == "table" and ShortestPathForever.API
    if not (type(api) == "table" and type(api.Guidance) == "function" and type(api.JourneyState) == "function") then return unusable() end
    local state, guidance = api.JourneyState(), api.Guidance()
    local blocked = type(state) == "table" and state.blocked
    if blocked == "combat" and not stopInCombat then blocked = nil end
    if not (type(state) == "table" and state.owner == OWNER and not blocked and not state.failure
        and not state.preview and not state.settling and type(guidance) == "table" and guidance.owner == OWNER) then return unusable() end
    local leg = type(state.legs) == "table" and state.legs[state.index or 1]
    if not (leg and leg.mode == "walk" and leg.measured) then return unusable() end
    local point = guidance.point
    if not (type(point) == "table" and finite(point.map) and finite(point.x) and finite(point.y)
        and point.x >= 0 and point.x <= 1 and point.y >= 0 and point.y <= 1) then return unusable() end
    local _, _, targetMap = world(point.map, point.x, point.y)
    local px, py, pz, playerMap
    if UnitPosition then px, py, pz, playerMap = UnitPosition("player") end
    if not (finite(px) and finite(py) and playerMap == targetMap) then
        local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
        if not pos then return unusable() end
        local x, y = pos:GetXY()
        px, py, playerMap = world(map, x, y)
    end
    if not (finite(px) and finite(py) and playerMap == targetMap) then return unusable() end
    local tx, ty, tz = ns.betaPath.target(guidance, px, py, playerMap, world)
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not (finite(tx) and finite(ty) and finite(px) and finite(py) and finite(facing) and playerMap == targetMap) then return unusable() end
    local moved = lastMap == playerMap and lastX and (px - lastX)^2 + (py - lastY)^2 > 0.0025
    routeToken=ns.betaPath.revision()
    if IsSwimming and IsSwimming() then context=context+1 end
    if IsFalling and IsFalling() then context=context+2 end
    if IsSwimming and IsFalling then context=context+4 end
    if finite(pz) and finite(tz) and math.abs(pz-tz)<=1.5 then context=context+8 end
    context=context+ns.betaAvoidance.sample(api,guidance,px,py,playerMap,tx,ty,routeToken,moved)
    lastX, lastY, lastMap = px, py, playerMap
    local dx, dy = tx - px, ty - py
    -- World x points north and y west; positive heading error turns left, like GetPlayerFacing.
    local error = (math.atan2(dy, dx) - facing + PI) % TURN - PI
    local threatBits
    threatBits,enemyToken=ns.betaThreat.sample(px,py,playerMap,tx,ty,pz)
    mobData=ns.betaMobPath.sample(api,guidance,px,py,playerMap,routeToken,enemyToken,moved,facing)
    if mobData.pending and math.floor(context/64)%2==0 then context=context+64 end
    return (moved and 5 or 1)+threatBits, error, math.sqrt(dx * dx + dy * dy)
end

local function xor(a, b)
    local value, place = 0, 1
    for _ = 1, 16 do
        if a % 2 ~= b % 2 then value = value + place end
        a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
    end
    return value
end

local function crc16(bytes)
    local crc = 65535
    for _, byte in ipairs(bytes) do
        crc = xor(crc, byte * 256)
        for _ = 1, 8 do
            if crc >= 32768 then crc = xor((crc * 2) % 65536, 4129)
            else crc = (crc * 2) % 65536 end
        end
    end
    return crc
end

function T.packet()
    seq = (seq + 1) % 65536
    local ok, flags, error, distance = pcall(sample)
    if not ok then ns.betaAvoidance.pause("Guidance error; detour probes cancelled."); ns.betaMobPath.reset(); flags, error, distance = 0, 0, 0 end
    local angle = math.floor(((error + PI) % TURN) / TURN * 65535 + 0.5)
    local yards = math.min(65535, math.floor(distance * 10 + 0.5))
    local function a(v) return math.floor(((v or 0)+PI)%TURN/TURN*255+.5) end
    local function d(v) return math.max(0,math.min(255,math.floor((v or 0)*10+.5))) end
    local cross=math.max(0,math.min(255,math.floor((mobData.cross or 100)*10+128+.5)))
    local bytes = { 4, seq % 256, math.floor(seq / 256), flags, angle % 256, math.floor(angle / 256), yards % 256, math.floor(yards / 256), context, routeToken, enemyToken, a(mobData.le),d(mobData.ld),a(mobData.re),d(mobData.rd),a(mobData.be),d(mobData.bd),cross,mobData.id or 0 }
    local checksum = crc16(bytes)
    bytes[#bytes + 1], bytes[#bytes + 2] = checksum % 256, math.floor(checksum / 256)
    local bits = {}
    for _, byte in ipairs(bytes) do
        for power = 7, 0, -1 do bits[#bits + 1] = math.floor(byte / 2^power) % 2 end
    end
    local colors = { {255,0,255}, {0,255,255}, {255,255,0} }
    for i = 1, #bits, 3 do
        colors[#colors + 1] = { (bits[i] or 0)*255, (bits[i+1] or 0)*255, (bits[i+2] or 0)*255 }
    end
    return colors
end

local function build()
    if frame then return end
    frame = CreateFrame("Frame", "QuestSharingBetaTelemetry", UIParent)
    frame:SetFrameStrata("TOOLTIP")
    local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if scale > 0 then frame:SetScale(1 / scale) end
    frame:SetWidth(472); frame:SetHeight(8)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 8, -8)
    frame:EnableMouse(false)
    tiles = {}
    for i = 1, 59 do
        local tile = frame:CreateTexture(nil, "OVERLAY")
        tile:SetWidth(8); tile:SetHeight(8)
        tile:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * 8, 0)
        tiles[i] = tile
    end
end

local function pulse()
    timer = nil
    if not active() then if frame then frame:Hide() end; return end
    build()
    for i, rgb in ipairs(T.packet()) do tiles[i]:SetColorTexture(rgb[1]/255, rgb[2]/255, rgb[3]/255, 1) end
    frame:Show()
    timer = ns.after(0.1, pulse)
end

function T.settingChanged()
    if timer then ns.cancel(timer); timer = nil end
    lastX, lastY, lastMap = nil, nil, nil
    ns.betaPath.reset()
    ns.betaAvoidance.reset()
    ns.betaThreat.reset()
    ns.betaMobPath.reset()
    if active() then pulse() elseif frame then frame:Hide() end
end

ns.on("PLAYER_ENTERING_WORLD", T.settingChanged)
ns.on("DISPLAY_SIZE_CHANGED", T.settingChanged)
ns.on("UI_SCALE_CHANGED", function()
    local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if frame and scale > 0 then frame:SetScale(1 / scale) end
    T.settingChanged()
end)
