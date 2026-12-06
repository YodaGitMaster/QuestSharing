-- Modules.lua: every tool is its own addon, so the player turns tools on and off in Settings > Tools (which calls the
-- game's EnableAddOn / DisableAddOn) or in the game's AddOns list, then /reloads.
--   core   QuestSharing/            settings, saved data, shared helpers and UI (this folder)
--   tools  QuestSharing_<Tool>/     one folder per entry of ns.MODULES; its .toc says "## Dependencies: QuestSharing"
-- A tool file reaches the core namespace through the global QuestSharingNS (Core.lua) and says which tool it belongs
-- to with ns.inModule("<id>") right after its first lines; that also marks the tool as loaded. While a tool is not
-- loaded:
--   * its /qs commands say how to turn it on (ns.commandAllowed),
--   * its Settings rows are dimmed and their buttons and status lines only say so (Settings.lua),
--   * the core, the minimap button, Diagnostics and the key bindings skip it.
-- Files without a tag (Compat, Core, Style, Settings, shared UI and data) are the always-loaded core.
local ADDON, ns = ...

-- id, the AddOns list folder, its title (the AddOns list shows "Quest Sharing: <title>"), what it covers,
-- the switches the Tools page links to, its /qs commands
ns.MODULES = {
    { id = "autoBuffs", addon = "QuestSharing_AutoBuffs", title = "Auto Buffs",
      switches = { "autoBuffsEnabled" },
      desc = "Prepare missing buffs for friendly players, with per-class alternatives and one-click casting out of combat." },
    { id = "actionBars", addon = "QuestSharing_ActionBars", title = "Action Bars",
      switches = { "actionBarsEnabled" }, commands = { "actionbars" },
      desc = "Configure native spell rows, a small utility row and an optional combat swap." },
    { id = "chatVisibility", addon = "QuestSharing_ChatVisibility", title = "Chat Visibility",
      commands = { "hidechat" }, desc = "Hide or show the chat windows with one click." },
    { id = "dungeonPickups", addon = "QuestSharing_DungeonPickups", title = "Dungeon Quests",
      switches = { "dungeonArrivalAlerts" }, commands = { "dungeonpickups" },
      desc = "Dungeon-related quest pickups by city or zone, with optional arrival alerts." },
    { id = "zoneSuggestions", addon = "QuestSharing_ZoneSuggestions", title = "Zone Suggestions",
      switches = { "zoneIncludeDrops", "zoneExcludeUnknown" },
      commands = { "zonesuggestions" }, desc = "Rank zones by remaining quest and estimated mob XP." },
    { id = "sharing", addon = "QuestSharing_Sharing", title = "Quest sharing & party window",
      switches = { "auto", "shareNew", "chat", "announce", "pickup", "sync", "markers", "panel", "click", "link", "friends", "mapPins", "teamWaypoint" },
      desc = "Share quests with your party, the Party quests window, party progress messages, party map pins, quest invitations and party friends.",
      commands = { "share", "stop", "friends", "panel", "adventure", "probe" } },
    { id = "markers", addon = "QuestSharing_Markers", title = "Quest markers",
      switches = { "markMobs", "highlightCVars" },
      desc = "The ! above quest enemies, and object highlights.",
      commands = { "highlight" } },
    { id = "tracker", addon = "QuestSharing_Tracker", title = "Quest list helper",
      switches = { "near", "nearPin", "hideTracker" },
      desc = "Tracks your nearest quests automatically, the nearest-quest waypoint and hiding the game's quest list.",
      commands = { "near" } },
    { id = "automation", addon = "QuestSharing_Automation", title = "Accept & turn in",
      switches = { "autoAcceptQuests", "autoCompleteQuests" },
      desc = "Accepts quest offers and finishes safe turn-ins for you (each still has its own switch)." },
    { id = "items", addon = "QuestSharing_Items", title = "Quest items & item tips",
      switches = { "questItems", "itemSources" },
      desc = "Quest item buttons and key, and item source and gathering tips.",
      commands = { "itemkey", "gather" } },
    { id = "bags", addon = "QuestSharing_Bags", title = "Bags",
      switches = { "autoSellGray" },
      desc = "Optionally sell gray items when you open a vendor." },
    { id = "guide", addon = "QuestSharing_Guide", title = "Quest guide",
      switches = { "questPlanner", "campMap" },
      desc = "The quest route guide, its learned pace and the shared camps on the map.",
      commands = { "plan" } },
    { id = "maps", addon = "QuestSharing_Maps", title = "World map tools",
      switches = { "travelMap", "myTrainers", "vendorSearch" },
      desc = "Dungeon entrances and travel links, your trainers and the vendor search on the world map.",
      commands = { "map" } },
    { id = "spellRanks", addon = "QuestSharing_SpellRanks", title = "Spell ranks",
      switches = { "autoSpellRanks" },
      desc = "Update spells on your action bars to the highest rank you know." },
    { id = "finder", addon = "QuestSharing_Finder", title = "Party finder",
      switches = { "lfgWatch" },
      desc = "Inviting players from the game's party finder.",
      commands = { "lfg", "finder" } },
    { id = "quick", addon = "QuestSharing_Quick", title = "Quick chat ring",
      switches = { "quick" },
      desc = "The quick chat ring and its key.", commands = { "quick", "key" } },
}

-- settings rows / tabs that belong to one tool (Settings.lua dims them while it is not loaded)
ns.MODULE_TABS = { autoBuffs = "autoBuffs", actionBars = "actionBars", chatVisibility = "chatVisibility", dungeonPickups = "dungeonPickups", zoneSuggestions = "zoneSuggestions", objectives = "markers", tracker = "tracker", dialogs = "automation",
                   items = "items", bags = "bags", sharing = "sharing", party = "sharing", finder = "finder",
                   quick = "quick", maps = "maps", guide = "guide" }
ns.MODULE_KEYS = { itemSources = "items", vendorSearch = "maps",
                   autoSpellRanks = "spellRanks", mapPins = "sharing", teamWaypoint = "sharing",
                   nearPin = "tracker" }

local loaded = {}
ns.moduleById, ns.moduleByAddon, ns.moduleCommand = {}, {}, {}
for _, m in ipairs(ns.MODULES) do
    ns.moduleById[m.id] = m
    ns.moduleByAddon[m.addon] = m
    for _, c in ipairs(m.commands or {}) do ns.moduleCommand[c] = m.id end
end

-- the tool the file being loaded (or the handler / timer running now) belongs to; nil = core.
-- A tool file calling this is the proof that its addon is loaded.
function ns.inModule(id)
    ns.currentModule = id
    if id then loaded[id] = true end
end

-- is this tool's addon loaded? unknown ids and the core (nil) always are
function ns.moduleOn(id)
    return not (id and ns.moduleById[id]) or loaded[id] == true
end

-- "loaded", "off" (installed, not loaded: off in the AddOns list or needs /reload) or "missing" (folder not installed)
function ns.moduleState(id)
    local m = ns.moduleById[id]
    if not m or loaded[id] then return "loaded" end
    local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    if info then
        local ok, _, _, _, _, reason = pcall(info, m.addon)
        if ok and reason == "MISSING" then return "missing" end
    end
    return "off"
end

-- The game's own enable list, read and changed from inside the game (a change applies at the next /reload).
local function addonCall(name) return (C_AddOns and C_AddOns[name]) or _G[name] end

-- will this tool's addon load after a /reload? (false: switched off in the AddOns list, or not installed)
function ns.moduleWanted(id)
    local m = ns.moduleById[id]
    if not m then return true end
    local info = addonCall("GetAddOnInfo")
    if not info then return loaded[id] == true end
    local ok, _, _, _, _, reason = pcall(info, m.addon)
    if not ok then return loaded[id] == true end
    return reason ~= "DISABLED" and reason ~= "MISSING"
end

-- Settings > Tools: turn a tool's addon on or off. The game cannot load or unload Lua in play, so it applies on /reload.
function ns.setModuleAddon(id, on)
    local m = ns.moduleById[id]
    if not m then return false end
    if ns.moduleState(id) == "missing" then ns.print(ns.moduleOffText(id)); return false end
    local fn = addonCall(on and "EnableAddOn" or "DisableAddOn")
    if not fn then ns.print("this game cannot change addons from here: use the AddOns list on the character screen"); return false end
    pcall(fn, m.addon)
    ns.print(string.format("%s will be %s after /reload (Reload button on the Tools page).", m.title, on and "loaded" or "switched off"))
    if ns.refreshSettings then ns.refreshSettings() end
    return true
end

function ns.moduleOffText(id)
    local m = ns.moduleById[id]
    if not m then return tostring(id) .. " is not loaded." end
    if ns.moduleState(id) == "missing" then
        return string.format("%s is not installed: copy the %s folder into Interface\\AddOns, then restart the game.", m.title, m.addon)
    end
    return string.format("%s is not loaded. Turn it on in Settings > Tools (or the game's AddOns list), then /reload.", m.title)
end

-- Is this addon name ours: the core or one of its tool addons? (The game names the addon whose code made a call, e.g.
-- "QuestSharing_Sharing" in ADDON_ACTION_BLOCKED.)
function ns.isOurAddon(name)
    return name == ADDON or (type(name) == "string" and string.sub(name, 1, #ADDON + 1) == ADDON .. "_"
        and ns.moduleByAddon[name] ~= nil)
end

-- /qs <cmd>: false (and a message) when the command belongs to a tool that is not loaded
function ns.commandAllowed(cmd)
    local id = ns.moduleCommand[cmd]
    if id and not ns.moduleOn(id) then ns.print(ns.moduleOffText(id)); return false end
    return true
end

-- Before tools were addons, the Tools page of the settings saved one switch per tool (module_<id>). Those switches are gone: say once
-- which tools were off and where to turn them off now, then forget the old values.
function ns.forgetModuleSwitches()
    local d, wasOff = ns.db, {}
    for _, m in ipairs(ns.MODULES) do
        if d["module_" .. m.id] == false then wasOff[#wasOff + 1] = m end
    end
    for k in pairs(d) do
        if type(k) == "string" and string.sub(k, 1, 7) == "module_" then d[k] = nil end
    end
    if #wasOff == 0 then return end
    ns.after(8, function()                  -- the tool addons load after our ADDON_LOADED: check them later
        local off = {}
        for _, m in ipairs(wasOff) do
            if loaded[m.id] then off[#off + 1] = "\"Quest Sharing: " .. m.title .. "\"" end
        end
        if #off == 0 then return end
        ns.print("Tools are now separate addons. You had switched off " .. table.concat(off, ", ") ..
            ": they are off switches on the Tools page now (they take effect after /reload).")
    end)
end
