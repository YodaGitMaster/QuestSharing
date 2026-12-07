-- Shared window, control and overlay artwork for Quest Sharing.
local ADDON, ns = ...
ns.inModule(nil)          -- core: always on (Modules.lua)

local S = {}
ns.style = S

S.GOLD, S.BLUE, S.GREY, S.GREEN, S.RED, S.WHITE = "|cffe7c694", "|cff87c7ed", "|cffb4aaa1", "|cff91d7ac", "|cffe99087", "|cfffff2e2"
S.palette = {
    ink = {0.034, 0.029, 0.026, 0.92},
    well = {0.054, 0.045, 0.041, 0.95},
    row = {0.13, 0.106, 0.092, 0.92},
    pressed = {0.32, 0.145, 0.133, 1},
    edge = {0.46, 0.385, 0.338, 0.8},
    highlight = {0.88, 0.69, 0.56, 0.15},
    selected = {0.66, 0.29, 0.25, 1},
}
S.WHITE8 = "Interface\\Buttons\\WHITE8X8"

-- the colours the game uses for each chat channel, so the ring tells you at a glance where a message goes
S.CHAT = {
    PARTY = { 0.67, 0.67, 1 }, INSTANCE_CHAT = { 1, 0.5, 0.1 }, RAID = { 1, 0.5, 0.1 },
    WHISPER = { 1, 0.5, 1 }, SAY = { 1, 1, 1 }, YELL = { 1, 0.25, 0.25 }, INVITE = { 1, 0.82, 0 }, EMOTE = { 1, 0.5, 0.25 },
}

function S.hex(r, g, b) return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)) end

function S.classHex(class)
    local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if not c then return S.WHITE end
    return S.hex(c.r or 1, c.g or 1, c.b or 1)
end

-- a flat coloured rectangle
function S.fill(frame, layer, r, g, b, a)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND")
    if t.SetColorTexture then t:SetColorTexture(r, g, b, a) else t:SetTexture(S.WHITE8); t:SetVertexColor(r, g, b, a) end
    return t
end

local GRAIN = "Interface\\AddOns\\QuestSharing\\ThemeGrain"
local EDGE = "Interface\\AddOns\\QuestSharing\\ThemeEdge"
local P = S.palette
local function grain(frame, layer, color)
    local texture = frame:CreateTexture(nil, layer)
    if not pcall(texture.SetTexture, texture, GRAIN, "REPEAT", "REPEAT") then texture:SetTexture(GRAIN) end
    if texture.SetHorizTile and texture.SetVertTile then
        texture:SetHorizTile(true)
        texture:SetVertTile(true)
    end
    texture:SetVertexColor(unpack(color))
    return texture
end

local function surface(frame, translucent)
    local r, g, b, a = unpack(P.ink)
    local base = S.fill(frame, "BACKGROUND", r, g, b, translucent and a or 1)
    local tile = grain(frame, "BACKGROUND", {0.18, 0.138, 0.115, 0.37})
    local inset = translucent and 5 or 0
    for _, region in ipairs({base, tile}) do
        region:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
        region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    end
    if base.SetDrawLayer then base:SetDrawLayer("BACKGROUND", -8); tile:SetDrawLayer("BACKGROUND", -7) end
    frame.stone = {base = base, tile = tile}
    return base
end

function S.rim(owner, anchor, color)
    anchor = anchor or owner
    local edges = {}
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = S.fill(owner, "BORDER", unpack(color or P.edge))
        if side == "TOP" or side == "BOTTOM" then
            edge:SetHeight(1)
            edge:SetPoint(side .. "LEFT", anchor, side .. "LEFT")
            edge:SetPoint(side .. "RIGHT", anchor, side .. "RIGHT")
        else
            edge:SetWidth(1)
            edge:SetPoint("TOP" .. side, anchor, "TOP" .. side)
            edge:SetPoint("BOTTOM" .. side, anchor, "BOTTOM" .. side)
        end
        edges[#edges + 1] = edge
    end
    return edges
end

function S.inset(frame)
    local base = S.fill(frame, "BACKGROUND", unpack(P.well))
    base:SetAllPoints(frame)
    S.rim(frame)
    return base
end

-- The strip's transparent side faces outward on each edge.
local WEATHERED_EDGES = {
    {"TOP",    0, 0, 0, 1, 1, 0, 1, 1},
    {"BOTTOM", 1, 1, 1, 0, 0, 1, 0, 0},
    {"LEFT",   1, 0, 0, 0, 1, 1, 0, 1},
    {"RIGHT",  0, 1, 1, 1, 0, 0, 1, 0},
}

local function weatheredRim(frame)
    for _, spec in ipairs(WEATHERED_EDGES) do
        local side = spec[1]
        local strip = frame:CreateTexture(nil, "BORDER")
        strip:SetTexture(EDGE)
        strip:SetTexCoord(unpack(spec, 2))
        if side == "TOP" or side == "BOTTOM" then
            strip:SetHeight(8)
            strip:SetPoint(side .. "LEFT", frame, side .. "LEFT", 2, 0)
            strip:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", -2, 0)
        else
            strip:SetWidth(8)
            strip:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -2)
            strip:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, 2)
        end
    end
