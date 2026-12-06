-- BagTools.lua: two small helpers for your bags, each with its own switch in Settings > Bags.
--   * Bookmarks (bagBookmarks): point at an item in your bags and press Space. A bookmarked item shows a note icon and
--     is never sold by the addon. The bookmark follows the item type (its item ID), so it survives moving the item.
--   * Sell gray items (autoSellGray): at a vendor, every gray item is sold except bookmarked ones and ones a quest needs.
-- Only the game's own bags are handled (bag replacement addons use their own buttons).
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("bags")          -- Modules.lua: marks this tool's addon as loaded

local T = {}
ns.bagTools = T

local TICK = 0.4              -- how often the bookmark icons are refreshed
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

-- { id, count, quality, locked, noValue, link } for the item in a slot, or nil when the slot is empty
local function slotInfo(bag, slot)
    local id, count, quality, locked, noValue, link
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, i = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(i) == "table" then
            id, count, quality, locked, noValue, link = i.itemID, i.stackCount, i.quality, i.isLocked, i.hasNoValue, i.hyperlink
        end
    elseif GetContainerItemInfo then
        local ok, _, n, lk, q, _, _, l, _, nv, iid = pcall(GetContainerItemInfo, bag, slot)
        if ok then id, count, quality, locked, noValue, link = iid, n, q, lk, nv, l end
    end
    if not id then return nil end
    return { id = id, count = tonumber(count) or 1, quality = quality, locked = locked and true or false,
             noValue = noValue and true or false, link = link }
end

local factMemo = {}
-- what the game says about an item type: name, quality, sell price, class and subclass
local function facts(id)
    local m = factMemo[id]
    if m then return m end
    m = {}
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if f then
        local ok, name, _, quality, _, _, _, _, stack, _, _, sell, class, sub = pcall(f, id)
        if ok then m.name, m.quality, m.stack, m.sell, m.class, m.sub = name, quality, tonumber(stack), sell, class, sub end
    end
    if m.class == nil then
        local inst = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        if inst then
            local ok, _, _, _, _, _, class, sub = pcall(inst, id)
            if ok then m.class, m.sub = class, sub end
        end
    end
    if m.name ~= nil then factMemo[id] = m end        -- an item the game has not told us about yet is asked again
    return m
end

local function itemText(id, info)
    return (info and info.link) or facts(id).name or ("item " .. tostring(id))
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

local function inFight()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

local function holdingItem() return CursorHasItem and CursorHasItem() or false end

-- Bookmarks --------------------------------------------------------------------------------------------------------------
local function bookmarks()
    ns.db.bookmarks = type(ns.db.bookmarks) == "table" and ns.db.bookmarks or {}
    return ns.db.bookmarks
end

-- Kept even when the Space key is switched off: a bookmark you made still protects the item from being sold.
function T.isBookmarked(id)
    return id ~= nil and type(ns.db.bookmarks) == "table" and ns.db.bookmarks[id] == true
end

function T.toggleBookmark(bag, slot)
    local info = slotInfo(bag, slot)
    if not info then return false end
    local m = bookmarks()
    if m[info.id] then
        m[info.id] = nil
        ns.print("bookmark removed: " .. itemText(info.id, info) .. " can be sold again")
    else
        m[info.id] = true
        ns.print("bookmarked: " .. itemText(info.id, info) .. " - it will not be sold (press Space on it again to remove)")
    end
    ns.log("bookmark", tostring(info.id) .. " = " .. tostring(m[info.id] == true))
    if T.refreshIcons then pcall(T.refreshIcons) end
    return true
end

function T.clearBookmarks()
    local n = 0
    for _ in pairs(bookmarks()) do n = n + 1 end
    ns.db.bookmarks = {}
    if T.refreshIcons then pcall(T.refreshIcons) end
    return n
end

