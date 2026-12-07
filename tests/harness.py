"""A mock of the WoW API (modern and classic quest styles) plus a loader for the real addon files,
run in a Lua 5.1 interpreter (the same Lua version the game uses).   Needs:  pip install lupa"""
import pathlib
import re

from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON_DIR = ROOT / "QuestSharing"                 # the core addon


def toc_files(addon):
    """The .lua files an addon folder's .toc lists, in its order (exactly as the game reads it)."""
    return [line.strip() for line in (ROOT / addon / (addon + ".toc")).read_text().splitlines()
            if line.strip().endswith(".lua") and not line.startswith("#")]


def toc_deps(addon):
    m = re.search(r"^## (?:Dependencies|RequiredDeps):\s*(.+)$", (ROOT / addon / (addon + ".toc")).read_text(), re.M)
    return [d.strip() for d in m.group(1).split(",")] if m else []


# Every tool is its own addon: a QuestSharing_<Tool> folder with its own .toc that depends on the core.
TOOL_ADDONS = sorted((p.name for p in ROOT.glob("QuestSharing_*") if (p / (p.name + ".toc")).is_file()), key=str.lower)


def load_order(tools=None):
    """The game's order: dependencies first, otherwise the AddOns list's alphabetical order. tools = the tool addons
    turned on (None = all of them); the core always loads."""
    on = ["QuestSharing"] + [a for a in TOOL_ADDONS if tools is None or a in tools]
    done = []

    def visit(a):
        if a in done:
            return
        for d in toc_deps(a):
            assert d in on, "%s needs %s, which is not loaded" % (a, d)
            visit(d)
        done.append(a)
    for a in on:
        visit(a)
    return done


FILES = [f for a in load_order() for f in toc_files(a)]           # every shipped .lua file, in load order
SOURCE = {f: ROOT / a / f for a in load_order() for f in toc_files(a)}


def source(name):
    """The path of a shipped file by its name, whichever addon folder holds it (Bindings.xml and .toc too)."""
    if name in SOURCE:
        return SOURCE[name]
    for a in ["QuestSharing"] + TOOL_ADDONS:
        if (ROOT / a / name).exists():
            return ROOT / a / name
    raise FileNotFoundError(name)

