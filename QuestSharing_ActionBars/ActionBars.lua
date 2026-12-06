local _, addon = ...
local ns = QuestSharingNS
ns.inModule("actionBars")
local A, U, HUD = {}, ns.optionalUI, addon.playerHUD
ns.actionBars = A

local frames = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
    "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local utilityItems = {
    {"Character", "CharacterMicroButton"},
    {"Spellbook", "SpellbookMicroButton"},
    {"Talents", "TalentMicroButton"},
    {"Quests", "QuestLogMicroButton"},
    {"Guild", "GuildMicroButton", "SocialsMicroButton"},
    {"Group", "LFDMicroButton"},
    {"Menu", "MainMenuMicroButton"},
    {"Bags"},
}
local layoutFields = {"numRows", "numButtonsShowable", "isHorizontal", "addButtonsToRight", "addButtonsToTop",
    "buttonPadding", "hideBarArt", "visibility"}
local barArt = {"EndCaps", "BorderArt", "ActionBarPageNumber", "Background", "LayoutArt", "LeftEndCap", "RightEndCap"}
local snapshots, holders, rules = {}, {}, {}
local utility, nativeUtility, auxiliary, experience, combatHUD, nativePlayer
local compactXP, hideNativeXP, xpArtwork, xpHooks = false, false, {art = {}}, {}
local queued, pending = false, false
local special = "[petbattle][vehicleui][overridebar][possessbar]"
local combatOnly = special .. " hide; [combat] show; hide"

local function fighting()
    return InCombatLockdown and InCombatLockdown()
end

local function enabled()
    return ns.db.enabled and ns.db.actionBarsEnabled
end

local function gamepad()
    return InputUtil and U.call(InputUtil.IsGamepadUIEnabled)
end

local function supported()
    return RegisterStateDriver and UnregisterStateDriver and MainActionBar
        and MainActionBar.UpdateGridLayout and MainActionBar.UpdateShownButtons
end

local function restorePoints(frame, points)
    local clear = frame.ClearAllPointsBase or frame.ClearAllPoints
    local set = frame.SetPointBase or frame.SetPoint
    clear(frame)
    for _, point in ipairs(points) do set(frame, unpack(point, 1, 5)) end
end

local function remember(frame, spellBar)
    local old = snapshots[frame]
    if old then return old end
    old = {parent = frame:GetParent(), scale = frame:GetScale(), alpha = frame:GetAlpha(), points = {}, art = {}}
    if spellBar then
        old.shown = frame.isShownExternal
        if old.shown == nil then old.shown = frame:IsShown() end
        old.layout = {}
        for _, field in ipairs(layoutFields) do old.layout[field] = frame[field] end
    end
    for i = 1, frame:GetNumPoints() do old.points[i] = {frame:GetPoint(i)} end
    snapshots[frame] = old
    return old
end

local function setArt(region, hide, old)
    if not (region and region.GetAlpha and region.SetAlpha) then return end
    if hide then
        if old.art[region] == nil then old.art[region] = region:GetAlpha() end
        region:SetAlpha(0)
    elseif old.art[region] ~= nil then
        region:SetAlpha(old.art[region])
        old.art[region] = nil
    end
end

local function setActive(frame, shown)
    if frame:IsShown() ~= shown then
        if shown then frame:Show() else frame:Hide() end
    end
end

local function syncExperienceArtwork(container)
    local index = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
        and StatusTrackingBarInfo.BarsEnum.Experience
    local bar = index and container.bars and container.bars[index]
    if not bar then return end
    setArt(bar, hideNativeXP, xpArtwork)
    local hideFrame = hideNativeXP and container.shownBarIndex == index
    setArt(container.BarFrameTexture, hideFrame, xpArtwork)
    if container.HorizontalDividersPool then
        for divider in container.HorizontalDividersPool:EnumerateActive() do
            setArt(divider, hideFrame, xpArtwork)
        end
    end
end

local function refreshExperience()
    if not compactXP then return end
    local maximum, earned = U.call(UnitXPMax, "player"), U.call(UnitXP, "player")
    local canShow = GameRulesUtil and U.call(GameRulesUtil.CanShowExperienceBar)
    local show = type(maximum) == "number" and maximum > 0 and type(earned) == "number"
        and canShow ~= false and not U.call(IsXPUserDisabled)
    if show then
        local portion = math.max(0, math.min(1, earned / maximum))
        experience.fill:SetWidth(math.max(1, experience:GetWidth() * portion))
        setActive(experience.fill, portion > 0)
    end
    setActive(experience, show)
end

local function restoreExperience()
    compactXP, hideNativeXP = false, false
    if experience then experience:Hide() end
    for region, alpha in pairs(xpArtwork.art) do region:SetAlpha(alpha) end
    xpArtwork.art = {}
end