end

function S.panel(frame, translucent)
    local base = surface(frame, translucent)
    if translucent then weatheredRim(frame) else S.rim(frame) end
    return base
end

function S.window(name, w, h, title, kind)
    local ok, f = pcall(CreateFrame, "Frame", name, UIParent)
    if not (ok and f) then return nil end
    f:SetWidth(w)
    f:SetHeight(h)
    S.panel(f, true)
    local hud = kind == "hud"
    f:SetFrameStrata(hud and "MEDIUM" or "DIALOG")
    if not hud then
        local rule = S.fill(f, "ARTWORK", unpack(P.edge))
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -42)
        rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -42)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", hud and "GameFontHighlight" or "GameFontHighlightLarge")
    if kind == "dialog" then
        f.title:SetPoint("TOP", f, "TOP", 0, -12)
    else
        f.title:SetPoint("TOPLEFT", f, "TOPLEFT", hud and 12 or 20, hud and -9 or -13)
    end
    f.title:SetText(title or "")
    f:SetMovable(true)
    f:EnableMouse(true)
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() if self.onMoved then self.onMoved(self) end end)
    return f
end

-- Add the shared artwork to an existing button, including secure spell controls.
function S.skinButton(b, text, floating)
    b.bg = S.fill(b, "BACKGROUND", 0.035, 0.029, 0.026, floating and 0.96 or 0)
    b.bg:SetAllPoints(b)
    if floating then S.rim(b) end
    b.pushedArt = S.fill(b, "BACKGROUND", 0.52, 0.35, 0.29, 0.21)
    b.pushedArt:SetAllPoints(b)
    b.pushedArt:Hide()
    b.highlightArt = S.fill(b, "HIGHLIGHT", unpack(P.highlight))
    b.highlightArt:SetHeight(1)
    b.highlightArt:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 6, 2)
    b.highlightArt:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 2)
    b:SetScript("OnMouseDown", function(self) if self.bg:IsShown() then self.pushedArt:Show() end end)
    b:SetScript("OnMouseUp", function(self) self.pushedArt:Hide() end)
    b.edge = S.fill(b, "BORDER", unpack(P.selected))
    b.edge:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 6, 2)
    b.edge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 2)
    b.edge:SetHeight(2)
    b.edge:Hide()
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER", b, "CENTER")
    function b:SetLabel(t) self.text = t; self.label:SetText(t) end
    b:SetLabel(text)
end

function S.selectButton(button, selected)
    button.edge:SetShown(selected)
end

function S.closeButton(parent, onClick, x, y)
    local b = S.button(parent, "×", 22, onClick)
    b:SetHeight(22)
    b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", x or -6, y or -7)
    b:RegisterForClicks("LeftButtonUp")
    return b
end

function S.button(parent, text, w, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w)
    b:SetHeight(20)
    S.skinButton(b, text)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, which) if onClick then onClick(self, which) end end)
    b:SetScript("OnEnter", function(self)
        self.label:SetText(S.WHITE .. tostring(self.text or "") .. "|r")
        if tip and GameTooltip then
            pcall(function()
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(tip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end)
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.label:SetText(self.text)
        if GameTooltip then pcall(function() GameTooltip:Hide() end) end
    end)
    return b
end

-- the game's check box picture (an empty box, and the tick on top of it when on)
function S.checkBox(parent)
    local box = parent:CreateTexture(nil, "ARTWORK")
    box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    box:SetVertexColor(0.66, 0.58, 0.51, 1)
    box:SetWidth(24)
    box:SetHeight(24)
    local tick = parent:CreateTexture(nil, "OVERLAY")
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tick:SetVertexColor(1, 0.89, 0.76, 1)
    tick:SetWidth(24)
    tick:SetHeight(24)
    tick:SetPoint("CENTER", box, "CENTER", 0, 0)
    return box, tick
end

-- a soft sound for good news (never in combat, never when switched off)
local SOUND_NAMES = { "MAP_PING", "IG_QUEST_LIST_SELECT", "TELL_MESSAGE" }
function ns.goodNews()
    if not (ns.db and ns.db.sound and PlaySound) then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    for _, n in ipairs(SOUND_NAMES) do
        local id = SOUNDKIT and SOUNDKIT[n]
        if id and pcall(PlaySound, id, "SFX") then return true end
    end
    return false
end