MOCK = r'''
NOW = 1000
CALLS = {}
FRAMES, SENT, PRINTED, OPENED, PUSHED = {}, {}, {}, {}, {}
UNKNOWN_EVENTS = {}
SELECTED = 0
ON_QUEST = {}                  -- ON_QUEST["party1"][questID] = true
SHIFT, CTRL, ALT = false, false, false
GROUP = { members = {} }
INSTANCE_GROUP, RAID = false, false
ZONE = "Elwynn Forest"
QUESTS = {}

ERR_QUEST_PUSH_SUCCESS_S = "Sharing quest with %s."
ERR_QUEST_PUSH_ACCEPTED_S = "%s has accepted your quest."
ERR_QUEST_PUSH_DECLINED_S = "%s has declined your quest."
ERR_QUEST_PUSH_ONQUEST_S = "%s is already on that quest."
ERR_QUEST_PUSH_ALREADY_DONE_S = "%s has already completed that quest."
ERR_QUEST_PUSH_BUSY_S = "%s is busy."
ERR_QUEST_PUSH_LOG_FULL_S = "%s's quest log is full."
ERR_QUEST_PUSH_DEAD_S = "%s is dead."
ERR_QUEST_PUSH_TIMER_EXPIRED_S = "%s did not respond."
LE_PARTY_CATEGORY_INSTANCE = 2

UISpecialFrames = {}
OPTIONS_ADDED = {}
TOOLTIP = {}
GameTooltip = {
    HookScript = function(self, event, fn)
        self.posthooks = self.posthooks or {}
        self.posthooks[event] = self.posthooks[event] or {}
        table.insert(self.posthooks[event], fn)
    end,
    SetOwner = function(_, owner) TOOLTIP.owner, TOOLTIP.lines = owner, {} end,
    GetOwner = function() return TOOLTIP.owner end,
    SetText = function(_, t) TOOLTIP.text = t end,
    AddLine = function(_, t) TOOLTIP.lines = TOOLTIP.lines or {}; TOOLTIP.lines[#TOOLTIP.lines + 1] = t end,
    AddDoubleLine = function(_, a, b) TOOLTIP.lines = TOOLTIP.lines or {}; TOOLTIP.lines[#TOOLTIP.lines + 1] = a .. " " .. b end,
    Show = function() TOOLTIP.shown = true end,
    Hide = function() TOOLTIP.shown = false end,
}
CLASSES = {}
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PRIEST = { r = 1, g = 1, b = 1 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
SOUNDKIT, SOUNDS = { MAP_PING = 3175 }, {}
function PlaySound(id, channel) SOUNDS[#SOUNDS + 1] = id; return true end
CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, PRIEST = { 0.5, 0.75, 0.25, 0.5 } }
function UnitClass(unit)
    local n = UnitName(unit)
    local c = CLASSES[n] or "WARRIOR"
    return c, c
end
function GetTime() return NOW end

ADDON_SENT, PREFIXES = {}, {}

local function newObject()
    local o = { scripts = {}, events = {}, shown = true, text = "", point = { "CENTER", nil, "CENTER", 0, 0 } }
    function o:SetScript(n, fn) self.scripts[n] = fn end
    function o:RegisterEvent(e)
        if UNKNOWN_EVENTS[e] then error("unknown event " .. e) end
        self.events[e] = true
    end
    function o:Show() self.shown = true end
    function o:Hide() self.shown = false end
    function o:SetShown(v) self.shown = not not v end
    function o:IsShown() return self.shown end
    function o:IsVisible() return self.shown end
    function o:SetText(t) self.text = t; self.sets = (self.sets or 0) + 1 end
    function o:GetText() return self.text end
    function o:GetStringHeight()
        local text, width = tostring(self.text or ""), self.width or 300
        local charsPerLine = math.max(1, math.floor(width / 6))
        local lines = 0
        for line in (text .. "\n"):gmatch("(.-)\n") do
            lines = lines + (self.wordWrap and math.max(1, math.ceil(#line / charsPerLine)) or 1)
        end
        return lines * 12
    end
    function o:SetEnabled(v) self.enabled = v end
    function o:CreateFontString()
        local child = newObject(); child.parent, child.isFontString = self, true
        self.children = self.children or {}; self.children[#self.children + 1] = child
        return child
    end
    function o:CreateTexture()
        local child = newObject(); child.parent, child.isTexture = self, true
        self.children = self.children or {}; self.children[#self.children + 1] = child
        return child
    end
    function o:SetTexture(path) self.texture = path end
    -- Mirrors the client signatures: FontString flags are optional, EditBox flags are not (Nilable = false).
    function o:SetFont(file, size, flags)
        if self.kind == "EditBox" and flags == nil then error("Usage: EditBox:SetFont(fontFile, height, flags)") end
        self.font = { file, size, flags }
        return true
    end
    function o:SetTexCoord(...) self.coords = { ... } end
    function o:GetWidth() return self.width or 100 end
    function o:GetRight() return self.right or 1500 end
    function o:GetTop() return self.top or 700 end
    function o:GetHeight() return self.height or 20 end
    function o:SetPoint(p, rel, rp, x, y) self.point = { p, rel, rp, x or 0, y or 0 } end
    function o:GetPoint() return unpack(self.point) end
    function o:SetHeight(h) self.height = h end
    function o:SetWidth(w) self.width = w end
    function o:SetMinMaxValues(low, high) self.minimum,self.maximum=low,high end
    function o:SetValueStep(step) self.valueStep=step end
    function o:SetValue(value)
        local old=self.value; self.value=value
        if old~=value and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value) end
    end
    function o:GetValue() return self.value or 0 end
    function o:SetOrientation(direction) self.orientation=direction end
    function o:SetThumbTexture(texture) self.thumbTexture=texture end
    function o:SetObeyStepOnDrag(value) self.obeyStep=value end
    function o:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
    function o:SetAttribute(k, v) self.attrs = self.attrs or {}; self.attrs[k] = v end
    function o:GetAttribute(k) return self.attrs and self.attrs[k] end
    function o:HookScript(n, fn) self.posthooks = self.posthooks or {}; self.posthooks[n] = self.posthooks[n] or {}; table.insert(self.posthooks[n], fn) end
    function o:SetScale(v) self.scale = v end
    function o:GetScale() return self.scale or 1 end
    function o:SetParent(parent) self.parent = parent end
    function o:GetParent() return self.parent end
    function o:SetRotation(radians) self.rotation = radians end
    function o:CreateLine()
        local child = newObject(); child.parent, child.isLine = self, true
        self.children = self.children or {}; self.children[#self.children + 1] = child
        function child:SetThickness(n) self.thickness = n end
        function child:SetStartPoint(...) self.startPoint = { ... } end
        function child:SetEndPoint(...) self.endPoint = { ... } end
        return child
    end
    function o:EnableKeyboard(v) self.keyboard = v end
    function o:SetNormalTexture(t) self.normal = t end
    -- scroll frames: one child, a position and a range (tests set scrollRange)
    function o:SetScrollChild(c) self.scrollChild = c end
    function o:SetVerticalScroll(v) self.vscroll = v end
    function o:GetVerticalScroll() return self.vscroll or 0 end
    function o:GetVerticalScrollRange() return self.scrollRange or 0 end
    for _, name in ipairs({ "SetBackdrop", "SetBackdropColor", "SetFrameStrata", "EnableMouse",
                            "RegisterForDrag", "SetJustifyH", "StartMoving", "StopMovingOrSizing", "SetAllPoints",
                            "ClearAllPoints", "SetFontObject", "SetAutoFocus", "SetMaxLetters", "ClearFocus", "SetFocus",
                            "SetMultiLine", "HighlightText", "SetFrameLevel", "RegisterForClicks", "SetHighlightTexture",
                            "SetAlpha", "SetBlendMode", "SetColorTexture", "SetDesaturated", "SetNormalFontObject", "EnableMouseWheel", "SetClampedToScreen", "SetPushedTexture", "SetPropagateKeyboardInput", "SetTextInsets", "SetJustifyV",
                            }) do
        o[name] = function() end
    end
    function o:SetMovable(v) self.movable = v end
    function o:SetWordWrap(v) self.wordWrap = v end
    return o
end

function CreateFrame(kind, name, parent)
    local f = newObject()
    f.name, f.parent, f.kind = name, parent, kind
    if parent then parent.children = parent.children or {}; parent.children[#parent.children + 1] = f end
    if name then _G[name] = f end
    FRAMES[#FRAMES + 1] = f
    return f
end

UI_SCALE, CURSOR = 1, { x = 960, y = 540 }
Minimap = newObject()
function Minimap:GetWidth() return 140 end
function Minimap:GetCenter() return 800, 400 end
function Minimap:GetEffectiveScale() return UI_SCALE end
function date(fmt) return "12:34:56" end
function GetAddOnMetadata(addon, field) if field == "Version" then return ADDON_VERSION end end
ERROR_HANDLER = function(msg) ERROR_SEEN = msg end
function geterrorhandler() return ERROR_HANDLER end
function seterrorhandler(h) ERROR_HANDLER = h end
function RAISE(msg) return ERROR_HANDLER(msg) end
-- the game's debugstack(start, top, bottom): start 1 = the function calling it; one line per call, newest first
function debugstack(start, top)
    local tb = debug.traceback("", (start or 1) + 1)
    tb = string.gsub(string.gsub(tb, "^\n?stack traceback:\n", ""), "\t", "")
    local out = {}
    for line in string.gmatch(tb, "[^\n]+") do
        if top and top > 0 and #out >= top then break end
        out[#out + 1] = line
    end
    return table.concat(out, "\n") .. "\n"
end
INVITED, LEADER = {}, true
function InviteUnit(name) INVITED[#INVITED + 1] = name end
EMOTED = {}
-- like the game: an emote is answered with a line ("You dance."), unless EMOTE_SILENT[token] (it does nothing)
EMOTE_SILENT = {}
function DoEmote(token, target)
    EMOTED[#EMOTED + 1] = token
    if not EMOTE_SILENT[token] then FIRE("CHAT_MSG_TEXT_EMOTE", "You " .. string.lower(token) .. ".", "Me") end
end
function UnitIsGroupLeader(u) return LEADER end
function GetNumGroupMembers() return #GROUP.members > 0 and (#GROUP.members + 1) or 0 end
UIParent = newObject()
UIParent.width, UIParent.height = 1920, 1080
function UIParent:GetEffectiveScale() return UI_SCALE end
function GetCursorPosition() return CURSOR.x * UI_SCALE, CURSOR.y * UI_SCALE end
ChatFontNormal = {}

-- targets, sub-zone, key bindings
TARGET, SUBZONE = nil, ""
function UnitExists(u)
    if u == "questnpc" then return QUESTNPC ~= nil end
    if u == "mouseover" and HOVER_PLAYER then return true end          -- a player under the mouse
    if u == "softenemy" or u == "mouseover" then local a = (u == "softenemy") and SOFTENEMY or MOUSEOVER; return a ~= nil and CREATURES[a] ~= nil end
    if CREATURES and CREATURES[u] then return true end
    return u == "target" and TARGET ~= nil
end
function UnitIsPlayer(u)
    if u == "questnpc" then return QUESTNPC ~= nil and QUESTNPC.player == true end
    if u == "mouseover" and HOVER_PLAYER then return true end
    return u == "target" and TARGET ~= nil and TARGET.player == true
end
RAID_ICONS, IN_INSTANCE = {}, false
function SetRaidTarget(unit, i) RAID_ICONS[unit] = (i ~= 0) and i or nil end
function GetRaidTargetIndex(unit) return RAID_ICONS[unit] end
function IsInInstance() return IN_INSTANCE, IN_INSTANCE and "party" or "none" end
WAYPOINT = nil
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
-- where the player stands (0..1 on the zone map), nil inside a dungeon
POS, MAP_ID = { x = 0.423, y = 0.618 }, 1429
C_Map = { GetBestMapForUnit = function() return MAP_ID end,
          GetPlayerMapPosition = function() if POS then return { x = POS.x, y = POS.y } end end,
          SetUserWaypoint = function(p) WAYPOINT = p end }
function UnitIsUnit(a, b) return a == b end
function GetSubZoneText() return SUBZONE end
BINDINGS, SAVED_BINDINGS = {}, 0
function SetBinding(key, action)
    if action == nil then BINDINGS[key] = nil; return true end
    if string.find(key, "[^%w%-]") then return false end
    BINDINGS[key] = action
    return true
end
function GetBindingAction(key) return BINDINGS[key] or "" end
function GetBindingKey(action)
    local keys = {}
    for k, a in pairs(BINDINGS) do if a == action then keys[#keys + 1] = k end end
    table.sort(keys)
    return unpack(keys)
end
function SaveBindings() SAVED_BINDINGS = SAVED_BINDINGS + 1 end
function GetCurrentBindingSet() return 1 end

function FIRE(event, ...)
    for _, f in ipairs(FRAMES) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

function ADVANCE(seconds)
    for _ = 1, math.floor(seconds * 10 + 0.5) do
        NOW = NOW + 0.1
        for _, f in ipairs(FRAMES) do
            if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.1) end
        end
    end
end

function hooksecurefunc(a, b, c)
    local tbl, name, fn
    if type(a) == "string" then tbl, name, fn = _G, a, b else tbl, name, fn = a, b, c end
    local orig = tbl[name]
    assert(orig, "cannot hook missing function " .. tostring(name))
    tbl[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end

function SendChatMessage(msg, channel, lang, target) SENT[#SENT + 1] = { msg = msg, channel = channel, target = target } end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) PRINTED[#PRINTED + 1] = m end }
function ChatFrame_OpenChat(text)
    OPENED[#OPENED + 1] = text
    -- like the game: the box opens, a "/p " in front switches it to party chat and is not part of the text
    local chan, rest = string.match(text, "^(/%a+) (.*)$")
    EDITBOX.text = rest or text
    EDITBOX.chat = chan or "/s"
    ACTIVE_BOX = EDITBOX
end
SlashCmdList = {}
function IsShiftKeyDown() return SHIFT end
function IsControlKeyDown() return CTRL end
function IsAltKeyDown() return ALT end
function GetBuildInfo() return "1.60.1", "70862", "Nov 6 2026", 16001 end

function IsInGroup(cat) if cat == 2 then return INSTANCE_GROUP end return #GROUP.members > 0 end
function IsInRaid() return RAID end
function GetNumSubgroupMembers() return #GROUP.members end
REALMS = {}
function UnitName(unit)
    local i = tonumber(string.match(unit, "^party(%d)$") or "")
    if i then return GROUP.members[i], REALMS[GROUP.members[i]] end
    if unit == "player" then return "Me" end
    if unit == "target" and TARGET then return TARGET.name end
    if unit == "questnpc" and QUESTNPC then return QUESTNPC.name end
    if unit == "mouseover" and HOVER_PLAYER then return HOVER_PLAYER.name, HOVER_PLAYER.realm end
    if unit == "softenemy" and SOFTENEMY then unit = SOFTENEMY elseif unit == "mouseover" and MOUSEOVER then unit = MOUSEOVER end
    if CREATURES and CREATURES[unit] then return CREATURES[unit].name end
end
-- players: the other faction (hostile = true) is not a friend; party members are in the party
function UnitIsFriend(a, u)
    if u == "target" then return TARGET ~= nil and not TARGET.hostile end
    if u == "mouseover" and HOVER_PLAYER then return not HOVER_PLAYER.hostile end
    return true
end
function UnitInParty(u)
    local n = UnitName(u)
    for _, m in ipairs(GROUP.members) do if m == n then return true end end
    return false
end
function UnitInRaid(u) return nil end
function GetRealZoneText() return ZONE end

-- chat edit box for the shift-click link hook
EDITBOX = { text = "" }
function EDITBOX:Insert(t) self.text = self.text .. t end
function EDITBOX:SetText(t) self.text = t end
function EDITBOX:GetText() return self.text end
function CLOSE_CHAT() ACTIVE_BOX = nil; EDITBOX.text = "" end
ACTIVE_BOX = nil
function ChatEdit_GetActiveWindow() return ACTIVE_BOX end
function ChatEdit_InsertLink(text) if ACTIVE_BOX then ACTIVE_BOX:Insert(text) end return true end

function BYID(id) for _, q in ipairs(QUESTS) do if q.id == id then return q end end end
function SET_PARTY(list) GROUP.members = list end
function LINK(q) return "|cffffff00|Hquest:" .. q.id .. ":" .. (q.level or 1) .. "|h[" .. q.title .. "]|h|r" end

function DEFAULT_QUESTS()
    QUESTS = {
        { header = "Elwynn Forest" },
        { id = 100, title = "Wolves Among Us", level = 3, objectives = {
            { text = "Wolf slain: 3/8", finished = false, numFulfilled = 3, numRequired = 8, type = "monster" },
            { text = "Wolf Pelt: 0/4", finished = false, numFulfilled = 0, numRequired = 4, type = "item" } } },
        { id = 101, title = "Report to Goldshire", level = 2, complete = true, objectives = {
            { text = "Speak with Marshal Dughan", finished = true } } },
        { id = 102, title = "A Personal Quest", level = 2, pushable = false, objectives = {} },
        { header = "Westfall" },
        { id = 200, title = "The Defias Brotherhood", level = 10, objectives = {
            { text = "Defias Thief slain: 1/5", finished = false, numFulfilled = 1, numRequired = 5 } } },
    }
end

function MODERN_API()
    C_QuestLog = {
        GetNumQuestLogEntries = function() return #QUESTS end,
        GetInfo = function(i)
            CALLS.GetInfo = (CALLS.GetInfo or 0) + 1
            local q = QUESTS[i]
            if not q then return nil end
            if q.header then return { title = q.header, isHeader = true } end
            return { title = q.title, questID = q.id, level = q.level, isHeader = false, isHidden = q.hidden or false }
        end,
        IsComplete = function(id) local q = BYID(id); return q and q.complete or false end,
        GetQuestObjectives = function(id) local q = BYID(id); return q and q.objectives or {} end,
        IsPushableQuest = function(id) local q = BYID(id); return q ~= nil and q.pushable ~= false end,
        SetSelectedQuest = function(id) SELECTED = id end,
        GetSelectedQuest = function() return SELECTED end,
        IsUnitOnQuest = function(unit, id) return (ON_QUEST[unit] and ON_QUEST[unit][id]) and true or false end,
    }
    function QuestLogPushQuest() PUSHED[#PUSHED + 1] = SELECTED end
    function GetQuestLink(id) return LINK(BYID(id)) end
    Settings = {
        RegisterCanvasLayoutCategory = function(f, name) return { frame = f, name = name } end,
        RegisterAddOnCategory = function(cat) OPTIONS_ADDED[#OPTIONS_ADDED + 1] = cat end,
    }
    C_ChatInfo = {
        RegisterAddonMessagePrefix = function(p) PREFIXES[p] = true; return true end,
        SendAddonMessage = function(prefix, text, channel) ADDON_SENT[#ADDON_SENT + 1] = { prefix = prefix, text = text, channel = channel } end,
    }
end

-- The quest tracker and quest distances -------------------------------------------------------------------
IN_COMBAT, IN_INSTANCE = false, false
WATCHED, WATCH_LOG, DIST, OFF_CONTINENT, DISTANCE_CALLS = {}, {}, {}, {}, 0
function InCombatLockdown() return IN_COMBAT end
function IsInInstance() return IN_INSTANCE, "party" end

function TRACKER_MODERN()
    Constants = { QuestWatchConsts = { MAX_QUEST_WATCHES = 25 } }
    C_QuestLog.GetQuestWatchType = function(id) return WATCHED[id] and 0 or nil end
    C_QuestLog.AddQuestWatch = function(id) WATCHED[id] = true; WATCH_LOG[#WATCH_LOG + 1] = "+" .. id end
    C_QuestLog.RemoveQuestWatch = function(id) WATCHED[id] = nil; WATCH_LOG[#WATCH_LOG + 1] = "-" .. id end
    C_QuestLog.GetDistanceSqToQuest = function(id)
        DISTANCE_CALLS = DISTANCE_CALLS + 1
        local d = DIST[id]
        if d == nil then return nil end
        return d, not OFF_CONTINENT[id]
    end
end

function TRACKER_CLASSIC()                       -- no distance information on this client
    MAX_WATCHABLE_QUESTS = 5
    function IsQuestWatched(i) return WATCHED[QUESTS[i].id] and true or false end
    function AddQuestWatch(i) WATCHED[QUESTS[i].id] = true; WATCH_LOG[#WATCH_LOG + 1] = "+" .. QUESTS[i].id end
    function RemoveQuestWatch(i) WATCHED[QUESTS[i].id] = nil; WATCH_LOG[#WATCH_LOG + 1] = "-" .. QUESTS[i].id end
end

-- The friends list ----------------------------------------------------------------------------------------
FRIENDS, IGNORED, FRIEND_CALLS, FRIEND_OVERRIDE, FRIEND_EXTRA = {}, {}, {}, {}, 0
FRIEND_REPLY = "auto"              -- "auto": the game answers at once, "hold": the test sends the answers
MAX_FRIENDS = 100
ERR_FRIEND_ADDED_S = "%s added to friends."
ERR_FRIEND_ALREADY_S = "%s is already your friend."
ERR_FRIEND_NOT_FOUND = "Player not found."
ERR_FRIEND_LIST_FULL = "Your friends list is full."
ERR_FRIEND_SELF = "You cannot add yourself as a friend."
ERR_FRIEND_WRONG_FACTION = "You cannot add players from the opposing faction."
ERR_FRIEND_ERROR = "Unknown friend response from server."
ERR_FRIEND_ONLINE_SS = "|Hplayer:%s|h[%s]|h has come online."

local function shortname(n) return string.lower(string.match(n, "^([^-]+)")) end
function FRIEND_COUNT() local n = FRIEND_EXTRA; for _ in pairs(FRIENDS) do n = n + 1 end return n end

local function doAddFriend(name, note)
    FRIEND_CALLS[#FRIEND_CALLS + 1] = { name = name, note = note, at = NOW }
    if FRIEND_REPLY == "hold" then return end
    local k, ov = shortname(name), FRIEND_OVERRIDE[shortname(name)]
    local function say(t) FIRE("CHAT_MSG_SYSTEM", t) end
    if ov == "notfound" then say(ERR_FRIEND_NOT_FOUND)
    elseif ov == "faction" then say(ERR_FRIEND_WRONG_FACTION)
    elseif FRIEND_COUNT() >= MAX_FRIENDS then say(ERR_FRIEND_LIST_FULL)
    elseif FRIENDS[k] then say(string.format(ERR_FRIEND_ALREADY_S, name))
    else FRIENDS[k] = true; say(string.format(ERR_FRIEND_ADDED_S, name)) end
end

function FRIENDS_MODERN()
    C_FriendList = {
        AddFriend = doAddFriend,
        GetNumFriends = FRIEND_COUNT,
        GetFriendInfo = function(name) if FRIENDS[shortname(name)] then return { name = name } end end,
        IsIgnored = function(name) return IGNORED[shortname(name)] and true or false end,
    }
end

function FRIENDS_CLASSIC()                       -- the classic list is read by position, not by name
    AddFriend = doAddFriend
    GetNumFriends = FRIEND_COUNT
    function GetFriendInfo(i)
        local names = {}
        for k in pairs(FRIENDS) do names[#names + 1] = k end
        table.sort(names)
        return names[i]
    end
    IsIgnored = function(name) return IGNORED[shortname(name)] and true or false end
end

-- Nameplates, the game's highlighted quest, game settings (CVars) ---------------------------------------------------
PLATES, RELATED, SUPER, SUPER_LOG, RELATED_ERROR = {}, {}, 0, {}, false
CVARS, CVAR_LOG = { nameplateShowEnemies = "1", SoftTargetIconGameObject = "0" }, {}

function HIGHLIGHT_MODERN()
    C_NamePlate = {
        GetNamePlateForUnit = function(unit) return PLATES[unit] end,
        GetNamePlates = function()
            local t = {}
            for _, p in pairs(PLATES) do t[#t + 1] = p end
            table.sort(t, function(a, b) return a.unitToken < b.unitToken end)
            return t
        end,
    }
    C_QuestLog.UnitIsRelatedToActiveQuest = function(unit)
        if RELATED_ERROR then error("attempt to compare a secret value") end
        if unit == "softenemy" then unit = SOFTENEMY or "" elseif unit == "mouseover" then unit = MOUSEOVER or "" end
        if unit == "target" then return TARGET ~= nil and TARGET.related == true end
        return RELATED[unit] == true
    end
    C_Ping = { IsPingSystemEnabled = function() return PING_ENABLED ~= false end }
    C_SuperTrack = {
        GetSuperTrackedQuestID = function() return SUPER end,
        SetSuperTrackedQuestID = function(id) SUPER = id; SUPER_LOG[#SUPER_LOG + 1] = id end,
    }
    C_CVar = {
        GetCVar = function(n) return CVARS[n] end,
        SetCVar = function(n, v) CVARS[n] = v; CVAR_LOG[#CVAR_LOG + 1] = n .. "=" .. v end,
    }
end

-- Bags and items: BAGS[bag][slot] = { id, questID, isQuestItem }; ITEMS[id] = { name, spell, icon, count }
BAGS, ITEMS, SPECIAL, ITEM_IN_RANGE, USED = {}, {}, {}, true, {}
C_Container = {
    GetContainerNumSlots = function(bag) return BAGS[bag] and #BAGS[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot) local it = BAGS[bag] and BAGS[bag][slot]; return it and { itemID = it.id } end,
    GetContainerItemQuestInfo = function(bag, slot)
        local it = BAGS[bag] and BAGS[bag][slot]
        return it and { isQuestItem = it.isQuestItem or false, questID = it.questID, isActive = it.questID ~= nil } or {}
    end,
    GetItemCooldown = function(id) return 0, 0, 1 end,
}
function GetItemSpell(id) local it = ITEMS[id]; return it and it.spell end
function GetItemIcon(id) local it = ITEMS[id]; return it and it.icon end
function GetItemCount(id) local it = ITEMS[id]; return it and (it.count or 1) or 0 end
function GetItemInfo(id) local it = ITEMS[id]; return it and it.name end
function IsItemInRange(id, unit) return ITEM_IN_RANGE end
function GetQuestLogSpecialItemInfo(index) local id = SPECIAL[index]; if id then return "|Hitem:" .. id .. "|h[x]|h", "icon", 1, false end end

-- The ping system: secure buttons, their wrapped snippets, click bindings, pings
PINGS, SOFTINTERACT = {}, nil
function SecureHandlerWrapScript(frame, script, header, pre) frame.wrapped = frame.wrapped or {}; frame.wrapped[script] = pre end
function SetBindingClick(key, button, mouse) BINDINGS[key] = "CLICK " .. button .. ":" .. (mouse or "LeftButton"); return true end
local function optionParse(spec)
    if spec == "[@target,harm,nodead] alive; free" then
        return (TARGET and TARGET.hostile and not TARGET.dead) and "alive" or "free"
    end
end
-- a click on a secure button, the way the game does it: the wrapped snippet first (it may say no), then the macro
function SECURE_CLICK(b, down)
    local pre = b.wrapped and b.wrapped.OnClick
    local allowed = true
    if pre then
        local fn = assert(loadstring("local self, button, down = ...\n" .. pre))
        setfenv(fn, { SecureCmdOptionParse = optionParse, IsShiftKeyDown = function() return SHIFT end })
        allowed = fn(b, "LeftButton", down) ~= false
    end
    if allowed and not down and b:GetAttribute("type") == "macro" then
        for line in string.gmatch(b:GetAttribute("macrotext") or "", "[^\n]+") do
            local name = string.match(line, "^/targetexact (.+)$")
            if name then TARGET = { name = name, player = false, hostile = true, dead = false } end
            if line == "/ping [@target] attack" and TARGET then PINGS[#PINGS + 1] = "attack:" .. TARGET.name end
            if line == "/ping [@softinteract,exists]" and SOFTINTERACT then PINGS[#PINGS + 1] = "look:" .. SOFTINTERACT end
        end
    end
    for _, fn in ipairs((b.posthooks or {}).OnClick or {}) do fn(b, "LeftButton", down) end
    return allowed
end
function PRESS(b) SECURE_CLICK(b, true); SECURE_CLICK(b, false) end
-- creatures on nameplates: a name, hostile, alive or dead, how far from the middle of the screen
CREATURES = {}
-- "softenemy" (what the game soft-targets in front of you) and "mouseover" point at one of the creatures
SOFTENEMY, MOUSEOVER = nil, nil
local function alias(u) if u == "softenemy" then return SOFTENEMY elseif u == "mouseover" then return MOUSEOVER end return u end
function UnitCanAttack(a, u)
    if u == "target" then return TARGET ~= nil and TARGET.hostile == true end
    u = alias(u)
    return u ~= nil and CREATURES[u] ~= nil and CREATURES[u].dead ~= nil
end
function UnitIsDead(u)
    if u == "target" then return TARGET ~= nil and TARGET.dead == true end
    u = alias(u)
    return u ~= nil and CREATURES[u] ~= nil and CREATURES[u].dead == true
end
function CheckInteractDistance(u, i) u = alias(u); return u ~= nil and CREATURES[u] ~= nil and CREATURES[u].near == true end
function ADD_CREATURE(unit, name, related, x, y, near)
    local p = ADD_PLATE(unit, related)
    CREATURES[unit] = { name = name, dead = false, near = near }
    p.GetCenter = function() return x or 960, y or 540 end
    return p
end

function HIGHLIGHT_CLASSIC()                      -- no nameplate / super-track API on this client, but CVars exist
    function GetCVar(n) return CVARS[n] end
    function SetCVar(n, v) CVARS[n] = v; CVAR_LOG[#CVAR_LOG + 1] = n .. "=" .. v end
end

function ADD_PLATE(unit, related)
    local p = newObject()
    p.unitToken, p.UnitFrame = unit, newObject()
    PLATES[unit] = p
    RELATED[unit] = related
    FIRE("NAME_PLATE_UNIT_ADDED", unit)
    return p
end

function REMOVE_PLATE(unit)
    FIRE("NAME_PLATE_UNIT_REMOVED", unit)
    PLATES[unit] = nil
end

function CLASSIC_API()
    function GetNumQuestLogEntries() return #QUESTS end
    function GetQuestLogTitle(i)
        CALLS.GetInfo = (CALLS.GetInfo or 0) + 1
        local q = QUESTS[i]
        if not q then return nil end
        if q.header then return q.header, 0, nil, true, false, nil, nil, nil end
        return q.title, q.level, nil, false, false, q.complete and 1 or nil, nil, q.id
    end
    function GetNumQuestLeaderBoards(i) return #(QUESTS[i].objectives or {}) end
    function GetQuestLogLeaderBoard(j, i) local o = QUESTS[i].objectives[j]; return o.text, o.type or "monster", o.finished end
    function SelectQuestLogEntry(i) SELECTED = i end
    function GetQuestLogSelection() return SELECTED end
    function GetQuestLogPushable() local q = QUESTS[SELECTED]; return q ~= nil and q.pushable ~= false end
    function IsUnitOnQuest(index, unit)
        local q = QUESTS[index]
        return (q and ON_QUEST[unit] and ON_QUEST[unit][q.id]) and 1 or nil
    end
    function QuestLogPushQuest() PUSHED[#PUSHED + 1] = QUESTS[SELECTED].id end
    function GetQuestLink(i) return LINK(QUESTS[i]) end
    function InterfaceOptions_AddCategory(f) OPTIONS_ADDED[#OPTIONS_ADDED + 1] = f end
    function RegisterAddonMessagePrefix(p) PREFIXES[p] = true end                 -- returns nothing, like the old API
    function SendAddonMessage(prefix, text, channel) ADDON_SENT[#ADDON_SENT + 1] = { prefix = prefix, text = text, channel = channel } end
end

-- Fake quest logs, shaped like the real ones ---------------------------------------------------------------
function CLASSIC_QUESTLOG(slots)
    QUESTS_DISPLAYED = slots or 6
    QuestLogFrame = newObject()
    for i = 1, QUESTS_DISPLAYED do
        local b = newObject()
        b.id = i
        function b:GetID() return self.id end
        _G["QuestLogTitle" .. i] = b
    end
    function QuestLog_Update()                       -- what Blizzard's function does: titles from the log
        for i = 1, QUESTS_DISPLAYED do
            local b, q = _G["QuestLogTitle" .. i], QUESTS[i]
            if q then
                b.shown, b.isHeader, b.id = true, q.header ~= nil, i
                b:SetText(" " .. (q.header or q.title))
            else b.shown = false end
        end
    end
end

function MODERN_QUESTLOG()
    QuestScrollFrame = { titleFramePool = { active = {} } }
    function QuestScrollFrame.titleFramePool:EnumerateActive() return pairs(self.active) end
    function QuestLogQuests_Update()
        local pool = QuestScrollFrame.titleFramePool
        pool.active = {}
        for _, q in ipairs(QUESTS) do
            if q.id then
                local b = { questID = q.id, Text = newObject() }
                b.Text:SetText(q.title)
                pool.active[b] = true
            end
        end
    end
end
'''


