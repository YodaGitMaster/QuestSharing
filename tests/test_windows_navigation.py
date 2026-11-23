"""Steering policy, cross-language pixel protocol and closed-loop movement simulation."""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "companion"))
from navigate import Controller, Frame, Session, Windows, decode_colors, function_key
from harness import Game
from test_beta_navigation import SETUP

TELEMETRY = SETUP + r'''
CONTROL_X, CONTROL_Y, CONTROL_FACE = 0, 0, 0
function GetPlayerFacing() return CONTROL_FACE end
function UnitPosition() return CONTROL_X, CONTROL_Y, 0, 0 end
function UnitOnTaxi() return CONTROL_TAXI end
function UnitIsDeadOrGhost() return CONTROL_DEAD end
function GetCurrentKeyBoardFocus() return CONTROL_TYPING end
function CreateVector2D(x,y) return {x=x,y=y,GetXY=function(self) return self.x,self.y end} end
C_Map.GetWorldPosFromMapPos=function(map,p) return 0,CreateVector2D(p.x*100,p.y*100) end
ShortestPathForever.API.JourneyState=function()
 return {owner=CURRENT,blocked=CONTROL_BLOCKED,pending=CONTROL_PENDING,preview=CONTROL_PREVIEW,settling=CONTROL_SETTLING,
         index=1,legs={{mode="walk",measured=not CONTROL_UNMEASURED}}}
end
ShortestPathForever.API.Guidance=function()
 local goal={map=1429,x=CONTROL_TARGET_X or .2,y=CONTROL_TARGET_Y or 0}
 return {owner=CURRENT,leg=1,index=2,point=goal,waypoints={{map=1429,x=0,y=0},goal}}
end
PIN_AT(.2,0)
'''


def packet(g):
    raw = g.eval("NS.betaTelemetry.packet()")
    return decode_colors([tuple(raw[i][j] for j in range(1, 4)) for i in range(1, len(raw)+1)])


def telemetry_game():
    g = Game("modern", TELEMETRY)
    g.start()
    g.run('NS.setSetting("betaWaypointNavigation",true); NS.setSetting("betaControlTelemetry",true)')
    return g


def ready(policy):
    policy.step(Frame(1, 1, 0, 20), 0)
    keys, _ = policy.step(Frame(2, 1, 0, 20), .1, toggle=True)
    return keys


def test_lua_packet_round_trip_north_west_and_right_turn():
    g = telemetry_game()
    p = packet(g)
    assert p.flags & 1 and abs(p.error) < .0001 and p.distance == 20
    g.run("CONTROL_TARGET_X=0; CONTROL_TARGET_Y=.2")
    p = packet(g)
    assert abs(p.error - math.pi/2) < .0001
    g.run("CONTROL_FACE=math.pi")
    p = packet(g)
    assert abs(p.error + math.pi/2) < .0001


def test_telemetry_requires_both_switches_and_measured_owned_guidance():
    for extra in ['NS.setSetting("betaControlTelemetry",false)',
                  'NS.setSetting("betaWaypointNavigation",false)',
                  'NS.setSetting("enabled",false)', 'CURRENT="OtherGuide"',
                  'CONTROL_PREVIEW=true', 'CONTROL_SETTLING=true', 'CONTROL_UNMEASURED=true']:
        g = telemetry_game()
        g.run(extra)
        assert not packet(g).flags & 1, extra
    g = telemetry_game()
    g.run("CONTROL_PENDING=true")
    assert packet(g).flags & 1, "background refinement keeps measured guidance usable"


def test_combat_death_taxi_and_typing_disable_feedback():
    for key in ("COMBAT", "CONTROL_DEAD", "CONTROL_TAXI", "CONTROL_TYPING"):
        g = telemetry_game()
        g.run(key + "=true")
        assert packet(g).flags == 2


def test_lua_feedback_records_actual_position_progress():
    g = telemetry_game()
    packet(g)
    g.run("CONTROL_X=1")
    assert packet(g).flags & 4
    assert not packet(g).flags & 4


def test_bad_guidance_fails_closed_and_ui_strip_hides_when_disabled():
    g = telemetry_game()
    assert g.eval("QuestSharingBetaTelemetry:IsShown()")
    g.run('ShortestPathForever.API.Guidance=function() error("loading") end')
    assert not packet(g).flags & 1
    g.run('NS.setSetting("betaControlTelemetry",false)')
    assert not g.eval("QuestSharingBetaTelemetry:IsShown()")
    assert g.eval("#(NS.db.errors or {})") == 0


