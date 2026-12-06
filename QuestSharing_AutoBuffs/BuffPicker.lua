local ns = QuestSharingNS
ns.inModule("autoBuffs")
local B, U, S = ns.autoBuffs, ns.optionalUI, ns.style
local window, target, targetName, primaryIcons, alternativeIcons

local function selectSpell(spell, alternative)
    if not alternative then
        ns.setSetting(B.key(target, "Primary"), tostring(spell.id))
    else
        local ordered = B.alternatives(target)
        local found
        for i, value in ipairs(ordered) do
            if B.resolve(value) == spell.id then table.remove(ordered, i); found = true; break end
        end
        if not found then ordered[#ordered + 1] = tostring(spell.id) end
        ns.setSetting(B.key(target, "Alternatives"), table.concat(ordered, ","))
    end
    B.refreshPicker()
end

local function paintIcons(buttons, spells, alternative, selected)
    for i, spell in ipairs(spells) do
        local button = buttons[i]
        if not button then
            button = CreateFrame("Button", nil, window)
            button:SetWidth(40)
            button:SetHeight(40)
            button:SetPoint("TOPLEFT", window, "TOPLEFT", 20 + (i - 1) % 8 * 48,
                -(alternative and 179 or 86) - math.floor((i - 1) / 8) * 47)
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetAllPoints(button)
            button.mark = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            button.mark:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
            button:SetScript("OnClick", function(self) selectSpell(self.spell, alternative) end)
            button:SetScript("OnEnter", function(self)
                U.tip(self, self.spell.name, {alternative and "Click to add or remove this alternative." or "Click to select as primary."})
            end)
            button:SetScript("OnLeave", U.hideTip)
            buttons[i] = button
        end
        button.spell = spell
        local mark = selected[spell.id]
        button.icon:SetTexture(spell.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        button.icon:SetAlpha(mark and 1 or 0.72)
        button.mark:SetText(mark or "")
        button:Show()
    end
    for i = #spells + 1, #buttons do buttons[i]:Hide() end
end

function B.refreshPicker()
    if not window or not window:IsShown() then return end
    local spells = B.choices()
    local primary = ns.db[B.key(target, "Primary")]
    local selected, ordered = {}, {}
    local id = B.resolve(primary)
    if id then selected[id] = "✓" end
    for i, value in ipairs(B.alternatives(target)) do
        local alternative = B.resolve(value)
        if alternative then ordered[alternative] = tostring(i) end
    end
    window.context:SetText(targetName .. " targets")
    window.summary:SetText(#spells == 0 and "No learned targeted buffs for your class."
        or (primary == "none" and "Buffs are off for this target class."
        or ((not primary or primary == "") and "Using the class default." or "")))
    paintIcons(primaryIcons, spells, false, selected)
    paintIcons(alternativeIcons, spells, true, ordered)
end

function B.openPicker(token, label)
    if not window then
        window = U.window("QuestSharingBuffPicker", 424, 291, "Choose buffs")
        if not window then return end
        primaryIcons, alternativeIcons = {}, {}
        window.context = U.text(window, "", 20, 39, 360)
        U.text(window, "Primary buff", 20, 65)
        U.text(window, "Alternatives · click in priority order", 20, 157, 365)
        window.summary = U.text(window, "", 20, 238, 382)
        for i, spec in ipairs({{"Use default", ""}, {"Turn off", "none"}}) do
            local button = S.button(window, spec[1], 98, function()
                ns.setSetting(B.key(target, "Primary"), spec[2])
                B.refreshPicker()
            end)
            button:SetPoint("TOPLEFT", window, "TOPLEFT", 20 + (i - 1) * 105, -124)
        end
    end
    target, targetName = token, label
    window:Show()
    B.refreshPicker()
end
