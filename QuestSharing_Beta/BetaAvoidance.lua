-- BetaAvoidance.lua: bounded public-API detour probes, never a claim of collision/terrain certainty.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("beta")
local A = {}
ns.betaAvoidance = A
local jobs, generation, result, anchor, due, started = {}, 0, {}, nil, 0, nil
-- Consecutive still samples: turn/step pauses are too short to need a probe batch.
local still = 0
local message = "Enable walking detour probes for local-vision recovery."
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function now() return GetTime and GetTime() or 0 end
function A.reset()
    generation = generation+1
    for _,cancel in pairs(jobs) do pcall(cancel) end
    jobs, result, anchor, started = {}, {}, nil, nil
end
function A.status() return message end
function A.pause(reason) still=0;if anchor then A.reset() end;message=reason end
local function place(map, continent, x, y)
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local id, p = C_Map.GetMapPosFromWorldPos(continent, CreateVector2D(x,y), map)
    if id~=map or not p then return end
    local px,py=p:GetXY()
    if finite(px) and finite(py) and px>=0 and px<=1 and py>=0 and py<=1 then return {map=map,x=px,y=py} end
end
local function valid(path, a, b, continent)
    if type(path)~="table" or type(path.waypoints)~="table" or #path.waypoints<2 or not finite(path.yards) then return false end
    local dx,dy=b.wx-a.wx,b.wy-a.wy
    local length=math.sqrt(dx*dx+dy*dy)
    if path.yards>length*1.3+1 or path.yards<length*.8 then return false end
    for i,p in ipairs(path.waypoints) do
        if type(p)~="table" or p.map~=a.map or not(finite(p.x) and finite(p.y)) or p.x<0 or p.x>1 or p.y<0 or p.y>1 then return false end
        local c,w=C_Map.GetWorldPosFromMapPos(p.map,CreateVector2D(p.x,p.y))
        if c~=continent or not w then return false end
        local x,y=w:GetXY()
        if not(finite(x) and finite(y)) then return false end
        local t=math.max(0,math.min(1,((x-a.wx)*dx+(y-a.wy)*dy)/(length*length)))
        if (x-a.wx-t*dx)^2+(y-a.wy-t*dy)^2>.6^2 then return false end
        if i==1 and (x-a.wx)^2+(y-a.wy)^2>1 then return false end
        if i==#path.waypoints and (x-b.wx)^2+(y-b.wy)^2>1 then return false end
    end
    return true
end
A.project=place
A.pathFits=valid
function A.sample(api, guidance, px,py,continent,tx,ty,token,moved)
    if not ns.db.betaVisionProbes then if anchor then A.reset() end; message="Detour probes off."; return 0 end
    still = moved and 0 or still+1
    local bits=128
    if not(type(api.WalkPath)=="function" and type(api.NavVersion)=="function") then message="Detour probes need SPF API 2.7+ WalkPath."; return bits end
    local version=api.NavVersion()
    if type(version)~="string" or version=="" then message="Walking-data version unavailable; no direction approved."; return bits end
    if anchor and anchor.retryAt and now()>=anchor.retryAt then A.reset() end
    if anchor and (anchor.token~=token or anchor.version~=version or (px-anchor.x)^2+(py-anchor.y)^2>.5^2) then A.reset() end
    if started and now()-started>4 then A.reset(); due=now()+2; message="Detour probe timed out; no direction approved." end
    if anchor then
        if started then return bits+64 end
        local function pair(name)
            local a,b=result[name.."dry"],result[name.."water"]
            return a and b and a.good and b.good and math.abs(a.yards-b.yards)<=math.max(.2,a.yards*.03)
        end
        local back=pair("back")
        local left=back and pair("left") and pair("leftReturn")
        local right=back and pair("right") and pair("rightReturn")
        message="2D/cost probes: left "..(left and "matched" or "unconfirmed")..", right "..(right and "matched" or "unconfirmed").."; water/drop still visual estimates."
        return bits+(left and 16 or 0)+(right and 32 or 0)
    end
    if moved or now()<due or still<3 then return bits end
    if InCombatLockdown and InCombatLockdown() then message="SPF cannot start detour probes in combat."; return bits end
    local dx,dy=tx-px,ty-py
    local d=math.sqrt(dx*dx+dy*dy)
    if d<3 then message="Too close to a route bend for a side detour."; return bits end
    dx,dy=dx/d,dy/d
    local coords={origin={px,py},back={px-1.2*dx,py-1.2*dy},
        left={px-1.2*dx+1.591*(dx-dy),py-1.2*dy+1.591*(dy+dx)},
        right={px-1.2*dx+1.591*(dx+dy),py-1.2*dy+1.591*(dy-dx)},
        rejoin={px+math.min(6,d)*dx,py+math.min(6,d)*dy}}
    local points={}
    for key,v in pairs(coords) do
        local p=place(guidance.point.map,continent,v[1],v[2])
        if not p then due=now()+2;message="Cannot project nearby detour points on this walking map.";return bits end
        p.wx,p.wy=v[1],v[2];points[key]=p
    end
    anchor={x=px,y=py,token=token,version=version};started=now();generation=generation+1
    local gen,remaining,retry=generation,10,false
    local segments={{"back","origin","back"},{"left","back","left"},{"right","back","right"},{"leftReturn","left","rejoin"},{"rightReturn","right","rejoin"}}
    for _,segment in ipairs(segments) do
        for _,water in ipairs({false,true}) do
            local key=segment[1]..(water and "water" or "dry")
            local a,b=points[segment[2]],points[segment[3]]
            local answered=false
            local function finish(path,reason)
                if gen~=generation or answered then return end
                answered=true;jobs[key]=nil;remaining=remaining-1
                if reason=="loading" or reason=="nodata" or reason=="combat" then retry=true end
                result[key]={good=valid(path,a,b,continent) and path.navVersion==version,yards=type(path)=="table" and path.yards or 0}
                if remaining==0 then started=nil;if retry and anchor then anchor.retryAt=now()+2 end end
            end
            local ok,cancel,reason=pcall(api.WalkPath,"QuestSharingBetaProbe"..key,{map=a.map,x=a.x,y=a.y},{map=b.map,x=b.x,y=b.y},finish,{waterWalking=water})
            if ok and type(cancel)=="function" and not answered then jobs[key]=cancel
            elseif not answered then finish(nil,ok and reason or "error") end
        end
    end
    return bits+64
end