def test_corrupted_or_unrelated_pixels_rejected():
    g = telemetry_game()
    raw = g.eval("NS.betaTelemetry.packet()")
    colors = [[raw[i][j] for j in range(1, 4)] for i in range(1, len(raw)+1)]
    assert decode_colors(colors)
    for i in range(len(colors)):
        bad = [row[:] for row in colors]
        bad[i][0] = 255 - bad[i][0]
        assert decode_colors(bad) is None
    assert decode_colors([]) is None


def test_controller_starts_disarmed_and_requires_live_frames():
    p = Controller()
    keys, _ = p.step(Frame(1, 1, 0, 20), 0, toggle=True)
    assert not keys and not p.armed
    keys, _ = p.step(Frame(2, 1, 0, 20), .1, toggle=True)
    assert keys == {"W"} and p.armed


def test_turns_correct_direction_and_stops_forward_for_heading_error():
    for error, expected in ((.3,{"A"}),(-.3,{"D"}),(2,{"A"})):
        p=Controller()
        assert ready(p)=={"W"}
        assert p.step(Frame(3,5,error,20),.2)[0]==expected
        assert not p.step(Frame(4,5,error,20),.4)[0], "wait for measured turn feedback before another pulse"




def test_focus_loss_invalid_data_pause_staleness_and_manual_stop_release_keys():
    for options in ({"focused":False}, {"stop":True}):
        p = Controller(); ready(p)
        assert p.step(Frame(3, 5, 0, 20), .2, **options)[0] == set()
        assert not p.armed
    for frame in (None, Frame(3, 0, 0, 20), Frame(3, 2, 0, 20), Frame(3, 1, float('nan'), 20)):
        p = Controller(); ready(p)
        assert not p.step(frame, .2)[0] and not p.armed
    p = Controller(); ready(p)
    assert not p.step(Frame(2, 5, 0, 20), 1)[0] and not p.armed


def test_no_progress_stops_and_arrival_waits_without_walking_past_turn():
    p = Controller(); ready(p)
    for i in range(3, 80):
        keys, message = p.step(Frame(i, 1, 0, 20), i*.1)
        if not p.armed:
            break
    assert not keys and not p.armed and "progress" in message
    p = Controller(); ready(p)
    assert not p.step(Frame(3, 5, 0, .5), .2)[0]


def test_sequence_wrap_is_valid_and_restart_disarms():
    p = Controller()
    p.step(Frame(65535, 1, 0, 20), 0)
    assert p.step(Frame(0, 1, 0, 20), .1, toggle=True)[0] == {"W"}
    assert not p.step(Frame(65535, 1, 0, 20), .2)[0] and not p.armed


def test_missing_heading_progress_stops_turn_keys():
    p=Controller();ready(p)
    for i in range(3,90):
        keys,message=p.step(Frame(i,1,2,20),i*.1)
        if not p.armed:break
    assert not keys and not p.armed and "heading progress" in message


def test_closed_loop_simulation_follows_bends_in_both_turn_directions():
    for targets in (((20,0),(20,20),(0,20)), ((20,0),(20,-20),(0,-20))):
        p = Controller()
        x=y=facing=0.0
        target=0
        moved=False
        for i in range(1600):
            tx,ty=targets[target]
            distance=math.hypot(tx-x,ty-y)
            if distance<=1:
                target+=1
                if target==len(targets):break
                tx,ty=targets[target];distance=math.hypot(tx-x,ty-y)
            error=(math.atan2(ty-y,tx-x)-facing+math.pi)%math.tau-math.pi
            keys,_=p.step(Frame(i%65536,5 if moved else 1,error,distance),i*.05,toggle=(i==2))
            facing += (int("A" in keys)-int("D" in keys))*math.pi*.05
            moved="W" in keys
            if moved:
                x+=7*math.cos(facing)*.05;y+=7*math.sin(facing)*.05
        assert target==len(targets), (targets,x,y,target)