local function layoutExperience(health)
    local swap = ns.db.actionBarsCombatSwap
    compactXP = ns.db.actionBarsCompactXP and UnitXP and UnitXPMax and true or false
    hideNativeXP = swap or compactXP
    if not hideNativeXP then
        restoreExperience()
        return
    end
    setArt(MainMenuExpBar, true, xpArtwork)
    local manager = StatusTrackingBarManager
    for _, container in ipairs(manager and manager.barContainers or {}) do
        syncExperienceArtwork(container)
        if hooksecurefunc and not xpHooks[container] then
            -- Tracking slots can switch between XP and other progress bars.
            for _, method in ipairs({"ApplyPendingBarToShow", "UpdateDividers"}) do
                if container[method] then hooksecurefunc(container, method, syncExperienceArtwork) end
            end
            xpHooks[container] = true
        end
    end
    if not compactXP then
        if experience then experience:Hide() end
        return
    end
    local parent = swap and combatHUD or utility
    if not experience then
        experience = CreateFrame("Frame", "QuestSharingCompactXP", parent)
        experience:SetHeight(3)
        local track = experience:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(0.04, 0.04, 0.06, 0.85)
        experience.fill = experience:CreateTexture(nil, "ARTWORK")
        experience.fill:SetPoint("TOPLEFT")
        experience.fill:SetPoint("BOTTOMLEFT")
        experience.fill:SetColorTexture(0.93, 0.69, 0.27, 1)
    end
    if experience:GetParent() ~= parent then experience:SetParent(parent) end
    experience:ClearAllPoints()
    if health then
        experience:SetWidth(health:GetWidth())
        experience:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -4)
    elseif swap then
        experience:SetWidth(72)
        experience:SetPoint("TOPLEFT", MainActionBar, "BOTTOMLEFT", 0, -4)
    else
        experience:SetWidth(160)
        experience:SetPoint("TOP", utility, "BOTTOM", 0, -5)
    end
    refreshExperience()
end

local function grid(frame)
    frame:UpdateShownButtons()
    frame:UpdateGridLayout()
    if frame.UpdateDividers then frame:UpdateDividers() end
end

local function setRule(frame, rule)
    if rules[frame] == rule then return end
    RegisterStateDriver(frame, "visibility", rule)
    rules[frame] = rule
end

local function placeNative(frame, holder)
    if frame:GetParent() ~= holder then frame:SetParent(holder) end
    restorePoints(frame, {{"BOTTOM", holder, "BOTTOM", 0, 0}})
end

local function reset(preserveVisibility)
    HUD.reset()
    restoreExperience()
    for frame, old in pairs(snapshots) do
        frame:SetParent(old.parent)
        restorePoints(frame, old.points)
        frame:SetScale(old.scale)
        frame:SetAlpha(old.alpha)
        if old.layout then
            for _, field in ipairs(layoutFields) do frame[field] = old.layout[field] end
            grid(frame)
            if not preserveVisibility then setActive(frame, old.shown) end
            if frame.UpdateVisibility then frame:UpdateVisibility() end
        end
        for region, alpha in pairs(old.art) do region:SetAlpha(alpha) end
    end
    snapshots = {}
    for frame in pairs(rules) do
        UnregisterStateDriver(frame, "visibility")
        frame:Hide()
    end
    rules = {}
end

-- Use the native extra-bar switches so Blizzard's own paging and override updates
-- keep selected bars enabled even when we cannot change protected frames in combat.
local function syncNativeBarFlags(restore)
    if not (Settings and Settings.GetValue and Settings.SetValue) then return end
    local originals = ns.db.actionBarsNativeVisibility
    if not restore and type(originals) ~= "table" then originals = {} end
    if type(originals) ~= "table" then return end
    for index = 2, #frames do
        local key = "PROXY_SHOW_ACTIONBAR_" .. index
        local current = U.call(Settings.GetValue, key)
        if type(current) == "boolean" and _G[frames[index]] then
            local desired
            if restore then desired = originals[index]
            else
                if originals[index] == nil then originals[index] = current end
                desired = ns.db["actionBar" .. index .. "Enabled"] and true or false
            end
            if type(desired) == "boolean" and current ~= desired then
                U.call(Settings.SetValue, key, desired)
            end
        end
    end
    if restore then ns.db.actionBarsNativeVisibility = nil
    else ns.db.actionBarsNativeVisibility = originals end
end

local function nativeOverride()
    local action = C_ActionBar
    return (action and (U.call(action.HasVehicleActionBar) or U.call(action.HasOverrideActionBar)
        or U.call(action.HasTempShapeshiftActionBar))) or U.call(HasPossessBar)
        or U.call(UnitInVehicle, "player") or (C_PetBattles and U.call(C_PetBattles.IsInBattle))
end

