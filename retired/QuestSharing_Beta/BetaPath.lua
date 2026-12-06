-- BetaPath.lua: keep a movement cursor on the full SPF walk, independent of its arrow tolerance.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("beta")
local P = {}
ns.betaPath = P
local saved, worldPoints, cursor, owner, leg
local revision=0
function P.revision() return revision%256 end
local function finite(v) return type(v) == "number" and v == v and v > -math.huge and v < math.huge end
local function distance2(a, x, y) return (a.x-x)^2 + (a.y-y)^2 end
function P.reset() revision=revision+1; saved, worldPoints, cursor, owner, leg = nil, nil, nil, nil, nil end

function P.geometry(x,y)
    if not(worldPoints and cursor and worldPoints[cursor]) then return end
    local a,b=worldPoints[math.max(1,cursor-1)],worldPoints[cursor]
    local dx,dy=b.x-a.x,b.y-a.y
    local length=math.sqrt(dx*dx+dy*dy)
    if length<.1 then return end
    dx,dy=dx/length,dy/length
    local along=math.max(0,math.min(length,(x-a.x)*dx+(y-a.y)*dy))
    return a.x+along*dx,a.y+along*dy,dx,dy,length-along,dx*(y-a.y)-dy*(x-a.x)
end

function P.target(guidance, x, y, continent, project)
    local points = guidance.waypoints
    if type(points) ~= "table" or #points == 0 then P.reset(); return end
    local same = saved and owner == guidance.owner and leg == guidance.leg and #saved == #points
    for i, p in ipairs(points) do
        if type(p) ~= "table" or not (finite(p.map) and finite(p.x) and finite(p.y))
            or p.x < 0 or p.x > 1 or p.y < 0 or p.y > 1 then P.reset(); return end
        local old = saved and saved[i]
        if not old or old.map ~= p.map or old.x ~= p.x or old.y ~= p.y or old.z ~= p.z then same = false end
    end
    if not same then
        P.reset()
        local copied, projected = {}, {}
        for i, p in ipairs(points) do
            local wx, wy, map = project(p.map, p.x, p.y)
            if not (finite(wx) and finite(wy) and map == continent) then return end
            copied[i], projected[i] = {map=p.map,x=p.x,y=p.y,z=p.z}, {x=wx,y=wy,z=p.z}
        end
        saved, worldPoints, owner, leg = copied, projected, guidance.owner, guidance.leg
        cursor = 1
        -- Starting/replanned halfway along a walk: resume at the nearest segment's endpoint.
        local best
        for i = 1, #worldPoints-1 do
            local a, b = worldPoints[i], worldPoints[i+1]
            local dx, dy = b.x-a.x, b.y-a.y
            local length2 = dx*dx+dy*dy
            local t = length2 > 0 and math.max(0, math.min(1, ((x-a.x)*dx+(y-a.y)*dy)/length2)) or 0
            local off = (x-a.x-t*dx)^2+(y-a.y-t*dy)^2
            if not best or off < best then best, cursor = off, i+1 end
        end
    end
    -- Never inherit the arrow's 25-yard advancement: reach each bend within one yard.
    while cursor < #worldPoints and distance2(worldPoints[cursor],x,y) <= 1 do cursor = cursor+1;revision=revision+1 end
    if finite(worldPoints[cursor].z) then return worldPoints[cursor].x, worldPoints[cursor].y, worldPoints[cursor].z end
    return worldPoints[cursor].x, worldPoints[cursor].y
end
