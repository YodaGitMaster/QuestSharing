"""Beta waypoint-to-SPF lifecycle, against the real addon in Lua 5.1."""
from harness import Game

SETUP = r'''
PIN, CALLS, CANCELS, CURRENT, ENDED = nil, {}, {}, nil, nil
COMBAT, LOADING, REFUSE, BROKEN = false, false, false, false
FAILURE = nil
C_Map.GetUserWaypoint = function() return PIN end
function InCombatLockdown() return COMBAT end
function PIN_AT(x, y, map)
    PIN = { uiMapID = map or 1429, position = { GetXY = function() return x, y end } }
end
ShortestPathForever = { API = { version = 2, minor = 7,
    NavigateRoute = function(owner, stops, options)
        CALLS[#CALLS+1] = {owner=owner, stops=stops, options=options}
        if BROKEN then error("provider unavailable") end
        if REFUSE then return false end
        CURRENT, ENDED = owner, nil
        return true
    end,
    Cancel = function(owner)
        CANCELS[#CANCELS+1] = owner
        if CURRENT ~= owner then return false end
        CURRENT, ENDED = nil, "cancelled"
        return true
    end,
    Ended = function() return ENDED end,
    JourneyState = function()
        if LOADING then return nil, "loading" end
        return { owner=CURRENT, pending=false, failure=FAILURE }
    end,
} }
'''


def game(extra=""):
    g = Game("modern", SETUP + extra)
    g.start()
    return g


def enable(g):
    g.run('NS.setSetting("betaWaypointNavigation", true)')


def test_default_off_then_enable_existing_waypoint():
    g = game("PIN_AT(.4, .6)")
    g.advance(2)
    assert g.eval("#CALLS") == 0
    enable(g)
    assert g.eval("#CALLS") == 1
    assert g.eval("CALLS[1].owner") == "QuestSharingBetaWaypoint"
    assert g.eval("CALLS[1].options.policy") == "walking"
    assert g.eval("CALLS[1].stops[1].map") == 1429
    assert g.eval("CALLS[1].stops[1].x") == .4
    g.advance(3)
    assert g.eval("#CALLS") == 1


def test_set_replace_clear_and_poll_without_event():
    g = game()
    enable(g)
    assert "Place a waypoint" in g.eval("NS.betaNavigation.status()")
    g.run("PIN_AT(.1, .2)")
    g.fire("USER_WAYPOINT_UPDATED")
    g.run("PIN_AT(.3, .4, 1426)")
    g.advance(1)
    assert g.eval("#CALLS") == 2 and g.eval("#CANCELS") == 1
    assert g.eval("CALLS[2].stops[1].map") == 1426
    g.run("PIN = nil")
    g.fire("USER_WAYPOINT_UPDATED")
    assert g.eval("CURRENT") is None
    g.advance(2)
    assert g.eval("#CALLS") == 2


def test_combat_and_loading_defer_and_take_latest_pin():
    g = game("COMBAT=true; PIN_AT(.1,.2)")
    enable(g)
    assert g.eval("#CALLS") == 0
    g.run("PIN_AT(.7,.8); COMBAT=false; LOADING=true")
    g.fire("PLAYER_REGEN_ENABLED")
    assert g.eval("#CALLS") == 0
    g.run("LOADING=false")
    g.advance(1)
    assert g.eval("#CALLS") == 1 and g.eval("CALLS[1].stops[1].x") == .7


def test_off_master_off_and_reset_cancel_without_clearing_pin():
    for change in ('NS.setSetting("betaWaypointNavigation", false)',
                   'NS.setSetting("enabled", false)', 'NS.resetSettings()'):
        g = game("PIN_AT(.1,.2)")
        enable(g)
        g.run(change)
        assert g.eval("CURRENT") is None
        assert g.eval("PIN") is not None
        g.advance(3)
        assert g.eval("#CALLS") == 1


def test_completed_cleared_or_replaced_routes_do_not_restart():
    for reason in ("arrived", "cleared", "replaced", "cancelled"):
        g = game("PIN_AT(.1,.2)")
        enable(g)
        g.run(f'ENDED="{reason}"; CURRENT="OtherGuide"')
        g.advance(2)
        g.fire("PLAYER_ENTERING_WORLD")
        g.advance(2)
        assert g.eval("#CALLS") == 1
        g.run('NS.setSetting("betaWaypointNavigation", false)')
        assert g.eval("CURRENT") == "OtherGuide"


def test_provider_failures_are_bounded_and_retry_is_explicit():
    for mode in ("REFUSE=true", "BROKEN=true"):
        g = game("PIN_AT(.1,.2);" + mode)
        enable(g)
        g.advance(3)
        assert g.eval("#CALLS") == 1
        g.run("REFUSE=false; BROKEN=false; NS.betaNavigation.retry()")
        assert g.eval("#CALLS") == 2
        assert g.eval("#(NS.db.errors or {})") == 0


