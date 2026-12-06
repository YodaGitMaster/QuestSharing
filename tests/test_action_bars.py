"""Extracted-install checks for the opt-in native action-bar layout."""
import harness
from test_release_flows import installed

PRE = r'''
local newFrame = CreateFrame
function CreateFrame(kind, name, parent, template)
    local frame = newFrame(kind, name, parent, template)
    function frame:GetAlpha() return self.alpha or 1 end
    function frame:SetAlpha(value) self.alpha = value end
    if kind == "StatusBar" then
        local newTexture = frame.CreateTexture
        function frame:CreateTexture(...)
            local texture = newTexture(self, ...)
            function texture:AddMaskTexture(mask) self.mask = mask end
            return texture
        end
        function frame:CreateMaskTexture() return self:CreateTexture() end
        function frame:SetStatusBarTexture(path)
            self.fill = self:CreateTexture()
            self.fill:SetTexture(path)
        end
        function frame:GetStatusBarTexture() return self.fill end
        function frame:SetMinMaxValues(_, maximum) self.maximum = maximum end
        function frame:SetValue(current) self.current = current end
        function frame:SetOrientation(direction) self.orientation = direction end
        function frame:SetStatusBarColor(r, g, b) self.color = {r, g, b} end
    end
    return frame
end
function EFFECTIVELY_SHOWN(frame)
    while frame do
        if not frame:IsShown() then return false end
        frame = frame:GetParent()
    end
    return true
end
local function fixtureFrame(name)
    local f = CreateFrame("Frame", name, UIParent)
    function f:GetNumPoints() return 1 end
    function f:GetAlpha() return self.alpha or 1 end
    function f:SetAlpha(value) self.alpha = value end
    f:SetPoint("CENTER", UIParent, "CENTER", 15, 30)
    local setParent, setPoint = f.SetParent, f.SetPoint
    f.SetParentSecure = setParent
    function f:SetParent(...) assert(not IN_COMBAT); setParent(self, ...) end
    function f:SetPoint(...) assert(not IN_COMBAT); setPoint(self, ...) end
    return f
end
local function spellbar(name)
    local bar = fixtureFrame(name)
    bar.numRows, bar.isHorizontal, bar.numButtonsShowable = 1, true, 12
    bar.actionButtons = {}
    bar.EndCaps = fixtureFrame(nil)
    for i = 1, 12 do
        bar.actionButtons[i] = {SlotBackground=fixtureFrame(nil)}
    end
    function bar:UpdateShownButtons() self.lastCount = self.numButtonsShowable end
    function bar:UpdateGridLayout() self.lastRows = self.numRows end
    return bar
end
MainActionBar = spellbar("MainActionBar")
MultiBarBottomLeft = spellbar("MultiBarBottomLeft")
MultiBarBottomLeft:Hide()
MultiBarBottomRight = spellbar("MultiBarBottomRight")
PlayerFrame = fixtureFrame("PlayerFrame")
MicroMenuContainer = fixtureFrame("MicroMenuContainer")
MicroMenu = fixtureFrame("MicroMenu")
function NativeResetMenu() MicroMenu:SetParentSecure(MicroMenuContainer) end
NativeResetMenu()
MainMenuExpBar = fixtureFrame("MainMenuExpBar")
local xp, reputation = fixtureFrame(nil), fixtureFrame(nil)
StatusTrackingBarInfo = {BarsEnum = {Experience = 1, Reputation = 2}}
NativeTracking = fixtureFrame(nil)
NativeTracking.bars = {xp, reputation}
NativeTracking.BarFrameTexture = fixtureFrame(nil)
NativeTracking.shownBarIndex = 1
function NativeTracking:ApplyPendingBarToShow() self.shownBarIndex = self.pendingBarToShowIndex end
StatusTrackingBarManager = {barContainers = {NativeTracking}}
HEALTH, MAX_HEALTH, POWER, MAX_POWER, POWER_TOKEN = 300, 400, 40, 100, "MANA"
PowerBarColor = {MANA = {r=0, g=0, b=1}, ENERGY = {r=1, g=.85, b=.1}}
function UnitHealth() return HEALTH end
function UnitHealthMax() return MAX_HEALTH end
function UnitPower() return POWER end
function UnitPowerMax() return MAX_POWER end
function UnitPowerType() return 0, POWER_TOKEN end
XP, MAX_XP = 25, 100
function UnitXP() return XP end
function UnitXPMax() return MAX_XP end
BagsBar = fixtureFrame("BagsBar")
PetActionBar = fixtureFrame("PetActionBar")
CharacterMicroButton = fixtureFrame("CharacterMicroButton")
function CharacterMicroButton:Click() CHARACTER_OPENED = true end
function ToggleSpellBook(tab) SPELLBOOK_OPENED = tab end
function ToggleAllBags() ALL_BAGS_OPENED = true end
GuildMicroButton = fixtureFrame("GuildMicroButton")
function GuildMicroButton:Click() GUILD_OPENED = true end
for _, name in ipairs({"TalentMicroButton", "QuestLogMicroButton", "LFDMicroButton", "MainMenuMicroButton"}) do
    local button = fixtureFrame(name)
    function button:Click() end
end
function UIParent:GetCenter() return 500, 300 end
function UIParent:GetWidth() return SCREEN_WIDTH or 1000 end
function UIParent:GetBottom() return 0 end
local nativeFlags = {PROXY_SHOW_ACTIONBAR_2=false}
Settings = {
    GetValue=function(key) return nativeFlags[key] end,
    SetValue=function(key, value)
        assert(not IN_COMBAT)
        nativeFlags[key] = value
    end,
}
DRIVERS = {}
local function visibleByDriver(rule)
    local states = {combat=IN_COMBAT, vehicleui=IN_VEHICLE}
    for clause in rule:gmatch("[^;]+") do
        local match = not clause:find("%[")
        for state in clause:gmatch("%[([^%]]+)%]") do
            if states[state] then match = true end
        end
        if match then return clause:match("(%a+)%s*$") == "show" end
    end
    return false
end
function APPLY_DRIVERS()
    for frame, rule in pairs(DRIVERS) do
        if visibleByDriver(rule) then frame:Show() else frame:Hide() end
    end
end
function RegisterStateDriver(frame, name, rule)
    assert(not IN_COMBAT)
    assert(name == "visibility")
    DRIVERS[frame] = rule
    APPLY_DRIVERS()
end
function UnregisterStateDriver(frame)
    assert(not IN_COMBAT)
    DRIVERS[frame] = nil
end
'''