function T.listBookmarks()
    local out = {}
    for id in pairs(bookmarks()) do out[#out + 1] = itemText(id) end
    table.sort(out)
    return out
end

-- the bag slot the mouse is over: bag, slot (or nil)
function T.pointedSlot()
    local each = ns.bagEachSlot
    if not each then return nil end
    local bag, slot
    each(function(b, bg, sl)
        if not bag and bg and sl and b.IsVisible and b:IsVisible() and b.IsMouseOver and b:IsMouseOver() then bag, slot = bg, sl end
    end)
    return bag, slot
end

-- true when the key was used (the character then does not jump)
function T.keyDown(key)
    if key ~= "SPACE" or not (ns.db.enabled and ns.db.bagBookmarks) then return false end
    if holdingItem() then return false end
    local bag, slot = T.pointedSlot()
    if not bag then return false end
    return T.toggleBookmark(bag, slot)
end

local keys = CreateFrame("Frame", nil, UIParent)
local propagating = true
keys:SetPropagateKeyboardInput(true)
-- SetPropagateKeyboardInput is protected during combat lockdown: never call it then (keys stay passed on to the game)
local function propagate(self, v)
    if v == propagating or (InCombatLockdown and InCombatLockdown()) then return end
    propagating = v
    self:SetPropagateKeyboardInput(v)
end
keys:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown and InCombatLockdown() then                -- no bookmarks in a fight: say so once instead of a silent jump
        if key == "SPACE" and not T.toldFight and ns.db.enabled and ns.db.bagBookmarks then
            local ok, bag = pcall(T.pointedSlot)
            if ok and bag then T.toldFight = true; ns.print("bookmarks cannot be changed during a fight; press Space on the item again afterwards") end
        end
        return
    end
    local ok, taken = pcall(T.keyDown, key)
    if not ok then ns.logError("bookmark key", taken); taken = false end
    propagate(self, not taken)                          -- every other key (and Space away from the bags) goes on to the game
end)
-- fires just before the lockdown starts: the last chance to make sure every key reaches the game during the fight
ns.on("PLAYER_REGEN_DISABLED", function() propagate(keys, true) end)

-- the note icon in a corner of bookmarked items
local icons = setmetatable({}, { __mode = "k" })
local function iconFor(b)
    local m = icons[b]
    if not m then
        ns.trying("marking bookmarked items in your bags", "bookmarks")
        m = CreateFrame("Frame", nil, UIParent)
        m:EnableMouse(false)
        m:SetWidth(14)
        m:SetHeight(14)
        m.tex = m:CreateTexture(nil, "OVERLAY")
        m.tex:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
        m.tex:SetAllPoints(m)
        icons[b] = m
    end
    return m
end

function T.refreshIcons()
    local on = ns.db.enabled and ns.db.bagBookmarks and ns.bagEachSlot and not ns.isBlocked("bookmarks")
        and type(ns.db.bookmarks) == "table" and next(ns.db.bookmarks) ~= nil
    local used = {}
    if on then
        ns.bagEachSlot(function(b, bag, slot)
            if not (bag and slot and b.IsVisible and b:IsVisible()) then return end
            local info = slotInfo(bag, slot)
            if not (info and T.isBookmarked(info.id)) then return end
            local m = iconFor(b)
            m:ClearAllPoints()
            m:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
            if b.GetFrameStrata then m:SetFrameStrata(b:GetFrameStrata()) end
            if b.GetFrameLevel then m:SetFrameLevel((b:GetFrameLevel() or 1) + 4) end
            m:Show()
            used[b] = true
        end)
    end
    for b, m in pairs(icons) do if not used[b] then m:Hide() end end
end
function T.icons() return icons end                                    -- for the tests

local function iconTick()
    local ok, err = pcall(T.refreshIcons)
    if not ok then ns.logError("bookmark icons", err) end
    ns.after(TICK, iconTick)
end
ns.after(2, iconTick)

local hooked = false
local function hookTooltip()
    if hooked or not (GameTooltip and hooksecurefunc) then return end
    hooked = pcall(hooksecurefunc, GameTooltip, "SetBagItem", function(tip, bag, slot)
        if not ns.db.enabled then return end
        local info = slotInfo(bag, slot)
        if not (info and T.isBookmarked(info.id)) then return end
        pcall(function()
            tip:AddLine("Quest Sharing: bookmarked - never sold" .. (ns.db.bagBookmarks and " (Space removes it)" or ""), 0.9, 0.8, 0.4)
            tip:Show()
        end)
    end)
end
ns.on("PLAYER_LOGIN", hookTooltip)
hookTooltip()

-- Sell the gray items -----------------------------------------------------------------------------------------------------
local merchantOpen = false
local selling = false

local function merchantReady()
    if not merchantOpen then return false end
    return not (MerchantFrame and MerchantFrame.IsShown and not MerchantFrame:IsShown())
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
                if quality == 0 and not info.noValue and f.sell ~= 0 and not T.isBookmarked(info.id)
                    and not (ns.bagItemFor and ns.bagItemFor(bag, slot)) then          -- a quest still needs it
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
    local info = slotInfo(it.bag, it.slot)            -- still the same item, still not bookmarked?
    if info and info.id == it.id and not info.locked and not T.isBookmarked(it.id) then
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

-- a setting changed (Core.lua ns.setSetting)
function T.refresh()
    keys:EnableKeyboard((ns.db.enabled and ns.db.bagBookmarks) and true or false)
    pcall(T.refreshIcons)
end
ns.on("PLAYER_LOGIN", T.refresh)
ns.on("PLAYER_ENTERING_WORLD", T.refresh)
