"""Every tool is its own addon (QuestSharing_<Tool> folders): the player turns tools on and off in the game's AddOns
list, and the core and each tool work with any set of tools loaded.
     python tests/test_modules.py"""
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from harness import Game, ROOT, ADDON_DIR, TOOL_ADDONS, toc_files, toc_deps  # noqa: E402

GENERATED = {"SkinningData.lua", "DungeonQuestData.lua", "DungeonLore.lua", "DungeonBossData.lua"}   # data only: no events
SAVED = 'QuestSharingDB = { near = false, panel = false, dbVersion = 3, welcomed = "x", %s }'


def modules(g):
    return [dict(m) for m in g.eval("NS.MODULES").values()]


def game(pre="", tools=None):
    g = Game("modern", tools=tools)
    if pre:
        g.run(pre)
    g.start()
    return g


def game_order(tools, saved="", style="modern"):
    """As the game loads it: the core's files, its ADDON_LOADED (saved settings in), then each tool addon's files and
    its ADDON_LOADED, then the login events."""
    g = Game(style, tools=[])
    g.run(SAVED % saved)
    g.fire("ADDON_LOADED", "QuestSharing")
    for addon in tools:
        g.load_addon(addon)
        g.fire("ADDON_LOADED", addon)
    g.fire("PLAYER_LOGIN")
    g.fire("PLAYER_ENTERING_WORLD")
    return g


def header(addon, field):
    m = re.search(r"^## %s:\s*(.*)$" % field, (ROOT / addon / (addon + ".toc")).read_text(), re.M)
    return m and m.group(1).strip()


def errors(g):
    return list((g.eval("NS.db.errors") or {}).values())


# ---- the folders --------------------------------------------------------------------------------------------------------
def test_every_tool_is_one_addon_folder_that_needs_the_core():
    g = Game("modern")
    folders = {m["addon"] for m in modules(g)}
    assert len(folders) == len(modules(g)) == 17
    assert set(TOOL_ADDONS) == folders, "every QuestSharing_* folder is a tool of Modules.lua and the other way round"
    for m in modules(g):
        a = m["addon"]
        assert toc_deps(a) == ["QuestSharing"], a
        assert header(a, "Title") == "Quest Sharing: " + m["title"], a
        for field in ("Interface", "Version", "Author"):
            assert header(a, field) == header("QuestSharing", field), (a, field)
        assert header(a, "SavedVariables") is None, "the saved settings belong to the core"
        assert toc_files(a), a
        for f in toc_files(a):
            assert (ROOT / a / f).is_file(), (a, f)


def test_every_tool_file_says_its_tool_and_uses_the_core_namespace():
    g = Game("modern")
    for m in modules(g):
        for f in toc_files(m["addon"]):
            text = (ROOT / m["addon"] / f).read_text()
            assert 'ns = "QuestSharing", QuestSharingNS' in text, f + ": a tool addon's own table is not the core's"
            assert not re.search(r"^local\s+\w+\s*,\s*ns\s*=\s*\.\.\.", text, re.M), f
            tags = re.findall(r'ns\.inModule\(("?\w+"?)\)', text)
            if f in GENERATED:
                assert tags == [], f
            else:
                assert tags == ['"%s"' % m["id"]], (f, tags)


def test_core_files_belong_to_no_tool():
    for f in toc_files("QuestSharing"):
        text = (ADDON_DIR / f).read_text()
        code = "\n".join(line.split("--", 1)[0] for line in text.splitlines())     # comments may name a tool
        assert not re.search(r'ns\.inModule\("', code), f
        assert "QuestSharingNS" not in text or f in ("Core.lua", "Modules.lua"), f   # sets it / explains it


# ---- what is loaded -----------------------------------------------------------------------------------------------------
def test_a_tool_is_on_only_when_its_addon_is_loaded():
    g = game(tools=["QuestSharing_Bags"])
    assert g.eval('NS.moduleOn("bags")') is True
    assert g.eval('NS.moduleOn("dungeons")') is False
    assert g.eval("NS.moduleOn(nil)") is True and g.eval('NS.moduleOn("no such tool")') is True
    assert g.eval('NS.moduleState("dungeons")') == "off"
    g = Game("modern", 'C_AddOns = { GetAddOnInfo = function(name) return name, name, "", false, "MISSING" end }', tools=[])
    g.start()
    assert g.eval('NS.moduleState("bags")') == "missing"
    assert "copy the QuestSharing_Bags folder into Interface\\AddOns" in g.eval('NS.moduleOffText("bags")')