class MenuBackend:
    def __init__(self):
        self.focus = True
        self.sequence = 0
        self.keys = set()
        self.f8 = self.emergency = self.interrupt = False
        self.valid = True
        self.shortcut_calls = []

    def hotkeys(self, start, stop):
        self.shortcut_calls.append((start, stop))
        toggle = self.f8 and start == function_key("F8")
        self.f8 = False
        return toggle, self.emergency, self.interrupt

    def window(self):return 42 if self.focus else None
    def is_focused(self, hwnd):return self.focus and hwnd == 42
    def read(self, hwnd):
        self.sequence += 1
        return Frame(self.sequence,5,0,20) if self.valid else None
    def apply(self, keys):self.keys=set(keys)


def started_menu():
    backend=MenuBackend();session=Session(backend)
    session.start(now=0)
    for i in range(101):session.tick(now=i*.05)
    assert session.policy.armed and backend.keys=={"W"}
    return backend,session


def test_menu_countdown_allows_alt_tab_and_starts_only_after_five_seconds():
    backend=MenuBackend();session=Session(backend);session.start(now=0)
    for i in range(100):
        backend.interrupt = 20 <= i <= 24
        session.tick(now=i*.05)
        assert not backend.keys and not session.policy.armed
    backend.interrupt=False
    session.tick(now=5)
    assert backend.keys=={"W"} and session.policy.armed


def test_menu_default_does_not_observe_f8_and_stop_cancels_countdown():
    backend=MenuBackend();session=Session(backend)
    backend.f8=True;session.tick(now=0)
    assert not session.policy.armed
    assert backend.shortcut_calls[-1]==(None,None)
    session.start(now=1);session.stop()
    for i in range(2,10):session.tick(now=i)
    assert not backend.keys and not session.policy.armed and session.start_at is None


def test_menu_stop_focus_loss_and_bad_data_release_keys():
    backend,session=started_menu();session.stop()
    assert not backend.keys and not session.policy.armed
    for kind in ("focus","valid"):
        backend,session=started_menu();setattr(backend,kind,False);session.tick(now=5.1)
        assert not backend.keys and not session.policy.armed


def test_menu_start_without_game_focus_does_not_arm_later_automatically():
    backend=MenuBackend();backend.focus=False;session=Session(backend);session.start(now=0)
    session.tick(now=5);assert session.start_at is None and not session.policy.armed
    backend.focus=True
    for i in range(6,10):session.tick(now=i)
    assert not backend.keys and not session.policy.armed


def test_optional_shortcut_uses_shared_session_and_validates_collisions():
    backend=MenuBackend();session=Session(backend);session.tick(now=0,shortcuts=True)
    backend.f8=True;session.tick(now=.1,shortcuts=True)
    assert not session.policy.armed and not backend.keys and session.start_at==5.1
    backend.f8=False
    for i in range(2,52):session.tick(now=i/10,shortcuts=True)
    assert session.policy.armed and backend.keys=={"W"}
    session.tick(now=5.2,shortcuts=True,start_key="F8",stop_key="F8")
    assert not session.policy.armed and not backend.keys and "different" in session.message


def test_windows_shortcut_observer_can_exclude_f8_and_f9():
    class API:
        def __init__(self):self.seen=[]
        def GetAsyncKeyState(self,key):self.seen.append(key);return 0x8000 if key==0x77 else 0
    backend=Windows.__new__(Windows);backend.user=API();backend.old_keys=set()
    assert backend.hotkeys(None,None)==(False,False,False)
    assert 0x77 not in backend.user.seen and 0x78 not in backend.user.seen
    assert function_key("F12")==0x7B


def test_windows_emits_wasd_scan_codes_and_releases_them_without_arrow_keys():
    from types import SimpleNamespace
    events=[]
    backend=Windows.__new__(Windows)
    backend.held=set();backend.dry_run=False
    backend.ct=SimpleNamespace(byref=lambda item:item, sizeof=lambda item:40)
    backend.Input=lambda:SimpleNamespace(kind=0,body=SimpleNamespace(keyboard=None))
    backend.Keyboard=lambda vk,scan,flags,stamp,extra:SimpleNamespace(scan=scan,flags=flags)
    def send(count,item,size):
        assert count==1 and size==40 and item.kind==1
        events.append((item.body.keyboard.scan,item.body.keyboard.flags))
        return 1
    backend.user=SimpleNamespace(SendInput=send)
    backend.apply({"W","A"});backend.apply({"W","D"});backend.apply(set())
    assert events==[(0x1E,8),(0x11,8),(0x1E,10),(0x20,8),(0x20,10),(0x11,10)]
    assert not backend.held
    backend.apply({"S"});backend.apply(set())
    assert events[-2:]==[(0x1F,8),(0x1F,10)], "S backs up using a normal nonextended letter scan"
    backend.apply({"SPACE"});backend.apply(set())
    assert events[-2:]==[(0x39,8),(0x39,10)], "jump sends and releases Space"


