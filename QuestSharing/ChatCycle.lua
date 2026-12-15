-- Blizzard calls this extension point after edit-box autocomplete, before slash completion.
local _, ns = ...
ns.inModule(nil)
local C = ns.compat

local function excluded(key)
    local skip = ns.db.chatTabSkip
    return type(skip) == "table" and skip[key]
end

local function joinedChannels(add)
    if not GetChannelList then return end
    local channels = {GetChannelList()}
    for i = 1, #channels, 3 do
        local id, name, disabled = channels[i], channels[i+1], channels[i+2]
        if type(id) == "number" and id > 0 and name and not disabled then
            add("channel:" .. name, id, name)
        end
    end
end

function ns.chatTabOptions()
    local options = {}
    local function add(key, label)
        options[#options+1] = {value=key, label=(excluded(key) and "|cffb4aaa1Off|r  " or "|cff91d7acOn|r  ") .. label}
    end
    for _, key in ipairs({"SAY","PARTY","RAID","INSTANCE_CHAT","GUILD","OFFICER","YELL"}) do
        add(key, _G["CHAT_" .. key] or key:gsub("_", " "))
    end
    joinedChannels(function(key, id, name) add(key, id .. ". " .. name) end)
    return options
end

function ns.toggleChatTab(key)
    local skip = ns.db.chatTabSkip
    if type(skip) ~= "table" then skip = {}; ns.db.chatTabSkip = skip end
    if skip[key] then skip[key] = nil else skip[key] = true end
end

local function destinations()
    local list = {"SAY"}
    if IsInGroup and LE_PARTY_CATEGORY_HOME then
        if IsInGroup(LE_PARTY_CATEGORY_HOME) then list[#list + 1] = "PARTY" end
        if IsInRaid and IsInRaid(LE_PARTY_CATEGORY_HOME) then list[#list + 1] = "RAID" end
    elseif C.inGroup() and not C.inInstanceGroup() then
        list[#list + 1] = "PARTY"
        if C.inRaid() then list[#list + 1] = "RAID" end
    end
    if C.inInstanceGroup() then list[#list + 1] = "INSTANCE_CHAT" end
    if IsInGuild and IsInGuild() then
        local canSpeak = C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat or CanSpeakInGuildChat
        local officer = C_GuildInfo and C_GuildInfo.IsGuildOfficer or IsGuildOfficer
        if not canSpeak or canSpeak() then list[#list + 1] = "GUILD" end
        if officer and officer() then
            list[#list + 1] = "OFFICER"
        end
    end
    list[#list + 1] = "YELL"
    for i = #list, 1, -1 do
        if excluded(list[i]) then table.remove(list, i) end
    end
    joinedChannels(function(key, id)
        if not excluded(key) then list[#list + 1] = id end
    end)
    return list
end

-- The input can lose focus before a button click. Keep the destination, never a global draft.
local lastChat
local function activeBox()
    return ACTIVE_CHAT_EDIT_BOX or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
        or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
end

local function destination(box)
    if not box or box.isGM or not box.GetAttribute then return end
    local kind = box:GetAttribute("chatType")
    if not kind or kind == "" then return end
    local route = {kind=kind, frame=box.chatFrame}
    if kind == "CHANNEL" then
        route.channelTarget = box:GetAttribute("channelTarget")
    elseif kind == "WHISPER" or kind == "BN_WHISPER" then
        route.tellTarget = box:GetAttribute("tellTarget")
    elseif kind == "COMMUNITIES_CHANNEL" then
        route.clubId, route.streamId = box:GetAttribute("clubId"), box:GetAttribute("streamId")
    end
    return route
end

local function remember(box)
    if not ns.db or not ns.db.enabled then return end
    local route = destination(box)
    if not route then return end
    lastChat = route
    -- WoW normally updates stickyType only after sending. Tab and slash selection can be cancelled earlier.
    if box:GetAttribute("stickyType") ~= route.kind then box:SetAttribute("stickyType", route.kind) end
end

local function headerChanged(box)
    if box and (box == activeBox() or (box.HasFocus and box:HasFocus())) then remember(box) end
end

function ns.captureChatDraft()
    local box = activeBox()
    local route = destination(box)
    if route then route.draft = box:GetText() end
    return route
end

function ns.appendChatDraft(message, captured)
    local box = activeBox()
    local route = ns.captureChatDraft() or captured or lastChat or destination(LAST_ACTIVE_CHAT_EDIT_BOX)
        or {kind=C.inGroup() and C.channel() or "SAY"}
    -- A remembered group can disappear while the editor is closed. Resolve it before WoW resets the header.
    if (route.kind == "PARTY" and not C.inGroup())
        or (route.kind == "RAID" and not C.inRaid())
        or (route.kind == "INSTANCE_CHAT" and not C.inInstanceGroup()) then
        route = {kind=C.inGroup() and C.channel() or "SAY", draft=route.draft}
    end
    if ((route.kind == "WHISPER" or route.kind == "BN_WHISPER") and (not route.tellTarget or route.tellTarget == ""))
        or (route.kind == "CHANNEL" and not route.channelTarget) then return false end
    local draft = route.draft or ""
    local text = draft .. (draft:find("%S$") and " " or "") .. message
    if draft:match("^%s*/") or #text > 255 then
        ns.print("Send or shorten your draft before adding this message.")
        text = draft
    end
    if not box then
        -- OpenChat queues even an empty string for the next frame, overwriting SetText below.
        if ChatFrameUtil and ChatFrameUtil.OpenChat then
            ChatFrameUtil.OpenChat(nil, route.frame)
        elseif ChatFrame_OpenChat then
            ChatFrame_OpenChat(text, route.frame)
        end
        box = activeBox()
    end
    if not box or box.isGM or not box.SetAttribute then return false end
    for _, key in ipairs({"channelTarget","tellTarget","clubId","streamId"}) do
        if route[key] then box:SetAttribute(key, route[key]) end
    end
    box:SetAttribute("chatType", route.kind)
    if box.UpdateHeader then box:UpdateHeader() elseif ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(box) end
    if box:GetAttribute("chatType") ~= route.kind then return false end
    remember(box)
    box:SetText(text)
    if box.SetCursorPosition then box:SetCursorPosition(#text) end
    if box.SetFocus then box:SetFocus() end
    return true
end

-- Observe clicks without replacing the secure player frame's mouse handlers.
local function hoveredManaBar()
    local content = PlayerFrame and PlayerFrame.PlayerFrameContent
    local main = content and content.PlayerFrameContentMain
    local area = main and main.ManaBarArea
    local bar = (area and area.ManaBar) or PlayerFrameManaBar or (PlayerFrame and PlayerFrame.manabar)
    if not bar or not bar:IsVisible() or not bar:IsMouseOver() then return end
    local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
    if focus and focus ~= bar and focus ~= PlayerFrame and focus ~= area and focus ~= main then return end
    if UnitPowerType and UnitPowerType("player") ~= 0 then return end
    return bar
end

local pressedBar, manaDraft
ns.on("GLOBAL_MOUSE_DOWN", function(_, button)
    pressedBar, manaDraft = nil, nil
    if button ~= "LeftButton" or not ns.db.enabled or IsControlKeyDown() or IsShiftKeyDown() or IsAltKeyDown() then return end
    pressedBar = hoveredManaBar()
    if pressedBar then manaDraft = ns.captureChatDraft() end
end)

ns.on("GLOBAL_MOUSE_UP", function(_, button)
    local bar, draft = pressedBar, manaDraft
    pressedBar, manaDraft = nil, nil
    if not bar or button ~= "LeftButton" or not ns.db.enabled or hoveredManaBar() ~= bar then return end
    local power, maxPower = UnitPower or UnitMana, UnitPowerMax or UnitManaMax
    if not power or not maxPower then return end
    local current, maximum = power("player", 0), maxPower("player", 0)
    if (issecretvalue and (issecretvalue(current) or issecretvalue(maximum))) or not current or not maximum or maximum <= 0 then
        ns.print("Mana is unavailable right now.")
        return
    end
    local percent = math.floor(current * 100 / maximum + 0.5)
    if not ns.appendChatDraft(string.format("Wait, my mana is at %d%%.", percent), draft) then
        ns.print("Could not open chat for the mana message.")
    end
end)

local function cycle(box)
    if not ns.db or not ns.db.enabled or not box or box.isGM or not box.GetAttribute
        or not box.SetAttribute or not (box.UpdateHeader or ChatEdit_UpdateHeader)
        or box:GetText():match("^%s*/") then return end
    local current = box:GetAttribute("chatType")
    -- Keep private drafts in Blizzard's recipient cycle.
    if current == "WHISPER" or current == "BN_WHISPER" or current == "SMART_WHISPER" then return end
    if current == "CHANNEL" then
        local target = box:GetAttribute("channelTarget")
        current = tonumber(target) or (target and GetChannelName and GetChannelName(target))
    end

    local list = destinations()
    if #list == 0 then return end
    local step = IsShiftKeyDown() and -1 or 1
    local index = step == 1 and 0 or 1
    for i, value in ipairs(list) do
        if value == current then index = i; break end
    end
    local nextChat = list[(index - 1 + step) % #list + 1]
    if type(nextChat) == "number" then
        box:SetAttribute("channelTarget", nextChat)
        nextChat = "CHANNEL"
    end
    -- Reopening chat would replace the draft and move its cursor.
    box:SetAttribute("chatType", nextChat)
    remember(box)
    if box.UpdateHeader then box:UpdateHeader() else ChatEdit_UpdateHeader(box) end
    return true
end

ns.on("PLAYER_LOGIN", function()
    if hooksecurefunc then
        if ChatEdit_UpdateHeader then hooksecurefunc("ChatEdit_UpdateHeader", headerChanged) end
        for i = 1, NUM_CHAT_WINDOWS or 10 do
            local name = "ChatFrame" .. i
            local box = _G[name] and _G[name].editBox or _G[name .. "EditBox"]
            if box and box.UpdateHeader then hooksecurefunc(box, "UpdateHeader", headerChanged) end
            if box and box.HookScript then box:HookScript("OnEditFocusGained", remember) end
        end
    end
    local previous = ChatEdit_CustomTabPressed
    ChatEdit_CustomTabPressed = function(box)
        if previous and previous(box) then return true end
        return cycle(box)
    end
end)