def test_settings_select_and_restore_native_bars(style):
    with installed(style, PRE) as g:
        for filename in ("OrbMask.tga", "OrbGlass.tga", "OrbLiquid.tga"):
            data = (harness.ROOT / "QuestSharing_ActionBars" / filename).read_bytes()
            assert data[2] == 2 and data[12:18] == bytes([128, 0, 128, 0, 32, 40])
        g.advance(1)
        if style == "modern":
            g.run('PlayerSpellsUtil={FrameTabs={SpellBook=42}, TogglePlayerSpellsFrame=function(tab) SPELLBOOK_OPENED=tab end}')
        g.run('''
            assert(MainActionBar:GetParent() == UIParent and QuestSharingActionBarUtility == nil)
            SlashCmdList.QUESTSHARING("actionbars")
            function ROW(label)
                for i, row in ipairs(NS.settingRows) do
                    if row.tab == "actionBars" and row.label == label then return i end
                end
                error(label)
            end
            NS.settingsClick(ROW("Use the Quest Sharing bar layout"))
            assert(NS.db.actionBarsHideMainOutOfCombat)
            NS.settingsClick(ROW("Bar to configure"))
            NS.settingsClick(ROW("Show selected bar"))
            NS.settingsText(ROW("Rows"), "2")
            NS.settingsText(ROW("Buttons per row (maximum)"), "4")
            NS.settingsText(ROW("Button scale (%)"), "60")
            NS.settingsText(ROW("Vertical position"), "150")
            NS.settingsText(ROW("Horizontal position"), "130")
            NS.settingsText(ROW("Bar opacity (%)"), "50")
        ''')
        g.advance(1)
        g.run('''
            assert(MainActionBar.lastCount==12 and MainActionBar:GetAlpha()==.5)
            assert(MultiBarBottomLeft.lastRows==2 and MultiBarBottomLeft.lastCount==8)
            assert(MultiBarBottomLeft:GetScale()==.6 and MultiBarBottomLeft:GetParent().point[5]==150)
            assert(MultiBarBottomLeft:GetParent().point[4]==130 and EFFECTIVELY_SHOWN(MultiBarBottomLeft))
            assert(not EFFECTIVELY_SHOWN(MultiBarBottomRight))
            assert(MainActionBar.EndCaps:GetAlpha()==0)
            assert(MainActionBar.actionButtons[1].SlotBackground:GetAlpha()==0)
            assert(not MainActionBar:GetParent():IsShown() and not PetActionBar:GetParent():IsShown())
            assert(Settings.GetValue("PROXY_SHOW_ACTIONBAR_2")==true)
            assert(QuestSharingActionBarUtility:IsShown())
            assert(not MicroMenuContainer:GetParent():IsShown() and not BagsBar:GetParent():IsShown())
            assert(QuestSharingCompactXP:GetHeight()==3 and not EFFECTIVELY_SHOWN(QuestSharingCompactXP))
            assert(QuestSharingCompactXP:GetParent()==QuestSharingCombatHUD and QuestSharingCompactXP.point[2]==QuestSharingHealthOrb)
            assert(QuestSharingCompactXP.fill:GetWidth()==22)
            assert(not EFFECTIVELY_SHOWN(QuestSharingHealthOrb) and not EFFECTIVELY_SHOWN(QuestSharingPowerOrb))
            assert(not EFFECTIVELY_SHOWN(PlayerFrame))
            assert(QuestSharingHealthOrb.point[2]==MainActionBar and QuestSharingPowerOrb.point[2]==MainActionBar)
            assert(QuestSharingHealthOrb.maximum==400 and QuestSharingHealthOrb.current==300)
            assert(QuestSharingHealthOrb.orientation=="VERTICAL" and QuestSharingHealthOrb.fill.mask)
            assert(QuestSharingPowerOrb.maximum==100 and QuestSharingPowerOrb.current==40)
            assert(MainMenuExpBar:GetAlpha()==0 and NativeTracking.bars[1]:GetAlpha()==0)
            assert(NativeTracking.BarFrameTexture:GetAlpha()==0 and NativeTracking.bars[2]:GetAlpha()==1)
            NativeTracking.pendingBarToShowIndex=2
            NativeTracking:ApplyPendingBarToShow()
            assert(NativeTracking.BarFrameTexture:GetAlpha()==1)
            NativeTracking.pendingBarToShowIndex=1
            NativeTracking:ApplyPendingBarToShow()
            assert(NativeTracking.BarFrameTexture:GetAlpha()==0)
            assert(QuestSharingActionBarUtility.buttons[5]:IsShown())
            QuestSharingActionBarUtility.buttons[5].scripts.OnClick()
            assert(GUILD_OPENED)
            QuestSharingActionBarUtility.buttons[1].scripts.OnClick()
            QuestSharingActionBarUtility.buttons[2].scripts.OnClick()
            assert(CHARACTER_OPENED and not ALL_BAGS_OPENED)
            IN_COMBAT=true
            APPLY_DRIVERS()
            assert(EFFECTIVELY_SHOWN(MainActionBar) and EFFECTIVELY_SHOWN(MultiBarBottomLeft))
            assert(EFFECTIVELY_SHOWN(QuestSharingHealthOrb) and EFFECTIVELY_SHOWN(QuestSharingPowerOrb))
            assert(EFFECTIVELY_SHOWN(QuestSharingCompactXP) and not EFFECTIVELY_SHOWN(PlayerFrame))
            IN_VEHICLE=true
            APPLY_DRIVERS()
            assert(EFFECTIVELY_SHOWN(PlayerFrame) and not EFFECTIVELY_SHOWN(QuestSharingHealthOrb))
            IN_VEHICLE=false
            APPLY_DRIVERS()
            assert(PetActionBar:GetParent():IsShown())
            NativeResetMenu()
            assert(MicroMenu:GetParent()==MicroMenuContainer and not MicroMenuContainer:GetParent():IsShown())
            assert(not QuestSharingActionBarUtility:IsShown())
            assert(MainActionBar:GetParent().point[4]==0 and MultiBarBottomLeft:GetParent().point[4]==130)
            NS.settingsText(ROW("Button scale (%)"), "100")
        ''')
        assert g.eval("SPELLBOOK_OPENED") == (42 if style == "modern" else "spell")
        g.run('HEALTH=225; MAX_HEALTH=450; POWER=70; MAX_POWER=110; POWER_TOKEN="ENERGY"')
        g.fire("UNIT_HEALTH", "target")
        assert g.eval("QuestSharingHealthOrb.current") == 300
        g.fire("UNIT_HEALTH", "player")
        g.fire("UNIT_DISPLAYPOWER", "player")
        assert g.eval("QuestSharingHealthOrb.maximum") == 450
        assert g.eval("QuestSharingHealthOrb.current") == 225
        assert g.eval("QuestSharingPowerOrb.current") == 70
        assert g.eval("QuestSharingPowerOrb.maximum") == 110
        assert g.eval("QuestSharingPowerOrb.color[2]") == .85
        g.advance(1)
        assert g.eval("MultiBarBottomLeft:GetScale()") == .6
        g.run("XP=75; IN_COMBAT=false; APPLY_DRIVERS()")
        g.fire("PLAYER_XP_UPDATE", "player")
        assert g.eval("QuestSharingCompactXP.fill:GetWidth()") == 66
        assert not g.eval("EFFECTIVELY_SHOWN(QuestSharingCompactXP)")
        assert g.eval("EFFECTIVELY_SHOWN(MultiBarBottomLeft)")
        g.run("MAX_XP=0")
        g.fire("PLAYER_MAX_LEVEL_UPDATE")
        assert not g.eval("QuestSharingCompactXP:IsShown()")
        g.run("MAX_XP=100")
        g.fire("PLAYER_XP_UPDATE", "player")
        assert g.eval("QuestSharingCompactXP:IsShown()")
        g.fire("PLAYER_REGEN_ENABLED")
        g.advance(1)
        assert g.eval("MultiBarBottomLeft:GetScale()") == 1
        g.run('NS.settingsText(ROW("Vertical position"), "42")')
        g.advance(1)
        assert g.eval("MultiBarBottomLeft:GetParent().point[5] > MainActionBar:GetParent().point[5]")
        g.run('NS.settingsClick(ROW("Compact experience bar"))')
        g.advance(1)
        assert g.eval("MainMenuExpBar:GetAlpha()") == 0
        g.run('NS.settingsClick(ROW("Hide main spell bar while exploring"))')
        g.advance(1)
        g.run('''
            assert(MainMenuExpBar:GetAlpha()==0 and NativeTracking.bars[1]:GetAlpha()==0)
            assert(not QuestSharingCompactXP:IsShown())
            assert(not EFFECTIVELY_SHOWN(QuestSharingHealthOrb) and not EFFECTIVELY_SHOWN(PlayerFrame))
            assert(EFFECTIVELY_SHOWN(MainActionBar) and not EFFECTIVELY_SHOWN(MicroMenu))
            assert(QuestSharingActionBarUtility:GetAlpha()==1)
            assert(QuestSharingActionBarUtility.buttons[8]:IsShown())
            QuestSharingActionBarUtility.buttons[8].scripts.OnClick()
            assert(ALL_BAGS_OPENED)
            assert(MultiBarBottomLeft:GetParent().point[4]==130 and MultiBarBottomLeft:GetParent().point[5]>=MainActionBar:GetParent().point[5]+QuestSharingHealthOrb:GetHeight())
            NS.settingsClick(ROW("Use the Quest Sharing bar layout"))
        ''')
        g.advance(1)
        g.run('''
            assert(MainActionBar:GetParent()==UIParent and MainActionBar.point[5]==30)
            assert(PlayerFrame:GetParent()==UIParent and PlayerFrame.point[4]==15 and PlayerFrame.point[5]==30)
            assert(MainMenuExpBar:GetAlpha()==1 and NativeTracking.bars[1]:GetAlpha()==1)
            assert(MainActionBar:GetAlpha()==1 and MainActionBar.EndCaps:GetAlpha()==1)
            assert(MainActionBar.actionButtons[1].SlotBackground:GetAlpha()==1)
            assert(MultiBarBottomLeft:GetParent()==UIParent and not MultiBarBottomLeft:IsShown())
            assert(MicroMenu:GetParent()==MicroMenuContainer and MicroMenuContainer:GetParent()==UIParent)
            assert(BagsBar:GetParent()==UIParent and PetActionBar:GetParent()==UIParent)
            assert(not QuestSharingActionBarUtility:IsShown() and not next(DRIVERS))
            assert(Settings.GetValue("PROXY_SHOW_ACTIONBAR_2")==false)
        ''')


