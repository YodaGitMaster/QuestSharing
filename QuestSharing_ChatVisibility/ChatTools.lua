local ns = QuestSharingNS
ns.inModule("chatVisibility")
local chat = ns.chatVisibility
local hooked, arrowModes = {}, {}
local copyWindow, edit

local function jump(frame, delta)
    if not ns.db.enabled or not ns.db.chatFastScroll or not IsShiftKeyDown() then return end
    if delta > 0 then frame:ScrollToTop() elseif delta < 0 then frame:ScrollToBottom() end
end

function chat.syncTools()
    if copyWindow and (not ns.db.enabled or not ns.db.chatCopy or chat.isHidden()) then copyWindow:Hide() end
    if not ns.db.enabled or not ns.db.chatArrows then
        for box, mode in pairs(arrowModes) do box:SetAltArrowKeyMode(mode) end
        arrowModes = {}
    end
    if not ns.db.enabled then return end
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local name = "ChatFrame" .. i
        local frame = _G[name]
        if frame and not hooked[frame] and frame.ScrollToTop and frame.ScrollToBottom then
            frame:HookScript("OnMouseWheel", jump)
            hooked[frame] = true
        end
        local box = frame and frame.editBox or _G[name .. "EditBox"]
        if ns.db.chatArrows and box and box.GetAltArrowKeyMode and box.SetAltArrowKeyMode then
            if arrowModes[box] == nil then arrowModes[box] = box:GetAltArrowKeyMode() end
            box:SetAltArrowKeyMode(false)
        end
    end
end

local function showCopy(text)
    -- Retain link labels, stripping display codes only from this one selected message.
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
    if not text:find("%S") then return end
    if not copyWindow then
        copyWindow = ns.optionalUI.window("QuestSharingChatCopy", 440, 94, "Copy message  ·  Ctrl+C / Cmd+C")
        if not copyWindow then return end
        edit = CreateFrame("EditBox", nil, copyWindow)
        edit:SetAutoFocus(false)
        edit:SetFontObject(ChatFontNormal or GameFontHighlight)
        edit:SetPoint("TOPLEFT", copyWindow, "TOPLEFT", 16, -50)
        edit:SetPoint("BOTTOMRIGHT", copyWindow, "BOTTOMRIGHT", -16, 14)
        edit:SetTextInsets(6, 6, 0, 0)
        ns.style.inset(edit)
        edit:SetScript("OnEscapePressed", function() copyWindow:Hide() end)
        edit:SetScript("OnEnterPressed", function() copyWindow:Hide() end)
        copyWindow:SetScript("OnHide", function() edit:ClearFocus(); edit:SetText("") end)
    end
    copyWindow:Show()
    edit:SetText(text)
    edit:SetFocus()
    edit:HighlightText()
end

-- Chat backgrounds are click-through. Inspect visible text only on a modified click.
local function clickedLine(frame)
    local lines = frame.visibleLines or (frame.GetRegions and {frame:GetRegions()})
    if not lines then return end
    local _, y = GetCursorPosition()
    y = y / frame:GetEffectiveScale()
    for _, line in ipairs(lines) do
        if line.GetText and line:IsVisible() and line:GetAlpha() > 0 then
            local top, bottom = line:GetTop(), line:GetBottom()
            if top and bottom and y <= top and y >= bottom then return line:GetText() end
        end
    end
end

ns.on("GLOBAL_MOUSE_DOWN", function(_, button)
    if button ~= "LeftButton" or not IsControlKeyDown() or not ns.db.enabled
        or not ns.db.chatCopy or chat.isHidden() then return end
    -- Taking focus from a live editor can discard its draft.
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
    if ACTIVE_CHAT_EDIT_BOX or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()) then return end
    local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local frame = _G["ChatFrame" .. i]
        if frame and (not focus or focus == WorldFrame or focus == UIParent or focus == frame)
            and frame:IsVisible() and frame:IsMouseOver() then
            local text = clickedLine(frame)
            if text and not (issecretvalue and issecretvalue(text)) then showCopy(text) end
            return
        end
    end
end)
