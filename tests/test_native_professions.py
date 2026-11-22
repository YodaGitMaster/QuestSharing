"""Quest Sharing leaves the native profession windows alone."""
from harness import Game
from test_gather_sources import DATA, STYLES


def test_native_window_gets_no_addon_children_or_recipe_reads(style):
    g = Game(style, r'''
        QuestSharingDB = { professionGuide = true }
        ProfessionsFrame = CreateFrame("Frame", "ProfessionsFrame", UIParent)
        local page = CreateFrame("Frame", nil, ProfessionsFrame)
        ProfessionsFrame.CraftingPage = page
        page.RecipeList = CreateFrame("Frame", nil, page)
        page.RecipeList:SetWidth(304); page.RecipeList:SetHeight(516)
        page.SchematicForm = CreateFrame("Frame", nil, page)
        page.SchematicForm:SetWidth(360); page.SchematicForm:SetHeight(490)
        page.CreateButton = CreateFrame("Button", nil, page)
        function page:SelectRecipe() end
        function page:Refresh() end
        READS = 0
        C_TradeSkillUI = {
            GetBaseProfessionInfo = function() READS = READS + 1; return { professionID = 185 } end,
            GetRecipeInfo = function() READS = READS + 1 end,
        }
        ProfessionsFrame:Hide()
    ''', fresh=True)
    g.start()
    g.fire("PLAYER_LOGIN")
    g.run("ProfessionsFrame:Show()")
    for event in ("TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED"):
        g.fire(event)
    g.advance(3)

    assert g.eval("READS") == 0
    assert g.eval("#ProfessionsFrame.children") == 1
    assert g.eval("#ProfessionsFrame.CraftingPage.children") == 3
    assert g.eval("ProfessionsFrame.CraftingPage.RecipeList.children") is None


def test_item_hints_and_gather_click_skip_professions_but_still_work_in_bags(style):
    g = Game(style, DATA + '''
        QUESTIE_NPCS[18] = { name = "Trader", subName = "Trade Supplies" }
        QUESTIE_ITEMS[1000].vendors = { 18 }
        function HoverItem(owner)
            GameTooltip:SetOwner(owner)
            GameTooltip.CUR = "|Hitem:1000::::::::|h[Light Hide]|h"
            TOOLTIP.shown = true
            local callbacks = TooltipDataProcessor and POST or GameTooltip.posthooks.OnTooltipSetItem
            for _, fn in ipairs(callbacks) do fn(GameTooltip, TooltipDataProcessor and { id = 1000 }) end
        end
    ''' + ('TooltipDataProcessor = nil\n' if style == "classic" else ""), fresh=True)
    g.start()
    g.fire("PLAYER_LOGIN")
    g.run('''
        -- The profession and trainer frames can be loaded after Quest Sharing.
        ProfessionsFrame = CreateFrame("Frame", "ProfessionsFrame", UIParent)
        TradeSkillFrame = CreateFrame("Frame", "TradeSkillFrame", UIParent)
        CraftFrame = CreateFrame("Frame", "CraftFrame", UIParent)
        ClassTrainerFrame = CreateFrame("Frame", "ClassTrainerFrame", UIParent)
        NS.db.itemSources = true
        CTRL = true
    ''')
    for frame in ("ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "ClassTrainerFrame"):
        g.run(f'HoverItem(CreateFrame("Button", nil, CreateFrame("Frame", nil, {frame})))')
        g.fire("GLOBAL_MOUSE_DOWN", "RightButton")
        g.advance(2)
        assert len(g.eval("TOOLTIP.lines")) == 0, frame
        assert g.eval("NS.gatherSources._active()") is None, frame

    g.run('HoverItem(CreateFrame("Button", nil, UIParent))')
    g.advance(2)
    lines = list(g.eval("TOOLTIP.lines").values())
    assert "Sold by: Trade Supplies" in lines
    assert "Where to gather (for your level and faction)" in lines
    g.fire("GLOBAL_MOUSE_DOWN", "RightButton")
    g.advance(2)
    assert g.eval("NS.gatherSources._active().id") == 1000


if __name__ == "__main__":
    for style in STYLES:
        test_native_window_gets_no_addon_children_or_recipe_reads(style)
        test_item_hints_and_gather_click_skip_professions_but_still_work_in_bags(style)
    print("4/4 passed")
