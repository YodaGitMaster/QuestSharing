local ns = QuestSharingNS
ns.inModule("finder")
local U, S, L = ns.optionalUI, ns.style, ns.lfgInvite
local P = {}
ns.lfgPlayers = P

local PAGE_SIZE, WHO_TIMEOUT, WHO_GAP, AREA_LIFETIME = 9, 6, 3, 90
local view, waiting, search, sentAt
local areas = {}

local function shown()
    return view and view.window:IsShown() and view.pane:IsShown()
end

local function text(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == "string" and value:find("%S") then return value end
end

local function identity(name)
    if not text(name) then return end
    local character, realm = name:lower():match("^([^%-]+)%-?(.*)$")
    if character then return character, realm:gsub("[%s%-]", "") end
end

local function samePlayer(wanted, name)
    local player, realm = identity(name)
    if player ~= wanted.character then return false end
    local ownRealm = U.call(GetNormalizedRealmName) or U.call(GetRealmName)
    ownRealm = text(ownRealm) and ownRealm:lower():gsub("[%s%-]", "") or ""
    return (realm ~= "" and realm or ownRealm) == (wanted.realm ~= "" and wanted.realm or ownRealm)
end

local function finishWho(request, message)
    if waiting ~= request then return end
    waiting = nil
    if request.route then U.call(request.route, false) end
    view.message = message
    P.refresh()
end

local function manualWho(name)
    if ChatFrame_OpenChat then
        ChatFrame_OpenChat("/who " .. name)
        return "Press Enter in chat to look up " .. name .. "."
    end
    return "Type /who " .. name .. " in chat."
end

function P.who(row)
    if not ns.db.enabled or not row or not row.name then return end
    local character, realm = identity(row.name)
    if not character or character:find('[%s"%c|]') then return end
    if waiting then
        view.message = "Waiting for Who to return " .. waiting.name .. "."
    elseif sentAt and GetTime() - sentAt < WHO_GAP then
        view.message = "Wait a moment before the next Who lookup."
    else
        local F = C_FriendList
        if F and F.SendWho and F.GetNumWhoResults and F.GetWhoInfo and not ns.isBlocked("lfgwho") then
            local whoPanel = LFGWhoListFrame or WhoFrame
            local alreadyOpen = whoPanel and U.call(whoPanel.IsVisible, whoPanel)
            local request = {name = row.name, character = character, realm = realm,
                route = not alreadyOpen and F.SetWhoToUi or nil}
            waiting, sentAt = request, GetTime()
            if request.route then U.call(request.route, true) end
            view.message = "Looking up " .. row.name .. "…"
            ns.trying("looking up a player's area", "lfgwho")
            local ok, accepted = pcall(F.SendWho, 'n-"' .. character .. '"')
            if not ok or accepted == false or ns.isBlocked("lfgwho") then finishWho(request, manualWho(row.name)); return end
            ns.after(WHO_TIMEOUT, function()
                if waiting == request then finishWho(request, "No area returned for " .. request.name .. ". You can retry Who.") end
            end)
        else
            view.message = manualWho(row.name)
        end
    end
    P.refresh()
end

ns.on("WHO_LIST_UPDATE", function()
    local request, F = waiting, C_FriendList
    if not request or not F then return end
    local count = math.min(50, tonumber((U.call(F.GetNumWhoResults))) or 0)
    for i = 1, count do
        local info = U.call(F.GetWhoInfo, i)
        if type(info) == "table" and samePlayer(request, info.fullName) then
            local area = text(info.area)
            if area then areas[request.name:lower()] = {area = area, at = GetTime()} end
            finishWho(request, area and (request.name .. " · " .. area) or ("Who returned no area for " .. request.name .. "."))
            return
        end
    end
end)

function P.search()
    if not view then return end
    local ticket = {}
    local prior = search
    search = ticket
    view.page, view.message = 1, "Searching for players…"
    local ok, why = L.browse()
    if not ok then
        search, view.message = prior, why
    else
        ns.after(7, function()
            if search ~= ticket then return end
            search = nil
            view.message = "No new search response. Click Search players to try again."
            P.refresh()
        end)
    end
    P.refresh()
end

function P.resultsReceived()
    if not view then return end
    if search then search, view.message = nil, nil end
    P.refresh()
end

function P.searchFailed()
    if not search then return end
    search, view.message = nil, "The game did not complete the search. Try again in a moment."
    P.refresh()
end

function P.refresh()
    if not shown() then return end
    local listing = ns.db.enabled and L.listing()
    local entries = L.playerResults(listing)
    local now = GetTime()
    for name, saved in pairs(areas) do if now - saved.at >= AREA_LIFETIME then areas[name] = nil end end
    local pages = math.max(1, math.ceil(#entries / PAGE_SIZE))
    view.page = math.max(1, math.min(view.page, pages))
    view.heading:SetText(listing and ("Listed for: " .. listing.name) or "Register for an activity in the game's Party Finder.")
    view.count:SetText(#entries .. " players  ·  " .. view.page .. "/" .. pages)
    view.detail:SetText(not ns.db.enabled and "Turn on Quest Sharing first." or (listing and (view.message
        or (#entries == 0 and "Click Search players to load results." or "")) or ""))
    for i, line in ipairs(view.lines) do
        local row = entries[(view.page - 1) * PAGE_SIZE + i]
        line.row = row
        if row then
            local cached = areas[row.name:lower()]
            local area = row.area or (cached and cached.area)
            local label = row.name .. (row.level and (" · " .. row.level) or "") .. (row.class and (" " .. row.class) or "")
            line.name:SetText(label)
            line.area:SetText(area and (area .. (not row.area and " · Who" or "")) or "Area not reported")
            line.frame:Show()
            if area then line.who:Hide() else line.who:Show() end
        else line.frame:Hide() end
    end
end

function P.build(win)
    local f = CreateFrame("Frame", nil, win)
    f:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -56)
    f:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
    view = {pane = f, window = win, lines = {}, page = 1, height = 470}
    view.heading = U.text(f, "", 12, 8, 350)
    view.detail = U.text(f, "", 12, 58, 350)
    view.detail:SetHeight(29)
    view.detail:SetWordWrap(true)
    view.count = U.text(f, "", 172, 34, 190)
    local find = S.button(f, "Search players", 132, P.search)
    find:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -30)
    view.find = find

    for i = 1, PAGE_SIZE do
        local frame = CreateFrame("Frame", nil, f)
        frame:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -93 - (i - 1) * 31)
        frame:SetWidth(350)
        frame:SetHeight(30)
        local line = {frame = frame, name = U.text(frame, "", 2, 0, 282), area = U.text(frame, "", 2, 14, 282)}
        line.who = S.button(frame, "Who", 60, function() P.who(line.row) end,
            "Look up this player's area with WoW's Who search.")
        line.who:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        view.lines[i] = line
        frame:Hide()
    end
    local prev = S.button(f, "Previous", 92, function() view.page = view.page - 1; P.refresh() end)
    prev:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 15)
    local nextPage = S.button(f, "Next", 92, function() view.page = view.page + 1; P.refresh() end)
    nextPage:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    f:Hide()
    return view
end

ns.on("LFG_LIST_ACTIVE_ENTRY_UPDATE", function()
    if not view then return end
    view.page, view.message = 1, nil
    P.refresh()
end)
