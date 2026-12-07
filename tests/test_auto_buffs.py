"""Auto Buffs through extracted addon packages: target, aura, settings and secure-action contracts."""
from test_release_flows import installed

DATA = r'''
CASTER, TARGET_CLASS = "PRIEST", "MAGE"
FRIENDLY, DEAD, RANGE, USABLE = true, false, true, true
AURAS, BOOK, DRIVER = {}, {1243,14752,976}, {}
SPELL_NAMES = {
 [1243]="Fortitude",[10938]="Fortitude",[21562]="Prayer of Fortitude",
 [14752]="Spirit",[27681]="Prayer of Spirit",[976]="Shadow Protection",[27683]="Prayer of Shadow Protection",[6346]="Fear Ward",
 [1459]="Intellect",[23028]="Brilliance",[604]="Dampen Magic",[1008]="Amplify Magic",
 [1126]="Mark",[21849]="Gift",[467]="Thorns",
 [19740]="Might",[25782]="Greater Might",[19742]="Wisdom",[25894]="Greater Wisdom",
 [20217]="Kings",[25898]="Greater Kings",[20911]="Sanctuary",[25899]="Greater Sanctuary",
 [1038]="Salvation",[25895]="Greater Salvation",[19977]="Light",[25890]="Greater Light",
 [5697]="Breath",[132]="Lesser Detection",[2970]="Detection",[11743]="Greater Detection",[974]="Earth Shield",
}
function UnitClass(unit) return unit=="player" and CASTER or TARGET_CLASS, unit=="player" and CASTER or TARGET_CLASS end
function UnitExists(unit) return unit=="target" and TARGET~=nil end
function UnitIsPlayer(unit) return unit=="target" and TARGET and TARGET.player end
function UnitCanAssist() return FRIENDLY end
function UnitIsDeadOrGhost() return DEAD end
function RegisterStateDriver(frame, state, text) DRIVER[frame.name]=text end
function CastSpellByName() error("insecure direct casting is forbidden") end
function GetSpellInfo(id) return SPELL_NAMES[id] end
function GetSpellTexture(id) return 50000 + id end
function GetNumSpellTabs() return 1 end
function GetSpellTabInfo() return "Buffs",nil,0,#BOOK end
function GetSpellBookItemInfo(i) return "SPELL",BOOK[i] end
function GetSpellBookItemName(i) return SPELL_NAMES[BOOK[i]], "Rank "..i end
function IsPassiveSpell() return false end
function UnitBuff(_, i)
 local a = AURAS[i]
 if a then return a.name,nil,0,nil,0,0,a.sourceUnit end
end
function IsSpellInRange() return RANGE and 1 or 0 end
function IsUsableSpell() return USABLE end
function issecretvalue(v) return v=="SECRET" end
TARGET={player=true}
'''
MODERN = r'''
Enum=Enum or {}; Enum.SpellBookSpellBank={Player=0}; Enum.SpellBookItemType={Spell=1}
C_Spell={GetSpellInfo=function(id) return SPELL_NAMES[id] and {name=SPELL_NAMES[id]} end,
 IsSpellInRange=function() return RANGE end, IsSpellUsable=function() return USABLE end}
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,
 GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=#BOOK} end,
 GetSpellBookItemInfo=function(i) return {name=SPELL_NAMES[BOOK[i]],spellID=BOOK[i],itemType=1} end}
C_UnitAuras={GetAuraDataByIndex=function(_,i) return AURAS[i] end}
'''

def setup(style, saved="autoBuffsEnabled=true"):
    return installed(style, DATA + (MODERN if style == "modern" else ""), "autoBuffFriendlyBar=false," + saved)