def test_tools_page_shows_the_loaded_addon_version():
    for metadata, expected in [('"9.8.7-test"', "9.8.7-test"), ("nil", "Unknown")]:
        g = Game("modern", 'C_AddOns = { GetAddOnMetadata = function(name, key) '
                 f'if name == "QuestSharing" and key == "Version" then return {metadata} end end }}')
        g.start()
        g.slash("tools")
        rows = [r for r in g.eval("NS._settingsWindow().rows").values() if r.frame.shown]
        assert rows[0].line.shown and "Addon version" in rows[0].text.text
        value = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", rows[1].desc.text)
        assert value.splitlines()[0] == expected
        assert not rows[1].box.shown and not rows[1].button.shown


def test_tools_page_says_which_tool_addons_are_loaded():
    g = game(tools=["QuestSharing_Bags"])
    info = '(function() for _, r in ipairs(NS.settingRows) do if r.tab == "tools" and r.label == "%s" then return r.info() end end end)()'
    assert g.eval(info % "Load Quest Sharing: Bags") == "Loaded"
    assert g.eval(info % "Load Quest Sharing: Dungeon journal & loot") == "Switched off"
    assert g.eval('(function() for _, r in ipairs(NS.settingRows) do if r.key and string.sub(r.key, 1, 7) == "module_" then return true end end end)()') is None, \
        "no in-addon tool switches any more"
    assert g.eval('NS.db.module_bags') is None and g.eval('NS.defaults.module_bags') is None


def test_tools_page_switches_a_tool_addon_on_and_off_in_game():
    pre = """
        ADDON_STATE = { QuestSharing_Bags = "ok", QuestSharing_Quick = "DISABLED" }
        CALLS = {}
        function GetAddOnInfo(n) local s = ADDON_STATE[n]; return n, n, "", s == "ok", s ~= "ok" and s or nil end
        function EnableAddOn(n) ADDON_STATE[n] = "ok"; CALLS[#CALLS + 1] = "on " .. n end
        function DisableAddOn(n) ADDON_STATE[n] = "DISABLED"; CALLS[#CALLS + 1] = "off " .. n end
    """
    g = Game("modern", pre, tools=["QuestSharing_Bags"])
    g.start()
    row = '(function() for i, r in ipairs(NS.settingRows) do if r.tab == "tools" and r.label == "Load Quest Sharing: %s" then return i, r end end end)()'
    bags_i = g.eval("(%s)" % (row % "Bags"))
    quick_i = g.eval("(%s)" % (row % "Quick chat ring"))
    assert g.eval("NS.moduleWanted('bags')") is True and g.eval("NS.moduleWanted('quick')") is False
    g.eval("function(i) NS.settingsClick(i) end")(bags_i)                       # on -> off
    g.eval("function(i) NS.settingsClick(i) end")(quick_i)                      # off -> on
    assert list(g.eval("CALLS").values()) == ["off QuestSharing_Bags", "on QuestSharing_Quick"]
    info = lambda name: g.eval("select(2, %s).info()" % (row % name))
    assert info("Bags") == "Loaded now; switched off after /reload"
    assert info("Quick chat ring") == "Not loaded yet: click Reload to load it"
    assert any("after /reload" in l for l in g.printed())
    assert g.eval('NS.moduleOn("bags")') is True, "nothing unloads until /reload"
    g = Game("modern", pre.replace('QuestSharing_Quick = "DISABLED"', 'QuestSharing_Quick = "MISSING"'), tools=[])
    g.start()
    before = len(g.printed())
    g.eval("function(i) NS.settingsClick(i) end")(g.eval("(%s)" % (row % "Quick chat ring")))
    assert any("not installed" in l for l in g.printed()[before:]) and list(g.eval("CALLS").values()) == []


