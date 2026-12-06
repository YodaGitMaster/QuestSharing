-- Optional sale of gray items at a vendor.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("bags")          -- Modules.lua: marks this tool's addon as loaded

local T = {}
ns.bagTools = T

-- The game's bag functions, old and new names ----------------------------------------------------------------------------
local function cont(name)
    return (C_Container and C_Container[name]) or _G[name]
end

local function numSlots(bag)
    local f = cont("GetContainerNumSlots")
    if not f then return 0 end
    local ok, n = pcall(f, bag)
    return ok and tonumber(n) or 0
end

local function lastBag() return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 end

-- { id, count, quality, locked, noValue } for the item in a slot, or nil when the slot is empty
local function slotInfo(bag, slot)
    local id, count, quality, locked, noValue
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, i = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(i) == "table" then
            id, count, quality, locked, noValue = i.itemID, i.stackCount, i.quality, i.isLocked, i.hasNoValue
        end
    elseif GetContainerItemInfo then
        local ok, _, n, lk, q, _, _, _, _, nv, iid = pcall(GetContainerItemInfo, bag, slot)
        if ok then id, count, quality, locked, noValue = iid, n, q, lk, nv end
    end
    if not id then return nil end
    return { id = id, count = tonumber(count) or 1, quality = quality, locked = locked and true or false,
             noValue = noValue and true or false }
end

local factMemo = {}
-- The cached name, quality and sell price for each known item.
local function facts(id)
    local m = factMemo[id]
    if m then return m end
    m = {}
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if f then
        local ok, name, _, quality, _, _, _, _, _, _, _, sell = pcall(f, id)
        if ok then m.name, m.quality, m.sell = name, quality, sell end
    end
    if m.name ~= nil then factMemo[id] = m end        -- an item the game has not told us about yet is asked again
    return m
end

local function money(c)
    c = math.floor(tonumber(c) or 0)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. "g" end
    if s > 0 then out[#out + 1] = s .. "s" end
    if k > 0 or #out == 0 then out[#out + 1] = k .. "c" end
    return table.concat(out, " ")
end

-- Sell the gray items -----------------------------------------------------------------------------------------------------
local merchantOpen = false
local selling = false

local function merchantReady()
    if not merchantOpen then return false end
    return not (MerchantFrame and MerchantFrame.IsShown and not MerchantFrame:IsShown())
end

local function protected(bag, slot, id, name)
    -- Honor saved exclusions so an upgrade cannot sell previously protected items.
    local exclusions = ns.db.bookmarks
    return (type(exclusions) == "table" and exclusions[id] == true) or ns.bagQuestProtected(bag, slot, id, name)
end

-- every gray item that may go: { bag, slot, id, price }
function T.grayItems()
    local list = {}
    for bag = 0, lastBag() do
        for slot = 1, numSlots(bag) do
            local info = slotInfo(bag, slot)
            if info then
                local f = facts(info.id)
                local quality = info.quality
                if quality == nil then quality = f.quality end
                if quality == 0 and not info.noValue and f.sell ~= 0 and not protected(bag, slot, info.id, f.name) then
                    list[#list + 1] = { bag = bag, slot = slot, id = info.id, price = (tonumber(f.sell) or 0) * info.count }
                end
            end
        end
    end
    return list
end

local function sellNext(list, i, count, total)
    if not (merchantReady() and ns.db.enabled and ns.db.autoSellGray) then selling = false; return end
    local it = list[i]
    if not it then
        selling = false
        if count > 0 then
            ns.print(string.format("sold %d gray item%s for %s", count, count == 1 and "" or "s", money(total)))
            ns.log("sell", count .. " gray items, " .. total .. " copper")
        end
        return
    end
    local info = slotInfo(it.bag, it.slot)
    if info and info.id == it.id and not info.locked and not protected(it.bag, it.slot, it.id, facts(it.id).name) then
        local use = cont("UseContainerItem")
        if use then
            ns.trying("selling gray items", "autosell")
            if pcall(use, it.bag, it.slot) then count, total = count + 1, total + it.price end
        end
    end
    ns.after(0.1, function() sellNext(list, i + 1, count, total) end)
end

function T.sellGray()
    if selling or not merchantReady() or ns.isBlocked("autosell") then return 0 end
    local list = T.grayItems()
    if #list == 0 then return 0 end
    selling = true
    sellNext(list, 1, 0, 0)
    return #list
end

local hinted = false                               -- the "selling is off" hint, once per session
ns.on("MERCHANT_SHOW", function()
    merchantOpen = true
    if not ns.db.enabled then return end
    if ns.db.autoSellGray then ns.after(0.2, T.sellGray); return end
    -- Off (the default): say once that the gray items could go, so a quiet vendor does not look like a broken feature.
    if hinted then return end
    ns.after(0.2, function()
        if hinted or not merchantReady() or ns.db.autoSellGray then return end
        local n = #T.grayItems()
        if n == 0 then return end
        hinted = true
        ns.print(string.format("%d gray item%s could be sold here - selling gray items is off: /qs sellgray on or Settings > Bags",
            n, n == 1 and "" or "s"))
    end)
end)
ns.on("MERCHANT_CLOSED", function() merchantOpen = false end)