def test_primary_alternatives_and_no_unattended_cast(style):
    with setup(style) as g:
        g.run('''
            local b=assert(QuestSharingAutoBuffButton)
            assert(b:IsShown())
            assert(b:GetAttribute("macrotext")=="/cast [@target,help,nodead,nocombat] Fortitude")
            assert(DRIVER.QuestSharingAutoBuffHolder=="[combat] hide; show")
            assert(not b.scripts.OnClick, "secure template must retain the cast handler")
            NS.setSetting(NS.autoBuffs.key("MAGE","Alternatives"),"Spirit, Shadow Protection")
            AURAS={{name="Prayer of Fortitude",sourceUnit="party1"}}
        ''')
        g.fire("UNIT_AURA", "target")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")').endswith("Spirit")
        g.run('AURAS[2]={name="Prayer of Spirit",sourceUnit="party2"}')
        g.fire("UNIT_AURA", "target")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")').endswith("Shadow Protection")
        g.run('AURAS[3]={name="Shadow Protection",sourceUnit="party2"}')
        g.fire("UNIT_AURA", "target")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        assert not g.eval('QuestSharingAutoBuffButton:IsShown()')


def test_all_classes_spellbooks_and_caster_profiles(style):
    with setup(style) as g:
        g.run('''
            for _,c in ipairs({"MAGE","PRIEST","DRUID","PALADIN","WARLOCK","SHAMAN","WARRIOR","ROGUE","HUNTER"}) do
                CASTER=c; BOOK={}
                for _,family in ipairs(NS.autoBuffs.catalogue[c]) do BOOK[#BOOK+1]=family[1] end
                FIRE("SPELLS_CHANGED")
                for _,target in ipairs({"MAGE","PRIEST","DRUID","PALADIN","WARLOCK","SHAMAN","WARRIOR","ROGUE","HUNTER"}) do
                    TARGET_CLASS=target; FIRE("PLAYER_TARGET_CHANGED")
                    local text=QuestSharingAutoBuffButton:GetAttribute("macrotext")
                    assert((text~=nil)==(#BOOK>0), c.." -> "..target)
                end
            end
            CASTER="PRIEST"; BOOK={10938,14752}; FIRE("SPELLS_CHANGED")
            assert(NS.autoBuffs.available():find("Fortitude",1,true))
            NS.setSetting(NS.autoBuffs.key("MAGE","Primary"),"Spirit")
            CASTER="MAGE"; BOOK={1459}; TARGET_CLASS="MAGE"; FIRE("SPELLS_CHANGED")
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"):find("Intellect",1,true))
            CASTER="PRIEST"; BOOK={10938,14752}; FIRE("SPELLS_CHANGED")
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"):find("Spirit",1,true))
        ''')


def test_invalid_targets_disable_and_combat_no_protected_writes(style):
    with setup(style) as g:
        for change in ('FRIENDLY=false', 'FRIENDLY=true; DEAD=true',
                       'DEAD=false; TARGET.player=false', 'TARGET=nil'):
            g.run(change)
            g.fire("PLAYER_TARGET_CHANGED")
            assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        g.run('TARGET={player=true}; AURAS={}; IN_COMBAT=false')
        g.fire("PLAYER_TARGET_CHANGED")
        g.run('''
            local b=QuestSharingAutoBuffButton
            local original=b.SetAttribute
            b.SetAttribute=function(self,...) assert(not IN_COMBAT,"protected write in combat"); return original(self,...) end
            IN_COMBAT=true
        ''')
        g.fire("PLAYER_REGEN_DISABLED")
        g.run('TARGET=nil; NS.setSetting("autoBuffsEnabled",false)')
        g.fire("PLAYER_TARGET_CHANGED")
        g.fire("UNIT_AURA", "target")
        g.run('IN_COMBAT=false')
        g.fire("PLAYER_REGEN_ENABLED")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        assert not g.eval('QuestSharingAutoBuffButton:IsShown()')


def test_unreadable_auras_unlearned_spells_and_blessing_preservation(style):
    with setup(style) as g:
        g.run('AURAS={{name="SECRET"}}')
        g.fire("UNIT_AURA", "target")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        g.run('AURAS={}; NS.setSetting(NS.autoBuffs.key("MAGE","Primary"),"Fear Ward")')
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        g.run('''
            CASTER="PALADIN"; BOOK={19740,19742,20217}; TARGET_CLASS="WARRIOR";
            FIRE("SPELLS_CHANGED")
            NS.setSetting(NS.autoBuffs.key("WARRIOR","Alternatives"),"Kings")
            AURAS={{name="Greater Might",sourceUnit="party1"}}; FIRE("UNIT_AURA","target")
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"):find("Kings",1,true))
            AURAS[2]={name="Kings",sourceUnit="player"}; FIRE("UNIT_AURA","target")
            assert(not QuestSharingAutoBuffButton:GetAttribute("macrotext"))
        ''')


