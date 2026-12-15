-- Menu.lua: the small menu a right click on a quest in the Party quests window opens.
--   Tell the party how I am doing    "I still need Wolf Pelt 2/4 (Wolf Pelt at 42.3, 61.8). What about you?"
--   Ask in chat to do this quest    "Anyone need [quest]? Wanna group up?" in the current chat; Enter sends
--   Offer it to the party            the quest popup, for whoever does not have it (the same as a left click)
--   Tell them where to get it        with Questie: "Bob: [quest] starts at Marshal Dughan in Elwynn Forest (42.1, 65.9)"
--   Trace back the chain             with Questie, one line: every quest before it, where the first and this one start
--   How to do it                     with Questie, one line: what is still open and where, then where to turn it in
--   Focus it on my map               place a personal waypoint for the current step
--   Open it in the quest log
-- A line that cannot be used right now is grey and says why. Our own small frame (not the game's dropdown menus,
-- which are known to cause "action blocked" problems for addons). Esc, a choice, or moving away closes it.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("sharing")          -- Modules.lua: marks this tool's addon as loaded
local C = ns.compat
local S = ns.style

local menu, lines
local WIDTH, LINE_H = 240, 20

-- who in the party does not have quest e (by the same rules as the grid)
local function lacking(e)
    local out = {}
    for _, m in ipairs(C.members()) do
        local st = ns.memberStatus and ns.memberStatus(m, e) or "unknown"
        if st == "no" or st == "cant" or st == "unknown" then out[#out + 1] = m.name end
    end
    return out
end

-- "Bob and Cy: [Wolves Among Us] starts at Marshal Dughan in Elwynn Forest (42.1, 65.9), after "A Threat Within"."
function ns.whereMessage(e)
    local where = ns.questie and ns.questie.available() and ns.questie.whereText(e.questID)
    if not where then return nil end
    local names = lacking(e)
    local who = (#names == 1 and names[1]) or (#names > 1 and (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names])) or nil
    local msg = (who and (who .. ": ") or "") .. C.link(e) .. " " .. where .. "."
    return C.safeCut(msg, 255)
end

function ns.tellWhere(e)
    local msg = ns.whereMessage(e)
    if not msg then ns.print("Questie does not know where this quest starts (or Questie is not installed)"); return false end
    if not C.inGroup() then ns.print(msg .. "  (not sent: you are not in a party)"); return false end
    if ns.db.mode == "send" and ns.chatAllowed(C.channel()) then
        ns.trying("telling the party where to get a quest", "chat")
        SendChatMessage(msg, C.channel())
    else
        ns.addToChatBox(msg, C.link(e))                       -- typed into the chat box for you: press Enter
    end
    return true
end

local function nearestPin(q, spawns)
    local valid = {}
    for _, s in ipairs(spawns or {}) do
        local map = s.map or (s.area and q.uiMapOf(s.area))
        if map and map > 0 and not s.dungeon and s.x and s.y
            and s.x >= 0 and s.x <= 100 and s.y >= 0 and s.y <= 100 then
            valid[#valid + 1] = {map = map, x = s.x, y = s.y}
        end
    end
    return q.nearest(valid, 1)[1]
end

local function finishedObjectives(e)
    local finished = {}
    for _, o in ipairs(not e.catalogue and C.objectives(e) or {}) do
        if o.finished and o.text then finished[#finished + 1] = string.lower(o.text) end
    end
    local function done(name)
        name = string.lower(name or "")
        for _, txt in ipairs(finished) do if name ~= "" and string.find(txt, name, 1, true) then return true end end
        return false
    end
    return done
end

-- "[Wolves Among Us] (level 5+): 2 quests before it: "A Threat Within" at ... > ... > then this one at ..." (one line)
function ns.chainMessage(e)
    local q = ns.questie
    local text = q and q.available() and q.chainText and q.chainText(e.questID, C.link(e))
    return text and C.safeCut(text, 255) or nil
end

-- In a party: to the party (sent at once or into the chat box, like the other messages); alone: only shown to you
function ns.traceBack(e)
    local msg = ns.chainMessage(e)
    if not msg then ns.print("Questie does not know this quest (or Questie is not installed)"); return false end
    ns.log("trace", msg)
    if not C.inGroup() then ns.print(msg); return true end
    if ns.db.mode == "send" and ns.chatAllowed(C.channel()) then
        ns.trying("telling the party the chain of a quest", "chat")
        SendChatMessage(msg, C.channel())
    else
        ns.addToChatBox(msg, C.link(e))
    end
    return true
end

-- "[Wolves Among Us]: kill Kobold Vermin (Elwynn Forest 40.1, 80.2); ...; then turn in at ..." (one line). Objectives
-- the game already counts as finished are left out.
function ns.howMessage(e)
    local q = ns.questie
    if not (q and q.available() and q.howText) then return nil end
    local done = finishedObjectives(e)
    local text = q.howText(e.questID, C.link(e), done, e.complete)
    return text and C.safeCut(text, 255) or nil
end

-- In a party: to the party (sent at once or into the chat box, like the other messages); alone: only shown to you
function ns.howTo(e)
    local msg = ns.howMessage(e)
    if not msg then ns.print("Questie does not know this quest (or Questie's data is not loaded)"); return false end
    ns.log("how", msg)
    if not C.inGroup() then ns.print(msg); return true end
    if ns.db.mode == "send" and ns.chatAllowed(C.channel()) then
        ns.trying("telling the party how to do a quest", "chat")
        SendChatMessage(msg, C.channel())
    else
        ns.addToChatBox(msg, C.link(e))
    end
    return true
end

local function focusPoint(e)
    local q = ns.questie
    if not q.available() then return end
    if not C.doneByMe(e) then
        local done, points, pending = finishedObjectives(e), {}, false
        for _, target in ipairs(q.targets(e.questID)) do
            if not done(target.name) then
                pending = true
                local point = nearestPin(q, target.spawns)
                if point then points[#points + 1] = point end
            end
        end
        if pending then return q.nearest(points, 1)[1] end
    end
    local finish = q.turnIn(e.questID)
    return finish and nearestPin(q, finish.spawns)
end

function ns.focusQuest(e)
    local point = focusPoint(e)
    if point then
        if not C.setWaypoint(point.map, point.x / 100, point.y / 100) then
            ns.print("The game could not place this quest pin.")
            return false
        end
        ns.print(string.format("%s pinned on the world map at %.1f, %.1f.", C.link(e), point.x, point.y))
    elseif ns.canPin and ns.canPin() then
        ns.trying("focusing the quest on your map")
        if not pcall(C_SuperTrack.SetSuperTrackedQuestID, e.questID) then return false end
        ns.print(C.link(e) .. " is now the focus on your map. Questie has no coordinates for a separate pin.")
    else
        ns.print("Questie has no usable coordinates for this quest step.")
        return false
    end
    if ns.pinPauseFor then ns.pinPauseFor(60) end
    return true
end

-- The old quest log window is opened at the quest. A quest log that lives inside the WORLD MAP is never opened from
-- addon code: the map would then build its pins in the addon's name and the game refuses part of that
-- ("tried to call the protected function SetPassThroughButtons()"). There the quest is selected and you open it.
function ns.mapQuestLog() return QuestLogFrame == nil end

function ns.openInLog(e)
    if QuestLogFrame and ShowUIPanel then
        ns.trying("opening the quest log")
        pcall(ShowUIPanel, QuestLogFrame)
        if QuestLog_SetSelection and e.index then pcall(QuestLog_SetSelection, e.index) end
        if QuestLog_Update then pcall(QuestLog_Update) end
        return true
    end
    if C_QuestLog and C_QuestLog.SetSelectedQuest then
        pcall(C_QuestLog.SetSelectedQuest, e.questID)
        ns.print(C.link(e) .. " is selected: open your quest log (L) or the map (M) to see it")
        return true
    end
    ns.print("this client has no quest log to open")
    return false
end

-- the lines of the menu for quest e: { text, run, why (nil = usable) }
function ns.questMenuItems(e)
    local inParty, raid = C.inGroup(), C.inRaid()
    local missing = lacking(e)
    local items = {}
    local function add(text, run, why) items[#items + 1] = { text = text, run = run, why = why } end
    local notInLog=e.catalogue and "this quest is not in your quest log" or nil
    add("Tell the party how I am doing", function() ns.askParty(e) end, notInLog or (not inParty) and "you are not in a party" or nil)
    add("Ask in chat to do this quest", function() ns.adventure.ask(e) end,
        notInLog or C.doneByMe(e) and "you have finished this quest" or nil)
    add("Offer it to the party", function() ns.offerQuest(e) end,
        notInLog or (not inParty and "you are not in a party") or (raid and "not in a raid") or (not C.pushable(e) and "the game does not let this quest be shared")
        or (#missing == 0 and "everybody has it") or nil)
    local qOk = ns.questie and ns.questie.available()
    add("Tell them where to get it", function() ns.tellWhere(e) end,
        (not qOk and ns.questie.whyMissing()) or (not inParty and "you are not in a party") or (#missing == 0 and "everybody has it")
        or (not ns.whereMessage(e) and "Questie does not know where it starts") or nil)
    add("How to do it", function() ns.howTo(e) end,
        (not qOk and ns.questie.whyMissing()) or (not ns.howMessage(e) and "Questie does not know this quest") or nil)
    add("Trace back the chain", function() ns.traceBack(e) end,
        (not qOk and ns.questie.whyMissing()) or (not ns.chainMessage(e) and "Questie does not know this quest") or nil)
    add("Focus it on my map", function() ns.focusQuest(e) end, notInLog or (not qOk and not (ns.canPin and ns.canPin())) and "not on this client" or nil)
    add(ns.mapQuestLog() and "Select it in the quest log" or "Open it in the quest log", function() ns.openInLog(e) end, notInLog)
    return items
end

local function close() if menu then menu:Hide() end end
ns.closeQuestMenu = close

-- a menu line: a grey one says why on hover (its tipText), the same words a click prints
local function menuLine(f, i)
    local b = S.button(f, "", WIDTH - 16, function() ns.questMenuPick(i) end)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -26 - (i - 1) * (LINE_H + 2))
    b:SetScript("OnEnter", function(self)
        self.label:SetText(S.WHITE .. tostring(self.text or "") .. "|r")       -- the hover look of S.button
        if self.tipText and GameTooltip then
            pcall(function()
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.tipText, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end)
        end
    end)
    return b
end

local function build()
    if menu then return menu end
    local f = S.window("QuestSharingMenu", WIDTH, 40, "", "hud")
    if not f then return nil end
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    lines = {}
    for i = 1, 8 do lines[i] = menuLine(f, i) end
    local away = 0
    f:SetScript("OnUpdate", function(self, dt)                   -- the mouse went elsewhere for a while: close it
        if MouseIsOver and not MouseIsOver(self) then
            away = away + (dt or 0)
            if away > 2.5 then away = 0; self:Hide() end
        else
            away = 0
        end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestSharingMenu") end          -- Esc closes it
    f:Hide()
    menu = f
    return f
end

function ns.openQuestMenu(e, items)
    if not e then return end
    local f = build()
    if not f then return end
    f.entry, f.items = e, items or ns.questMenuItems(e)
    for i = #lines + 1, #f.items do lines[i] = menuLine(f, i) end
    f.title:SetText(S.GOLD .. e.title .. "|r")
    for i, b in ipairs(lines) do
        local it = f.items[i]
        if it then
            b:SetLabel(it.why and (S.GREY .. it.text .. "|r") or it.text)
            b.tipText = it.why
            b:Show()
        else
            b:Hide()
        end
    end
    f:SetHeight(32 + #f.items * (LINE_H + 2))
    local x, y = 400, 400
    if GetCursorPosition and UIParent then
        local cx, cy = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        x, y = cx / s, cy / s
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x + 8, y + 8)
    f:Show()
end

-- Resolve only on click. Party members may still need a step the sender finished.
function ns.openQuestPins(e, captured)
    local q = ns.questie
    if not q.available() then ns.print(q.whyMissing()); return end
    local items = {}
    local function add(label, sentence, spawns, objective)
        local point = nearestPin(q, spawns)
        items[#items + 1] = {
            text = C.safeCut(label, 32),
            why = not point and "Questie has no usable map coordinates for this step." or nil,
            run = function()
                local quest = C.link(e)
                if #quest > 95 then quest = C.safeCut(e.title, 65) end
                local detail = objective and (" (" .. C.safeCut(objective, 40) .. ")") or ""
                ns.shareQuestPin(point, sentence .. quest .. detail .. ". ", captured)
            end,
        }
    end
    add("Pick up", "This is where you pick up ", {q.starter(e.questID)})
    local targets = q.targets(e.questID)
    if #targets == 0 then add("Objective", "This is where you do ") end
    for i, target in ipairs(targets) do
        add("Objective " .. i .. " - " .. target.name, "This is where you do ", target.spawns, target.name)
    end
    local finish = q.turnIn(e.questID)
    add("Turn in", "This is where you turn in ", finish and finish.spawns)
    ns.openQuestMenu(e, items)
end

function ns.questMenuPick(i)
    local it = menu and menu.items and menu.items[i]
    if not it then return end
    if it.why then ns.print(it.text .. ": " .. it.why); return end
    close()
    it.run()
end

-- The quest entry of the open right-click menu, or nil when no menu shows.
function ns.questMenuEntry() return menu and menu:IsShown() and menu.entry or nil end
function ns._questMenu() return menu, lines end                -- for the tests
