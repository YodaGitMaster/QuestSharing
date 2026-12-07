local ns = QuestSharingNS
ns.inModule("autoBuffs")
local B, U = ns.autoBuffs, ns.optionalUI

-- Single-target spells. Spellbook availability gates every entry, including talents.
-- Each rank family is resolved by its localized name.
local spells = {
    PALADIN = {19740, 19742, 20217, 20911, 1038, 19977, 633, 1022, 1044, 6940, 19750, 635, 4987, 1152},
    PRIEST = {1243, 14752, 976, 6346, 17, 139, 2061, 2050, 2054, 2060, 527, 552, 10060},
    DRUID = {1126, 467, 774, 8936, 5185, 18562, 2782, 2893, 29166},
    SHAMAN = {974, 331, 8004, 526, 2870},
    MAGE = {1459, 604, 1008, 475},
    WARLOCK = {5697, 132, 2970, 11743, 20707},
    ROGUE = {57934}, HUNTER = {34477}, WARRIOR = {3411, 50720},
}
-- Put the most relevant class buff first. Keep the other options selectable.
local physical = {WARRIOR=true, ROGUE=true, HUNTER=true}
local first = {MAGE=1459, PRIEST=1243, DRUID=1126, SHAMAN=974, WARLOCK=5697}
local holder, buttons, lastLayout = nil, {}, nil
local fallback = "Interface\\Icons\\INV_Misc_QuestionMark"

local function token(unit)
    local _, class = U.call(UnitClass, unit)
    if not (issecretvalue and issecretvalue(class)) then return class end
end

function B.friendlyChoices(caster, target)
    local preferred = first[caster]
    if caster == "PALADIN" then preferred = physical[target] and 19740 or 19742 end
    local saved = ns.db[B.key(target, "Primary")]
    local configured = saved and B.resolve(saved)
    local result, seen = {}, {}
    for _, base in ipairs(spells[caster] or {}) do
        local spell = B.learnedSpell(base)
        if spell and not seen[spell.id] then
            seen[spell.id] = true
            if spell.id == configured or (not configured and base == preferred) then
                table.insert(result, 1, spell)
            else
                result[#result + 1] = spell
            end
        end
    end
    return result
end

local function buttonAt(i)
    if buttons[i] then return buttons[i] end
    local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:SetWidth(33)
    button:SetHeight(33)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    ns.style.rim(button)
    button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button:SetScript("OnEnter", function(self) U.tip(self, self.spellName) end)
    button:SetScript("OnLeave", U.hideTip)
    buttons[i] = button
    return button
end

function B.refreshFriendlyBar()
    if InCombatLockdown and InCombatLockdown() then return end
    local class = token("target")
    local valid = ns.db.enabled and ns.db.autoBuffsEnabled and ns.db.autoBuffFriendlyBar
        and class and U.call(UnitIsPlayer, "target") and U.call(UnitCanAssist, "player", "target")
        and not U.call(UnitIsDeadOrGhost, "target")
    local choices = valid and B.friendlyChoices(token("player"), class) or {}
    local ids = {}
    for i, spell in ipairs(choices) do ids[i] = spell.id end
    local layout = table.concat(ids, ",")
    if layout == lastLayout then return end
    lastLayout = layout
    if #choices == 0 or not RegisterStateDriver then
        for _, button in ipairs(buttons) do button:Hide() end
        return
    end
    if not holder then
        holder = CreateFrame("Frame", "QuestSharingFriendlySpellBar", UIParent, "SecureHandlerStateTemplate")
        holder:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
        RegisterStateDriver(holder, "visibility", "[@target,help,nodead] show; hide")
    end
    holder:SetWidth(math.min(8, #choices) * 37)
    holder:SetHeight(math.ceil(#choices / 8) * 37)
    for i, spell in ipairs(choices) do
        local button = buttonAt(i)
        button:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) % 8 * 37, -math.floor((i - 1) / 8) * 37)
        if button.spellName ~= spell.name then
            button.spellName = spell.name
            button.icon:SetTexture(U.call(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, spell.id) or fallback)
            button:SetAttribute("macrotext", "/cast [@target,help,nodead] " .. spell.name)
        end
        button:Show()
    end
    for i = #choices + 1, #buttons do buttons[i]:Hide() end
end

ns.whenLoaded(B.refreshFriendlyBar)