def test_settings_opt_in_keys_and_module_install(style):
    with setup(style, "") as g:
        assert not g.eval("NS.db.autoBuffsEnabled")
        assert g.eval("QuestSharingAutoBuffButton") is None
        g.run('''
            assert(NS.moduleOn("autoBuffs"))
            NS.toggleSettings(true,"autoBuffs")
            local profiles, keyRow=0,nil
            for i,row in ipairs(NS.settingRows) do
                if row.which=="autoBuffs" then keyRow=i end
                if row.tab=="autoBuffs" and row.kind=="action" and row.label:find(": buff profile",1,true) then
                    profiles=profiles+1
                    assert(NS.settingTool(row)=="autoBuffs")
                    if row.label=="Mage: buff profile" then NS.settingsClick(i) end
                end
            end
            assert(profiles==9 and QuestSharingBuffPicker:IsShown())
            local primary, alternate
            for _,f in ipairs(FRAMES) do
                if f.parent == QuestSharingBuffPicker and f.spell and f.spell.name == "Spirit" then
                    assert(f.icon.texture == 50000+14752)
                    if not primary then primary=f else alternate=f end
                end
            end
            assert(primary and alternate)
            primary.scripts.OnClick(primary)
            assert(NS.db.autoBuff_PRIEST_MAGE_Primary=="14752")
            alternate.scripts.OnClick(alternate)
            assert(NS.db.autoBuff_PRIEST_MAGE_Alternatives=="14752")
            alternate.scripts.OnClick(alternate)
            assert(NS.db.autoBuff_PRIEST_MAGE_Alternatives=="")
            NS.setSetting("autoBuffsEnabled",true)
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"):find("Spirit",1,true))
            NS.settingsClick(keyRow)
            QuestSharingKeyCapture.scripts.OnKeyDown(QuestSharingKeyCapture, "F9")
            assert(NS.autoBuffKeyName()=="F9" and NS.autoBuffs.keyStatus():find("F9",1,true))
            SetBinding("F10","JUMP")
            NS.settingsClick(keyRow)
            QuestSharingKeyCapture.scripts.OnKeyDown(QuestSharingKeyCapture, "F10")
            assert(GetBindingAction("F10")=="JUMP" and NS.autoBuffKeyName()=="F9")
            assert(NS.autoBuffs.keyStatus():find("F10 is assigned",1,true))
            local bindClick, bind = SetBindingClick, SetBinding
            SetBindingClick=function() return true end
            SetBinding=function() return true end
            NS.setAutoBuffKey("F8")
            assert(NS.autoBuffKeyName()=="F9" and NS.autoBuffs.keyStatus():find("did not bind",1,true))
            SetBinding=bind
            NS.setAutoBuffKey("F8")
            assert(NS.autoBuffKeyName()=="F8" and GetBindingAction("F9")=="")
            SetBindingClick=bindClick
            NS.setAutoBuffKey("NONE"); assert(not NS.autoBuffKeyName())
            NS.setSetting(NS.autoBuffs.key("MAGE","Primary"),"none")
            assert(not QuestSharingAutoBuffButton:GetAttribute("macrotext"))
            NS.resetSettings()
            assert(not NS.db.autoBuffsEnabled and not NS.db.autoBuff_PRIEST_MAGE_Primary)
            assert(not QuestSharingAutoBuffButton:GetAttribute("macrotext"))
        ''')



def test_range_resource_retry_and_failed_key_binding(style):
    with setup(style) as g:
        g.run('RANGE=false')
        g.fire("PLAYER_TARGET_CHANGED")
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        g.run('RANGE=true')
        g.advance(.7)
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")')
        g.run('USABLE=false')
        g.fire("SPELL_UPDATE_USABLE")
        g.advance(.2)
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")') is None
        g.run('USABLE=true')
        g.advance(.7)
        assert g.eval('QuestSharingAutoBuffButton:GetAttribute("macrotext")')
        g.run('''
            NS.setAutoBuffKey("CTRL-F9")
            local bindClick, bind = SetBindingClick, SetBinding
            SetBindingClick=function() return false end
            SetBinding=function() return false end
            NS.setAutoBuffKey("CTRL-F10")
            assert(NS.autoBuffKeyName()=="CTRL-F9", "a failed rebind must preserve the old key")
            SetBindingClick, SetBinding=bindClick, bind
            CASTER="WARLOCK"; BOOK={11743}; FIRE("SPELLS_CHANGED")
            NS.setSetting(NS.autoBuffs.key("MAGE","Primary"),"Greater Detection")
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"):find("Greater Detection",1,true))
        ''')


