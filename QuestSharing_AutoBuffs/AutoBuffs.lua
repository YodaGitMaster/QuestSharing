local ADDON, ns = "QuestSharing", QuestSharingNS
ns.inModule("autoBuffs")
local B = {}
ns.autoBuffs = B
local button, holder
local message = "Auto Buffs is off."
local books, families, learned

-- Only targeted, persistent friendly buffs belong here. Shouts, totems, aspects,
-- weapon enchants and self-only spells cannot buff an arbitrary selected player.
-- IDs identify localized spell families; the spellbook supplies the learned rank.
local catalogue = {
    MAGE = {{1459, 23028}, {604}, {1008}},
    PRIEST = {{1243, 21562}, {14752, 27681}, {976, 27683}, {6346}},
    DRUID = {{1126, 21849}, {467}},
    PALADIN = {{19740, 25782}, {19742, 25894}, {20217, 25898},
        {20911, 25899}, {1038, 25895}, {19977, 25890}},
    WARLOCK = {{5697}, {132, 2970, 11743}},
    SHAMAN = {{974}},
    WARRIOR = {}, ROGUE = {}, HUNTER = {},
}
B.catalogue = catalogue

local function combat() return InCombatLockdown and InCombatLockdown() end
local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end
local function plain(value)
    return not (issecretvalue and issecretvalue(value))
end
local function class(unit)
    local _, token = call(UnitClass, unit)
    return plain(token) and token or nil
end
function B.key(targetClass, suffix)
    return "autoBuff_" .. (class("player") or "UNKNOWN") .. "_" .. targetClass .. "_" .. suffix
end
local function spellName(id)
    local data = call(C_Spell and C_Spell.GetSpellInfo, id)
    if type(data) == "table" then return data.name end
    return call(GetSpellInfo, id)
end

