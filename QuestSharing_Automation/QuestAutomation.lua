-- Optional quest dialog actions. Calls happen only in response to the game's own quest events.
local ADDON, ns = "QuestSharing", QuestSharingNS   -- the core addon's namespace (Core.lua)
ns.inModule("automation")          -- Modules.lua: marks this tool's addon as loaded

local function enabled(key, feature)
    return ns.db and ns.db.enabled and ns.db[key] and not ns.isBlocked(feature)
        and not (InCombatLockdown and InCombatLockdown())
end

local function read(fn)
    if type(fn) ~= "function" then return false end
    local ok, result = pcall(fn)
    if not ok then return false end
    return true, result
end

local function act(label, feature, fn, ...)
    if type(fn) ~= "function" then return false end
    ns.trying(label, feature)
    fn(...)
    return true
end

local function complete(value) return value == true or value == 1 end

ns.on("GOSSIP_SHOW", function()
    if not enabled("autoCompleteQuests", "questComplete") then return end
    if C_GossipInfo and type(C_GossipInfo.GetActiveQuests) == "function"
        and type(C_GossipInfo.SelectActiveQuest) == "function" then
        local ok, quests = read(C_GossipInfo.GetActiveQuests)
        if not ok or type(quests) ~= "table" then return end
        for _, quest in ipairs(quests) do
            if type(quest) == "table" and complete(quest.isComplete)
                and type(quest.questID) == "number" and quest.questID > 0 then
                act("opening a completed quest at this NPC", "questComplete", C_GossipInfo.SelectActiveQuest, quest.questID)
                return                  -- one selection; the game's quest events drive the rest
            end
        end
        return
    end

    if type(GetGossipActiveQuests) ~= "function" or type(SelectGossipActiveQuest) ~= "function" then return end
    local ok, count = read(GetNumGossipActiveQuests)
    if not ok or type(count) ~= "number" or count <= 0 or count >= math.huge or count ~= math.floor(count) then return end
    local function pack(...) return { n = select("#", ...), ... } end
    local dataOK, quests = pcall(function() return pack(GetGossipActiveQuests()) end)
    if not dataOK then return end
    -- Older clients return flat tuples, including nil fields. Never use #quests to infer their width.
    local width = quests.n / count
    if width ~= 4 and width ~= 6 then return end
    for i = 1, count do
        if complete(quests[(i - 1) * width + 4]) then
            act("opening a completed quest at this NPC", "questComplete", SelectGossipActiveQuest, i)
            return
        end
    end
end)

ns.on("QUEST_GREETING", function()
    if not enabled("autoCompleteQuests", "questComplete") or type(GetActiveTitle) ~= "function"
        or type(SelectActiveQuest) ~= "function" then return end
    local ok, count = read(GetNumActiveQuests)
    if not ok or type(count) ~= "number" or count <= 0 or count >= math.huge or count ~= math.floor(count) then return end
    for i = 1, count do
        local titleOK, _, ready = pcall(GetActiveTitle, i)
        if titleOK and complete(ready) then
            act("opening a completed quest at this NPC", "questComplete", SelectActiveQuest, i)
            return
        end
    end
end)

ns.on("QUEST_DETAIL", function()
    if not enabled("autoAcceptQuests", "questAccept") then return end
    -- This is the same event the built-in quest offer panel handles; no synthetic button click is used.
    act("accepting an offered quest", "questAccept", AcceptQuest)
end)

ns.on("QUEST_PROGRESS", function()
    if not enabled("autoCompleteQuests", "questComplete") then return end
    local ok, ready = read(IsQuestCompletable)
    if ok and (ready == true or ready == 1) then
        -- Completes the progress stage; the resulting QUEST_COMPLETE event handles the reward safely.
        act("continuing a ready quest turn-in", "questComplete", CompleteQuest)
    end
end)

ns.on("QUEST_COMPLETE", function()
    if not enabled("autoCompleteQuests", "questComplete") then return end
    local ok, choices = read(GetNumQuestChoices)
    if not ok or type(choices) ~= "number" or choices < 0 or choices > 1 then return end

    -- The normal UI asks before a turn-in that costs money. Leave those quests for an explicit click.
    local moneyOK, money = read(GetQuestMoneyToGet)
    if not moneyOK or type(money) ~= "number" or money > 0 then return end

    if type(GetQuestReward) ~= "function" then return end
    act("claiming an unambiguous quest reward", "questComplete", GetQuestReward, choices == 1 and 1 or 0)
end)