def test_default_extra_main_visibility_and_move(style):
    with installed(style, PRE, "actionBarsEnabled=true") as g:
        g.advance(1)
        g.run('''
            assert(EFFECTIVELY_SHOWN(MultiBarBottomLeft) and not EFFECTIVELY_SHOWN(MainActionBar))
            NS.setSetting("actionBarsHideMainOutOfCombat", false)
            NS.setSetting("actionBarsUnlock", true)
        ''')
        g.advance(1)
        g.run('''
            assert(EFFECTIVELY_SHOWN(MainActionBar) and not EFFECTIVELY_SHOWN(QuestSharingHealthOrb))
            for _,f in ipairs(FRAMES) do
                if f.text=="Drag action bars" then HANDLE=f; break end
            end
            assert(HANDLE and HANDLE:IsShown())
            function HANDLE:GetCenter() return 570, 220 end
            function HANDLE:GetBottom() return 85 end
            HANDLE.scripts.OnDragStop(HANDLE)
            assert(NS.db.actionBar1X==70 and NS.db.actionBar1Y==85)
        ''')
        g.advance(1)
        g.run('''
            assert(MainActionBar:GetParent().point[4]==70 and MainActionBar:GetParent().point[5]==85)
            assert(MultiBarBottomLeft:GetParent().point[4]==70 and MultiBarBottomLeft:GetParent().point[5]>85)
            IN_COMBAT=true
            APPLY_DRIVERS()
            FIRE("PLAYER_REGEN_DISABLED")
            assert(not HANDLE:IsShown())
        ''')



