local ns = QuestSharingNS
ns.inModule("chatVisibility")
local chat = {}
ns.chatVisibility = chat

local hidden = false
local previouslyShown, watchedInputs = {}, {}
local controls = {"GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton"}

local button, edgeY

local function syncButton()
    if not ns.db.enabled or not ChatFrame1 then
        if button then button:Hide() end
        return
    end
    if not button then
        button = CreateFrame("Button", "QuestSharingChatEdgeButton", UIParent)
        ns.style.skinButton(button, "<", true)
        button:SetWidth(24)
        button:SetHeight(24)
        button:SetFrameStrata("MEDIUM")
        button:SetClampedToScreen(true)
        button:SetScript("OnClick", function() chat.toggle() end)
        button:SetScript("OnEnter", function(self)
            ns.optionalUI.tip(self, hidden and "Show chat" or "Hide chat")
        end)
        button:SetScript("OnLeave", ns.optionalUI.hideTip)
    end
    button:ClearAllPoints()
    if hidden then
        button:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 3, edgeY or 120)
        button:SetLabel(">")
    else
        button:SetPoint("RIGHT", ChatFrame1, "LEFT", -2, 0)
        button:SetLabel("<")
    end
    button:Show()
end

local function hide(frame)
    if frame and frame.IsShown and frame:IsShown() then
        frame:Hide()
        previouslyShown[frame] = true
    end
end

local function hideInput(box)
    if not box or not box.IsShown then return end
    if not watchedInputs[box] and box.HookScript then
        watchedInputs[box] = true
        box:HookScript("OnShow", function(self)
            if hidden then
                if self.ClearFocus then self:ClearFocus() end
                self:Hide()
            end
        end)
    end
    if box.ClearFocus then box:ClearFocus() end
    box:Hide()
end

local function hideChat()
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local name = "ChatFrame" .. i
        local frame = _G[name]
        hideInput(_G[name .. "EditBox"])
        if frame and frame.editBox ~= _G[name .. "EditBox"] then hideInput(frame.editBox) end
        hide(_G[name .. "Tab"])
        hide(_G[name .. "ButtonFrame"])
        hide(_G[name])
    end
    local util = ChatFrameUtil
    local active = util and util.GetActiveWindow and util.GetActiveWindow() or ACTIVE_CHAT_EDIT_BOX
    hideInput(active)
    for _, name in ipairs(controls) do hide(_G[name]) end
end

function chat.isHidden()
    return hidden
end

function chat.show()
    if not hidden then return end
    hidden = false
    for frame in pairs(previouslyShown) do frame:Show() end
    previouslyShown = {}
    syncButton()
    ns.refreshSettings()
end

function chat.enabledChanged()
    chat.syncStyle()
    chat.syncTools()
    if not ns.db.enabled then chat.show() end
    syncButton()
end

function chat.toggle()
    if hidden then chat.show(); return end
    if not ns.db.enabled then return end
    local frame = ChatFrame1
    if not frame then return end
    local _, y
    if frame.GetCenter then _, y = frame:GetCenter() end
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or UIParent:GetEffectiveScale()
    edgeY = y and y * scale / UIParent:GetEffectiveScale() or nil
    hidden = true
    chat.syncTools()
    hideChat()
    syncButton()
    ns.optionalUI.hideTip()
    ns.refreshSettings()
end

for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS"}) do
    ns.on(event, function()
        ns.after(0, function()
            if hidden then hideChat() end
            chat.syncStyle()
            chat.syncTools()
            syncButton()
        end)
    end)
end

ns.on("PLAYER_LOGIN", function()
    chat.syncStyle()
    chat.syncTools()
    if not hooksecurefunc then return end
    if ChatFrameUtil and ChatFrameUtil.ActivateChat then
        hooksecurefunc(ChatFrameUtil, "ActivateChat", function(box) if hidden then hideInput(box) end end)
    elseif ChatEdit_ActivateChat then
        hooksecurefunc("ChatEdit_ActivateChat", function(box) if hidden then hideInput(box) end end)
    end
end)