local function value(key, fallback, low, high)
    local n = tonumber(ns.db[key])
    if not n or n ~= n then n = fallback end
    return math.max(low, math.min(high, n))
end

local function layoutSpell(frame, index)
    if not (frame and frame.UpdateGridLayout and frame.UpdateShownButtons) then return end
    local d = ns.db
    local key = "actionBar" .. index
    local visible = index == 1 or d[key .. "Enabled"]
    local holder = holders[index]
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        holder:SetWidth(1)
        holder:SetHeight(1)
        holders[index] = holder
    end
    local old = remember(frame, true)
    placeNative(frame, holder)
    if not visible then
        setRule(holder, "hide")
        return
    end
    holder:ClearAllPoints()
    local x = value(key .. "X", 0, -2000, 2000)
    local y = value(key .. "Y", 42 + (index - 1) * 42, 0, 1200)
    local swapMainBar = index == 1 and d.actionBarsCombatSwap
    if swapMainBar then
        x = 0
        y = math.max(y, 10)
    end
    holder:SetPoint("BOTTOM", UIParent, "BOTTOM", x, y)
    local rows = value(key .. "Rows", 1, 1, 12)
    local columns = value(key .. "Columns", 12, 1, 12)
    local count = math.min(#(frame.actionButtons or {}), math.floor(rows) * math.floor(columns))
    frame.numRows = math.min(math.floor(rows), math.max(count, 1))
    if count > 0 then frame.numButtonsShowable = count end
    frame.isHorizontal, frame.addButtonsToRight, frame.addButtonsToTop = true, true, true
    frame.buttonPadding = value(key .. "Gap", 2, 0, 20)
    frame.hideBarArt = d.actionBarsHideArt and true or false
    frame.visibility = "Always"
    frame:SetScale(value(key .. "Scale", 80, 40, 160) / 100)
    frame:SetAlpha(value("actionBarsOpacity", 85, 5, 100) / 100)
    grid(frame)
    if frame.UpdateEndCaps then frame:UpdateEndCaps(frame.hideBarArt) end
    for _, name in ipairs(barArt) do setArt(frame[name], d.actionBarsHideArt, old) end
    for _, button in ipairs(frame.actionButtons or {}) do
        setArt(button.SlotBackground, d.actionBarsHideBorders, old)
        setArt(button.NormalTexture or (button.GetNormalTexture and button:GetNormalTexture()), d.actionBarsHideBorders, old)
    end
    setActive(frame, true)
    if frame.UpdateVisibility then frame:UpdateVisibility() end
    setRule(holder, swapMainBar and (special .. "[combat] show; hide") or "show")
end

local function layoutAuxiliary()
    if not auxiliary then
        auxiliary = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    end
    for _, name in ipairs({"StanceBar", "PetActionBar"}) do
        local frame = _G[name]
        if frame then
            remember(frame)
            if frame:GetParent() ~= auxiliary then frame:SetParent(auxiliary) end
        end
    end
    setRule(auxiliary, ns.db.actionBarsCombatSwap and (special .. "[combat] show; hide") or "show")
end

local function layoutPlayer()
    if not ns.db.actionBarsCombatSwap then
        HUD.reset()
        if combatHUD then setRule(combatHUD, "hide") end
        local old = PlayerFrame and snapshots[PlayerFrame]
        if old then
            PlayerFrame:SetParent(old.parent)
            restorePoints(PlayerFrame, old.points)
            snapshots[PlayerFrame] = nil
        end
        if nativePlayer then setRule(nativePlayer, "hide") end
        return
    end
    if not combatHUD then
        combatHUD = CreateFrame("Frame", "QuestSharingCombatHUD", UIParent, "SecureHandlerStateTemplate")
    end
    local health = HUD.layout(combatHUD, MainActionBar)
    setRule(combatHUD, combatOnly)
    if health and PlayerFrame then
        if not nativePlayer then
            nativePlayer = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        end
        remember(PlayerFrame)
        if PlayerFrame:GetParent() ~= nativePlayer then PlayerFrame:SetParent(nativePlayer) end
        setRule(nativePlayer, special .. " show; hide")
    end
    return health
end

local function utilityCommand(item)
    if item[1] == "Character" and ToggleCharacter then
        return ToggleCharacter, "PaperDollFrame"
    elseif item[1] == "Spellbook" then
        local spells = PlayerSpellsUtil
        if spells and spells.TogglePlayerSpellsFrame and spells.FrameTabs and spells.FrameTabs.SpellBook then
            return spells.TogglePlayerSpellsFrame, spells.FrameTabs.SpellBook
        elseif ToggleSpellBook then
            return ToggleSpellBook, BOOKTYPE_SPELL or "spell"
        end
    elseif item[1] == "Bags" then
        return ToggleAllBags or (C_Container and C_Container.ToggleAllBags)
    end
    local button = _G[item[2]] or (item[3] and _G[item[3]])
    if button then return button.Click, button end
end

local function layoutUtility()
    if not utility then
        utility = CreateFrame("Frame", "QuestSharingActionBarUtility", UIParent, "SecureHandlerStateTemplate")
        utility:SetWidth(1)
        utility:SetHeight(1)
        utility.buttons = {}
        for i, item in ipairs(utilityItems) do
            local label = item[1]
            local button = CreateFrame("Button", nil, utility)
            button:SetWidth(math.max(48, #label * 7 + 12))
            button:SetHeight(24)
            button:RegisterForClicks("LeftButtonUp")
            local text = button:CreateFontString(nil, "OVERLAY", i <= 2 and "GameFontHighlight" or "GameFontNormal")
            text:SetPoint("CENTER")
            text:SetText(label)
            button:SetScript("OnClick", function()
                if fighting() and ns.db.actionBarsCombatSwap then return end
                local command, argument = utilityCommand(item)
                if not command then return end
                if argument ~= nil then command(argument) else command() end
            end)
            utility.buttons[i] = button
        end
    end
    if not nativeUtility then
        nativeUtility = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    end
    -- The native main action bar resets MicroMenu's parent when it appears.
    for _, frame in pairs({MicroMenuContainer or MicroMenu, BagsBar}) do
        remember(frame)
        if frame:GetParent() ~= nativeUtility then frame:SetParent(nativeUtility) end
    end
    setRule(nativeUtility, special .. " show; hide")
    local width, gap = 0, value("actionBarsUtilityGap", 4, 0, 20)
    for i, item in ipairs(utilityItems) do
        local button = utility.buttons[i]
        local show = ns.db["actionBarsUtility" .. i] and (not ns.db.actionBarsCombatSwap or i <= 2)
            and utilityCommand(item)
        button:ClearAllPoints()
        if show then
            button:SetPoint("LEFT", utility, "LEFT", width, 0)
            width = width + button:GetWidth() + gap
            button:Show()
        else button:Hide() end
    end
    utility:SetWidth(math.max(1, width - gap))
    utility:ClearAllPoints()
    utility:SetPoint("BOTTOM", UIParent, "BOTTOM", value("actionBarsUtilityX", 0, -2000, 2000),
        value("actionBarsUtilityY", 14, 0, 1200))
    utility:SetHeight(24)
    utility:SetScale(value("actionBarsUtilityScale", 90, 40, 160) / 100)
    utility:SetAlpha(value("actionBarsOpacity", 85, 5, 100) / 100)
    setRule(utility, special .. (ns.db.actionBarsCombatSwap and "[combat] hide; show" or " hide; show"))
end

local function apply()
    queued = false
    if fighting() then pending = true; return end
    pending = false
    local manager = EditModeManagerFrame
    if not enabled() then
        if next(snapshots) then reset() end
        syncNativeBarFlags(true)
        return
    end
    if not supported() or gamepad() or nativeOverride()
        or (manager and U.call(manager.IsEditModeActive, manager)) then
        if next(snapshots) then reset(true) end
        return
    end
    for index, name in ipairs(frames) do layoutSpell(_G[name], index) end
    syncNativeBarFlags(false)
    layoutAuxiliary()
    layoutUtility()
    local health = layoutPlayer()
    layoutExperience(health)
end

function A.schedule()
    if not enabled() and not next(snapshots) and not ns.db.actionBarsNativeVisibility then return end
    if queued then return end
    queued = true
    ns.after(0, apply)
end

function A.status()
    if not supported() then return "Native action bars are unavailable on this client." end
    if pending or (enabled() and fighting()) then return "Layout changes apply after combat." end
    if gamepad() then return "Uses the keyboard and mouse layout." end
    if enabled() then return "Quest Sharing layout enabled." end
    return "Using the native action-bar layout."
end

for _, event in ipairs({"PLAYER_ENTERING_WORLD", "SETTINGS_LOADED", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_OVERRIDE_ACTIONBAR",
    "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_POSSESS_BAR", "ACTIONBAR_PAGE_CHANGED", "PLAYER_REGEN_ENABLED",
    "PET_BATTLE_OPENING_START", "PET_BATTLE_CLOSE"}) do
    ns.on(event, A.schedule)
end

for _, event in ipairs({"PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_LEVEL_CHANGED", "PLAYER_MAX_LEVEL_UPDATE",
    "ENABLE_XP_GAIN", "DISABLE_XP_GAIN"}) do
    ns.on(event, refreshExperience)
end

ns.on("PLAYER_LOGIN", function()
    local manager = EditModeManagerFrame
    if manager and manager.HookScript then
        manager:HookScript("OnShow", A.schedule)
        manager:HookScript("OnHide", A.schedule)
    end
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("ActionBarShownSettingUpdated", A.schedule)
    end
    A.schedule()
end)
