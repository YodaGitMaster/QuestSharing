"""Extracted-install checks for the opt-in native action-bar layout."""
from test_release_flows import installed

PRE = r'''
local function fixtureFrame(name)
    local f = CreateFrame("Frame", name, UIParent)
    function f:GetNumPoints() return 1 end
    function f:GetAlpha() return self.alpha or 1 end
    function f:SetAlpha(value) self.alpha = value end
    f:SetPoint("CENTER", UIParent, "CENTER", 15, 30)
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
MicroMenu = fixtureFrame("MicroMenu")
BagsBar = fixtureFrame("BagsBar")
PetActionBar = fixtureFrame("PetActionBar")
CharacterMicroButton = fixtureFrame("CharacterMicroButton")
function CharacterMicroButton:Click() CHARACTER_OPENED = true end
function ToggleAllBags() ALL_BAGS_OPENED = true end
local nativeFlags = {PROXY_SHOW_ACTIONBAR_2=false}
Settings = {
    GetValue=function(key) return nativeFlags[key] end,
    SetValue=function(key, value)
        assert(not IN_COMBAT)
        nativeFlags[key] = value
    end,
}
DRIVERS = {}
function APPLY_DRIVERS()
    for frame, rule in pairs(DRIVERS) do
        if rule == "hide" or rule:find("show; hide",1,true) and not rule:find("%[combat%]")
            or (rule:find("%[combat%] hide") and IN_COMBAT)
            or (rule:find("%[combat%] show") and not IN_COMBAT) then
            frame:Hide()
        else frame:Show() end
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
        g.advance(1)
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
            NS.settingsClick(ROW("Swap rows in combat"))
            NS.settingsClick(ROW("Bar to configure"))
            NS.settingsClick(ROW("Show selected bar"))
            NS.settingsText(ROW("Rows"), "2")
            NS.settingsText(ROW("Buttons per row (maximum)"), "4")
            NS.settingsText(ROW("Button scale (%)"), "60")
            NS.settingsText(ROW("Vertical position"), "150")
            NS.settingsText(ROW("Bar opacity (%)"), "50")
        ''')
        g.advance(1)
        g.run('''
            assert(MainActionBar.lastCount==12 and MainActionBar:GetAlpha()==.5)
            assert(MultiBarBottomLeft.lastRows==2 and MultiBarBottomLeft.lastCount==8)
            assert(MultiBarBottomLeft:GetScale()==.6 and MultiBarBottomLeft:GetParent().point[5]==150)
            assert(MainActionBar.EndCaps:GetAlpha()==0)
            assert(MainActionBar.actionButtons[1].SlotBackground:GetAlpha()==0)
            assert(not MainActionBar:GetParent():IsShown() and not PetActionBar:GetParent():IsShown())
            assert(Settings.GetValue("PROXY_SHOW_ACTIONBAR_2")==true)
            assert(QuestSharingActionBarUtility:IsShown())
            assert(not MicroMenu:GetParent():IsShown() and not BagsBar:GetParent():IsShown())
            QuestSharingActionBarUtility.buttons[1].scripts.OnClick()
            QuestSharingActionBarUtility.buttons[8].scripts.OnClick()
            assert(CHARACTER_OPENED and ALL_BAGS_OPENED)
            IN_COMBAT=true
            APPLY_DRIVERS()
            assert(MainActionBar:GetParent():IsShown() and MultiBarBottomLeft:GetParent():IsShown())
            assert(PetActionBar:GetParent():IsShown())
            assert(not QuestSharingActionBarUtility:IsShown())
            NS.settingsText(ROW("Button scale (%)"), "100")
        ''')
        g.advance(1)
        assert g.eval("MultiBarBottomLeft:GetScale()") == .6
        g.run("IN_COMBAT=false; APPLY_DRIVERS()")
        g.fire("PLAYER_REGEN_ENABLED")
        g.advance(1)
        assert g.eval("MultiBarBottomLeft:GetScale()") == 1
        g.run('NS.settingsClick(ROW("Use the Quest Sharing bar layout"))')
        g.advance(1)
        g.run('''
            assert(MainActionBar:GetParent()==UIParent and MainActionBar.point[5]==30)
            assert(MainActionBar:GetAlpha()==1 and MainActionBar.EndCaps:GetAlpha()==1)
            assert(MainActionBar.actionButtons[1].SlotBackground:GetAlpha()==1)
            assert(MultiBarBottomLeft:GetParent()==UIParent and not MultiBarBottomLeft:IsShown())
            assert(MicroMenu:GetParent()==UIParent and BagsBar:GetParent()==UIParent and PetActionBar:GetParent()==UIParent)
            assert(not QuestSharingActionBarUtility:IsShown() and not next(DRIVERS))
            assert(Settings.GetValue("PROXY_SHOW_ACTIONBAR_2")==false)
        ''')

if __name__ == "__main__":
    for style in ("modern", "classic"):
        test_settings_select_and_restore_native_bars(style)
    print("Action Bars: 2 passed")
