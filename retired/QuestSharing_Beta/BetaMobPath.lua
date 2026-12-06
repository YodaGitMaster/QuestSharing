-- BetaMobPath.lua: short fixed offset/rejoin paths, bounded to a small corridor around the yellow leg.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("beta")
local M={};ns.betaMobPath=M
local anchor,jobs,answers,gen,nextAt,started=nil,{},{},0,0,nil
local serial=0
local function now() return GetTime and GetTime() or 0 end
local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
function M.reset()
    gen=gen+1
    for _,cancel in pairs(jobs) do pcall(cancel) end
    anchor,jobs,answers,started=nil,{},{},nil
end
local function dsegment(x,y,a,b)
    local dx,dy=b.wx-a.wx,b.wy-a.wy
    local len=dx*dx+dy*dy
    local t=len>0 and math.max(0,math.min(1,((x-a.wx)*dx+(y-a.wy)*dy)/len)) or 0
    return (x-a.wx-t*dx)^2+(y-a.wy-t*dy)^2
end
function M.sample(api,guidance,px,py,continent,token,enemyToken,moved,facing)
    local gx,gy,dx,dy,remaining,cross=ns.betaPath.geometry(px,py)
    local empty={cross=cross or 100}
    if type(api.NavVersion)~="function" then M.reset();return empty end
    if not(ns.db.betaAvoidMobs and ns.db.betaVisionProbes and gx) then M.reset();return empty end
    if not anchor and remaining<=4 then return empty end
    if anchor and anchor.retryAt and now()>=anchor.retryAt and not anchor.used then M.reset() end
    if anchor then
        local changed=anchor.route~=token or anchor.version~=api.NavVersion()
        if math.abs(cross)>.35 then anchor.used=true end
        local onRoute=math.abs(cross)<=.25
        local onPlan=false
        for _,pair in ipairs({{"origin","leftEnter"},{"origin","rightEnter"},{"leftEnter","left"},{"rightEnter","right"},{"left","rejoin"},{"right","rejoin"}}) do
            if dsegment(px,py,anchor[pair[1]],anchor[pair[2]])<=.8^2 then onPlan=true end
        end
        local passed=(px-anchor.rejoin.wx)*dx+(py-anchor.rejoin.wy)*dy>1.5
        if changed or (onRoute and not anchor.used and enemyToken~=anchor.enemy) or passed or (not onPlan and math.abs(cross)>.8) then M.reset() end
    end
    if started and now()-started>4 then M.reset();nextAt=now()+2 end
    if not anchor and not moved and now()>=nextAt and math.abs(cross)<=.5 and type(api.WalkPath)=="function" and type(api.NavVersion)=="function" and not(InCombatLockdown and InCombatLockdown()) then
        local version=api.NavVersion()
        if type(version)~="string" then return empty end
        local observations=ns.betaThreat.info()
        local ahead=math.min(18,observations.positioned and observations.positioned>0 and math.max(8,(observations.farAlong or 0)+3) or 18,remaining-3)
        local finish=math.min(remaining-1,ahead+4)
        local entry=math.min(3.5,ahead/2)
        local raw={origin={px,py},leftEnter={gx+entry*dx-2.5*dy,gy+entry*dy+2.5*dx},rightEnter={gx+entry*dx+2.5*dy,gy+entry*dy-2.5*dx},left={gx+ahead*dx-2.5*dy,gy+ahead*dy+2.5*dx},right={gx+ahead*dx+2.5*dy,gy+ahead*dy-2.5*dx},rejoin={gx+finish*dx,gy+finish*dy}}
        local points={}
        for name,p in pairs(raw) do
            local q=ns.betaAvoidance.project(guidance.point.map,continent,p[1],p[2])
            if not q then nextAt=now()+2;return empty end
            q.wx,q.wy=p[1],p[2];points[name]=q
        end
        serial=(serial+1)%16;gen=gen+1
        points.route,points.enemy,points.version,points.id=token,enemyToken,version,serial
        anchor=points;started=now()
        local generation,left,retry=gen,12,false
        for _,segment in ipairs({{"leftEnter","origin","leftEnter"},{"rightEnter","origin","rightEnter"},{"leftHold","leftEnter","left"},{"rightHold","rightEnter","right"},{"leftReturn","left","rejoin"},{"rightReturn","right","rejoin"}}) do
            for _,water in ipairs({false,true}) do
                local key=segment[1]..(water and "water" or "dry")
                local a,b=points[segment[2]],points[segment[3]]
                local done=false
                local function answer(path,reason)
                    if done or generation~=gen then return end
                    done=true;jobs[key]=nil;left=left-1
                    if reason=="loading" or reason=="nodata" or reason=="combat" then retry=true end
                    answers[key]={good=ns.betaAvoidance.pathFits(path,a,b,continent) and path.navVersion==version,yards=type(path)=="table" and path.yards or 0}
                    if left==0 then started=nil;if retry and anchor then anchor.retryAt=now()+2 end end
                end
                local ok,cancel,reason=pcall(api.WalkPath,"QuestSharingMobLane"..key,{map=a.map,x=a.x,y=a.y},{map=b.map,x=b.x,y=b.y},answer,{waterWalking=water})
                if ok and type(cancel)=="function" and not done then jobs[key]=cancel elseif not done then answer(nil,ok and reason or "error") end
            end
        end
    end
    if not anchor then return empty end
    local function pair(name)
        local a,b=answers[name.."dry"],answers[name.."water"]
        return a and b and a.good and b.good and math.abs(a.yards-b.yards)<=math.max(.2,a.yards*.03)
    end
    local function polar(p)
        local x,y=p.wx-px,p.wy-py
        return (math.atan2(y,x)-facing+math.pi)%(2*math.pi)-math.pi,math.sqrt(x*x+y*y)
    end
    if (px-anchor.leftEnter.wx)^2+(py-anchor.leftEnter.wy)^2<=.65^2 then anchor.leftStage=true end
    if (px-anchor.rightEnter.wx)^2+(py-anchor.rightEnter.wy)^2<=.65^2 then anchor.rightStage=true end
    local le,ld=polar(anchor.leftStage and anchor.left or anchor.leftEnter);local re,rd=polar(anchor.rightStage and anchor.right or anchor.rightEnter);local be,bd=polar(anchor.rejoin)
    return {pending=started~=nil,cross=cross,id=anchor.id+(anchor.leftStage and 16 or 0)+(anchor.rightStage and 32 or 0)+(pair("leftEnter") and pair("leftHold") and pair("leftReturn") and 64 or 0)+(pair("rightEnter") and pair("rightHold") and pair("rightReturn") and 128 or 0),le=le,ld=ld,re=re,rd=rd,be=be,bd=bd}
end
