-- MinimapButton.lua: a small button on the minimap.
--   left click: expand / collapse shortcuts     right click: show / hide the Party quests window
--   the tooltip shows how things are right now (party, tracker, quick chat key, problems)
--   drag it around the minimap edge to move it       /qs minimap off  hides it
-- Tool shortcut buttons sit beside it so nobody has to search the menus; they move
-- with it and are hidden with it; the row starts collapsed after reload.
local ADDON, ns = ...
ns.inModule(nil)          -- core: always on (Modules.lua)

local button
local shortcuts = {}
local expanded = false
local STEP = 32                                     -- horizontal spacing between shortcut icons

local function put(b)
    local angle = math.rad(ns.db.minimapAngle or 215)
    local radius = (Minimap:GetWidth() / 2) + 5
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function place()
    if not (button and Minimap) then return end
    put(button)
    -- Extend toward the screen centre, including when the minimap is moved.
    local mapX = Minimap:GetCenter()
    local screenX = UIParent:GetWidth() / 2
    local direction = mapX >= screenX and -1 or 1
    for _, b in ipairs(shortcuts) do
        b:ClearAllPoints()
        b.rowOffset = direction * b.slot * STEP
        b:SetPoint("CENTER", button, "CENTER", b.rowOffset, 0)
    end
end

-- dragging any of the buttons moves the whole row: the main button keeps the angle, the others keep their slot
local function dragging(self)
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cx, cy = cx / scale - (self and self.rowOffset or 0), cy / scale
    ns.db.minimapAngle = (math.deg(math.atan2(cy - my, cx - mx))) % 360
    place()
end

