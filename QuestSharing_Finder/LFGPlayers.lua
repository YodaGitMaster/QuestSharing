local ns = QuestSharingNS
ns.inModule("finder")
local U, S, L = ns.optionalUI, ns.style, ns.lfgInvite
local P = {}
ns.lfgPlayers = P

local PAGE_SIZE = 9
local view, search

local function shown()
    return view and view.window:IsShown() and view.pane:IsShown()
end

local function openWho(row)
    if not ns.db.enabled or not row then return end
    local name = row.name
    if (issecretvalue and issecretvalue(name)) or type(name) ~= "string"
        or not name:find("%S") or name:find('["%c|]') then return end
    local command = '/who z-"' .. name .. '"'
    local openChat = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if openChat then
        openChat(command)
        view.message = "Press Enter in chat to run Who."
    else
        view.message = "Type " .. command .. " in chat."
    end
    P.refresh()
end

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
            local label = row.name .. (row.level and (" · " .. row.level) or "") .. (row.class and (" " .. row.class) or "")
            line.name:SetText(label)
            line.area:SetText(row.area or "Area not reported")
            line.frame:Show()
            if row.area then line.who:Hide() else line.who:Show() end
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
        S.fill(frame, "BACKGROUND", unpack(S.palette.row)):SetAllPoints(frame)
        local line = {frame = frame, name = U.text(frame, "", 8, 1, 276), area = U.text(frame, "", 8, 15, 276)}
        line.who = S.button(frame, "Who", 60, function() openWho(line.row) end,
            "Open a Who command in chat for this row.")
        line.who:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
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