def test_tools_page_toggles_one_feature():
    g = game()
    g.slash("tools")
    assert g.eval("NS._settingsWindow().tab") == "tools"
    g.run('''
        local w = NS._settingsWindow()
        for _, r in ipairs(w.rows) do
            if r.index and NS.settingRows[r.index].sourceKey == "questItems" then
                r.frame.scripts.OnMouseUp(r.frame, "LeftButton")
                break
            end
        end
    ''')
    assert g.eval("NS.db.questItems") is False
    assert g.eval("NS.settingPath('questItems')") == ("Settings > Quest items > Show usable item buttons beside tracked quests", "items", "Find and use quest items")


def test_handlers_and_timers_keep_their_tool_and_no_stale_tag_is_left():
    g = game()
    assert g.eval("NS.currentModule") is None, "the last loaded file's tag must not stick"
    g.run('NS.inModule("quick"); NS.on("QS_OUTER", function() NS.on("QS_INNER", function() INNER = NS.currentModule end) end); NS.inModule(nil)')
    g.fire("QS_OUTER")
    g.fire("QS_INNER")
    assert g.eval("INNER") == "quick", "a handler registered inside a quick handler belongs to quick"
    assert g.eval("NS.currentModule") is None


# ---- a tool that is not loaded ------------------------------------------------------------------------------------------
def test_commands_of_a_missing_tool_say_how_to_turn_it_on():
    g = game(tools=[a for a in TOOL_ADDONS if a != "QuestSharing_Dungeons"])
    before = len(g.printed())
    g.slash("dungeons")
    g.slash("bossdump")
    g.slash("loot")
    out = g.printed()[before:]
    assert sum("Dungeon journal & loot is not loaded" in l and "Settings > Tools" in l for l in out) == 3, out
    assert errors(g) == []


def test_settings_rows_of_a_missing_tool_are_dimmed_and_only_say_so():
    g = game(tools=["QuestSharing_Combat"])
    row = '(function() for _, r in ipairs(NS.settingRows) do if r.%s == "%s" then return r end end end)()'
    assert g.eval("(NS.settingNeedsOff(%s))" % (row % ("key", "autoSortBags"))) == "Bags"
    assert g.eval("select(2, NS.settingNeedsOff(%s))" % (row % ("key", "autoSortBags"))) is True
    assert g.eval("(NS.settingNeedsOff(%s))" % (row % ("key", "aggroPlates"))) is None, "Fight tools is loaded"
    before = len(g.printed())
    g.run("%s.action()" % (row % ("button", "Review items")))                  # Bag cleanup is not loaded
    g.run("%s.action()" % (row % ("button", "Browse rewards")))
    assert g.eval("%s.info()" % (row % ("label", "Navigation status"))) == "Not loaded"
    out = g.printed()[before:]
    assert any("Bag cleanup is not loaded" in l for l in out) and any("Quest reward browser is not loaded" in l for l in out), out
    g.slash("settings")
    for i in range(1, int(g.eval("#NS.settingTabs")) + 1):              # every page paints without the missing tools
        g.run('NS.toggleSettings(true, NS.settingTabs[%d].id)' % i)
    g.run('NS.captureKey("quick")')
    assert any("Quick chat ring is not loaded" in l for l in g.printed()[before:])
    assert errors(g) == []


def test_finder_adds_its_class_rows_although_it_loads_after_the_settings():
    with_finder = game(tools=["QuestSharing_Finder"])
    rows = [r for r in with_finder.eval("NS.settingRows").values() if r.lfgClass]
    assert len(rows) >= 9 and all(r.tab == "finder" for r in rows)
    without = game(tools=[])
    assert [r for r in without.eval("NS.settingRows").values() if r.lfgClass] == []


