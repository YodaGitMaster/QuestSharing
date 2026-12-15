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
    if box.UpdateHeader then box:UpdateHeader() else ChatEdit_UpdateHeader(box) end
    return true
end

ns.on("PLAYER_LOGIN", function()
    local previous = ChatEdit_CustomTabPressed
    ChatEdit_CustomTabPressed = function(box)
        if previous and previous(box) then return true end
        return cycle(box)
    end
end)
