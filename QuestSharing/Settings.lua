-- Settings.lua: plain-language settings grouped by the thing the player wants to change.
-- Sidebar categories, visible explanations, direct choices, and explicit number controls.
local ADDON, ns = ...
ns.inModule(nil)          -- core: always on (Modules.lua)
local C = ns.compat
local S = ns.style

local ON, OFF = "|cff55ff55[ON] |r", "|cffff5555[OFF]|r"

-- Classic WoW options palette: gold titles, white values, soft white help, muted parchment notes. No blue anywhere.
local GOLD, WHITE, GREY = S.GOLD, S.WHITE, S.GREY
local HELP = "|cffe6e6e6"      -- explanation under a setting (the game's option descriptions are near-white)
local NOTE = "|cffb5a888"      -- a secondary note (what a tool needs): muted parchment
local DIM = "|cffc8c8c8"       -- a choice that is not picked

-- The Quest guide tab talks to QuestPlanner.lua / QuestCalibration.lua only through their public functions,
-- and every call checks first that the function exists (older or partly loaded versions keep working).
local function guide(name)
    return function()
        local fn = ns.questPlanner and ns.questPlanner[name]
        if type(fn) == "function" then return fn() end
        ns.print("the quest guide cannot do this in this version - update the addon or /reload")
    end
end

local function seconds(v) return (string.gsub(string.format("%.1f", tonumber(v) or 0), "%.0$", "")) end

-- "10 s per kill (default); 3 s per quest giver (default)" or "7 s per kill, from 23 kills; ..."
local function paceText()
    local cal
    if ns.questCalibration and type(ns.questCalibration.get) == "function" then
        local ok, value = pcall(ns.questCalibration.get)
        if ok and type(value) == "table" then cal = value end
    end
    cal = cal or {}
    local kill = cal.killCalibrated and string.format("%s s per kill, from %d kills", seconds(cal.killSeconds), cal.killSamples or 0)
        or string.format("%s s per kill (default)", seconds(cal.killSeconds or 10))
    local talk = cal.interactionCalibrated
        and string.format("%s s per quest giver, from %d visits", seconds(cal.interactionSeconds), cal.interactionSamples or 0)
        or string.format("%s s per quest giver (default)", seconds(cal.interactionSeconds or 3))
    return kill .. "; " .. talk
end

local function resetPace()
    if not (ns.questCalibration and type(ns.questCalibration.reset) == "function") then
        return ns.print("the quest guide has no learned pace in this version - update the addon or /reload")
    end
    ns.questCalibration.reset()
    -- replan at once with the default times
    if ns.questPlanner and type(ns.questPlanner.applySettings) == "function" then ns.questPlanner.applySettings() end
end

-- keep only the numbers someone typed: "12, abc 345" -> "12, 345"
local function questIDs(text)
    local ids = {}
    for id in string.gmatch(tostring(text or ""), "%d+") do ids[#ids + 1] = id end
    return table.concat(ids, ", ")
end

-- The automatic party messages (chat, announce, pickup) are only sent with "Send immediately" (Core.lua ns.say).
local function notSending(d) return d.mode ~= "send" end
local SEND_NOTE = "Has no effect until \"How to send quest progress messages\" is \"Send immediately\"."

-- Errors & logs tab: one line each saying how much has been recorded
local function errorsText()
    local n = ns.db and ns.db.errors and #ns.db.errors or 0
    return n == 0 and "none recorded" or string.format("%d recorded (newest last)", n)
end
local function logText()
    local n = type(QuestSharingLog) == "table" and #QuestSharingLog or 0
    return string.format("%d line%s%s", n, n == 1 and "" or "s", ns.logging() and "" or " (recording is off)")
end

ns.settingTabs = {
    { id = "general", group = "Basics", title = "General", intro = "Start here: turn the addon on, show its minimap button and choose how messages are sent." },
    { id = "tools", title = "Tools", intro = "Each tool is its own addon: switch whole tools on or off here, then click Reload. Below each tool are shortcuts to its feature switches." },
    { id = "objectives", group = "Questing", title = "Quest markers", intro = "Add ! above quest enemies and help find your next quest objective." },
    { id = "tracker", title = "Quest list", intro = "Choose which quests appear in the game's quest list on the right of your screen." },
    { id = "dialogs", title = "Accept & turn in", intro = "Let the addon accept quest offers or finish ready quests when you talk to an NPC." },
    { id = "items", title = "Quest items", intro = "Use quest items with one key and look up their sources." },
    { id = "bags", title = "Bags", intro = "Choose whether to sell gray items when you open a vendor." },
    { id = "sharing", group = "Party", title = "Quest sharing", intro = "Offer your quests to party members, choose which updates go to party chat and look for people to quest with." },
    { id = "party", title = "Party window", intro = "Show who has each quest, choose what clicks do, and manage party friends." },
    { id = "finder", title = "Party finder", intro = "List your group in the game's party finder first; then the addon invites solo players who fit what you choose here. The minimap spyglass or the key below opens the picker." },
    { id = "autoBuffs", title = "Auto Buffs", intro = "Select a friendly player to see learned spells you can cast. Choose a spell icon to cast once. Profiles are separate for each caster class." },
    { id = "actionBars", title = "Action Bars", intro = "Set up the spell bars and utility row here. Changes to layout apply out of combat." },
    { id = "chatVisibility", title = "Chat Visibility", intro = "Hide or show your chat windows." },
    { id = "quick", title = "Quick chat", intro = "Send a saved message from a ring of choices. Set the key and edit messages below." },
    { id = "maps", group = "Map & route", title = "Map", intro = "Show dungeon entrances, boats, zeppelins, your trainers and party members on the world map. Map search and gathering marks are in Item lookup." },
    { id = "guide", title = "Quest guide", intro = "Turn on the quest route guide and choose what it plans. Changes reach the open guide at once." },
    { id = "dungeonPickups", title = "Dungeon Quests", intro = "Find dungeon quest pickups in your zone and see where to go next." },
    { id = "zoneSuggestions", title = "Zone Suggestions", intro = "Open rankings here, from the minimap compass, or with /qs zonesuggestions. Rankings include quest and estimated mob XP." },
    { id = "browser", group = "Look up", title = "Item lookup", intro = "See where items come from and who sells them." },
    { id = "optional", title = "Professions & character", intro = "Update the spell ranks on your action bars." },
    { id = "support", group = "Help", title = "Errors & logs", intro = "Check your setup, read the errors and logs the addon recorded, copy them for a bug report, or reset everything." },
}

local function numericFilter(key, max)
    return function(text)
        local value = tonumber(text)
        if not value or value ~= value then return ns.db[key] end
        return math.max(0, math.min(max, value))
    end
end

local function actionBarKey(suffix)
    return "actionBar" .. (ns.db.actionBarsSelected or 1) .. suffix
end

local function actionBarNumber(label, keyFor, min, max, desc)
    return {tab = "actionBars", kind = "text", label = label, keyFor = keyFor, maxLetters = 6,
        clean = function(text)
            local value = tonumber(text)
            if not value or value ~= value then return ns.db[keyFor()] end
            return math.floor(math.max(min, math.min(max, value)) + 0.5)
        end,
        desc = desc}
end

local function barNumber(label, suffix, min, max, desc)
    return actionBarNumber(label, function() return actionBarKey(suffix) end, min, max, desc)
end

local function utilityNumber(label, suffix, min, max, desc)
    return actionBarNumber(label, function() return "actionBarsUtility" .. suffix end, min, max, desc)
end

local function rowKey(row)
    return row.keyFor and row.keyFor() or row.key
end

-- Every setting explains the visible result; choices also explain the selected value.
ns.settingRows = {
    { tab = "autoBuffs", kind = "bool", key = "autoBuffsEnabled", label = "Prepare buffs for selected players",
      desc = "Show a cast button for a missing buff on your living friendly target. Each cast requires your click or keypress." },
    { tab = "autoBuffs", kind = "bool", key = "autoBuffFriendlyBar", label = "Show friendly spell bar",
      desc = "Show learned spells for your friendly target. Click an icon to cast. The single buff button is available when this is off." },
    { tab = "autoBuffs", kind = "key", which = "autoBuffs", label = "Buff cast key",
      desc = "Choose an unused key. The same key casts the prepared buff; no action in combat." },
    { tab = "autoBuffs", kind = "action", label = "Remove buff cast key", button = "Clear key",
      desc = "Unbind the key used for the prepared buff without changing other key bindings.",
      action = function() ns.setAutoBuffKey("NONE") end },
    { tab = "autoBuffs", kind = "info", label = "Buff status", desc = "Shows the current buff choice or why no buff is prepared.", info = function() return ns.autoBuffs.status() end },
    { tab = "autoBuffs", kind = "info", label = "Buff key status", info = function() return ns.autoBuffs.keyStatus() end },
    { tab = "autoBuffs", kind = "info", label = "Classes without targeted buffs",
      desc = "Only spells that can buff a selected friendly player are offered.",
      info = function() return "Warrior shouts, hunter aspects, rogue poisons and shaman totems are not spells for an arbitrary selected player. Earth Shield is offered only if learned." end },
    { tab = "actionBars", kind = "bool", key = "actionBarsEnabled", label = "Use the Quest Sharing bar layout",
      desc = "Arrange the native bars and enable the custom layout. Turn off to restore the game layout." },
    { tab = "actionBars", kind = "info", label = "Layout status",
      info = function() return ns.actionBars.status() end },
    { tab = "actionBars", kind = "bool", key = "actionBarsHideMainOutOfCombat", label = "Hide main spell bar while exploring",
      desc = "Turn off to keep the same main bar visible while exploring. Enabled extra bars always stay above it." },
    { tab = "actionBars", kind = "bool", key = "actionBarsUnlock", label = "Unlock bar position",
      desc = "Drag the action bar handle outside combat to move the layout." },
    { tab = "actionBars", kind = "header", label = "Appearance" },
    actionBarNumber("Bar opacity (%)", function() return "actionBarsOpacity" end, 5, 100,
      "Lower the opacity of the spell rows."),
    { tab = "actionBars", kind = "bool", key = "actionBarsCompactXP", label = "Compact experience bar",
      desc = "Show a thin experience bar under the health orb during combat." },
    { tab = "actionBars", kind = "bool", key = "actionBarsHideArt", label = "Hide native bar decorations" },
    { tab = "actionBars", kind = "bool", key = "actionBarsHideBorders", label = "Hide spell slot backgrounds and borders" },
    { tab = "actionBars", kind = "header", label = "Spell bars" },
    { tab = "actionBars", kind = "number", key = "actionBarsSelected", label = "Bar to configure", min = 1, max = 8 },
    { tab = "actionBars", kind = "bool", label = "Show selected bar",
      get = function() return ns.db[actionBarKey("Enabled")] end,
      set = function(value)
          if ns.db.actionBarsSelected ~= 1 then
              ns.db.actionBarsExtraDefaultsApplied = true
              ns.setSetting(actionBarKey("Enabled"), value)
          end
      end,
      inactive = function(d) return d.actionBarsSelected == 1 end,
      desc = "Select an extra bar above, then turn it on or off. Bar 1 is the main spell bar." },
    barNumber("Rows", "Rows", 1, 12, "The number of rows to use for this bar."),
    barNumber("Buttons per row (maximum)", "Columns", 1, 12, "The game provides up to 12 spell slots per bar."),
    barNumber("Button scale (%)", "Scale", 40, 160, "Resize the icons on this bar."),
    barNumber("Button spacing", "Gap", 0, 20, "Change the gap between buttons."),
    barNumber("Horizontal position", "X", -2000, 2000, "Move the selected bar horizontally. Extra bars use an offset from the main bar."),
    barNumber("Vertical position", "Y", 0, 1200, "Height above the bottom. Enabled extras stack above the main bar and orbs."),
    { tab = "actionBars", kind = "header", label = "Utility row" },
    utilityNumber("Utility scale (%)", "Scale", 40, 160, "Resize the utility buttons."),
    utilityNumber("Utility button spacing", "Gap", 0, 20, "Change the gap between utility buttons."),
    utilityNumber("Utility horizontal position", "X", -2000, 2000, "Offset from the center of the screen. Negative moves left."),
    utilityNumber("Utility vertical position", "Y", 0, 1200, "Height above the bottom of the screen."),
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility1", label = "Character button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility2", label = "Spellbook button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility3", label = "Talents button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility4", label = "Quest log button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility5", label = "Guild button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility6", label = "Group finder button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility7", label = "Game menu button" },
    { tab = "actionBars", kind = "bool", key = "actionBarsUtility8", label = "Open All Bags button" },
    { tab = "chatVisibility", kind = "action", label = "Chat windows", button = "Hide / show",
      desc = "Toggle the chat windows for this session.",
      action = function() ns.chatVisibility.toggle() end },
    { tab = "dungeonPickups", kind = "action", label = "Dungeon quest pickups", button = "Open list",
      action = function() ns.dungeonPickups.open() end },
    { tab = "dungeonPickups", kind = "bool", key = "dungeonArrivalAlerts", label = "Announce available pickups on arrival",
      desc = "Show one notice per arrival in a zone with dungeon quests you can pick up now." },
    { tab = "dungeonPickups", kind = "bool", key = "dungeonMinimapAlerts", label = "Watch for pickups from login",
      desc = "Check dungeon quest availability on the minimap as you travel. Opening Dungeon Quests starts tracking for the current session." },
    { tab = "dungeonPickups", kind = "bool", key = "dungeonPickupSound", label = "Play a sound for available dungeon quests",
      desc = "Play a short sound when the minimap quest alert appears." },
    { tab = "zoneSuggestions", kind = "action", label = "Zone XP rankings", button = "Open rankings",
      action = function() ns.zoneSuggestions.open() end },
    { tab = "zoneSuggestions", kind = "bool", key = "zoneIncludeDrops", label = "Include item-drop quests",
      desc = "Include quests that require items dropped by mobs. Turn off to exclude those quests, even when the drop chance is unknown; direct kill quests and items obtainable from objects stay eligible." },
    { tab = "zoneSuggestions", kind = "slider", key = "zoneMaxFarm", label = "Maximum kills for item drops", min=0, max=10000, step=1,
      desc = "Exclude quests with more estimated item-drop kills. 0 turns off this filter." },
    { tab = "zoneSuggestions", kind = "slider", key = "zoneMaxKills", label = "Maximum required kills", min=0, max=10000, step=1,
      desc = "Exclude quests with more explicitly required kills. 0 turns off this filter." },
    { tab = "zoneSuggestions", kind = "slider", key = "zoneMaxTravel", label = "Maximum travel minutes", min=0, max=300, step=1,
      desc = "Exclude quests with longer or unmeasurable pickup-to-turn-in travel. 0 turns off this filter." },
    { tab = "zoneSuggestions", kind = "bool", key = "zoneExcludeUnknown", label = "Exclude unknown drops and kill counts",
      desc = "Leave out quests with an unknown required mob drop rate or kill count." },
    { tab = "general", kind = "header", label = "Start here" },
    { tab = "general", kind = "bool", key = "enabled", label = "Turn on Quest Sharing",
      desc = "Turn on to enable the addon. Each feature in the other categories still uses its own setting." },
    { tab = "general", kind = "bool", key = "minimap", label = "Show the minimap button",
      desc = "Turn on to add a button beside the minimap. Left-click: settings. Right-click: Party quests window. Drag to move it." },
    { tab = "general", kind = "action", label = "Choose which tools are on", button = "Tools",
      desc = "Open the switches for individual tools and features without turning the whole addon off.", action = function() ns.settingsTab("tools") end },
    { tab = "general", kind = "header", label = "Messages and sounds" },
    { tab = "general", kind = "choice", key = "mode", label = "How to send quest progress messages", values = { "box", "send", "print" },
      names = { box = "Draft in chat", send = "Send immediately", print = "Only show me" },
      desc = "Choose what happens when you post quest progress. Quick chat has its own send setting.",
      help = { box = "Draft in chat: fills your chat box; you review it and press Enter to send.",
               send = "Send immediately: posts without Enter where the game allows it; otherwise leaves a draft.",
               print = "Only show me: prints the message for you. Nobody else receives it." } },
    { tab = "general", kind = "bool", key = "sound", label = "Play a sound when a shared quest is accepted or finished",
      desc = "Turn on for a soft sound when someone accepts your quest or a teammate finishes a shared quest. Silent during combat." },

    { tab = "objectives", kind = "header", label = "! above quest enemies" },
    { tab = "objectives", kind = "bool", key = "markMobs", label = "Show ! above quest enemies",
      desc = "Turn on to add a gold ! above enemies needed for your active quests. Enemy health bars (nameplates) must be visible." },
    { tab = "objectives", kind = "bool", key = "highlightCVars", needs = "markMobs", label = "Turn on enemy health bars and nearby object icons",
      desc = "Turn on if quest ! marks are missing: enables enemy nameplates and game icons over nearby objects. Off restores your previous game settings." },
    { tab = "objectives", kind = "header", label = "Direction to the nearest quest" },
    { tab = "objectives", kind = "bool", key = "nearPin", needs = "near", label = "Follow my nearest quest with a waypoint",
      desc = "Turn on to point the game's waypoint at your nearest quest. Requires Quest list > Automatically track nearby quests, plus game distance and waypoint support." },

    { tab = "tracker", kind = "header", label = "The game's quest list" },
    { tab = "tracker", kind = "bool", key = "hideTracker", label = "Hide the game's quest list on the right",
      desc = "Turn on to hide the game's tracker outside combat. You can use the separate Party quests window instead." },
    { tab = "tracker", kind = "bool", key = "near", label = "Automatically track nearby quests",
      desc = "Turn on to keep nearby quests in the tracker as you move. Turn off to restore your previous tracked quests." },
    { tab = "tracker", kind = "number", key = "nearCount", needs = "near", label = "Maximum quests to track", min = 1, max = function() return C.maxWatch() end,
      desc = "Choose how many quests the addon keeps in your list when automatic tracking is on." },
    { tab = "tracker", kind = "choice", key = "nearMode", needs = "near", label = "Which quests count as nearby", values = { "auto", "distance", "zone" },
      names = { auto = "Automatic", distance = "Nearest first", zone = "Current zone" },
      desc = "Used when Automatically track nearby quests is on.",
      help = { auto = "Automatic: tracks the closest quests if the game supplies distances; otherwise uses your current zone.",
               distance = "Nearest first: tracks the closest quests. Falls back to your current zone if distances are unavailable.",
               zone = "Current zone: only tracks quests for the zone you are standing in." } },
    { tab = "tracker", kind = "number", key = "nearPause", needs = "near", label = "Pause after I edit the quest list (seconds)", min = 5, max = 300,
      desc = "After you manually track or untrack a quest, the addon waits this long before changing the list again." },

    { tab = "dialogs", kind = "header", label = "When a quest offer opens" },
    { tab = "dialogs", kind = "bool", key = "autoAcceptQuests", label = "Accept quest offers automatically",
      desc = "Turn on to accept a quest as soon as its offer opens, including offers from party members. You still choose which NPC to talk to." },
    { tab = "dialogs", kind = "header", label = "When I talk to a quest giver to turn in" },
    { tab = "dialogs", kind = "bool", key = "autoCompleteQuests", label = "Turn in completed quests automatically",
      desc = "Turn on to finish ready quests with no reward choice or one reward. Multiple rewards and quests costing money wait for your click." },

    { tab = "items", kind = "header", label = "Find and use quest items" },
    { tab = "items", kind = "bool", key = "questItems", label = "Show usable item buttons beside tracked quests",
      desc = "Turn on to add a clickable item icon beside a quest in the tracker. Click the icon to use the item." },
    { tab = "items", kind = "key", which = "item", label = "Key to use my nearest quest's item",
      desc = "Click Set key, then press a key. Use it in game to activate the item for your closest quest. Escape cancels." },
    { tab = "bags", kind = "bool", key = "autoSellGray", keywords = "junk vendor trash poor", label = "Sell gray items when I open a vendor",
      desc = "Turn on to sell every gray (poor quality) item as soon as a vendor window opens. Saved sale exclusions and items a quest still needs are protected.",
      note = "The game's Buyback tab keeps the last 12 items you sold." },
    { tab = "sharing", kind = "header", label = "Offering quests to your party" },
    { tab = "sharing", kind = "bool", key = "auto", label = "Share my quests when someone joins the party",
      desc = "Turn on to offer quests when you join a party or another player joins yours. Each offer is sent once per sharing round." },
    { tab = "sharing", kind = "choice", key = "area", label = "Which quests to share", values = { "zone", "all" },
      names = { zone = "Current zone only", all = "All my quests" },
      desc = "Choose whether sharing offers quests for your current zone or your whole quest log." },
    { tab = "sharing", kind = "number", key = "settle", label = "Seconds to wait after the party forms", min = 1, max = 30,
      desc = "Wait this many seconds after someone joins before the first quest offer, so the party has settled." },
    { tab = "sharing", kind = "number", key = "gap", label = "Seconds between shared quests", min = 2, max = 30,
      desc = "Wait this many seconds between quest offers so party members have time to read each one." },
    { tab = "sharing", kind = "bool", key = "shareNew", label = "Share new quests as I accept them",
      desc = "Turn on to offer each newly accepted quest to your current party." },
    { tab = "sharing", kind = "bool", key = "shareByClick", label = "Require a Share click for each quest offer",
      desc = "Turn on to prepare offers but send each only after you click Share. Overrides automatic offers; some clients require this." },
    { tab = "sharing", kind = "header", label = "Messages in party chat" },
    { tab = "sharing", kind = "bool", key = "chat", label = "Announce quests in common in party chat", inactive = notSending, inactiveNote = SEND_NOTE,
      desc = "Turn on to tell the party which quests you all have." },
    { tab = "sharing", kind = "bool", key = "announce", label = "Tell the party when I finish a shared quest", inactive = notSending, inactiveNote = SEND_NOTE,
      desc = "Turn on to announce once when you finish all objectives of a quest you share with the party." },
    { tab = "sharing", kind = "bool", key = "pickup", label = "Tell the party when I accept a quest a teammate has", inactive = notSending, inactiveNote = SEND_NOTE,
      desc = "Turn on to suggest doing a quest together when you accept one a party member already has." },
    { tab = "sharing", kind = "bool", key = "coords", label = "Include where I found quest items in progress messages",
      desc = "Turn on to add the item location to your message when a party member still needs those quest items." },
    { tab = "sharing", kind = "header", label = "Quest information between addon users" },
    { tab = "sharing", kind = "bool", key = "sync", label = "Sync quest lists with other Quest Sharing users",
      desc = "Turn on to exchange quest lists and progress with party members using this addon. Needed for exact shared-quest information." },
    { tab = "sharing", kind = "bool", key = "markers", label = "Mark shared quests with a star in my quest log",
      desc = "Turn on to add a star and party members' names beside shared quests in the quest log. This does not add ! above enemies." },
    { tab = "sharing", kind = "header", label = "Find people to quest with" },
    { tab = "sharing", kind = "action", label = "Quest invitation", title = "Quest invitation", button = "Open",
      desc = "Draft an invitation for an unfinished quest. Choose a chat, review it and press Enter to send.",
      action = function() ns.adventure.open() end },

    { tab = "party", kind = "header", label = "The separate Party quests window" },
    { tab = "party", kind = "bool", key = "panel", label = "Show the Party quests window",
      desc = "Turn on to show nearby quests and which party members have them. Left-click offers a quest; right-click opens its action menu." },
    { tab = "party", kind = "bool", key = "panelSolo", needs = "panel", label = "Also show the Party quests window when playing alone",
      desc = "Turn on to show your nearby quests without a party." },
    { tab = "party", kind = "bool", key = "panelCombat", needs = "panel", label = "Hide the Party quests window during combat",
      desc = "Turn on to hide this window during fights and bring it back afterward." },
    { tab = "party", kind = "number", key = "panelScale", needs = "panel", label = "Party quests window size (%)", min = 70, max = 150, step = 10,
      desc = "100 is the normal size. Increase to make the window and its text bigger." },
    { tab = "party", kind = "action", label = "Move the Party quests window back to its starting position", button = "Move back",
      desc = "Click if you dragged the window somewhere hard to find.", action = function() if ns.resetPanelPosition then ns.resetPanelPosition() end end },
    { tab = "party", kind = "header", label = "Posting progress by clicking" },
    { tab = "party", kind = "bool", key = "click", label = "Click tracked quests to prepare a progress message",
      desc = "Turn on to post progress by clicking a quest in the game's tracker or its progress in the Party quests window. Several clicks combine into one message." },
    { tab = "party", kind = "bool", key = "link", label = "Shift-click quest links in chat to post my progress",
      desc = "Turn on to add your progress when you Shift-click a quest link in chat." },
    { tab = "party", kind = "header", label = "Adding party members as friends" },
    { tab = "party", kind = "bool", key = "friends", label = "Automatically add party members as friends (beta)",
      desc = "Turn on to add people you group with to your friends list. Skips existing friends, ignored players, and random groups." },
    { tab = "party", kind = "number", key = "friendsReserve", needs = "friends", label = "Friend slots to keep free", min = 0, max = 20,
      desc = "Choose how many friend list slots the automatic mode never fills. The Add friends button can still use them." },
    { tab = "party", kind = "action", label = "Add my current party to my friends list", button = "Add friends",
      desc = "Click to add your current party once, without enabling automatic friend requests.", action = function() ns.addPartyFriends(true) end },
    { tab = "finder", kind = "header", label = "Roles" },
    { tab = "finder", kind = "bool", key = "lfgHealer", label = "Invite healers",
      desc = "Invite solo players signed up as healer." },
    { tab = "finder", kind = "bool", key = "lfgTank", label = "Invite tanks", desc = "Invite solo players signed up as tank." },
    { tab = "finder", kind = "bool", key = "lfgDps", label = "Invite damage dealers", desc = "Invite solo players signed up as damage dealer." },
    { tab = "finder", kind = "choice", key = "lfgMyRole", label = "My role in the party", values = { "auto", "tank", "healer", "damage" },
      names = { auto = "Automatic", tank = "Tank", healer = "Healer", damage = "Damage" },
      desc = "The party is at most 1 tank, 1 healer and 3 damage, you included. Automatic: the game's role, your one party finder role or your class, else damage." },
    { tab = "finder", kind = "bool", key = "lfgSupercharge", label = "Invite every match at once (supercharge)",
      desc = "Turn on to invite every player who fits at once (up to 10 per Find), not only as many as each role still needs. The first to accept get the spots." },
    { tab = "finder", kind = "bool", key = "lfgWatch", label = "Also invite from my own party finder searches",
      desc = "Turn on to invite matches whenever the game's party finder window shows new results while your group is listed." },
    { tab = "finder", kind = "header", label = "Invite whisper" },
    { tab = "finder", kind = "bool", key = "lfgWhisper", label = "Whisper invited players which dungeon it is for",
      desc = "Sends the message below as a whisper right after each invite." },
    { tab = "finder", kind = "text", key = "lfgWhisperText", needs = "lfgWhisper", label = "Invite whisper", maxLetters = 200,
      desc = "{dungeon} becomes your listed dungeon, {role} healer, tank or damage dealer. Empty = the standard text." },
    { tab = "finder", kind = "header", label = "Character level filters" },
    { tab = "finder", kind = "choice", key = "lfgLevelMode", label = "Levels to invite", values = { "dungeon", "manual" },
      names = { dungeon = "From the dungeon", manual = "Manual" },
      desc = "From the dungeon: its suggested levels, as the game's party finder shows them (e.g. 18-23); above them the game calls it trivial and the mobs soon give no experience. Manual: the two rows below." },
    { tab = "finder", kind = "number", key = "lfgMinLevel", label = "Lowest character level to invite", min = 1, max = function() return ns.db.lfgMaxLevel or 60 end,
      desc = "Players below this level are not invited. Shift-click changes it by 5." },
    { tab = "finder", kind = "number", key = "lfgMaxLevel", label = "Highest character level to invite", min = function() return ns.db.lfgMinLevel or 1 end,
      max = function() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end, desc = "Players above this level are not invited." },
    { tab = "finder", kind = "number", key = "lfgBlockMinutes", label = "Minutes before inviting the same player again", min = 60, max = 1440, step = 15,
      desc = "Anyone you invited - who did not answer, declined, joined or left - waits this long. /qs lfg history lists them." },
    { tab = "finder", kind = "choice", key = "lfgOrder", label = "Who goes first", values = { "balanced", "level", "near" },
      names = { balanced = "Level and nearness", level = "Highest level", near = "Nearest to the dungeon" },
      desc = "Nearness: the zone they are in (from the party finder) compared with the dungeon entrance." },
    { tab = "finder", kind = "action", label = "Forget the invite history", button = "Forget",
      desc = "Everyone may be invited again at once.", action = function() ns.lfgInvite.forgetHistory(); ns.print("party finder history cleared") end },
    { tab = "finder", kind = "header", label = "Picker and key" },
    { tab = "finder", kind = "action", label = "Open the party finder picker", button = "Open",
      desc = "Choose roles and classes, then Find. The key in Key Bindings > Quest Sharing searches at once.", action = function() ns.lfgFinder.toggle(true) end },
    { tab = "finder", kind = "action", label = "Browse players in my listed activity", button = "Players",
      desc = "Open the Players tab in Party Finder. Search lists players without sending invites.",
      action = function() ns.lfgFinder.showPlayers(false) end },
    { tab = "finder", kind = "key", which = "lfg", label = "Key to search the party finder and invite",
      desc = "Click Set key, then press a key. Use it in game to search and invite at once. Escape cancels." },
    { tab = "quick", kind = "header", label = "Open the message ring" },
    { tab = "quick", kind = "bool", key = "quick", label = "Enable the quick chat ring",
      desc = "Turn on to use your key to open a ring of saved messages and emotes." },
    { tab = "quick", kind = "key", needs = "quick", label = "Quick chat key",
      desc = "Click Set key, then press a key. Hold it in game to open the message ring. Escape cancels." },
    { tab = "quick", kind = "action", label = "Show the ring", button = "Preview ring",
      desc = "Click to preview the quick chat ring. Edit its messages below.", action = function() ns.quickOpen(true) end },
    { tab = "quick", kind = "action", label = "Test every message on the ring", button = "Test the ring",
      desc = "Runs every slot of every ring and shows what the game really did (/qs quick test). Emotes are seen by players near you; messages are whispered to yourself.",
      action = function() ns.quickTest() end },
    { tab = "quick", kind = "choice", key = "quickMode", needs = "quick", label = "How the quick chat key works", values = { "hold", "toggle" },
      names = { hold = "Hold key", toggle = "Press key" },
      desc = "Choose how to open the ring and select a message.",
      help = { hold = "Hold key: hold it down, point at a message, then release to select it.",
               toggle = "Press key: press once to open the ring, then click a message." } },
    { tab = "quick", kind = "bool", key = "quickSend", needs = "quick", label = "Send quick chat messages without pressing Enter",
      desc = "Turn on to send your selected message immediately. Turn off to review it in chat first. Some clients require Enter." },
    { tab = "quick", kind = "choice", key = "quickSize", needs = "quick", label = "Message ring size", values = { "small", "normal", "large" },
      names = { small = "Small", normal = "Normal", large = "Large" },
      desc = "Choose how far the message choices sit from the center of the ring." },
    { tab = "quick", kind = "choice", key = "quickChannel", needs = "quick", label = "Who receives messages set to Automatic", values = { "auto", "say", "party", "whisper" },
      names = { auto = "Automatic", say = "Nearby (/say)", party = "Party", whisper = "Whisper player" },
      desc = "Applies to messages whose individual channel is Auto.",
      help = { auto = "Automatic: whispers a player you target or point at outside your party; otherwise uses party chat, or /say when alone.",
               say = "Nearby (/say): players near your character can read the message.",
               party = "Party: only your current party receives the message.",
               whisper = "Whisper player: sends privately to the player you target or point at when opening the ring." } },

    { tab = "maps", kind = "header", label = "Dungeons, travel & trainers" },
    { tab = "maps", kind = "bool", key = "travelMap", label = "Show dungeons, boats and zeppelins on the world map",
      desc = "Skulls mark dungeon entrances; hover a boat, zeppelin or dungeon for its routes and closest towns. Positions are approximate." },
    { tab = "maps", kind = "choice", key = "travelFaction", needs = "travelMap", label = "Whose boats, zeppelins and towns to show", values = { "mine", "all", "Alliance", "Horde" },
      names = { mine = "My faction", all = "Both factions", Alliance = "Alliance only", Horde = "Horde only" },
      desc = "Neutral ones (white) always show.",
      help = { mine = "My faction: your own faction's transports and towns, plus neutral.",
               all = "Both factions: every transport, and the closest town for each faction.",
               Alliance = "Alliance only: Alliance transports and towns, plus neutral.",
               Horde = "Horde only: Horde transports and towns, plus neutral." } },
    { tab = "maps", kind = "bool", key = "myTrainers", label = "Show my class and profession trainers on the map",
      desc = "Gold-rimmed icons on zone and continent maps. Needs QuestieDB." },
    { tab = "maps", kind = "header", label = "Party locations" },
    { tab = "maps", kind = "bool", key = "mapPins", needs = "sync", label = "Show Quest Sharing party members on my world map",
      desc = "Turn on for class icons showing teammates using this addon. Requires Quest sharing > Sync quest lists." },
    { tab = "maps", kind = "bool", key = "teamWaypoint", label = "Add a waypoint where a teammate found quest items",
      desc = "Turn on to mark a location a teammate shares for quest items you still need. Requires a client with waypoints." },

    { tab = "guide", kind = "header", label = "Quest guide" },
    { tab = "guide", kind = "bool", key = "questPlanner", card = true, label = "Quest route guide", button = "Open plan",
      desc = "Shows your next quest stop, numbers the route on your map and lists the steps after it. Open plan shows the guide now.",
      note = "Requires QuestieDB. Optional: Shortest Path Forever for walking routes.", toggle = "Enable the quest guide",
      action = guide("open") },
    { tab = "guide", kind = "choice", key = "questPlannerGoal", needs = "questPlanner", label = "What the route aims for", values = { "all", "xp", "selected", "budget" },
      names = { all = "Complete zone", xp = "Quest XP/hour", selected = "Chosen quests", budget = "Time limit" },
      desc = "Choose which quests the route includes. The open guide replans at once.",
      help = { all = "Complete zone: picks up and hands in every quest it can in this zone, in the quickest order.",
               xp = "Quest XP/hour: keeps the quests that give the most experience for the time they take.",
               selected = "Chosen quests: plans only the quests you name in the box below.",
               budget = "Time limit: hands in as many quests as fit in the minutes set below." } },
    { tab = "guide", kind = "number", key = "questPlannerBudget", needs = "questPlanner", label = "Minutes for the Time limit goal", min = 5, max = 240, step = 5,
      inactive = function(d) return d.questPlannerGoal ~= "budget" end,
      desc = "Used when the goal is Time limit: the route keeps only quests you can hand in within this many minutes. Shift-click: 25 at a time." },
    { tab = "guide", kind = "text", key = "questPlannerSelected", needs = "questPlanner", label = "Quests for the Chosen quests goal", maxLetters = 200,
      inactive = function(d) return d.questPlannerGoal ~= "selected" end,
      -- names and IDs both count; the Quest guide resolves the names (questIDs is the fallback without it)
      clean = function(t) local P = ns.questPlanner; if P and P.cleanQuestList then return P.cleanQuestList(t) end; return questIDs(t) end,
      desc = "Type quest names or IDs separated by commas, then press Enter. Hover a Quest guide step to see its quest IDs." },
    { tab = "guide", kind = "choice", key = "questPlannerScope", needs = "questPlanner", label = "Which quests by level", values = { "all", "green-yellow" },
      names = { all = "Every level", ["green-yellow"] = "Green and yellow only" },
      desc = "Choose whether the route skips quests far from your level.",
      help = { all = "Every level: includes every quest you can accept, also grey (low level) and red (high level) quests.",
               ["green-yellow"] = "Green and yellow only: skips grey quests that give little experience and red quests that are too hard." } },
    { tab = "guide", kind = "header", label = "Camps" },
    { tab = "guide", kind = "action", label = "Mark selected camp busy (5 min)", button = "Camp busy",
      desc = "Select an objective step in the guide first. The route visits other camps for 5 minutes, then comes back.",
      action = guide("markCampBusy") },
    { tab = "guide", kind = "action", label = "Clear camp waits", button = "Clear waits",
      desc = "Click to forget busy camps and the camps the route chose earlier, so the guide plans the zone afresh.",
      action = guide("clearCampWaits") },
    { tab = "guide", kind = "bool", key = "campMap", needs = "questPlanner", label = "Show shared camps on the world map", button = "Camps table",
      desc = "Circles on the world map for the camps of your planned kill and collect quests: blue when one visit helps 2 or more quests, grey for one. Hover a camp's label for its mobs and quests.",
      toggle = "Show shared camps on the world map",
      action = function() if ns.campMap then ns.campMap.openTable() end end },
    { tab = "guide", kind = "header", label = "Learned pace" },
    { tab = "guide", kind = "info", label = "Times the route uses now", info = paceText,
      desc = "The guide times your kills and quest giver visits while it is open. After 5 of each, your own pace replaces the default." },
    { tab = "guide", kind = "action", label = "Reset learned pace", button = "Reset pace",
      desc = "Click to forget the learned times. The route goes back to 10 seconds per kill and 3 seconds per quest giver.",
      action = resetPace },
    { tab = "guide", kind = "header", label = "Report" },
    { tab = "guide", kind = "action", label = "Show plan report", button = "Show report",
      desc = "Opens a window explaining the current route: estimated time, travel, kills, and which quests are left out and why.",
      action = guide("showReport") },
    { tab = "guide", kind = "action", label = "Copy plan debug", button = "Copy debug",
      desc = "Opens the full Quest guide details. Click Copy all and press Ctrl+C (Windows) or Cmd+C (Mac) to share them in a bug report.",
      action = guide("debug") },

    { tab = "optional", kind = "header", label = "Spell ranks" },
    { tab = "optional", kind = "bool", key = "autoSpellRanks", label = "Auto-update spells to highest learned rank", title = "Spell ranks", button = "Update ranks",
      desc = "Replace old spells on your action bars with the highest rank you already know.",
      note = "Update ranks runs once now; the switch below updates automatically. Waits during combat; macros and pet bars stay unchanged.", toggle = "Automatically update spell ranks",
      action = function() ns.spellRanks.update(true) end },
    { tab = "browser", kind = "action", label = "Free the loaded quest database data", title = "QuestieDB data", button = "Purge",
      desc = "Map search, trainers, gather spots and the quest guide's zone lists are read once and kept until you log out. The IDs they need are also saved, so after a /reload or a new login they load in seconds. Purge frees the memory and deletes the saved IDs; each reads again the next time you use it.",
      note = "Closing a window keeps its data, so reopening is instant. Also: /qs memory purge.",
      action = function() ns.purgeData() end },
    { tab = "browser", kind = "header", label = "Items & vendors" },
    { tab = "browser", kind = "bool", key = "vendorSearch", label = "Search items and vendors on the map", title = "Item & vendor search",
      desc = "Enable below, then open the world map and use its search box. Search an item, vendor type or trainer role.",
      note = "Requires QuestieDB; Questie itself is optional. Check loaded data with /qs questie.", toggle = "Show the search box on the world map" },
    { tab = "browser", kind = "bool", key = "itemSources", label = "Show where items come from when I hover over them", title = "Item source tooltips",
      desc = "Show known seller types and Mining sources when you hover over bag items or recipe ingredients. Hides, leather, cloth, meat, herbs and ore also show where to gather them: the three places with the most spawns of what drops them (Ctrl+right-click the item to mark them on the map).",
      note = "Requires QuestieDB.", toggle = "Show item sources in tooltips" },

    { tab = "support", kind = "header", label = "Is something wrong?" },
    { tab = "support", kind = "action", label = "Check my setup, errors and logs", button = "Open report",
      desc = "Opens one report: what is missing or wrong in your setup, and the errors recorded. Show full report adds every error stack and log line. To share it in a bug report, click Copy all, then press Ctrl+C (Windows) or Cmd+C (Mac).",
      action = function() ns.diagnostics() end },
    { tab = "support", kind = "header", label = "Errors" },
    { tab = "support", kind = "info", label = "Errors recorded", info = errorsText,
      desc = "Lua errors from this addon and actions the game blocked. The newest are kept." },
    { tab = "support", kind = "action", label = "Clear the errors", button = "Clear errors", confirm = "Click again to clear",
      confirmHelp = "click Clear errors again within 5 seconds to forget every recorded error",
      desc = "Click twice to forget the recorded errors, for example after you fixed the cause.",
      action = function() ns.errorsCommand("clear"); ns.refreshSettings() end },
    { tab = "support", kind = "header", label = "Logs" },
    { tab = "support", kind = "bool", key = "debug", label = "Record addon actions for troubleshooting",
      desc = "On by default: records what the addon tried and what happened, including errors. Saved when you reload or log out." },
    { tab = "support", kind = "info", label = "Log lines kept", info = logText,
      desc = "Quest events, chat the addon showed and game messages around it." },
    { tab = "support", kind = "action", label = "Clear the logs", button = "Clear logs", confirm = "Click again to clear",
      confirmHelp = "click Clear logs again within 5 seconds to empty the debug log",
      desc = "Click twice to empty the debug log. Recording continues if it is on.",
      action = function() ns.logCommand("clear"); ns.refreshSettings() end },
    { tab = "support", kind = "header", label = "Reset" },
    { tab = "support", kind = "action", label = "Reset everything to the defaults", button = "Reset settings", confirm = "Click again to reset",
      confirmHelp = "click Reset settings again within 5 seconds to put every setting and your quick chat messages back to the defaults",
      desc = "Click twice to restore the default settings and the default quick chat messages (your own messages are replaced).",
      action = function() ns.resetSettings() end },

}

-- Party finder: one switch per role and class: added by the Party finder tool itself (LFGInvite.lua), which loads later.

-- Tools shows shortcuts to switches on other pages, not separate saved values.
do
    local switches = {}
    for _, row in ipairs(ns.settingRows) do if row.kind == "bool" and row.key then switches[row.key] = row end end
    local rows = ns.settingRows
    rows[#rows + 1] = { tab = "tools", kind = "header", label = "Addon version" }
    rows[#rows + 1] = { tab = "tools", kind = "info", label = "Version currently loaded",
        info = function() return ns.version ~= "?" and ns.version or "Unknown" end,
        desc = "The version of Quest Sharing that WoW has loaded." }
    rows[#rows + 1] = { tab = "tools", kind = "action", label = "Apply tool changes", button = "Reload",
        keywords = "module reload addon addons list",
        desc = "Each tool is its own addon. Switch a tool on or off below (or in the game's AddOns list on the character screen), then click Reload to apply.",
        action = function() if ReloadUI then ReloadUI() end end }
    local function status(m)
        local state, wanted = ns.moduleState(m.id), ns.moduleWanted(m.id)
        if state == "missing" then return "Not installed: its folder is missing from Interface\\AddOns" end
        if state == "loaded" then return wanted and "Loaded" or "Loaded now; switched off after /reload" end
        return wanted and "Not loaded yet: click Reload to load it" or "Switched off"
    end
    for _, m in ipairs(ns.MODULES or {}) do
        rows[#rows + 1] = { tab = "tools", kind = "header", label = m.title }
        rows[#rows + 1] = { tab = "tools", kind = "bool", label = "Load Quest Sharing: " .. m.title, keywords = "module tool addon load " .. m.id .. " " .. m.addon,
            get = function() return ns.moduleWanted(m.id) end,
            set = function(on) ns.setModuleAddon(m.id, on) end,
            info = function() return status(m) end,
            desc = m.desc .. " Folder: " .. m.addon .. ". A change applies after Reload." }
        for _, key in ipairs(m.switches or {}) do
            local row = assert(switches[key], "Missing tool switch: " .. key)
            rows[#rows + 1] = { tab = "tools", kind = "bool", sourceKey = key, module = m.id,
                label = row.toggle or row.label, desc = row.desc, needs = row.needs,
                inactive = row.inactive, inactiveNote = row.inactiveNote }
        end
    end
end

-- Zone filters use only switches, selection buttons and sliders.
do
    local rows=ns.settingRows
    local function add(kind,key,label,desc,extra)
        local row={tab="zoneSuggestions",kind=kind,key=key and ("zoneFilter"..key),label=label,desc=desc}
        for k,v in pairs(extra or {}) do row[k]=v end
        rows[#rows+1]=row
    end
    local function section(label) add("header",nil,label,"") end
    local function toggle(key,label,desc) add("bool",key,label,desc) end
    local function slider(key,label,max,step,unit)
        add("slider",key,label,"0 disables this limit. Drag the slider or use − / + for fine adjustment.",
            {min=0,max=max,step=step or 1,unit=unit})
    end
    local function picker(key,label,values,names,desc)
        add("picker",key,label,desc or "Click the selection button to choose from a list; use its pages or browse slider.",{values=values,names=names})
    end
    section("XP and efficiency")
    slider("MinXP","Minimum quest XP",50000,50,"XP")
    toggle("HideZero","Hide zero-XP quests","Quests with unknown reward XP are always excluded; this also removes known zero-XP quests.")
    slider("MinRate","Minimum estimated XP per minute",10000,10,"XP/min")
    section("Money and reward items")
    slider("MinMoney","Minimum guaranteed coin reward",10000,1,"silver")
    slider("MinVendor","Minimum reward-item vendor value",10000,1,"silver")
    picker("RewardType","Reward type",{"any","items","currency","none"},{any="Any",items="Items",currency="Currencies",none="No items or currencies"})
    picker("ItemType","Item category",{"any","equipment","consumable","recipe"},{any="Any",equipment="Equipment",consumable="Consumables",recipe="Recipes"})
    add("picker","ItemID","Specific reward item","Choose a known reward item from the paged list. Open rankings once to load the catalogue.",
        {options=function() return ns.zoneFilters and ns.zoneFilters.options("item") or {{value=0,label="Any"}} end})
    picker("Slot","Equipment slot",{"any","INVTYPE_HEAD","INVTYPE_NECK","INVTYPE_SHOULDER","INVTYPE_CLOAK","INVTYPE_CHEST","INVTYPE_ROBE","INVTYPE_WRIST","INVTYPE_HAND","INVTYPE_WAIST","INVTYPE_LEGS","INVTYPE_FEET","INVTYPE_FINGER","INVTYPE_TRINKET","INVTYPE_WEAPON","INVTYPE_2HWEAPON","INVTYPE_WEAPONMAINHAND","INVTYPE_WEAPONOFFHAND","INVTYPE_SHIELD","INVTYPE_HOLDABLE","INVTYPE_RANGED","INVTYPE_RANGEDRIGHT","INVTYPE_THROWN","INVTYPE_RELIC"},
        {any="Any",INVTYPE_HEAD="Head",INVTYPE_NECK="Neck",INVTYPE_SHOULDER="Shoulder",INVTYPE_CLOAK="Back",INVTYPE_CHEST="Chest",INVTYPE_ROBE="Robe",INVTYPE_WRIST="Wrist",INVTYPE_HAND="Hands",INVTYPE_WAIST="Waist",INVTYPE_LEGS="Legs",INVTYPE_FEET="Feet",INVTYPE_FINGER="Finger",INVTYPE_TRINKET="Trinket",INVTYPE_WEAPON="One-hand weapon",INVTYPE_2HWEAPON="Two-hand weapon",INVTYPE_WEAPONMAINHAND="Main hand",INVTYPE_WEAPONOFFHAND="Off-hand weapon",INVTYPE_SHIELD="Shield",INVTYPE_HOLDABLE="Held off-hand",INVTYPE_RANGED="Ranged",INVTYPE_RANGEDRIGHT="Ranged weapon",INVTYPE_THROWN="Thrown",INVTYPE_RELIC="Relic"})
    picker("Quality","Minimum item quality",{0,1,2,3,4,5},{[0]="Any",[1]="Common",[2]="Uncommon",[3]="Rare",[4]="Epic",[5]="Legendary"})
    toggle("Usable","Equipment usable by my class","Requires a matching reward usable by your class and level. Native usability takes priority; otherwise checks known weapon and armor families. Unknown item details follow the data choice below.")
    section("Chains and prerequisites")
    picker("Chain","Quest chain",{"any","standalone","chain"},{any="Either",standalone="Standalone only",chain="Chains only"})
    picker("Position","Chain position",{"any","start","middle","end"},{any="Any",start="Start",middle="Intermediate",["end"]="Final"},"Uses prerequisite links, child quests and reverse links. Filtered-out prerequisites still block dependent quests.")
    toggle("Ready","Available now only","Keep quests already in your log or whose prerequisites are met now; exclude future chain steps.")
    picker("Prereqs","Has prerequisite quests",{"any","with","without"},{any="Either",with="Has prerequisites",without="No prerequisites"})
    picker("Repeatability","Repeatability",{"once","all","repeatable"},{once="One-time only",all="Include repeatables",repeatable="Repeatables only"},"Each quest is counted at most once; repeatable quests are never treated as unlimited XP.")
    section("Objective types")
    for _,entry in ipairs({{"kill","Kill quests"},{"loot","Mob-drop objectives"},{"gather","Gathering and objects"},{"delivery","Delivery quests"},{"explore","Exploration quests"},{"other","Other, event and escort objectives"}}) do
        toggle("Objective_"..entry[1],"Include "..entry[2],"Turn off to exclude quests containing this objective type. Mixed-objective quests must pass every enabled type filter.")
    end
    section("Difficulty and effort")
    slider("MinLevel","Minimum quest level",100,1,"level")
    slider("MaxLevel","Maximum quest level",100,1,"level")
    toggle("NoElite","Exclude elite quests","Uses cached native quest difficulty. Unknown difficulty follows the data choice below.")
    toggle("NoDungeon","Exclude dungeon and raid quests","Uses native quest tags and known dungeon associations where available; missing tags remain unknown.")
    slider("MaxGroup","Maximum recommended group size",40,1,"players")
    slider("MaxObjectives","Maximum objectives",20,1,"objectives")
    slider("MaxMinutes","Maximum estimated completion time",300,1,"minutes")
    section("Required costs")
    toggle("NoMoney","Exclude quests requiring money","Requires known zero required money. Unknown costs follow the data choice below.")
    toggle("NoPurchased","Exclude required purchased items","Exclude objectives whose known sources are vendors only; do not treat optional vendor sources as mandatory purchases.")
    toggle("NoItems","Exclude quests requiring items","Exclude item turn-ins and additional required source items, including items you could otherwise farm.")
    section("Reputation and data")
    add("picker","Faction","Reward reputation faction","Select a faction from known quest rewards; Any applies the minimum to all positive reputation gains.",
        {options=function() return ns.zoneFilters and ns.zoneFilters.options("faction") or {{value=0,label="Any"}} end})
    slider("MinRep","Minimum reputation gain",10000,25,"reputation")
    toggle("AllowUnknown","Include unknown values for active filters","Off excludes quests whose selected reward, difficulty or time criteria cannot be verified. On includes them with an incomplete estimate. Known values that fail a filter are always excluded.")
    add("info",nil,"Estimate and data limits","Money and reward details require cached native quest data; item links alone cannot establish reward value. The specific-item list uses QuestieDB reward-item links. Time uses straight-line walking, kill pace and two interactions; unknown event or gathering time is not treated as zero.",
        {info=function() return "Unknown quest XP is always excluded. Reward and item data refresh when the game supplies it." end})
end

-- Per-target-class settings are stored separately for each casting class.
for _, target in ipairs({{"WARRIOR", "Warrior"}, {"PALADIN", "Paladin"}, {"HUNTER", "Hunter"},
    {"ROGUE", "Rogue"}, {"PRIEST", "Priest"}, {"SHAMAN", "Shaman"}, {"MAGE", "Mage"},
    {"WARLOCK", "Warlock"}, {"DRUID", "Druid"}}) do
    local token, label = target[1], target[2]
    ns.settingRows[#ns.settingRows + 1] = {tab = "autoBuffs", kind = "action", label = label .. ": buff profile",
        button = "Choose buffs", desc = "Choose a primary buff and ordered alternatives from learned spell icons.",
        action = function() ns.autoBuffs.openPicker(token, label) end}
end

for _, row in ipairs(ns.settingRows) do
    row.card = row.card == true or ((row.tab == "optional" or row.tab == "browser" or row.title ~= nil) and row.kind ~= "header")
end

-- the tool (Modules.lua) a row belongs to, nil = core
local function rowTool(row)
    return row.module or (row.key and ns.MODULE_KEYS and ns.MODULE_KEYS[row.key])
        or (row.sourceKey and ns.MODULE_KEYS and ns.MODULE_KEYS[row.sourceKey]) or (ns.MODULE_TABS and ns.MODULE_TABS[row.tab])
end
ns.settingTool = rowTool
-- Every tool is its own addon and loads after this file. A row of a tool that is not loaded stays visible (dimmed, see
-- needsOff) but its button / custom switch only says how to turn the tool on, and its status line says it is not loaded.
for _, row in ipairs(ns.settingRows) do
    local id = rowTool(row)
    if id and ns.moduleById and ns.moduleById[id] then
        local action, info, get, set = row.action, row.info, row.get, row.set
        if action then row.action = function(...) if ns.moduleOn(id) then return action(...) end ns.print(ns.moduleOffText(id)) end end
        if info then row.info = function(...) if ns.moduleOn(id) then return info(...) end return "Not loaded" end end
        if get then row.get = function(...) if ns.moduleOn(id) then return get(...) end return false end end
        if set then row.set = function(...) if ns.moduleOn(id) then return set(...) end ns.print(ns.moduleOffText(id)) end end
    end
end

local function limit(v) if type(v) == "function" then return v() end return v end
-- a switch row reads ns.db[row.key], or its own get()/set() when it is not a plain saved setting
local function boolOn(row) if row.get then return row.get() and true or false end return ns.db[row.key or row.sourceKey] end
ns.settingOn = boolOn

local function pickerOptions(row)
    if row.options then return row.options() end
    local out={}
    for _,value in ipairs(row.values or {}) do out[#out+1]={value=value,label=(row.names and row.names[value]) or tostring(value)} end
    return out
end
local function pickerLabel(row)
    for _,item in ipairs(pickerOptions(row)) do if item.value==ns.db[row.key] then return item.label end end
    return "Selected value unavailable"
end

local pickerWindow
function ns.openSettingPicker(index)
    local row=ns.settingRows[index]
    if not row or row.kind~="picker" then return end
    if not pickerWindow then
        local f=ns.optionalUI.window("QuestSharingFilterChoices",420,490,"Choose a filter")
        if not f then return end
        pickerWindow={frame=f,page=1,buttons={}}
        local p=pickerWindow
        local function paint()
            local options=pickerOptions(ns.settingRows[p.index])
            local pages=math.max(1,math.ceil(#options/12))
            p.page=math.max(1,math.min(pages,p.page))
            for i,b in ipairs(p.buttons) do
                local value=options[(p.page-1)*12+i]
                b.option=value
                if value then b:SetLabel(value.label); b:Show() else b:Hide() end
            end
            p.count:SetText("Page "..p.page.." / "..pages)
            p.slider.painting=true; p.slider:SetMinMaxValues(1,pages); p.slider:SetValue(p.page); p.slider.painting=nil
        end
        p.paint=paint
        for i=1,12 do
            local b=S.button(f,"",370,function(self)
                if self.option then ns.setSetting(ns.settingRows[p.index].key,self.option.value); f:Hide(); ns.refreshSettings() end
            end)
            b:SetPoint("TOPLEFT",f,"TOPLEFT",25,-45-(i-1)*29); b:SetHeight(25)
            p.buttons[i]=b
        end
        local prev=S.button(f,"Previous",100,function() p.page=p.page-1; paint() end)
        prev:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",25,50)
        local nextPage=S.button(f,"Next",100,function() p.page=p.page+1; paint() end)
        nextPage:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-25,50)
        p.count=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
        p.count:SetPoint("BOTTOM",f,"BOTTOM",0,59)
        local slider=CreateFrame("Slider",nil,f)
        slider:SetWidth(370); slider:SetHeight(20); slider:SetPoint("BOTTOM",f,"BOTTOM",0,24)
        slider:SetOrientation("HORIZONTAL"); slider:SetValueStep(1); slider:EnableMouse(true)
        slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        local track=S.fill(slider,"BACKGROUND",0.5,0.4,0.2,0.7)
        track:SetHeight(4); track:SetPoint("LEFT",slider,"LEFT",0,0); track:SetPoint("RIGHT",slider,"RIGHT",0,0)
        slider:SetScript("OnValueChanged",function(self,value)
            if not self.painting then p.page=math.floor(value+0.5); paint() end
        end)
        p.slider=slider
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel",function(_,delta) p.page=p.page-delta; paint() end)
    end
    local p=pickerWindow; p.index=index; p.page=1
    p.frame.title:SetText(row.label)
    p.paint(); p.frame:Show()
end

local function keyName(row)
    if row and row.which == "autoBuffs" then return ns.autoBuffKeyName and ns.autoBuffKeyName() end
    if row and row.which == "item" then return ns.itemKeyName and ns.itemKeyName() end
    if row and row.which == "lfg" then return ns.lfgKeyName and ns.lfgKeyName() end
    return ns.quickKeyName and ns.quickKeyName()
end

-- a one-line text version of a row (used by the tests and anywhere a plain line is enough)
function ns.rowText(row)
    local d = ns.db
    if row.kind == "bool" then
        return (boolOn(row) and ON or OFF) .. " " .. row.label
    elseif row.kind == "choice" then
        local v = d[row.key]
        return row.label .. ": |cffffffff" .. ((row.names and row.names[v]) or tostring(v)) .. "|r"
    elseif row.kind == "picker" then
        return row.label .. ": " .. pickerLabel(row)
    elseif row.kind == "slider" then
        return row.label .. ": " .. tostring(d[row.key] or 0)
    elseif row.kind == "number" then
        return string.format("%s: |cffffffff%d|r", row.label, d[row.key] or 0)
    elseif row.kind == "key" then
        return row.label .. ": |cffffffff" .. (keyName(row) or "not set") .. "|r"
    elseif row.kind == "text" then
        local v = tostring(d[rowKey(row)] or "")
        return row.label .. ": |cffffffff" .. (v ~= "" and v or "none") .. "|r"
    elseif row.kind == "info" then
        return row.label .. ": |cffffffff" .. row.info() .. "|r"
    end
    return "|cffffd100" .. row.label .. "|r"
end

-- A text row (i, an index into ns.settingRows) gets typed text: Enter or clicking away saves it.
function ns.settingsText(i, text)
    local row = ns.settingRows[i]
    if not (row and row.kind == "text") then return end
    local tool = rowTool(row)
    if tool and not ns.moduleOn(tool) then return end
    local key = rowKey(row)
    local value = row.clean and row.clean(text) or (string.gsub(tostring(text or ""), "^%s*(.-)%s*$", "%1"))
    if tostring(value) ~= tostring(ns.db[key] or "") then ns.setSetting(key, value) end    -- unchanged: no replan
    if ns.refreshSettings then ns.refreshSettings() end                                 -- shows what was kept
end

-- An action that cannot be undone (row.confirm: reset, clear) runs only on a second click within CONFIRM_SECONDS;
-- meanwhile its button reads row.confirm ("Click again to reset").
local CONFIRM_SECONDS = 5
local armed = {}                                   -- row -> GetTime() of the first click
local function armedNow(row)
    local t = armed[row]
    return t ~= nil and GetTime() - t <= CONFIRM_SECONDS
end
local function buttonLabel(row) return (row.confirm and armedNow(row)) and row.confirm or (row.button or "Open") end
local function runAction(row)
    if row.confirm and not armedNow(row) then
        armed[row] = GetTime()
        if row.confirmHelp then ns.print(row.confirmHelp) end
        -- the button reads its normal label again once the time is up
        if ns.after then ns.after(CONFIRM_SECONDS + 0.2, function() if ns.refreshSettings then ns.refreshSettings() end end) end
        return
    end
    armed[row] = nil
    row.action()
end

-- What a click on row i (an index into ns.settingRows) does. Used by the window and by the tests.
function ns.settingsClick(i, button)
    local row = ns.settingRows[i]
    if not row then return end
    local d = ns.db
    local back = (button == "RightButton")
    if row.kind == "bool" then
        if row.set then row.set(not boolOn(row)) else ns.setSetting(row.key or row.sourceKey, not boolOn(row)) end
    elseif row.kind == "choice" then
        local idx = 1
        for j, v in ipairs(row.values) do if v == d[row.key] then idx = j end end
        idx = back and (idx - 2) % #row.values + 1 or idx % #row.values + 1
        ns.setSetting(row.key, row.values[idx])
    elseif row.kind == "picker" then
        local options=pickerOptions(row)
        if #options>0 then
            local index=1
            for j,item in ipairs(options) do if item.value==d[row.key] then index=j end end
            index=back and (index-2)%#options+1 or index%#options+1
            ns.setSetting(row.key,options[index].value)
        end
    elseif row.kind == "number" or row.kind == "slider" then
        local base = row.step or 1
        local step = (IsShiftKeyDown and IsShiftKeyDown()) and base * 5 or base
        local v = (d[row.key] or 0) + (back and -step or step)
        ns.setSetting(row.key, math.max(limit(row.min), math.min(limit(row.max), v)))
    elseif row.kind == "action" then
        runAction(row)
    elseif row.kind == "key" then
        ns.captureKey(row.which)
    end
    if ns.refreshSettings then ns.refreshSettings() end
end

function ns.settingsSlider(i,value)
    local row=ns.settingRows[i]
    if not row or row.kind~="slider" or type(value)~="number" or value~=value then return end
    local tool=rowTool(row)
    if tool and not ns.moduleOn(tool) then return end
    local step=row.step or 1
    value=math.max(row.min,math.min(row.max,math.floor(value/step+0.5)*step))
    if ns.db[row.key]~=value then ns.setSetting(row.key,value) end
end

function ns.settingsAction(i)
    local row = ns.settingRows[i]
    if row and row.action then runAction(row) end
    if ns.refreshSettings then ns.refreshSettings() end
end

local function rowsOf(tab)
    local out = {}
    for i, row in ipairs(ns.settingRows) do if row.tab == tab then out[#out + 1] = i end end
    return out
end

local function tabTitle(id)
    for _, t in ipairs(ns.settingTabs) do if t.id == id then return t.title end end
    return id
end

-- Where a setting lives, as players read it: "Settings > Bags > Order items by" (key = a setting key or a label)
function ns.settingPath(key)
    local section
    for _, row in ipairs(ns.settingRows) do
        if row.kind == "header" then section = row.label end
        if row.key == key or row.label == key then return "Settings > " .. tabTitle(row.tab) .. " > " .. (row.toggle or row.label), row.tab, section end
    end
    return "Settings"
end

-- Search: every row of every tab whose words contain all the typed words, under a "Tab > Section" line per section
local function haystack(row, tab, section)
    local parts = { row.label or "", row.toggle or "", row.title or "", row.desc or "", row.note or "", row.button or "", tab, section or "", row.key or "",
                    row.keywords or "", row.kind == "key" and "keybind key binding hotkey shortcut" or "" }
    for _, v in pairs(row.names or {}) do parts[#parts + 1] = tostring(v) end
    return string.lower(table.concat(parts, " "))
end

-- Words players type that the settings say differently: a typed word also matches these.
local SEARCH_ALSO = {
    junk = { "gray" }, trash = { "gray" }, grey = { "gray" }, poor = { "gray" },
    keybind = { "key" }, keybinding = { "key" }, hotkey = { "key" }, binding = { "key" }, shortcut = { "key" },
    sell = { "vendor" }, vendor = { "sell" }, merchant = { "vendor", "sell" },
}
local function matches(hay, w)
    if string.find(hay, w, 1, true) then return true end
    for _, other in ipairs(SEARCH_ALSO[w] or {}) do if string.find(hay, other, 1, true) then return true end end
    return false
end

function ns.settingsResults(query)
    local words = {}
    for w in string.gmatch(string.lower(query or ""), "%S+") do words[#words + 1] = w end
    local out, count = {}, 0
    if #words == 0 then return out, 0 end
    for _, t in ipairs(ns.settingTabs) do
        local section, shown
        for i, row in ipairs(ns.settingRows) do
            if row.tab == t.id then
                if row.kind == "header" then section = row.label
                elseif not row.sourceKey then
                    local hay, ok = haystack(row, t.title, section), true
                    for _, w in ipairs(words) do if not matches(hay, w) then ok = false; break end end
                    if ok then
                        if shown ~= (section or "") then
                            shown = section or ""
                            out[#out + 1] = { kind = "header", label = t.title .. (section and ("  >  " .. section) or ""), jump = t.id }
                        end
                        out[#out + 1] = i
                        count = count + 1
                    end
                end
            end
        end
    end
    return out, count
end

-- The window -----------------------------------------------------------------------------------------------------
local W = { win = nil, tab = "general", rows = {}, tabs = {}, ed = { selected = nil }, capturing = false }
local WIDTH, HEIGHT, LEFT = 900, 724, 216
local CONTENT = WIDTH - LEFT - 28
local TOP, VIEW_H = 118, HEIGHT - 166
local ROW_H, HEADER_H = 26, 32
local MIN_ROWS = 18
-- the category list on the left: a gold caption per group, then its categories
local NAV_X, NAV_W = 18, 178
local GROUP_H, GROUP_GAP, TAB_H, TAB_STEP = 20, 6, 22, 24

local function shorten(s, n) if #s <= n then return s end return string.sub(s, 1, n - 3) .. "..." end

local function clickable(parent, w, h, onClick)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(w)
    f:SetHeight(h)
    f:EnableMouse(true)
    f:SetScript("OnMouseUp", onClick)
    return f
end

-- Four 1-px lines around `anchor` (default: the owner frame), drawn on `owner`: the classic option-panel edge.
local function edges(owner, anchor, r, g, b)
    anchor = anchor or owner
    local list = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = S.fill(owner, "BORDER", r or 0.62, g or 0.5, b or 0.22, 1)
        if side == "TOP" or side == "BOTTOM" then
            e:SetHeight(1); e:SetPoint(side .. "LEFT", anchor, side .. "LEFT", 0, 0); e:SetPoint(side .. "RIGHT", anchor, side .. "RIGHT", 0, 0)
        else
            e:SetWidth(1); e:SetPoint("TOP" .. side, anchor, "TOP" .. side, 0, 0); e:SetPoint("BOTTOM" .. side, anchor, "BOTTOM" .. side, 0, 0)
        end
        list[#list + 1] = e
    end
    return list
end

-- A recessed dark well with a bronze edge, painted on the window itself so every child frame draws above it.
local function well(f, x, y, w, h)
    local base = S.fill(f, "BACKGROUND", 0.03, 0.025, 0.02, 1)
    base:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    base:SetWidth(w); base:SetHeight(h)
    edges(f, base, 0.42, 0.33, 0.18)
    return base
end

-- A tool card: warm opaque plate with a gold edge. Shown and hidden as one piece.
local function showCard(r, on)
    if on then r.card:Show() else r.card:Hide() end
    for _, e in ipairs(r.cardEdges) do if on then e:Show() else e:Hide() end end
end

-- Press-a-key capture for the quick chat key ------------------------------------------------------------------------
local capture
local MODIFIER = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }

local function stopCapture()
    W.capturing = false
    if capture then capture:EnableKeyboard(false); capture:Hide() end
end

-- the tool (Modules.lua) each key belongs to: a key of a tool that is not loaded cannot be set
local KEY_TOOL = { autoBuffs = "autoBuffs", item = "items", lfg = "finder", quick = "quick" }

function ns.captureKey(which)
    local tool = KEY_TOOL[which or "quick"]
    if tool and not ns.moduleOn(tool) then return ns.print(ns.moduleOffText(tool)) end
    if InCombatLockdown and InCombatLockdown() then return ns.print("key bindings cannot be changed in combat") end
    W.captureFor = which
    if W.search then W.search:ClearFocus() end
    if not capture then
        local ok, f = pcall(CreateFrame, "Frame", "QuestSharingKeyCapture", UIParent)
        if not (ok and f) then return ns.print("this client does not allow it: use /qs key E") end
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetAllPoints(UIParent)
        f:EnableMouse(false)
        f:SetScript("OnKeyDown", function(_, key) ns.captureKeyPressed(key) end)
        f:Hide()
        capture = f
    end
    W.capturing = true
    capture:Show()
    capture:EnableKeyboard(true)
    if capture.SetPropagateKeyboardInput then pcall(capture.SetPropagateKeyboardInput, capture, false) end
    if ns.refreshSettings then ns.refreshSettings() end
end

function ns.captureKeyPressed(key)
    if not W.capturing or MODIFIER[key] then return end      -- wait for the real key after Shift / Ctrl / Alt
    stopCapture()
    if key ~= "ESCAPE" then
        local prefix = ((IsAltKeyDown and IsAltKeyDown()) and "ALT-" or "") .. ((IsControlKeyDown and IsControlKeyDown()) and "CTRL-" or "")
                    .. ((IsShiftKeyDown and IsShiftKeyDown()) and "SHIFT-" or "")
        if W.captureFor == "autoBuffs" then ns.setAutoBuffKey(prefix .. key)
        elseif W.captureFor == "item" then ns.setItemKey(prefix .. key)
        elseif W.captureFor == "lfg" then ns.setLfgKey(prefix .. key)
        else ns.setQuickKey(prefix .. key) end
    end
    ns.refreshSettings()
end

-- the message editor (inside the Quick chat tab) -------------------------------------------------------------------
local ed = W.ed

local function edList() return ns.quickListFor(ed.page or 1) or ns.quickItems() end

function ns.editorRefresh()
    if not ed.frame then return end
    local pages = ns.quickPageList()
    ed.page = math.max(1, math.min(ed.page or 1, #pages))
    for i, b in ipairs(ed.pageButtons or {}) do
        local pg = pages[i]
        if pg then
            b.text:SetText((i == ed.page and "|cffffd100[" or "|cffc8c8c8 ") .. pg.title .. (i == ed.page and "]|r" or " |r"))
            b.frame:Show()
        else
            b.frame:Hide()
        end
    end
    local list = edList()
    for i = 1, 8 do
        local line = ed.lines[i]
        if list[i] then
            local hot = (ed.selected == i)
            line.text:SetText(string.format("%s%d.  [%s]  %s%s|r", hot and "|cffffd100" or "|cffffffff", i, list[i].label,
                shorten(list[i].text, 50), "  |cff9d9d9d" .. (ns.QUICK_ROUTE_TAG[list[i].channel or "auto"] or "auto") .. "|r"))
            if hot then line.mark:Show() else line.mark:Hide() end
            line.frame:Show()
        else
            line.frame:Hide()
        end
    end
    local item = ed.selected and list[ed.selected]
    ed.labelBox:SetText(item and item.label or "")
    ed.textBox:SetText(item and item.text or "")
    local route = item and (item.channel or "auto")
    local isEmote = item and ns.quickIsEmote(item.text)
    ed.routeText:SetText((isEmote and "|cffffd100An emote: everybody around sees (and hears) it.|r")
        or (item and ("Goes to: |cffffd100" .. ns.QUICK_ROUTE_INFO[route] .. "|r")) or "")
    for _, c in ipairs(ed.routeButtons) do
        if item and not isEmote then
            local hot = (c.route == route)
            c.text:SetText((hot and "|cffffd100[" or "|cffc8c8c8 ") .. c.title .. (hot and "]|r" or " |r"))
            c.frame:Show()
        else
            c.frame:Hide()
        end
    end
    if item and not isEmote then ed.channelCaption:Show() else ed.channelCaption:Hide() end
    local looks = item and (isEmote and ("/" .. string.lower(string.match(item.text, "^@emote%s+(%S+)") or "") .. "  (an emote)")
        or ns.quickResolve(item.text))
    ed.preview:SetText(item and ("|cff888888Looks like:|r " .. shorten(looks, 110)) or "|cff888888Click a message above to edit it.|r")
end

-- which ring the editor shows (1 = your messages, then the emote rings)
function ns.editorPage(n) ed.page, ed.selected = n, nil; ns.editorRefresh() end
function ns.editorSelect(i) ed.selected = (edList()[i] and i) or nil; ns.editorRefresh() end
function ns.editorMove(delta)
    if ed.selected and ns.quickMove(ed.selected, ed.selected + delta, ed.page) then ed.selected = ed.selected + delta end
    ns.editorRefresh()
end
function ns.editorDelete()
    if ed.selected and ns.quickRemove(ed.selected, ed.page) then ed.selected = nil end
    ns.editorRefresh()
end
function ns.editorAdd()
    local n
    if (ed.page or 1) == 1 then n = ns.quickAdd("New message", "New", ed.page) else n = ns.quickAdd("/wave", "Wave", ed.page) end
    if n then ed.selected = n end
    ns.editorRefresh()
end
function ns.editorSave(label, text)
    if ed.selected then
        ns.quickEdit(ed.selected, text, ed.page)
        if label and label ~= "" then ns.quickLabel(ed.selected, label, ed.page) end
    end
    ns.editorRefresh()
end
-- choose the channel of the selected message (no argument: the next one in the list)
function ns.editorRoute(route)
    local item = ed.selected and ns.quickItems()[ed.selected]
    if item then
        if not route then
            local cur, list = item.channel or "auto", ns.QUICK_ROUTES
            for k, r in ipairs(list) do if r == cur then route = list[k % #list + 1] end end
            route = route or "auto"
        end
        ns.quickRoute(ed.selected, route, ed.page)
    end
    ns.editorRefresh()
end
function ns.editorReset() ns.quickReset(ed.page); ed.selected = nil; ns.editorRefresh() end
function ns.editorShowRing() ns.db.quickPage = ed.page or 1; ns.quickOpen(true) end

local function buildEditor(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(CONTENT)
    f:SetHeight(448)
    ed.frame, ed.lines = f, {}
    -- which ring to edit: your messages, or one of the emote rings (the mouse wheel flips them in play)
    local ringCap = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ringCap:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
    ringCap:SetText("Ring:")
    ed.pageButtons = {}
    for i = 1, 6 do
        local btn = clickable(f, 100, 16, function() ns.editorPage(i) end)
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", 40 + ((i - 1) % 3) * 190, -math.floor((i - 1) / 3) * 20)
        local t = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t:SetPoint("LEFT", btn, "LEFT", 0, 0)
        ed.pageButtons[i] = { frame = btn, text = t }
    end
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -40)
    title:SetText("1. Choose a message to edit (up to 8, clockwise from the top)")
    for i = 1, 8 do
        local line = clickable(f, CONTENT, 18, function() ns.editorSelect(i) end)
        line:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -62 - (i - 1) * 18)
        local mark = S.fill(line, "BACKGROUND", 1, 0.82, 0, 0.12)            -- the selected message is lit
        mark:SetAllPoints(line)
        mark:Hide()
        local hover = S.fill(line, "BACKGROUND", 1, 1, 1, 0.05)
        hover:SetAllPoints(line)
        hover:Hide()
        line:SetScript("OnEnter", function() hover:Show() end)
        line:SetScript("OnLeave", function() hover:Hide() end)
        local t = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t:SetPoint("LEFT", line, "LEFT", 4, 0)
        ed.lines[i] = { frame = line, text = t, mark = mark }
    end
    local cap1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cap1:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -216)
    cap1:SetText("2. Short label (14 letters)")
    local cap2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cap2:SetPoint("TOPLEFT", f, "TOPLEFT", 170, -216)
    cap2:SetText("3. Message or emote (press Enter to save)")
    local function box(width, x, max)
        local b = CreateFrame("EditBox", nil, f)
        b:SetWidth(width)
        b:SetHeight(20)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -234)
        S.inset(b)
        if ChatFontNormal then b:SetFontObject(ChatFontNormal) end
        b:SetAutoFocus(false)
        b:SetMaxLetters(max)
        if b.SetTextInsets then b:SetTextInsets(4, 4, 0, 0) end
        b:SetScript("OnEnterPressed", function() ns.editorSave(ed.labelBox:GetText(), ed.textBox:GetText()); b:ClearFocus() end)
        b:SetScript("OnEscapePressed", function() b:ClearFocus() end)
        return b
    end
    ed.labelBox, ed.textBox = box(150, 0, 14), box(CONTENT - 170, 170, 200)
    local examples = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    examples:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -262)
    examples:SetWidth(CONTENT); examples:SetWordWrap(true)
    examples:SetText("Examples: Hello {name}!   {quest} = your quest, {here} = your location. For an emote, type /wave.")
    ed.preview = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ed.preview:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -298)
    ed.preview:SetWidth(CONTENT)
    ed.preview:SetWordWrap(true)
    local x = 0
    ed.buttons = {}
    for _, b in ipairs({
        { "Up", function() ns.editorMove(-1) end }, { "Down", function() ns.editorMove(1) end },
        { "Remove", function() ns.editorDelete() end }, { "Add", function() ns.editorAdd() end },
        { "Reset", function() ns.editorReset() end }, { "Show the ring", function() ns.editorShowRing() end },
    }) do
        local w = (b[1] == "Show the ring") and 110 or 70
        local btn = S.button(f, b[1], w, b[2])
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", x, -340)
        ed.buttons[b[1]] = btn
        x = x + w + 6
    end
    -- the channel of the selected message: one click on a choice
    ed.channelCaption = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ed.channelCaption:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -380)
    ed.channelCaption:SetText("Channel:")
    ed.routeButtons = {}
    local TITLES = { auto = "Auto", nearby = "Nearby", say = "/s Say", yell = "/y Yell", party = "/p Party", whisper = "/w Whisper" }
    local rx = 56
    for _, r in ipairs(ns.QUICK_ROUTES or {}) do          -- nil while the Quick chat tool is not loaded (editor hidden)
        local btn = clickable(f, 80, 16, function() ns.editorRoute(r) end)
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", rx, -378)
        local t = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t:SetPoint("LEFT", btn, "LEFT", 0, 0)
        ed.routeButtons[#ed.routeButtons + 1] = { route = r, title = TITLES[r], frame = btn, text = t }
        rx = rx + 84
    end
    ed.routeText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ed.routeText:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -404)
    ed.routeText:SetWidth(CONTENT)
    ed.routeText:SetWordWrap(true)
    return f
end

-- tabs and rows ---------------------------------------------------------------------------------------------------------
-- the switch a row depends on (row.needs = a setting key): its label, and whether it is off now
-- (a row of a tool that is not loaded: the tool's title, and true)
local function needsOff(row)
    local mod = rowTool(row)
    if mod and ns.moduleOn and not ns.moduleOn(mod) then
        local owner = ns.moduleById[mod]
        return owner and owner.title or tostring(mod), true
    end
    if not row.needs or ns.db[row.needs] then return nil end
    for _, r in ipairs(ns.settingRows) do if r.key == row.needs and r.kind == "bool" then return r.label end end
    return nil
end
ns.settingNeedsOff = needsOff
local function description(row)
    local help = row.help and row.help[ns.db[row.key]]
    local text = help or row.desc or ""
    local need, tool = needsOff(row)
    if tool then text = text .. " |cffff8040Needs the \"Quest Sharing: " .. need .. "\" tool: switch it on in Settings > Tools, then reload.|r"
    elseif need then text = text .. " |cffff8040Has no effect until \"" .. need .. "\" is on.|r"
    elseif row.inactiveNote and row.inactive and row.inactive(ns.db) then text = text .. " |cffff8040" .. row.inactiveNote .. "|r" end
    return text
end

local function textHeight(font, text, width, size)
    -- The actual font measurement handles wrapping and localized game fonts.
    font:SetWidth(width)
    font:SetText(text)
    local h = font.GetStringHeight and font:GetStringHeight()
    return math.max(size, h or math.ceil(#text / math.max(1, math.floor(width / (size * 0.55)))) * size)
end

local function paintTool(r, row)
    showCard(r, true)
    r.text:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 16, -12)
    local labelH = textHeight(r.text, row.title or row.label, CONTENT - (row.action and 184 or 32), 14)
    r.text:SetText(GOLD .. (row.title or row.label) .. "|r")
    if row.action then
        r.button:SetLabel(buttonLabel(row))
        r.button:ClearAllPoints(); r.button:SetPoint("TOPRIGHT", r.frame, "TOPRIGHT", -12, -10)
        r.button:SetHeight(26); r.button:Show()
    end
    local y = math.max(44, labelH + 22)
    r.desc:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 16, -y)
    y = y + textHeight(r.desc, row.desc, CONTENT - 32, 13) + 8
    r.desc:SetText(HELP .. row.desc .. "|r")
    if row.note then
        r.note:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 16, -y)
        y = y + textHeight(r.note, row.note, CONTENT - 32, 12) + 8
        r.note:SetText(NOTE .. row.note .. "|r")
        r.note:Show()
    end
    if row.kind == "bool" then
        local enabled = boolOn(row)
        r.toggle:ClearAllPoints(); r.toggle:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 12, -y)
        r.toggleText:ClearAllPoints(); r.toggleText:SetPoint("TOPLEFT", r.toggle, "TOPLEFT", 30, -4)
        local toggleH = math.max(26, textHeight(r.toggleText, (row.toggle or row.label) .. (enabled and "  |cff55ff55On|r" or "  |cff9d9d9dOff|r"), CONTENT - 58, 13) + 8)
        r.toggleText:SetText(WHITE .. (row.toggle or row.label) .. "|r" .. (enabled and ("  " .. S.GREEN .. "On|r") or ("  " .. GREY .. "Off|r")))
        r.toggle:SetHeight(toggleH); r.toggle:Show(); r.toggleText:Show()
        r.box:ClearAllPoints(); r.box:SetPoint("TOPLEFT", r.toggle, "TOPLEFT", 0, 0)
        r.box:Show()
        if enabled then r.tick:Show() end
        y = y + toggleH + 4
    end
    return y + 8
end

-- The single-line box of a text row, made the first time a row frame shows one.
local function textBox(r)
    local b = CreateFrame("EditBox", nil, r.frame)
    b:SetHeight(22)
    S.inset(b)
    -- EditBox:SetFont rejects nil flags in the client (FontString accepts them): always pass "".
    if b.SetFont then b:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "") end
    b:SetAutoFocus(false)
    if b.SetTextInsets then b:SetTextInsets(6, 6, 0, 0) end
    -- Clearing the focus fires OnEditFocusLost, which saves; the extra save after it is a no-op.
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus(); ns.settingsText(self.rowIndex, self:GetText()) end)
    b:SetScript("OnEditFocusLost", function(self) if self.rowIndex then ns.settingsText(self.rowIndex, self:GetText()) end end)
    b:SetScript("OnEscapePressed", function(self)
        local row = self.rowIndex and ns.settingRows[self.rowIndex]
        if row then self:SetText(tostring(ns.db[rowKey(row)] or "")) end
        self:ClearFocus()
    end)
    r.edit = b
    return b
end

local function paintRow(r, row)
    local d = ns.db
    -- The box stays put while the same text row is repainted (typing is not interrupted). Otherwise hide it first:
    -- a box that loses focus by hiding still saves to the row it belonged to.
    if r.edit and not (row.kind == "text" and r.edit.rowIndex == r.index) then
        r.edit:Hide(); r.edit.rowIndex = nil
    end
    r.box:Hide(); r.tick:Hide(); r.value:SetText(""); r.button:Hide(); r.line:Hide()
    showCard(r, false); r.note:Hide(); r.toggle:Hide(); r.toggleText:Hide()
    r.note:ClearAllPoints()
    r.less:Hide(); r.more:Hide()
    if r.slider then r.slider:Hide() end
    for _, b in ipairs(r.choices) do b:Hide() end
    r.text:ClearAllPoints()
    r.desc:ClearAllPoints()
    -- section headings use the larger gold font; everything else the normal gold option font
    local font = (row.kind == "header" and not row.card) and GameFontNormalLarge or GameFontNormal
    if font and r.text.SetFontObject then r.text:SetFontObject(font) end
    if row.card then return paintTool(r, row) end
    r.box:ClearAllPoints(); r.box:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 0, 1)
    r.button:ClearAllPoints(); r.button:SetPoint("TOPRIGHT", r.frame, "TOPRIGHT", -4, -1)
    r.button:SetHeight(20)
    if row.kind == "header" then
        r.desc:SetText("")
        r.text:SetPoint("BOTTOMLEFT", r.frame, "BOTTOMLEFT", 0, 8)
        r.text:SetWidth(CONTENT)
        r.text:SetText(GOLD .. row.label .. "|r")
        r.line:Show()
        return HEADER_H
    end
    local inset = row.kind == "bool" and 30 or 0
    local reserved = (row.kind == "bool" and 56) or ((row.kind == "number" or row.kind == "slider" or row.kind == "picker" or row.kind == "action" or row.kind == "key") and 150) or 0
    r.text:SetPoint("TOPLEFT", r.frame, "TOPLEFT", inset, -4)
    local labelH = textHeight(r.text, row.label, CONTENT - inset - reserved, 14)
    r.text:SetText(GOLD .. row.label .. "|r")
    local y = math.max(ROW_H, labelH + 10)
    if row.kind == "bool" then
        r.box:Show()
        if boolOn(row) then r.tick:Show() end
        r.value:SetText(boolOn(row) and (S.GREEN .. "On|r") or (GREY .. "Off|r"))
        if d.enabled == false and row.key ~= "enabled" then r.text:SetText(GREY .. row.label .. "|r") end
    elseif row.kind == "choice" then
        local w = (CONTENT - (#row.values - 1) * 6) / #row.values
        for i, value in ipairs(row.values) do
            local b = r.choices[i]
            local selected = d[row.key] == value
            b.value = value
            b:SetWidth(w)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", r.frame, "TOPLEFT", (i - 1) * (w + 6), -y)
            -- the picked choice: gold text on lit button art with a gold rule; the others are dimmed
            b:SetLabel((selected and GOLD or DIM) .. (selected and "[x] " or "[ ] ") .. ((row.names and row.names[value]) or tostring(value)) .. "|r")
            local lit = selected and 1 or 0.55
            b.bg:SetVertexColor(lit, lit, lit)
            if selected then b.edge:Show() else b.edge:Hide() end
            b:Show()
        end
        y = y + 30
    elseif row.kind == "picker" then
        r.button:SetLabel(pickerLabel(row)); r.button:Show()
    elseif row.kind == "slider" then
        r.value:SetText(WHITE .. tostring(d[row.key] or 0) .. (row.unit and " "..row.unit or "") .. "|r")
        r.value:ClearAllPoints(); r.value:SetPoint("TOPRIGHT",r.frame,"TOPRIGHT",-6,-y)
        r.less:Show(); r.more:Show()
        if not r.slider then
            local slider=CreateFrame("Slider",nil,r.frame)
            slider:SetOrientation("HORIZONTAL"); slider:SetHeight(20); slider:EnableMouse(true)
            slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
            local track=S.fill(slider,"BACKGROUND",0.5,0.4,0.2,0.7)
            track:SetHeight(4); track:SetPoint("LEFT",slider,"LEFT",0,0); track:SetPoint("RIGHT",slider,"RIGHT",0,0)
            slider:SetScript("OnValueChanged",function(self,value)
                if not self.painting and r.index then
                    ns.settingsSlider(r.index,value)
                    local setting=ns.settingRows[r.index]
                    r.value:SetText(WHITE .. tostring(ns.db[setting.key]) .. (setting.unit and " "..setting.unit or "") .. "|r")
                end
            end)
            r.slider=slider
        end
        local slider=r.slider; slider.painting=true
        slider:ClearAllPoints(); slider:SetPoint("TOPLEFT",r.frame,"TOPLEFT",4,-(y+18))
        slider:SetWidth(CONTENT-12); slider:SetMinMaxValues(row.min,row.max); slider:SetValueStep(row.step or 1)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        slider:SetValue(math.max(row.min,math.min(row.max,d[row.key] or 0)))
        slider.painting=nil; slider:Show(); y=y+48
    elseif row.kind == "number" then
        r.value:SetText(WHITE .. tostring(d[row.key] or 0) .. "|r")
        r.value:ClearAllPoints(); r.value:SetPoint("TOPRIGHT", r.frame, "TOPRIGHT", -52, -5)
        r.less:Show(); r.more:Show()
    elseif row.kind == "key" then
        local mine = W.capturing and (W.captureFor == row.which)
        r.button:SetLabel(mine and (GOLD .. "press a key...|r") or (keyName(row) or "Set key"))
        r.button:Show()
    elseif row.kind == "action" then
        r.button:SetLabel(buttonLabel(row))
        r.button:Show()
    elseif row.kind == "text" then
        local box = r.edit or textBox(r)
        box:ClearAllPoints(); box:SetPoint("TOPLEFT", r.frame, "TOPLEFT", 0, -y)
        box:SetWidth(CONTENT - 4)
        if box.SetMaxLetters then box:SetMaxLetters(row.maxLetters or 200) end
        box.rowIndex = r.index
        if not (box.HasFocus and box:HasFocus()) then box:SetText(tostring(d[rowKey(row)] or "")) end
        box:Show()
        y = y + 30
    end
    -- An option used by only one choice (e.g. the minutes of the Time limit goal) is greyed while another is picked.
    if (row.inactive and row.inactive(d)) or needsOff(row) then r.text:SetText(GREY .. row.label .. "|r") end
    if row.kind ~= "number" and row.kind ~= "slider" then
        r.value:ClearAllPoints(); r.value:SetPoint("TOPRIGHT", r.frame, "TOPRIGHT", -6, -5)
    end
    local desc = description(row)
    local value = row.info and row.info()                                   -- read-only value line above the help
    r.desc:SetPoint("TOPLEFT", r.frame, "TOPLEFT", inset, -y)
    local h = textHeight(r.desc, value and (value .. "\n" .. desc) or desc, CONTENT - inset, 13)
    r.desc:SetText((value and (WHITE .. value .. "|r\n") or "") .. HELP .. desc .. "|r")
    return y + h + 12
end

local buildRow

function ns.settingsScroll(delta)
    if not W.rowScroll then return end
    local maximum = math.max(0, (W.contentHeight or 0) - VIEW_H)
    local offset = math.max(0, math.min(maximum, W.rowScroll:GetVerticalScroll() + delta))
    W.rowScroll:SetVerticalScroll(offset)
    W.scrollHint:SetText(maximum > 0 and (offset >= maximum and "End of page" or "More options below - scroll") or "All options shown")
    if maximum > 0 then W.scrollUp:Show(); W.scrollDown:Show() else W.scrollUp:Hide(); W.scrollDown:Hide() end
end

function ns.refreshSettings()
    if not W.win then return end
    local searching = W.query and W.query ~= ""
    local list, found = rowsOf(W.tab), 0
    if searching then list, found = ns.settingsResults(W.query) end
    local y = 0
    for n = 1, math.max(MIN_ROWS, #list, #W.rows) do
        if not W.rows[n] then buildRow(W.rowBody, n) end
        local r = W.rows[n]
        local idx = list[n]
        r.hover:Hide()
        if idx then
            local row = type(idx) == "table" and idx or ns.settingRows[idx]
            r.index = type(idx) == "number" and idx or nil
            r.jump = type(idx) == "table" and idx.jump or nil
            local h = paintRow(r, row)
            r.frame:ClearAllPoints()
            r.frame:SetPoint("TOPLEFT", W.rowBody, "TOPLEFT", 0, -y)
            r.frame:SetHeight(h)
            r.frame:Show()
            y = y + h + (row.card and 12 or 4)
        else
            if r.edit then r.edit:Hide(); r.edit.rowIndex = nil end     -- never leave the keyboard in a hidden box
            r.index, r.jump = nil, nil
            r.frame:Hide()
        end
    end
    for _, t in ipairs(ns.settingTabs) do
        local tab = W.tabs[t.id]
        local open = (t.id == W.tab) and not searching
        -- classic options list: categories in white, the open one gold on a gold wash with a gold bar
        tab.text:SetText((open and GOLD or WHITE) .. t.title .. "|r")
        if open then tab.under:Show(); tab.bg:Show() else tab.under:Hide(); tab.bg:Hide() end
        if open then W.heading:SetText(t.title); W.intro:SetText(HELP .. t.intro .. "|r") end
    end
    if searching then
        W.heading:SetText("Search: \"" .. W.query .. "\"")
        W.intro:SetText(HELP .. (found > 0 and (found .. (found == 1 and " setting matches" or " settings match") .. ". Click a gold page line to open that page, or a category on the left to leave the search.")
            or "Nothing matches. Try one word, such as bags, key, map, party, chat or sound.") .. "|r")
    end
    if W.tab == "quick" and not searching and ns.moduleOn("quick") then      -- the editor needs the Quick chat tool
        ed.frame:ClearAllPoints()
        ed.frame:SetPoint("TOPLEFT", W.rowBody, "TOPLEFT", 0, -(y + 12))
        ed.frame:Show()
        ns.editorRefresh()
        y = y + 12 + ed.frame:GetHeight()
    else
        ed.frame:Hide()
    end
    W.bottom, W.contentHeight = TOP + y, y
    W.rowBody:SetHeight(math.max(VIEW_H, y))
    ns.settingsScroll(0) -- Keep the reading position when a setting changes.
end

function ns.settingsSearch(text)
    local q = string.gsub(string.lower(tostring(text or "")), "^%s*(.-)%s*$", "%1")
    q = q ~= "" and q or nil
    if q ~= W.query and W.rowScroll then W.rowScroll:SetVerticalScroll(0) end
    W.query = q
    if W.searchHint then if q then W.searchHint:Hide() else W.searchHint:Show() end end
    ns.refreshSettings()
end

local function selectTab(id)
    if W.query then
        W.query = nil
        if W.search and W.search:GetText() ~= "" then W.search:SetText("") end
        if W.searchHint then W.searchHint:Show() end
        if W.rowScroll then W.rowScroll:SetVerticalScroll(0) end
    end
    for _, t in ipairs(ns.settingTabs) do
        if t.id == id then
            if W.tab ~= id and W.rowScroll then W.rowScroll:SetVerticalScroll(0) end
            W.tab = id
        end
    end
    if W.capturing then stopCapture() end
    ns.refreshSettings()
end

-- Other windows ask for a tab with the settings closed (the quest guide's Options button, /qs plan options):
-- then the window opens on that tab.
function ns.settingsTab(id)
    if not (W.win and W.win:IsShown()) then return ns.toggleSettings(true, id) end
    selectTab(id)
end

local function tooltip(owner, text)
    if not (text and GameTooltip) then return end
    pcall(function()
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

buildRow = function(f, n)
    local r = { choices = {} }
    local frame = clickable(f, CONTENT, ROW_H, nil)
    r.frame = frame
    r.card = S.fill(frame, "BACKGROUND", 0.13, 0.095, 0.06, 1)
    r.card:SetAllPoints(frame)
    r.cardEdges = edges(frame)
    showCard(r, false)
    r.hover = S.fill(frame, "BACKGROUND", 1, 0.82, 0, 0.08)
    r.hover:SetAllPoints(frame); r.hover:Hide()
    r.box, r.tick = S.checkBox(frame)
    r.box:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 1)
    r.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(true)
    r.desc = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.desc:SetJustifyH("LEFT"); r.desc:SetWordWrap(true)
    r.note = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.note:SetJustifyH("LEFT"); r.note:SetWordWrap(true)
    r.toggle = clickable(frame, CONTENT - 24, 26, function(_, button)
        if r.index then ns.settingsClick(r.index, button) end
    end)
    r.toggleText = r.toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.toggleText:SetJustifyH("LEFT"); r.toggleText:SetWordWrap(true)
    r.value = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.value:SetJustifyH("RIGHT")
    r.line = S.fill(frame, "ARTWORK", 1, 0.82, 0, 0.45)
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 2)
    r.line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 2)
    r.button = S.button(frame, "", 140, function(_, which)
        local row = r.index and ns.settingRows[r.index]
        if row and row.card and row.action then ns.settingsAction(r.index)
        elseif row and row.kind=="picker" then ns.openSettingPicker(r.index)
        elseif row then ns.settingsClick(r.index, which) end
    end)
    r.button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -1)
    r.less = S.button(frame, "-", 32, function() if r.index then ns.settingsClick(r.index, "RightButton") end end)
    r.less:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -100, -1)
    r.more = S.button(frame, "+", 32, function() if r.index then ns.settingsClick(r.index, "LeftButton") end end)
    r.more:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -1)
    for i = 1, 4 do
        local b = S.button(frame, "", 100, function(self)
            local row = r.index and ns.settingRows[r.index]
            if row and row.kind == "choice" then ns.setSetting(row.key, self.value); ns.refreshSettings() end
        end)
        r.choices[i] = b
    end
    frame:SetScript("OnMouseUp", function(_, button)
        if r.jump then return ns.settingsTab(r.jump) end
        local row = r.index and ns.settingRows[r.index]
        if row and row.kind == "bool" and not row.card then ns.settingsClick(r.index, button) end
    end)
    frame:SetScript("OnEnter", function(self)
        local row = r.index and ns.settingRows[r.index]
        if not row or row.kind == "header" then return end
        r.hover:Show()
        tooltip(self, description(row))
    end)
    frame:SetScript("OnLeave", function()
        r.hover:Hide()
        if GameTooltip then pcall(function() GameTooltip:Hide() end) end
    end)
    W.rows[n] = r
end

local function build()
    if W.win then return W.win end
    if not (CreateFrame and UIParent) then return nil end
    local f = S.window("QuestSharingSettings", WIDTH, HEIGHT, "Quest Sharing", "dialog")
    if not f then return nil end
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    W.win = f
    local version = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    version:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, -22)
    version:SetText(S.GREY .. "version " .. tostring(ns.version or "?") .. "|r")
    W.close = S.closeButton(f, function() f:Hide() end, -6, -6)

    -- Search every page at once: type a word, the matching settings show with the page they are on.
    local search = CreateFrame("EditBox", "QuestSharingSettingsSearch", f)
    search:SetWidth(260); search:SetHeight(24)
    search:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -16)
    S.inset(search)
    if search.SetFont then search:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "") end
    search:SetAutoFocus(false)
    if search.SetTextInsets then search:SetTextInsets(8, 8, 0, 0) end
    search:SetScript("OnTextChanged", function(self) ns.settingsSearch(self:GetText()) end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); ns.settingsSearch("") end)
    W.search = search
    W.searchHint = search:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    W.searchHint:SetPoint("LEFT", search, "LEFT", 8, 0)
    W.searchHint:SetText(GREY .. "Search settings (e.g. key, map, vendor)|r")

    -- Left: the category list in a dark well, grouped under gold captions (like the game's Interface Options).
    well(f, NAV_X, 46, NAV_W, HEIGHT - 70)
    W.groups = {}
    local y = 58
    for i, t in ipairs(ns.settingTabs) do
        if t.group then
            if i > 1 then y = y + GROUP_GAP end
            local cap = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            cap:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_X + 10, -y)
            cap:SetText(GOLD .. string.upper(t.group) .. "|r")
            local rule = S.fill(f, "ARTWORK", 1, 0.82, 0, 0.45)
            rule:SetHeight(1); rule:SetWidth(NAV_W - 20)
            rule:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_X + 10, -(y + 14))
            W.groups[#W.groups + 1] = { text = cap, rule = rule }
            y = y + GROUP_H
        end
        local b = clickable(f, NAV_W - 12, TAB_H, function() ns.settingsTab(t.id) end)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_X + 6, -y)
        local bg = S.fill(b, "BACKGROUND", 1, 0.82, 0, 0.16)          -- the open category's gold wash
        bg:SetAllPoints(b); bg:Hide()
        local hover = S.fill(b, "BACKGROUND", 1, 1, 1, 0.07)
        hover:SetAllPoints(b); hover:Hide()
        b:SetScript("OnEnter", function() hover:Show() end)
        b:SetScript("OnLeave", function() hover:Hide() end)
        local under = S.fill(b, "ARTWORK", 1, 0.82, 0, 1)
        under:SetWidth(3); under:SetHeight(TAB_H)
        under:SetPoint("LEFT", b, "LEFT", 0, 0)
        local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", b, "LEFT", 12, 0)
        text:SetWidth(NAV_W - 30); text:SetJustifyH("LEFT"); text:SetWordWrap(true)
        W.tabs[t.id] = { frame = b, text = text, under = under, bg = bg, hover = hover }
        y = y + TAB_STEP
    end
    -- Right: the open category's title and one-line summary, then its settings in a dark well.
    W.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    W.heading:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, -52)
    W.intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    W.intro:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, -76)
    W.intro:SetWidth(CONTENT); W.intro:SetWordWrap(true)
    W.well = well(f, LEFT - 10, TOP - 8, CONTENT + 20, VIEW_H + 12)

    W.rowScroll = CreateFrame("ScrollFrame", nil, f)
    W.rowScroll:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, -TOP)
    W.rowScroll:SetWidth(CONTENT); W.rowScroll:SetHeight(VIEW_H)
    W.rowScroll:EnableMouseWheel(true)
    W.rowScroll:SetScript("OnMouseWheel", function(_, delta) ns.settingsScroll(-delta * 64) end)
    W.rowBody = CreateFrame("Frame", nil, W.rowScroll)
    W.rowBody:SetWidth(CONTENT); W.rowBody:SetHeight(VIEW_H)
    W.rowScroll:SetScrollChild(W.rowBody)
    for n = 1, MIN_ROWS do buildRow(W.rowBody, n) end
    buildEditor(W.rowBody)
    W.scrollHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    W.scrollHint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", LEFT, 24)
    W.scrollUp = S.button(f, "Scroll up", 92, function() ns.settingsScroll(-VIEW_H * 0.75) end)
    W.scrollUp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -128, 16)
    W.scrollDown = S.button(f, "Scroll down", 92, function() ns.settingsScroll(VIEW_H * 0.75) end)
    W.scrollDown:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 16)
    local saved = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    saved:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NAV_X + 10, 18)
    saved:SetText(GREY .. "Changes save automatically.|r")
    saved:SetWidth(150); saved:SetWordWrap(true)
    W.savedNote = saved
    -- Keep this wider layout usable on short or narrow screens.
    if UIParent.GetWidth and UIParent.GetHeight then
        local scale = math.min(1, (UIParent:GetWidth() - 24) / WIDTH, (UIParent:GetHeight() - 48) / HEIGHT)
        if scale > 0 then f:SetScale(scale) end
    end
    f:SetScript("OnHide", function() if W.capturing then stopCapture() end end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestSharingSettings") end       -- Esc closes it
    f:Hide()
    return f
end

function ns.toggleSettings(show, tab)
    local f = build()
    if not f then return ns.print("this client does not allow the settings window (frame creation failed)") end
    if show == nil then show = not f:IsShown() end
    if tab then selectTab(tab) end
    if show then ns.refreshSettings(); f:Show() else f:Hide() end
end

function ns._settingsWindow() return W end              -- for the tests

-- An entry in the game's own options (Game Menu > Options > AddOns) that opens this window ---------------------
local function registerOptionsEntry()
    if ns.hooks and ns.hooks.optionsEntry then return end
    local ok, f = pcall(CreateFrame, "Frame", "QuestSharingOptionsEntry", UIParent)
    if not (ok and f) then return end
    f.name = "Quest Sharing"
    local text = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    text:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
    text:SetText("Quest Sharing")
    local open = S.button(f, "Open the Quest Sharing settings", 240, function() ns.toggleSettings(true) end)
    open:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -44)
    local hint = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -72)
    hint:SetText("or type /qs settings, or left-click the minimap button")
    ns.hooks = ns.hooks or {}
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local good, category = pcall(Settings.RegisterCanvasLayoutCategory, f, "Quest Sharing")
        if good and category then
            Settings.RegisterAddOnCategory(category)
            ns.hooks.optionsEntry = true
        end
    elseif InterfaceOptions_AddCategory then
        ns.hooks.optionsEntry = pcall(InterfaceOptions_AddCategory, f)
    end
end

ns.on("PLAYER_LOGIN", registerOptionsEntry)
ns.on("PLAYER_ENTERING_WORLD", registerOptionsEntry)
