local _, addon = ...
local ns = QuestSharingNS
ns.inModule("actionBars")

local HUD = {}
addon.playerHUD = HUD

local artwork = "Interface\\AddOns\\QuestSharing_ActionBars\\Orb"
local size, spacing = 72, 8
local health, power
local active, unsupported

local function createOrb(name, parent)
    local orb = CreateFrame("StatusBar", name, parent)
    orb:Hide()
    if not orb.CreateMaskTexture or not orb.SetOrientation then return end
    orb:SetWidth(size)
    orb:SetHeight(size)
    orb:SetStatusBarTexture(artwork .. "Liquid.tga")
    local fill = orb:GetStatusBarTexture()
    if not fill or not fill.AddMaskTexture then return end
    orb:SetOrientation("VERTICAL")

    local mask = orb:CreateMaskTexture()
    mask:SetTexture(artwork .. "Mask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints()

    local well = orb:CreateTexture(nil, "BACKGROUND")
    well:SetColorTexture(0.045, 0.042, 0.052, 0.92)
    well:SetAllPoints()
    well:AddMaskTexture(mask)
    fill:AddMaskTexture(mask)

    local glass = orb:CreateTexture(nil, "OVERLAY")
    glass:SetTexture(artwork .. "Glass.tga")
    glass:SetAllPoints()
    return orb
end

local function setValues(orb, maximum, current)
    if type(maximum) ~= "number" or type(current) ~= "number" then return end
    -- The client can draw secret unit values directly in a status bar.
    if (not issecretvalue or not issecretvalue(maximum)) and maximum <= 0 then
        maximum = 1
    end
    orb:SetMinMaxValues(0, maximum)
    orb:SetValue(current)
end

local function updateHealth()
    if active then setValues(health, UnitHealthMax("player"), UnitHealth("player")) end
end

local function updatePower()
    if active then setValues(power, UnitPowerMax("player"), UnitPower("player")) end
end

local function updatePowerType()
    if not active then return end
    local _, token = UnitPowerType("player")
    if issecretvalue and issecretvalue(token) then token = nil end
    local color = token ~= "MANA" and PowerBarColor and PowerBarColor[token]
    if color then
        power:SetStatusBarColor(color.r, color.g, color.b)
    else
        power:SetStatusBarColor(0.17, 0.49, 1)
    end
    updatePower()
end

function HUD.layout(parent, mainBar)
    if unsupported or not (UnitHealth and UnitHealthMax and UnitPower and UnitPowerMax and UnitPowerType) then return end
    if not health then
        health = createOrb("QuestSharingHealthOrb", parent)
        power = health and createOrb("QuestSharingPowerOrb", parent)
        if not power then
            unsupported = true
            return
        end
        health:SetPoint("BOTTOMRIGHT", mainBar, "BOTTOMLEFT", -spacing, 0)
        power:SetPoint("BOTTOMLEFT", mainBar, "BOTTOMRIGHT", spacing, 0)
        health:SetStatusBarColor(0.99, 0.19, 0.25)
        health:Show()
        power:Show()
    end
    active = true
    updateHealth()
    updatePowerType()
    return health
end

function HUD.reset()
    active = false
end

for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT"}) do
    ns.on(event, function(_, unit)
        if unit == "player" then updateHealth() end
    end)
end

for _, event in ipairs({"UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER"}) do
    ns.on(event, function(_, unit)
        if unit == "player" then updatePower() end
    end)
end

ns.on("UNIT_DISPLAYPOWER", function(_, unit)
    if unit == "player" then updatePowerType() end
end)
