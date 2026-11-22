"""Steering policy, cross-language pixel protocol and closed-loop movement simulation."""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "companion"))
from navigate import Controller, Frame, decode_colors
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
 return {owner=CURRENT,pending=CONTROL_PENDING,preview=CONTROL_PREVIEW,settling=CONTROL_SETTLING,
         index=1,legs={{mode="walk",measured=not CONTROL_UNMEASURED}}}
end
ShortestPathForever.API.Guidance=function()
 return {owner=CURRENT,point={map=1429,x=CONTROL_TARGET_X or .2,y=CONTROL_TARGET_Y or 0}}
end
PIN_AT(.2,0)
'''


def packet(g):
    raw = g.eval("NS.betaTelemetry.packet()")
    return decode_colors([tuple(raw[i][j] for j in range(1, 4)) for i in range(1, 6)])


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
    colors = [[raw[i][j] for j in range(1, 4)] for i in range(1, 6)]
    assert decode_colors(colors)
    for i in range(5):
        bad = [row[:] for row in colors]
        bad[i][0] ^= 1
        assert decode_colors(bad) is None
    assert decode_colors([]) is None


def test_controller_starts_disarmed_and_requires_live_frames():
    p = Controller()
    keys, _ = p.step(Frame(1, 1, 0, 20), 0, toggle=True)
    assert not keys and not p.armed
    keys, _ = p.step(Frame(2, 1, 0, 20), .1, toggle=True)
    assert keys == {"W"} and p.armed


def test_turns_correct_direction_and_stops_forward_for_large_heading_error():
    p = Controller()
    assert ready(p) == {"W"}
    assert p.step(Frame(3, 5, .3, 20), .2)[0] == {"W", "LEFT"}
    assert p.step(Frame(4, 5, -.3, 20), .3)[0] == {"W", "RIGHT"}
    assert p.step(Frame(5, 1, 2, 20), .4)[0] == {"LEFT"}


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
    assert not p.step(Frame(3, 5, 0, 2), .2)[0]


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
            if distance<=2.5:
                target+=1
                if target==len(targets):break
                tx,ty=targets[target];distance=math.hypot(tx-x,ty-y)
            error=(math.atan2(ty-y,tx-x)-facing+math.pi)%math.tau-math.pi
            keys,_=p.step(Frame(i%65536,5 if moved else 1,error,distance),i*.05,toggle=(i==2))
            facing += (int("LEFT" in keys)-int("RIGHT" in keys))*math.pi*.05
            moved="W" in keys
            if moved:
                x+=7*math.cos(facing)*.05;y+=7*math.sin(facing)*.05
        assert target==len(targets), (targets,x,y,target)


if __name__ == "__main__":
    failed=0
    for name,fn in sorted(list(globals().items())):
        if name.startswith("test_") and callable(fn):
            try:fn();print("ok",name)
            except Exception as e:failed+=1;print("FAIL",name,repr(e))
    sys.exit(bool(failed))