def test_minimap_button_and_keys_say_a_tool_is_missing():
    g = game(tools=[])
    g.fire("PLAYER_LOGIN")
    before = len(g.printed())
    for b in g.eval("NS._minimapShortcuts()").values():
        b.scripts.OnClick(b, "LeftButton")
    g.eval("NS._minimapButton()").scripts.OnClick(g.eval("NS._minimapButton()"), "RightButton")
    lines = "\n".join(g.eval("NS.minimapLines()").values())
    assert "Tracker: |cff9d9d9dnot loaded" in lines or "not loaded" in lines
    out = g.printed()[before:]
    for title in ("Quest guide", "Dungeon journal & loot", "Party finder & item level", "Quest sharing & party window"):
        assert any(title + " is not loaded" in l for l in out), (title, out)
    bindings = (ADDON_DIR / "Bindings.xml").read_text()
    run = g.eval("function(code, state) local f = assert(loadstring(code)); setfenv(f, setmetatable({ keystate = state }, { __index = _G })); f() end")
    for code in re.findall(r"<Binding [^>]*>(.*?)</Binding>", bindings, re.S):
        run(code, "down")
        run(code, "up")
    assert sum("is not loaded" in l for l in g.printed()[before:]) >= 6
    assert errors(g) == []


def test_old_tool_switches_are_forgotten_and_named_once():
    g = game_order(TOOL_ADDONS, "module_bags = false, module_dungeons = true")
    assert g.eval("NS.db.module_bags") is None and g.eval("NS.db.module_dungeons") is None
    before = len(g.printed())
    g.advance(10)
    out = [l for l in g.printed()[before:] if "separate addons" in l]
    assert len(out) == 1 and '"Quest Sharing: Bags"' in out[0] and "Tools page" in out[0], out
    g = game_order([a for a in TOOL_ADDONS if a != "QuestSharing_Bags"], "module_bags = false")
    before = len(g.printed())
    g.advance(10)
    assert not any("separate addons" in l for l in g.printed()[before:]), "already off: nothing to say"


# ---- any set of tools works ---------------------------------------------------------------------------------------------
CORE_COMMANDS = ("", "help", "status", "settings", "tools", "map", "doctor", "errors", "questie", "on", "off", "on")


def exercise(g, commands):
    g.join_party(["Anna"])
    g.advance(10)
    for cmd in CORE_COMMANDS + tuple(commands):
        g.slash(cmd)
    g.run("NS.doctorLines(); NS.minimapLines()")
    for i in range(1, int(g.eval("#NS.settingTabs")) + 1):
        g.run('NS.toggleSettings(true, NS.settingTabs[%d].id)' % i)
    g.run('NS.settingsSearch("bags"); NS.settingsSearch(nil); NS.toggleSettings(false)')
    g.leave_party()
    g.advance(10)


def test_the_core_alone_loads_and_runs_without_errors():
    for style in ("modern", "classic"):
        g = game_order([], style=style)
        g.run("for _, m in ipairs(NS.MODULES) do assert(not NS.moduleOn(m.id), m.id) end")
        everything = [c for m in modules(g) for c in (m.get("commands") and m["commands"].values() or [])]
        exercise(g, everything)                      # every tool command only says how to turn the tool on
        assert errors(g) == [], (style, errors(g))


def test_each_tool_alone_with_the_core_loads_and_runs_without_errors():
    for addon in TOOL_ADDONS:
        g = game_order([addon])
        mine = [m for m in modules(g) if m["addon"] == addon][0]
        assert g.eval('NS.moduleOn("%s")' % mine["id"]) is True
        others = [m["id"] for m in modules(g) if m["addon"] != addon and g.eval('NS.moduleOn("%s")' % m["id"])]
        assert others == [], (addon, others)
        exercise(g, [c for c in (mine.get("commands") and mine["commands"].values() or [])])
        assert errors(g) == [], (addon, errors(g))


def test_every_tool_but_one_loads_and_runs_without_errors():
    for addon in TOOL_ADDONS:
        g = game_order([a for a in TOOL_ADDONS if a != addon])
        exercise(g, [])
        assert errors(g) == [], (addon, errors(g))


if __name__ == "__main__":
    failed = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print("ok  ", name)
            except Exception as e:  # noqa: BLE001
                failed += 1
                print("FAIL", name, repr(e))
    print()
    print("%d failed" % failed if failed else "all passed")
    sys.exit(1 if failed else 0)