def test_old_visibility_preferences_keep_one_hud_and_clear_shortcuts(style):
    for legacy in ("actionBarsCombatSwap=false", "actionBarsCombatSwap=true,actionBarsShowMainOutOfCombat=true"):
        with installed(style, PRE, "actionBarsEnabled=true,actionBar1Y=10,actionBar2Y=12," + legacy) as g:
            g.run("SCREEN_WIDTH=230")
            g.advance(1)
            g.run('''
                assert(not NS.db.actionBarsHideMainOutOfCombat and NS.db.actionBarsCombatSwap==nil)
                assert(EFFECTIVELY_SHOWN(MainActionBar) and not EFFECTIVELY_SHOWN(PlayerFrame))
                assert(QuestSharingActionBarUtility:GetHeight()>24 and QuestSharingActionBarUtility:GetScale()==.9)
                for _, button in ipairs(QuestSharingActionBarUtility.buttons) do
                    assert(EFFECTIVELY_SHOWN(button))
                end
                local utilityTop=QuestSharingActionBarUtility.point[5]+QuestSharingActionBarUtility:GetHeight()*.9
                assert(MainActionBar:GetParent().point[5]>utilityTop)
                assert(MultiBarBottomLeft:GetParent().point[5]>=MainActionBar:GetParent().point[5]+QuestSharingHealthOrb:GetHeight())
                assert(not EFFECTIVELY_SHOWN(MicroMenu) and not EFFECTIVELY_SHOWN(BagsBar))
                assert(not EFFECTIVELY_SHOWN(QuestSharingCompactXP))
                IN_COMBAT=true
                APPLY_DRIVERS()
                assert(EFFECTIVELY_SHOWN(MainActionBar) and not EFFECTIVELY_SHOWN(QuestSharingActionBarUtility))
                assert(EFFECTIVELY_SHOWN(QuestSharingHealthOrb) and EFFECTIVELY_SHOWN(QuestSharingCompactXP))
            ''')


if __name__ == "__main__":
    for style in ("modern", "classic"):
        test_settings_select_and_restore_native_bars(style)
        test_default_extra_main_visibility_and_move(style)
        test_old_visibility_preferences_keep_one_hud_and_clear_shortcuts(style)
    print("Action Bars: 6 passed")