def test_mutual_buffs_and_aura_api_failure(style):
    with setup(style) as g:
        g.run('''
            CASTER="MAGE"; BOOK={1459,604,1008}; FIRE("SPELLS_CHANGED")
            NS.setSetting(NS.autoBuffs.key("MAGE","Alternatives"),"Dampen Magic, Amplify Magic")
            AURAS={{name="Brilliance",sourceUnit="party1"},{name="Amplify Magic",sourceUnit="party2"}}
            FIRE("UNIT_AURA","target")
            assert(not QuestSharingAutoBuffButton:GetAttribute("macrotext"), "do not replace the opposite magic buff")
            AURAS={}; FIRE("UNIT_AURA","target")
            assert(QuestSharingAutoBuffButton:GetAttribute("macrotext"))
            if C_UnitAuras then C_UnitAuras.GetAuraDataByIndex=function() error("restricted") end
            else UnitBuff=function() error("restricted") end end
            FIRE("UNIT_AURA","target")
            assert(not QuestSharingAutoBuffButton:GetAttribute("macrotext"))
        ''')


def test_tool_can_be_disabled_independently(style):
    import harness
    tools = [a for a in harness.TOOL_ADDONS if a != "QuestSharing_AutoBuffs"]
    g = harness.Game(style, DATA + (MODERN if style == "modern" else ""), tools=tools)
    g.run("QuestSharingDB={autoBuffsEnabled=true,dbVersion=3}")
    g.start()
    g.run('''
        assert(not NS.moduleOn("autoBuffs"))
        assert(not NS.autoBuffs and not QuestSharingAutoBuffButton)
        NS.toggleSettings(true,"autoBuffs")
        assert(NS.moduleOn("items"))
        assert(#(NS.db.errors or {})==0)
    ''')

def test_friendly_spell_bar_prepares_class_priority_and_emergency_spells(style):
    with setup(style) as g:
        g.run('''
            CASTER="PALADIN"; TARGET_CLASS="WARRIOR"
            SPELL_NAMES[633]="Lay on Hands"; SPELL_NAMES[1022]="Blessing of Protection"
            BOOK={19740,19742,633,1022}
            NS.setSetting("autoBuffFriendlyBar",true)
            FIRE("SPELLS_CHANGED")
            local choices=NS.autoBuffs.friendlyChoices("PALADIN","WARRIOR")
            assert(#choices==4 and choices[1].name=="Might")
            assert(NS.autoBuffs.friendlyChoices("PALADIN","MAGE")[1].name=="Wisdom")
            local icons={}
            for _, frame in ipairs(FRAMES) do
                if frame.parent==QuestSharingFriendlySpellBar then
                    icons[frame.spellName]=frame:GetAttribute("macrotext")
                end
            end
            assert(icons["Lay on Hands"]=="/cast [@target,help,nodead] Lay on Hands")
            assert(icons["Blessing of Protection"])
            assert(not QuestSharingAutoBuffButton:IsShown())
        ''')


if __name__ == "__main__":
    count=0
    for style in ("modern", "classic"):
        for test in (test_friendly_spell_bar_prepares_class_priority_and_emergency_spells,
                     test_primary_alternatives_and_no_unattended_cast,
                     test_all_classes_spellbooks_and_caster_profiles,
                     test_invalid_targets_disable_and_combat_no_protected_writes,
                     test_unreadable_auras_unlearned_spells_and_blessing_preservation,
                     test_settings_opt_in_keys_and_module_install,
                     test_range_resource_retry_and_failed_key_binding,
                     test_mutual_buffs_and_aura_api_failure,
                     test_tool_can_be_disabled_independently):
            test(style); count+=1
    print(f"Auto Buffs: {count} passed")