local function buildBook()
    books, families, learned = {}, {}, {}
    for _, ids in ipairs(catalogue[class("player")] or {}) do
        local family = {names = {}, castNames = {}, blessing = class("player") == "PALADIN"}
        families[#families + 1] = family
        for i, id in ipairs(ids) do
            local name = spellName(id)
            if name then
                family.names[name] = true
                if i == 1 or class("player") == "WARLOCK" then family.castNames[name] = true end
            end
            if i == 1 then family.primary = name end
        end
    end
    local function add(name, id, passive)
        if not name or not id or passive then return end
        learned[name] = {name = name, id = id}
        for _, family in ipairs(families) do
            -- Group spells detect equivalent buffs but are never selected: they
            -- may require party membership and reagents, unlike the single buff.
            if family.castNames[name] then books[name:lower()] = {name = name, id = id, family = family} end
        end
    end
    local api = C_SpellBook
    if api and api.GetNumSpellBookSkillLines and api.GetSpellBookSkillLineInfo and api.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        local kind = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        if bank == nil or kind == nil then return end
        for line = 1, call(api.GetNumSpellBookSkillLines) or 0 do
            local info = call(api.GetSpellBookSkillLineInfo, line)
            if info and not info.shouldHide and (not info.offSpecID or info.offSpecID == 0) then
                for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local entry = call(api.GetSpellBookItemInfo, slot, bank)
                    if entry and entry.itemType == kind and not entry.isOffSpec then
                        local id = entry.spellID or entry.actionID
                        add(entry.name or spellName(id), id, entry.isPassive)
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName and GetSpellBookItemInfo then
        local bank = BOOKTYPE_SPELL or "spell"
        for line = 1, call(GetNumSpellTabs) or 0 do
            local _, _, offset, count = call(GetSpellTabInfo, line)
            for slot = (offset or 0) + 1, (offset or 0) + (count or 0) do
                local kind, id = call(GetSpellBookItemInfo, slot, bank)
                if kind == "SPELL" then
                    add(call(GetSpellBookItemName, slot, bank), id, call(IsPassiveSpell, slot, bank))
                end
            end
        end
    end
end

function B.learnedSpell(base)
    if not books then buildBook() end
    local name = spellName(base)
    return name and learned[name]
end

function B.available()
    if not books then buildBook() end
    local names = {}
    for _, spell in pairs(books) do names[#names + 1] = spell.name end
    table.sort(names)
    return #names > 0 and table.concat(names, ", ") or "No learned targeted buffs for your class."
end

function B.choices()
    if not books then buildBook() end
    local spells = {}
    for _, spell in pairs(books) do
        local icon = call(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, spell.id)
        spells[#spells + 1] = {id = spell.id, name = spell.name, icon = icon}
    end
    table.sort(spells, function(a, b) return a.name < b.name end)
    return spells
end
function B.status() return message end
function B.resetProfiles()
    for key in pairs(ns.db) do
        if type(key) == "string" and key:match("^autoBuff_") then ns.db[key] = nil end
    end
    B.settingChanged()
end

local function auras()
    local present, ownBlessing = {}, false
    local modern = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not modern and not UnitBuff then return end
    for i = 1, 255 do
        local name, source
        if modern then
            local ok, aura = pcall(modern, "target", i, "HELPFUL")
            if not ok or not plain(aura) then return end
            if not aura then return present, ownBlessing end
            name, source = aura.name, aura.sourceUnit
        else
            local ok, n, _, _, _, _, _, caster = pcall(UnitBuff, "target", i)
            if not ok then return end
            name, source = n, caster
            if not name then return present, ownBlessing end
        end
        if not plain(name) or not plain(source) or type(name) ~= "string" then return end
        if source == nil and class("player") == "PALADIN" then
            for _, family in ipairs(families) do
                if family.blessing and family.names[name] then return end
            end
        end
        present[name] = true
        if source == "player" then
            for _, family in ipairs(families) do
                if family.blessing and family.names[name] then ownBlessing = true end
            end
        end
    end
    -- A truncated or unreadable scan is not evidence of a missing buff.
end

local function defaultSpell(targetClass)
    local caster = class("player")
    if caster == "PALADIN" then
        local melee = targetClass == "WARRIOR" or targetClass == "ROGUE" or targetClass == "HUNTER"
        return spellName(melee and 19740 or 19742)
    end
    local first = catalogue[caster] and catalogue[caster][1]
    return first and spellName(first[1])
end
local function candidate(text)
    local clean = tostring(text or ""):match("^%s*(.-)%s*$")
    local name = tonumber(clean) and spellName(tonumber(clean)) or clean
    return name and books[name:lower()]
end
function B.resolve(text)
    if not books then buildBook() end
    local spell = candidate(text)
    return spell and spell.id
end

function B.alternatives(targetClass)
    local selected = {}
    local saved = ns.db[B.key(targetClass, "Alternatives")] or ""
    for name in saved:gmatch("[^,]+") do
        local trimmed = name:match("^%s*(.-)%s*$")
        if trimmed ~= "" then selected[#selected + 1] = trimmed end
    end
    return selected
end

local function choose()
    if not (call(UnitExists, "target") and call(UnitIsPlayer, "target")
        and call(UnitCanAssist, "player", "target")) or call(UnitIsDeadOrGhost, "target")
        or call(UnitIsConnected, "target") == false then
        return nil, "Select a living friendly player."
    end
    local targetClass = class("target")
    if not targetClass then return nil, "Target class is unavailable." end
    if not next(books) then return nil, "No learned targeted buffs for your class." end
    local present, ownBlessing = auras()
    if not present then return nil, "Target buffs are unavailable; waiting for readable data." end
    if ownBlessing then return nil, "Your blessing is already present; keeping it." end
    local primary = ns.db[B.key(targetClass, "Primary")]
    if primary == nil or primary == "" then primary = defaultSpell(targetClass) end
    if primary and primary:lower() == "none" then return nil, "Buffs are disabled for this target class." end
    local queue = {primary or ""}
    for _, name in ipairs(B.alternatives(targetClass)) do queue[#queue + 1] = name end
    for _, name in ipairs(queue) do
        local spell = candidate(name)
        if spell then
            local found = false
            for auraName in pairs(spell.family.names) do if present[auraName] then found = true end end
            if class("player") == "MAGE" and (spell.name == spellName(604) or spell.name == spellName(1008)) then
                if present[spellName(604) or ""] or present[spellName(1008) or ""] then found = true end
            end
            if not found then
                local range = call(C_Spell and C_Spell.IsSpellInRange or IsSpellInRange, spell.name, "target")
                local usable = call(C_Spell and C_Spell.IsSpellUsable or IsUsableSpell, spell.name)
                if not plain(range) or not plain(usable) then return nil, "Spell availability is unreadable." end
                if range == false or range == 0 then return nil, "Move closer to cast " .. spell.name .. "." end
                if usable == false then return nil, spell.name .. " is not usable yet (check mana and requirements)." end
                return spell, "Click to cast " .. spell.name .. "."
            end
        end
    end
    return nil, "Configured buffs are present or not learned."
end

local function createButton()
    if button then return true end
    if not (CreateFrame and RegisterStateDriver) then return false end
    holder = CreateFrame("Frame", "QuestSharingAutoBuffHolder", UIParent, "SecureHandlerStateTemplate")
    holder:SetWidth(240); holder:SetHeight(38)
    holder:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
    RegisterStateDriver(holder, "visibility", "[combat] hide; show")
    button = CreateFrame("Button", "QuestSharingAutoBuffButton", holder, "SecureActionButtonTemplate")
    ns.style.skinButton(button, "", true)
    button:SetAllPoints(holder)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:Hide()
    B.button = button
    return true
end

local function clearButton()
    if button then
        if button:GetAttribute("macrotext") then button:SetAttribute("macrotext", nil) end
        if button:IsShown() then button:Hide() end
    end
end
function B.refresh()
    if B.refreshFriendlyBar then B.refreshFriendlyBar() end
    -- The secure visibility driver hides the holder on combat entry; the macro's
    -- nocombat condition also stops bound keys. No protected writes in combat.
    if combat() then message = "Auto Buffs pauses in combat."; return end
    if not ns.db.enabled or not ns.db.autoBuffsEnabled then
        message = "Auto Buffs is off."; clearButton(); return
    end
    if ns.isBlocked("autoBuffs") then message = "Auto Buffs is paused until /reload."; clearButton(); return end
    if not books then buildBook() end
    local ok, spell, status = pcall(choose)
    if not ok then message = "Target data is unavailable; waiting for an update."; clearButton(); return end
    message = status
    if not spell then clearButton(); return end
    if not createButton() then message = "Secure buff buttons are unavailable on this client."; return end
    local macro = "/cast [@target,help,nodead,nocombat] " .. spell.name
    if button:GetAttribute("macrotext") ~= macro then
        ns.trying("preparing a buff button", "autoBuffs")
        button:SetAttribute("macrotext", macro)
        button:SetLabel("Buff: " .. spell.name)
    end
    if ns.db.autoBuffFriendlyBar then button:Hide()
    elseif not button:IsShown() then button:Show() end
end
local function invalidate()
    books, families = nil, nil
    B.refresh()
    if B.refreshPicker then B.refreshPicker() end
end
local queued
local function schedule()
    if queued then return end
    queued = ns.after(0.1, function() queued = nil; B.refresh() end)
end
local BIND_ACTION = "CLICK QuestSharingAutoBuffButton:LeftButton"
local keyStatus
function B.keyStatus() return keyStatus or "Choose an unused key." end

function ns.autoBuffKeyName()
    return GetBindingKey and GetBindingKey(BIND_ACTION)
end

local function reportKey(text)
    keyStatus = text
    if ns.refreshSettings then ns.refreshSettings() end
end

function ns.setAutoBuffKey(key)
    if combat() then return reportKey("Change your buff key after combat.") end
    if not (SetBinding and GetBindingAction and GetBindingKey) then
        return reportKey("This client cannot change the buff key from Settings.")
    end
    key = tostring(key or ""):upper()
    if key == "" then return end
    local existing = GetBindingAction(key) or ""
    if key ~= "NONE" and existing ~= "" and existing ~= BIND_ACTION then
        local name = GLOBAL_STRINGS and GLOBAL_STRINGS["BINDING_NAME_" .. existing]
            or _G["BINDING_NAME_" .. existing] or existing
        return reportKey(key .. " is assigned to " .. name .. ". Choose a free key.")
    end
    local old = {GetBindingKey(BIND_ACTION)}
    if key ~= "NONE" then
        if not createButton() then return reportKey("Secure buff keys are unavailable.") end
        if existing ~= BIND_ACTION then
            if SetBindingClick then pcall(SetBindingClick, key, "QuestSharingAutoBuffButton", "LeftButton") end
            if GetBindingAction(key) ~= BIND_ACTION then pcall(SetBinding, key, BIND_ACTION) end
            if GetBindingAction(key) ~= BIND_ACTION then
                return reportKey("WoW did not bind " .. key .. ". Your previous key is still assigned.")
            end
        end
    end
    local retained
    for _, previous in ipairs(old) do
        if previous ~= key then
            pcall(SetBinding, previous)
            if GetBindingAction(previous) == BIND_ACTION then retained = previous end
        end
    end
    local save = SaveBindings or AttemptToSaveBindings
    if save then
        local ok, result = pcall(save, GetCurrentBindingSet and GetCurrentBindingSet() or 1)
        if not ok or result == false then return reportKey("Binding changed for this session. WoW did not save it.") end
    end
    if retained then return reportKey("WoW kept your previous buff key " .. retained .. ".") end
    if key == "NONE" then reportKey("Buff key cleared.") else reportKey(key .. " casts the prepared buff out of combat.") end
end

-- Range checks do not necessarily emit events for arbitrary buff spells. Poll only
-- while opted in and outside combat so walking into range restores the button.
local polling
local function poll()
    polling = nil
    if not ns.db.enabled or not ns.db.autoBuffsEnabled then return end
    if not combat() then B.refresh() end
    polling = ns.after(0.5, poll)
end
function B.settingChanged()
    B.refresh()
    if ns.db.enabled and ns.db.autoBuffsEnabled and not polling then polling = ns.after(0.5, poll) end
end

ns.on("PLAYER_TARGET_CHANGED", B.refresh)
ns.on("UNIT_AURA", function(_, unit) if unit == "target" then B.refresh() end end)
ns.on("PLAYER_REGEN_DISABLED", B.refresh)
ns.on("PLAYER_REGEN_ENABLED", invalidate)
ns.on("SPELLS_CHANGED", invalidate)
ns.on("PLAYER_ENTERING_WORLD", function() invalidate(); B.settingChanged() end)
ns.on("SPELL_UPDATE_USABLE", schedule)
ns.on("UNIT_POWER_UPDATE", function(_, unit) if unit == "player" then schedule() end end)
ns.on("UNIT_SPELLCAST_SUCCEEDED", function(_, unit) if unit == "player" then schedule() end end)
ns.on("SPELL_RANGE_CHECK_UPDATE", schedule)
ns.on("ADDON_ACTION_BLOCKED", function(_, addon) if addon == "QuestSharing_AutoBuffs" then schedule() end end)
ns.on("ADDON_ACTION_FORBIDDEN", function(_, addon) if addon == "QuestSharing_AutoBuffs" then schedule() end end)
ns.whenLoaded(B.settingChanged)