local function newButton(name, texture)
    local ok, b = pcall(CreateFrame, "Button", name, Minimap)
    if not (ok and b) then return nil end
    b:SetWidth(31)
    b:SetHeight(31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(20)
    icon:SetHeight(20)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    icon:SetTexture(texture)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    b.icon = icon
    ns.style.fill(b, "HIGHLIGHT", unpack(ns.style.palette.highlight)):SetAllPoints(icon)
    b:SetScript("OnLeave", function() if GameTooltip then pcall(function() GameTooltip:Hide() end) end end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", dragging) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    return b
end

-- one shortcut: a title, a line of help, what a click does (looked up at click time, the tool addons load later)
-- and the tool it opens (Modules.lua: a tool that is not loaded says how to turn it on)
local function shortcut(slot, name, texture, title, help, run, tool)
    local b = newButton(name, texture)
    if not b then return nil end
    b.slot = slot
    b:SetScript("OnClick", function()
        if tool and not ns.moduleOn(tool) then ns.print(ns.moduleOffText(tool))
        elseif not run() then ns.print(title .. " is not available") end
    end)
    b:SetScript("OnEnter", function(self)
        if GameTooltip then
            pcall(function()
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText(title, 1, 0.82, 0)
                GameTooltip:AddLine(help, 1, 1, 1)
                GameTooltip:Show()
            end)
        end
    end)
    shortcuts[#shortcuts + 1] = b
    return b
end

local function buildShortcuts()
    if #shortcuts > 0 then return end
    shortcut(1, "QuestSharingGuideButton", "Interface\\Icons\\INV_Misc_Map_01", "Quest guide",
        "Click: open the Quest guide (route for this zone).",
        function() local P = ns.questPlanner; if P and P.open then P.open(); return true end end, "guide")
    shortcut(3, "QuestSharingDungeonPickupsButton", "Interface\\Icons\\INV_Misc_Key_03", "Dungeon Quests",
        "Click: see dungeon quest pickups and destinations.",
        function() ns.dungeonPickups.open(); return true end, "dungeonPickups")
    shortcut(4, "QuestSharingZoneSuggestionsButton", "Interface\\Icons\\INV_Misc_Compass_01", "Zone Suggestions",
        "Click: rank zones by remaining quest and mob XP.",
        function() ns.zoneSuggestions.open(); return true end, "zoneSuggestions")
    shortcut(5, "QuestSharingChatVisibilityButton", "Interface\\Icons\\INV_Misc_Note_01", "Chat Visibility",
        "Click: hide or show the chat windows.",
        function() ns.chatVisibility.toggle(); return true end, "chatVisibility")
    shortcut(6, "QuestSharingSettingsButton", "Interface\\Icons\\INV_Misc_Gear_01", "Settings",
        "Click: open Quest Sharing settings.",
        function() ns.toggleSettings(); return true end)
    -- party finder: left click opens the picker (roles, classes, Find), right click the settings
    local f = shortcut(2, "QuestSharingFinderButton", "Interface\\Icons\\INV_Misc_Spyglass_03", "Party finder",
        "", function() return true end)
    if f then
        f:SetScript("OnClick", function(_, which)
            local L = ns.lfgInvite
            if not L then return ns.print(ns.moduleOffText("finder")) end
            if which == "RightButton" then
                ns.toggleSettings(true, "finder")
            elseif ns.lfgFinder then ns.lfgFinder.toggle() else L.scan() end
        end)
        f:SetScript("OnEnter", function(self)
            if GameTooltip then
                pcall(function()
                    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                    GameTooltip:SetText("Party finder", 1, 0.82, 0)
                    for _, line in ipairs(ns.lfgInvite and ns.lfgInvite.tooltipLines() or {}) do GameTooltip:AddLine(line, 1, 1, 1) end
                    GameTooltip:Show()
                end)
            end
        end)
    end
end

local function build()
    if button then return button end
    if not (Minimap and CreateFrame) then return nil end
    local b = newButton("QuestSharingMinimapButton", "Interface\\Icons\\INV_Misc_Bag_10")
    if not b then return nil end
    b.slot = 0
    b:SetScript("OnClick", function(_, which)
        if which == "RightButton" then
            if not ns.moduleOn("sharing") then ns.print(ns.moduleOffText("sharing"))      -- the Party quests window's tool
            elseif ns.db.panel and ns.closePanel then ns.closePanel() else ns.setSetting("panel", not ns.db.panel) end
        else
            expanded = not expanded
            ns.syncMinimapButton()
        end
    end)
    b:SetScript("OnEnter", function(self)
        if GameTooltip then
            pcall(function()
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText("Quest Sharing", 1, 0.82, 0)
                for _, line in ipairs(ns.minimapLines()) do GameTooltip:AddLine(line, 1, 1, 1) end
                GameTooltip:Show()
            end)
        end
    end)
    button = b
    buildShortcuts()
    ns.hooks = ns.hooks or {}
    ns.hooks.minimap = true
    return b
end

-- what the tooltip of the button says: how things are right now, then what the clicks do
function ns.minimapLines()
    local S, d = ns.style, ns.db
    local lines = {}
    if not d.enabled then
        lines[#lines + 1] = S.RED .. "Switched off|r (open the shortcut row, then Settings to switch it on)"
    else
        local data = ns.panelData and ns.panelData()
        if data then
            lines[#lines + 1] = string.format("Party: %d %s, %s%d quest%s in common|r", #data.members,
                #data.members == 1 and "member" or "members", S.GREEN, #data.quests, #data.quests == 1 and "" or "s")
        else
            lines[#lines + 1] = S.GREY .. "Not in a party|r"
        end
        lines[#lines + 1] = "Tracker: " .. ((not ns.moduleOn("tracker") and (S.GREY .. "not loaded|r"))
            or (d.near and (S.GREEN .. "follows you|r")) or (S.GREY .. "off|r"))
        if ns.moduleOn("quick") then
            local key = ns.quickKeyName and ns.quickKeyName()
            lines[#lines + 1] = "Quick chat key: " .. (key and (S.GOLD .. key .. "|r") or (S.RED .. "not set|r - Settings > Quick chat"))
        end
        local errors = d.errors and #d.errors or 0
        if errors > 0 then lines[#lines + 1] = S.RED .. errors .. (errors == 1 and " problem" or " problems") .. " recorded|r - /qs errors" end
    end
    if ns.moduleOn("zoneSuggestions") then
        lines[#lines + 1] = "Zone Suggestions: compass shortcut or /qs zonesuggestions"
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = S.GREY .. "Left click: show / hide shortcuts   Right click: Party quests window   Drag: move|r"
    return lines
end

function ns.dungeonMinimapAlert(count, attention)
    local dungeon = QuestSharingDungeonPickupsButton
    if not (dungeon and button) then return end
    for _, target in ipairs({button, dungeon}) do
        if not target.badge then
            target.badge = target:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            target.badge:SetText("|cffffd100!|r")
            target.badge:SetPoint("TOPRIGHT", target, "TOPRIGHT", 0, 2)
        end
        if count > 0 then target.badge:Show() else target.badge:Hide() end
    end
    local b = expanded and dungeon or button
    if attention and b:IsShown() and b.CreateAnimationGroup then
        if not b.alertAnimation then
            local group = b:CreateAnimationGroup()
            for i, x in ipairs({3, -6, 6, -3}) do
                local move = group:CreateAnimation("Translation")
                move:SetOffset(x, 0)
                move:SetDuration(0.075)
                move:SetOrder(i)
            end
            b.alertAnimation = group
        end
        b.alertAnimation:Stop()
        b.alertAnimation:Play()
    end
end

function ns.syncMinimapButton()
    if ns.db.minimap then
        if build() then
            place()
            button:Show()
            for _, b in ipairs(shortcuts) do
                if expanded then b:Show() else b:Hide() end
            end
        end
    elseif button then
        expanded = false
        button:Hide()
        for _, b in ipairs(shortcuts) do b:Hide() end
    end
end

function ns._minimapButton() return button end              -- for the tests
function ns._minimapShortcuts() return shortcuts end

ns.on("PLAYER_LOGIN", ns.syncMinimapButton)
ns.on("PLAYER_ENTERING_WORLD", ns.syncMinimapButton)
ns.on("ADDON_LOADED", function(_, name) if name == ADDON then ns.syncMinimapButton() end end)