def test_route_measurement_failure_stops_and_is_not_retried():
    g = game("PIN_AT(.1,.2)")
    enable(g)
    g.run('FAILURE="unreachable"')
    g.advance(2)
    assert "No walking route" in g.eval("NS.betaNavigation.status()")
    assert g.eval("CURRENT") is None and g.eval("#CALLS") == 1


def test_missing_old_and_future_api_do_not_start():
    for provider in ("nil", "{}", "{API={version=1}}", "{API={version=3}}"):
        g = game("PIN_AT(.1,.2); ShortestPathForever=" + provider)
        enable(g)
        g.advance(1)
        assert g.eval("#CALLS") == 0
        assert "Install or update" in g.eval("NS.betaNavigation.status()")
    g = game("PIN_AT(.1,.2); ShortestPathForever.API.minor=5")
    enable(g)
    assert g.eval("#CALLS") == 0
    g.run("ShortestPathForever.API.minor=6")
    g.advance(1)
    assert g.eval("#CALLS") == 1


def test_missing_or_bad_waypoint_api_and_zero_coordinates():
    for pin in ('C_Map.GetUserWaypoint=nil', 'PIN={}', 'PIN_AT(0/0,.2)',
                'PIN_AT(.1,math.huge)', 'PIN_AT(-.1,.2)', 'PIN_AT(.1,.2,1.5)'):
        g = game(pin)
        enable(g)
        g.advance(1)
        assert g.eval("#CALLS") == 0
        assert g.eval("#(NS.db.errors or {})") == 0
    g = game("PIN_AT(0,0)")
    enable(g)
    assert g.eval("#CALLS") == 1


def test_saved_opt_in_and_independence_from_other_modules():
    from harness import TOOL_ADDONS
    g = Game("classic", SETUP + '''
        PIN_AT(.1,.2)
        QuestSharingDB={betaWaypointNavigation=true}
    ''', fresh=True, tools=[a for a in TOOL_ADDONS if a not in ("QuestSharing_Maps", "QuestSharing_Guide")])   # Beta needs neither
    g.start()
    assert g.eval("#CALLS") == 1
    g.fire("PLAYER_ENTERING_WORLD")
    assert g.eval("#CALLS") == 1


def test_settings_beta_controls_work_and_sidebar_fits():
    g = game("PIN_AT(.1,.2)")
    g.run('NS.toggleSettings(true,"beta")')
    assert g.eval('NS._settingsWindow().tabs.beta.text:GetText()')
    g.run('''
        for i,r in ipairs(NS.settingRows) do
            if r.tab=="beta" and r.button=="Navigate now" then NS.settingsAction(i); break end
        end
    ''')
    assert g.eval("#CALLS") == 1
    g.run('''
        for i,r in ipairs(NS.settingRows) do
            if r.tab=="beta" and r.button=="Stop" then NS.settingsAction(i); break end
        end
    ''')
    assert g.eval("CURRENT") is None
    assert g.eval("NS.db.betaWaypointNavigation") is False
    g.run('''
        local w=NS._settingsWindow()
        local last=w.tabs.support.frame
        BETA_NAV_BOTTOM=-last.point[5]+22
        BETA_NAV_LIMIT=w.win:GetHeight()-70
    ''')
    assert g.eval("BETA_NAV_BOTTOM <= BETA_NAV_LIMIT")


def test_measured_current_walk_is_followed_while_spf_refines_in_background():
    g = game("PIN_AT(.1,.2)")
    enable(g)
    g.run('''ShortestPathForever.API.JourneyState = function()
        return {owner=CURRENT, pending=true, settling=false, preview=false, index=1,
                legs={{mode="walk", measured=true}}}
    end''')
    g.advance(1)
    assert "Following your waypoint" in g.eval("NS.betaNavigation.status()")
    assert g.eval("#CALLS") == 1


def test_preview_settling_and_unmeasured_current_leg_still_show_finding():
    for flags in ('preview=true', 'settling=true', 'index=2'):
        g = game("PIN_AT(.1,.2)")
        enable(g)
        g.run('''ShortestPathForever.API.JourneyState = function()
            local s={owner=CURRENT,pending=true,index=1,legs={{mode="walk",measured=true},{mode="walk",measured=false}}}
            s.''' + flags + '''; return s end''')
        g.advance(1)
        assert "Finding a walking route" in g.eval("NS.betaNavigation.status()")


if __name__ == "__main__":
    import sys
    failed = 0
    for name, fn in sorted(list(globals().items())):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print("ok", name)
            except Exception as e:
                failed += 1
                print("FAIL", name, repr(e))
    sys.exit(bool(failed))
