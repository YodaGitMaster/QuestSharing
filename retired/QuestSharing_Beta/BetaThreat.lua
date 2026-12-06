-- BetaThreat.lua: read nearby hostile NPC units; never measure protected nameplate regions.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("beta")
local M={}
ns.betaThreat=M
local nextAt, signature, token, cached = 0, "", 0, 0
local info={farAlong=0}
function M.info() return info end
local message="Nearby enemy observations off."
local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function readable(v) return not canaccessvalue or canaccessvalue(v) end
local function now() return GetTime and GetTime() or 0 end
function M.status() return message end
function M.reset() nextAt=0;signature="";token=(token+1)%256;cached=0 end
local function inspect(unit,px,py,continent,tx,ty,pz)
    if type(unit)~="string" or not UnitExists or not UnitExists(unit) then return end
    if UnitIsPlayer and UnitIsPlayer(unit) then return end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return end
    if UnitIsDead and UnitIsDead(unit) then return end
    local reaction=UnitReaction and UnitReaction(unit,"player")
    if not readable(reaction) or type(reaction)~="number" then error("hostility is not readable") end
    if reaction>3 then return end
    if UnitCanAttack and not UnitCanAttack("player",unit) then return end
    local id=UnitGUID and UnitGUID(unit)
    if not readable(id) or type(id)~="string" then id=unit end
    local x,y,z,map
    if UnitPosition then x,y,z,map=UnitPosition(unit) end
    if finite(x) and finite(y) and map==continent then
        if finite(z) and finite(pz) and math.abs(z-pz)>6 then return end
        local dx,dy=tx-px,ty-py;local d=math.sqrt(dx*dx+dy*dy)
        local along
        if d>0 then
            along=((x-px)*dx+(y-py)*dy)/d
            local side=math.abs((x-px)*dy-(y-py)*dx)/d
            if along < -2 or along>math.min(35,d+8) or side>18 then return end
        end
        return id,true,along
    end
    -- An alert without a position is only a reason to look, never proof a direction is clear.
    return id,false
end
function M.sample(px,py,continent,tx,ty,pz)
    if not ns.db.betaAvoidMobs then message="Nearby enemy observations off.";return 0,token end
    if now()<nextAt then return cached,token end
    nextAt=now()+.5
    info={farAlong=0,positioned=0}
    if not(C_NamePlate and type(C_NamePlate.GetNamePlates)=="function") or (ns.enemyNameplatesOn and not ns.enemyNameplatesOn()) then
        message="Enemy nameplates unavailable/off: enable with V; vision estimates remain limited."
        cached=64;return cached,token
    end
    local ok,plates=pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates)~="table" then message="Enemy observations unavailable.";cached=64;return cached,token end
    local ids,positioned,known={},0,true
    info={farAlong=0}
    for i,plate in ipairs(plates) do
        if i>64 then known=false;break end
        local unit=plate.namePlateUnitToken or plate.unitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        local good,id,hasPosition,along=pcall(inspect,unit,px,py,continent,tx,ty,pz)
        if not good then known=false elseif id then ids[#ids+1]=id;if hasPosition then positioned=positioned+1;info.farAlong=math.max(info.farAlong,along or 0) end end
    end
    info.positioned=positioned
    table.sort(ids)
    local key=table.concat(ids,";")
    if signature~=key then signature=key;token=(token+1)%256 end
    cached=64+(known and 16 or 0)+(#ids>0 and 8 or 0)+(positioned>0 and 32 or 0)
    message=string.format("%d nearby hostile NPCs observed; %d exposed positions. Spacing and aggro remain estimates.",#ids,positioned)
    return cached,token
end
ns.on("NAME_PLATE_UNIT_ADDED",function() nextAt=0 end)
ns.on("NAME_PLATE_UNIT_REMOVED",function() nextAt=0 end)
