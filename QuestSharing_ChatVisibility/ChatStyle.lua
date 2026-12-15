-- Keep the native message frame, tab and editor in charge of all interaction.
local ns = QuestSharingNS
ns.inModule("chatVisibility")
local S, chat = ns.style, ns.chatVisibility
local panels, originals = {}, {}
local historyArt = {"Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture",
    "BottomRightTexture", "LeftTexture", "RightTexture", "TopTexture", "BottomTexture"}
local tabArt = {"Left", "Middle", "Right", "SelectedLeft", "SelectedMiddle", "SelectedRight",
    "ActiveLeft", "ActiveMiddle", "ActiveRight"}
local inputArt = {"Left", "Mid", "Right"}

local function backdrop(owner, name, parts, x, y)
    if not owner then return end
    -- Blizzard animates the alpha of these regions on hover. Leave that state intact.
    for _, suffix in ipairs(parts) do
        -- Newer chat tabs expose their artwork as parent keys instead of global names.
        local region = (parts == tabArt and owner[suffix]) or _G[name .. suffix]
        if region and region.GetTexture and not originals[region] then
            local file = region:GetTexture()
            if file and not (region.GetAtlas and region:GetAtlas()) then
                originals[region] = file
                region:SetTexture(nil)
            end
        end
    end
    local panel = panels[owner]
    if not panel then
        panel = CreateFrame("Frame", nil, owner)
        panels[owner] = panel
        panel:EnableMouse(false)
        panel:SetPoint("TOPLEFT", owner, "TOPLEFT", -x, y)
        panel:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", x, -y)
        if parts == historyArt then
            S.panel(panel, true)
            panel:SetAlpha(0.76)
        elseif parts == inputArt then
            S.inset(panel)
        end
    end
    if owner.GetFrameLevel then panel:SetFrameLevel(math.max(0, owner:GetFrameLevel() - 1)) end
    panel:Show()
    return panel
end

local function styleTab(frame, tab, name)
    local panel = backdrop(tab, name, tabArt, -2, -4)
    if not panel or panel.edge then return end
    local edge = S.fill(panel, "BORDER", unpack(S.palette.selected))
    panel.edge = edge
    edge:SetHeight(2)
    edge:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 5, 1)
    edge:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -5, 1)
    edge:SetShown(frame:IsShown())
    frame:HookScript("OnShow", function() edge:Show() end)
    frame:HookScript("OnHide", function() edge:Hide() end)
end

local function styleInput(box, name)
    local panel = backdrop(box, name, inputArt, 0, -2)
    if not panel or panel.marker then return end
    local marker = S.fill(panel, "BORDER", 1, 1, 1, 1)
    panel.marker = marker
    marker:SetWidth(3)
    marker:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -5)
    marker:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 4, 5)
    local function tint()
        local kind = box:GetAttribute("chatType")
        local key = kind
        if kind == "CHANNEL" then key = kind .. (box:GetAttribute("channelTarget") or "") end
        local color = ChatTypeInfo and ChatTypeInfo[key]
        if color then marker:SetVertexColor(color.r, color.g, color.b)
        else marker:SetVertexColor(unpack(S.CHAT[kind] or S.palette.edge)) end
    end
    box:HookScript("OnAttributeChanged", function(_, key)
        key = string.lower(key)
        if key == "chattype" or key == "channeltarget" then tint() end
    end)
    box:HookScript("OnShow", tint)
    tint()
end

function chat.syncStyle()
    if not ns.db.enabled then
        for _, panel in pairs(panels) do panel:Hide() end
        for region, file in pairs(originals) do
            if not region:GetTexture() then region:SetTexture(file) end
        end
        originals = {}
        return
    end
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local name = "ChatFrame" .. i
        local frame = _G[name]
        if frame then
            backdrop(frame, name, historyArt, 7, 6)
            styleTab(frame, _G[name .. "Tab"], name .. "Tab")
            styleInput(frame.editBox or _G[name .. "EditBox"], name .. "EditBox")
        end
    end
end
