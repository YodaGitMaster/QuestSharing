"""Verify the shared textured theme through installed addon windows and controls."""
from test_release_flows import installed

GRAIN = r"Interface\AddOns\QuestSharing\ThemeGrain"


def test_windows_share_the_packaged_surface(style):
    with installed(style, saved="panel=true, panelSolo=true, minimap=true") as g:
        g.advance(3)
        g.run("""
            NS.toggleSettings(true)
            NS.lfgFinder.toggle(true)
            NS.dungeonPickups.open()
            NS.zoneSuggestions.open()
        """)
        g.slash("log")
        for name in (
            "QuestSharingSettings", "QuestSharingPanel", "QuestSharingFinder",
            "QuestSharingReport", "QuestSharingDungeonPickups", "QuestSharingZoneSuggestions",
            "QuestSharingDungeonPickupsButton", "QuestSharingZoneSuggestionsButton",
        ):
            frame = g.eval(name)
            assert frame is not None and frame.stone is not None, name
            assert frame.stone.tile.texture == GRAIN, name
            if not name.endswith("Button") and name != "QuestSharingReport":
                rim = [region for region in frame.children.values()
                       if region.texture and region.texture.endswith("ThemeEdge")]
                assert len(rim) == 4, name


def test_themed_controls_preserve_clicks_and_text_only_buttons(style):
    with installed(style) as g:
        g.run("""
            function TEST_CONTROL()
                local selected = false
                local button = NS.style.button(UIParent, "Test", 100, function() selected = true end)
                NS.style.selectButton(button, true)
                assert(button.edge:IsShown())
                button.scripts.OnClick(button, "LeftButton")
                assert(selected)
                button.scripts.OnMouseDown(button)
                assert(button.pushedArt:IsShown())
                button.scripts.OnMouseUp(button)
                assert(not button.pushedArt:IsShown())
                button.bg:Hide()
                button.scripts.OnMouseDown(button)
                assert(not button.pushedArt:IsShown())
                return button
            end
        """)
        button = g.eval("TEST_CONTROL()")
        assert button.bg.texture != GRAIN
        assert button.pushedArt.texture != GRAIN


if __name__ == "__main__":
    for client in ("modern", "classic"):
        test_windows_share_the_packaged_surface(client)
        test_themed_controls_preserve_clicks_and_text_only_buttons(client)
    print("Shared theme: 4 passed")