# For tests about the sharing mechanics, which need two quests still in progress: quest 101 is finished by default
# (and finished quests are never shared, announced or listed), so these tests make it unfinished first.
OPEN_101 = "local q = BYID(101); q.complete = false; q.objectives[1].finished = false\n"


# the addon's version, from its .toc (so a new version needs no test changes)
VERSION = re.search(r"^## Version:\s*(\S+)", (ADDON_DIR / "QuestSharing.toc").read_text(), re.M).group(1)


class Game:
    """One Lua world with the mock API and the real addon loaded into it."""

    def __init__(self, style="modern", pre="", fresh=False, tools=None):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute('ADDON_VERSION = "%s"' % VERSION)
        self.lua.execute(MOCK)
        self.lua.execute("DEFAULT_QUESTS()")
        self.lua.execute("MODERN_API()" if style == "modern" else "CLASSIC_API()")
        self.lua.execute("TRACKER_MODERN()" if style == "modern" else "TRACKER_CLASSIC()")
        self.lua.execute("FRIENDS_MODERN()" if style == "modern" else "FRIENDS_CLASSIC()")
        self.lua.execute("HIGHLIGHT_MODERN()" if style == "modern" else "HIGHLIGHT_CLASSIC()")
        if pre:
            self.lua.execute(pre)
        self.style, self.fresh = style, fresh
        self.load(tools)

    def load(self, tools=None):
        """Loads the core and the tool addons (tools = folder names, None = all) as the game does: each addon's
        files get its folder name and that addon's own private table (the tools reach the core through QuestSharingNS)."""
        self.lua.execute("NS = {}")
        self.loaded_addons = []
        for addon in load_order(tools):
            self.load_addon(addon)
        self.lua.execute("NS.pick = function(list) return list[1] end")        # no randomness in tests

    def load_addon(self, addon):
        loader = self.lua.eval("function(addon, name, code, private) local f = assert(loadstring(code, name)); "
                               "f(addon, private) end")
        private = self.lua.eval("NS") if addon == "QuestSharing" else self.lua.table()
        for name in toc_files(addon):
            loader(addon, name, (ROOT / addon / name).read_text(), private)
        self.loaded_addons.append(addon)

    # -- helpers -----------------------------------------------------------------------------
    def run(self, code):
        return self.lua.execute(code)

    def eval(self, code):
        return self.lua.eval(code)

    def fire(self, event, *args):
        self.lua.eval("FIRE")(event, *args)

    def advance(self, seconds):
        self.lua.eval("ADVANCE")(seconds)

    def sent(self):
        return [(m["msg"], m["channel"]) for m in self.lua.eval("SENT").values()]

    def printed(self):
        return list(self.lua.eval("PRINTED").values())

    def opened(self):
        return list(self.lua.eval("OPENED").values())

    def pushed(self):
        return list(self.lua.eval("PUSHED").values())

    def watched(self):
        return sorted(int(k) for k in self.lua.eval("WATCHED").keys())

    def watch_log(self):
        return list(self.lua.eval("WATCH_LOG").values())

    def plate(self, unit):
        return self.lua.eval("PLATES")[unit]

    def super_log(self):
        return list(self.lua.eval("SUPER_LOG").values())

    def invited(self):
        return list(self.lua.eval("INVITED").values())

    def cursor(self, x, y):
        self.run(f"CURSOR.x, CURSOR.y = {x}, {y}")

    def wheel(self):
        return self.eval("NS._quickWheel()")

    def friends(self):
        return sorted(self.lua.eval("(function() local t = {} for k in pairs(FRIENDS) do t[#t+1] = k end return t end)()").values())

    def friend_calls(self):
        return [(c["name"], c["note"], c["at"]) for c in self.lua.eval("FRIEND_CALLS").values()]

    def set_dist(self, **kw):
        """set_dist(q100=400, q101=900): squared distances in yards; None removes the entry."""
        self.run("DIST = {%s}" % ", ".join(f"[{k[1:]}] = {v}" for k, v in kw.items()))

    def peer(self, sender, text, prefix="QSHARE", channel="PARTY"):
        """Another player's Quest Sharing addon sends us a message."""
        self.fire("CHAT_MSG_ADDON", prefix, text, channel, sender)

    def addon_sent(self):
        return [m["text"] for m in self.lua.eval("ADDON_SENT").values()]

    def slash(self, text):
        self.lua.eval('function(t) SlashCmdList["QUESTSHARING"](t) end')(text)

    def start(self):
        """World entered, not grouped yet. Unless fresh=True the saved settings start with the tracker and the
        panel off, as in the first versions, so the older tests keep testing what they were written for."""
        if not self.fresh:
            self.run('QuestSharingDB = { near = false, panel = false, dbVersion = 3, welcomed = "%s", chat = true, announce = true, pickup = true, mode = "send" }' % VERSION)
        self.fire("ADDON_LOADED", "QuestSharing")
        self.fire("PLAYER_ENTERING_WORLD")

    def join_party(self, names):
        self.run("SET_PARTY({%s})" % ", ".join('"%s"' % n for n in names))
        self.fire("GROUP_ROSTER_UPDATE")

    def leave_party(self):
        self.run("SET_PARTY({})")
        self.fire("GROUP_ROSTER_UPDATE")

    def reply(self, text):
        self.fire("CHAT_MSG_SYSTEM", text)