def test_lua_follows_full_path_bends_even_when_provider_arrow_already_advanced():
    g=telemetry_game()
    g.run('''ShortestPathForever.API.Guidance=function()
      return {owner=CURRENT,leg=1,index=3,point={map=1429,x=.2,y=.2},
        waypoints={{map=1429,x=0,y=0},{map=1429,x=.2,y=0},{map=1429,x=.2,y=.2}}}
    end''')
    p=packet(g)
    assert p.flags&1 and abs(p.error)<.0001 and p.distance==20, p
    g.run("CONTROL_X=18")
    p=packet(g)
    assert abs(p.error)<.0001 and p.distance==2, p
    g.run("CONTROL_X=19.5")
    assert packet(g).error>1.5


def test_missing_full_path_does_not_fall_back_to_corner_skipping_arrow():
    g=telemetry_game()
    g.run('''ShortestPathForever.API.Guidance=function()
      return {owner=CURRENT,point={map=1429,x=.2,y=.2}}
    end''')
    assert not packet(g).flags&1


def test_lost_feedback_cancels_turn_pulse_and_does_not_resume_it():
    p=Controller();ready(p)
    assert p.step(Frame(3,1,1,20),.2)[0]=={"A"}
    assert not p.step(None,.21)[0] and not p.armed
    assert not p.pulse_keys and p.pulse_until==0
    assert not p.step(Frame(4,1,0,20),.3)[0]
    assert p.step(Frame(5,1,0,20),.4,toggle=True)[0]=={"W"}


def test_no_progress_guard_survives_short_step_feedback_pauses():
    p=Controller();ready(p)
    for i in range(3,90):
        keys,message=p.step(Frame(i,1,0,3),i*.1)
        if not p.armed:break
    assert not p.armed and not keys and "position progress" in message


def test_combat_stop_option_defaults_on_and_can_continue_measured_route():
    g=telemetry_game()
    assert g.eval('NS.db.betaStopInCombat') is True
    g.run('COMBAT=true;CONTROL_BLOCKED="combat"')
    assert packet(g).flags==2
    g.run('NS.setSetting("betaStopInCombat",false)')
    assert packet(g).flags&1, "both local combat and provider combat block must honor option"
    g.advance(.6)
    assert "Following your waypoint" in g.eval("NS.betaNavigation.status()")
    p=Controller();ready(p)
    assert p.step(packet(g),.2)[0]=={"W"} and p.armed
    g.run('NS.setSetting("betaStopInCombat",true)')
    assert not p.step(packet(g),.3)[0] and not p.armed


def test_disabling_combat_stop_preserves_other_game_blocks():
    for extra in ('CONTROL_DEAD=true','CONTROL_TAXI=true','CONTROL_TYPING=true','CONTROL_BLOCKED="corpse"','CONTROL_BLOCKED="unknown"'):
        g=telemetry_game()
        g.run('NS.setSetting("betaStopInCombat",false);COMBAT=true;'+extra)
        assert not packet(g).flags&1,extra


def test_combat_stop_setting_is_saved_and_beta_checkbox_updates_it():
    g=Game("modern",TELEMETRY+'QuestSharingDB={betaWaypointNavigation=true,betaControlTelemetry=true,betaStopInCombat=false}',fresh=True)
    g.start();g.run('COMBAT=true;CONTROL_BLOCKED="combat"')
    assert packet(g).flags&1
    g.run('''for i,row in ipairs(NS.settingRows) do
      if row.key=="betaStopInCombat" then
        COMBAT_ROW_FOUND=row.tab=="beta" and row.kind=="bool"
        NS.settingsClick(i,"LeftButton");break
      end
    end''')
    assert g.eval('COMBAT_ROW_FOUND') and g.eval('NS.db.betaStopInCombat') is True
    assert packet(g).flags==2


if __name__ == "__main__":
    failed=0
    for name,fn in sorted(list(globals().items())):
        if name.startswith("test_") and callable(fn):
            try:fn();print("ok",name)
            except Exception as e:failed+=1;print("FAIL",name,repr(e))
    sys.exit(bool(failed))
