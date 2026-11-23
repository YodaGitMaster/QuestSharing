"""Soft route-preserving enemy choices, live NPC observations and fixed small-corridor following."""
import math,pathlib,sys,collections
from dataclasses import replace
sys.path[:0]=[str(pathlib.Path(__file__).resolve().parents[1]/'companion')]
from mobs import choose,Lane
from vision import Assessment
from navigate import Controller
from telemetry import Frame
from test_windows_navigation import telemetry_game,packet

SETUP='''
NS.db.betaAvoidMobs=true;NS.db.betaVisionProbes=true
NS.enemyNameplatesOn=function() return true end
function IsSwimming() return false end;function IsFalling() return false end
NPCS={enemy={x=10,y=0,reaction=2}}
C_NamePlate={GetNamePlates=function() local p={} for id,v in pairs(NPCS) do p[#p+1]={namePlateUnitToken=id} end return p end}
function UnitExists(u) return u=="player" or NPCS[u]~=nil end
function UnitIsPlayer(u) return NPCS[u] and NPCS[u].player or false end
function UnitIsDeadOrGhost(u) return NPCS[u] and NPCS[u].dead or false end
function UnitIsDead(u) return UnitIsDeadOrGhost(u) end
function UnitCanAttack(a,u) return NPCS[u]~=nil end
function UnitReaction(u) return NPCS[u] and NPCS[u].reaction end
function UnitGUID(u) return u end
function UnitPosition(u)
 if u=="player" then return CONTROL_X,CONTROL_Y,0,0 end
 local p=NPCS[u];if p and not p.hiddenPosition then return p.x,p.y,p.z or 0,0 end
end
C_Map.GetWorldPosFromMapPos=function(map,p) return 0,CreateVector2D(p.x*200-100,p.y*200-100) end
C_Map.GetMapPosFromWorldPos=function(map,p,override) return override,CreateVector2D((p.x+100)/200,(p.y+100)/200) end
ShortestPathForever.API.Guidance=function() return {owner=CURRENT,leg=1,index=2,
 point={map=1429,x=.6,y=.5,z=0},waypoints={{map=1429,x=.5,y=.5,z=0},{map=1429,x=.6,y=.5,z=0}}} end
ShortestPathForever.API.NavVersion=function() return "mob-test" end
ShortestPathForever.API.WalkPath=function(owner,a,b,callback,opts)
 callback({waypoints={a,b},yards=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)*200,navVersion="mob-test"})
 return function() end
end
'''

def mob_frame(seq=1,flags=1+8+16+64):
 return Frame(seq,flags,0,20,4,12+128,1,1,mob_plan=192)

def scene(left=.1,center=.9,right=.8,confidence=.95,terrain='dry'):
 return Assessment(True,{name:(terrain,.95) for name in ('left','center','right')},False,'fixture spacing',
                   {name:(value,confidence) for name,value in zip(('left','center','right'),(left,center,right))})

def test_gap_on_yellow_route_wins_and_detour_needs_clear_improvement():
 assert choose(scene(.8,.1,.8),mob_frame()).side==0
 assert choose(scene(.3,.4,.35),mob_frame()).side==0
 assert choose(scene(.1,.9,.8),mob_frame()).side==1
 assert choose(scene(.8,.9,.1),mob_frame()).side==-1
 assert choose(scene(.8,.9,.8),mob_frame()).side==0,'accept unavoidable exposure without a large reroute'
 assert choose(scene(confidence=.2),mob_frame()).side==0
 assert choose(scene(),replace(mob_frame(),mob_plan=0)).side==0
 assert choose(scene(terrain='water'),mob_frame()).side is None


def test_only_hostile_alive_npcs_alert_and_position_data_filters_behind_route():
 g=telemetry_game();g.run(SETUP)
 f=packet(g);assert f.flags&8 and f.flags&32 and f.flags&64
 g.run('NPCS={friendly={x=5,y=0,reaction=5},neutral={x=5,y=0,reaction=4},dead={x=5,y=0,reaction=2,dead=true},player={x=5,y=0,reaction=2,player=true},above={x=5,y=0,z=30,reaction=2},behind={x=-10,y=0,reaction=2}};NS.betaThreat.reset()')
 f=packet(g);assert not f.flags&8 and f.flags&16
 g.run('NPCS={enemy={x=10,y=0,reaction=2,hiddenPosition=true}};NS.betaThreat.reset()')
 f=packet(g);assert f.flags&8 and not f.flags&32
 g.run('NS.enemyNameplatesOn=function() return false end;NS.betaThreat.reset()')
 f=packet(g);assert f.flags&64 and not f.flags&16
 g.run('NS.enemyNameplatesOn=function() return true end;UnitReaction=function() return nil end;NS.betaThreat.reset()')
 f=packet(g);assert not f.flags&16,'unknown hostility must not be reported as a clear area'


def test_proactive_check_happens_before_walking_and_soft_choice_keeps_route():
 p=Controller(avoid_mobs=True)
 p.step(mob_frame(1),0);keys,_=p.step(mob_frame(2),.1,toggle=True)
 assert not keys and p.mob_recovery.phase=='survey'
 p.finish_mob_scan('gap on route',.2)
 assert p.step(mob_frame(3),.3)[0]=={'W'}
 assert not p.mob_recovery.active and p.mob_status=='gap on route'


def test_lane_limits_plan_changes_and_focus_loss_stop_motion():
 f=replace(mob_frame(),mob_left_error=.3,mob_left_distance=8,mob_rejoin_distance=12)
 lane=Lane(1,f,0)
 assert lane.target(f,1)[0].error==.3
 assert lane.target(replace(f,cross_track=3),1)[0] is None
 assert lane.target(replace(f,mob_plan=193),1)[0] is None
 p=Controller(avoid_mobs=True);p.armed=True;p.mob_lane=Lane(1,f,0)
 assert not p.step(f,1,focused=False)[0] and p.mob_lane is None


def simulate(speed=7,rate=math.pi,side=1,delay=0):
 g=telemetry_game();g.run(SETUP)
 p=Controller(avoid_mobs=True)
 x=y=facing=0.;last=None;maxoff=0;minimum=100;used=False;queue=collections.deque()
 for i in range(2400):
  now=i*.05
  if i%2==0:
   g.run('CONTROL_X=%.12f;CONTROL_Y=%.12f;CONTROL_FACE=%.12f'%(x,y,facing))
   queue.append((now+delay,packet(g)))
  while queue and queue[0][0]<=now+1e-9:last=queue.popleft()[1]
  if p.mob_recovery.phase=='survey':
   # The actual local model is replaced by an explicit risk fixture; Lua/API/codec/motion are real.
   decision=choose(scene(.1 if side==1 else .8,.9,.1 if side==-1 else .8),last)
   assert decision.side==side,(decision,last.mob_plan)
   p.mob_recovery.cancel();p.mob_lane=Lane(side,last,now);used=True
  keys,msg=p.step(last,now,toggle=(i==max(2,round(delay/.05)+2)))
  if i>5 and not p.armed:raise AssertionError((x,y,msg,last.cross_track,last.mob_plan))
  facing+=(int('A'in keys)-int('D'in keys))*rate*.05
  if 'W'in keys:x+=speed*math.cos(facing)*.05;y+=speed*math.sin(facing)*.05
  maxoff=max(maxoff,abs(y));minimum=min(minimum,math.hypot(x-10,y))
  if math.hypot(20-x,y)<=.8:return used,maxoff,minimum
 raise AssertionError(('timeout',x,y,msg))


def test_actual_lua_wire_and_checked_offset_corridor_pass_pack_then_rejoin():
 for side in (-1,1):
  for speed in (2.5,7,14):
   for delay in (0,.1,.2):
    result=simulate(speed=speed,side=side,delay=delay)
    assert result[0] and result[1]<=2.75 and result[2]>1.5,(side,speed,delay,result)


def test_entry_stage_cannot_be_mistaken_for_the_final_offset_waypoint():
 f=replace(mob_frame(),mob_plan=193,mob_left_distance=.7,mob_rejoin_distance=12)
 lane=Lane(1,f,0)
 assert lane.target(f,1)[0].distance==.7 and lane.stage=='out'
 assert lane.target(replace(f,mob_plan=209),2)[0].distance==12 and lane.stage=='return'
 assert lane.target(replace(f,mob_plan=209),61)[0] is None


def test_pending_mob_and_legacy_probe_jobs_cancel_on_owner_loss():
 g=telemetry_game();g.run(SETUP)
 g.run('''Q={};CANCELLED=0
 ShortestPathForever.API.WalkPath=function(owner,a,b,callback,opts)
  Q[#Q+1]={owner=owner,callback=callback};return function() CANCELLED=CANCELLED+1 end
 end''')
 packet(g);assert g.eval('#Q')==22
 g.run('CURRENT="OtherGuide"');assert not packet(g).flags&1
 assert g.eval('CANCELLED')==22


def test_async_enemy_estimate_selects_a_lane_or_keeps_route_when_stale():
 from navigate import Session
 from vision import Scout
 from telemetry import Image
 from test_windows_navigation import MenuBackend
 import threading,time
 class Backend(MenuBackend):
  enemy=1
  def read(self,hwnd):
   self.sequence+=1
   return replace(mob_frame(self.sequence),enemy_token=self.enemy,mob_plan=193,mob_left_error=.3,mob_left_distance=8,mob_rejoin_distance=12)
  def capture(self,hwnd,full=False):return Image(1,1,bytes(4))
 for changed in (False,True):
  b=Backend();session=Session(b,avoid_mobs=True,camera=True)
  gate=threading.Event();session.scout=Scout(lambda image:(gate.wait(.5),scene())[1])
  from test_navigation_setup import ReadyChecker
  session.setup_checker=ReadyChecker()
  session.start(now=0)
  for i in range(101):session.tick(now=i*.05)
  assert session.policy.mob_recovery.phase=='survey' and not b.keys
  if changed:b.enemy=2
  gate.set()
  for j in range(100):
   time.sleep(.001);session.tick(now=5.05+j*.001)
   if not session.policy.mob_recovery.active:break
  if changed:assert session.policy.mob_lane is None and b.keys=={'W'} and 'changed' in session.policy.mob_status
  else:assert session.policy.mob_lane and session.policy.mob_lane.side==1 and b.keys=={'A'}
  b.focus=False;session.tick(now=5.3)
  assert not b.keys and not session.policy.armed and session.policy.mob_lane is None


def test_enemy_risk_schema_validates_scores_and_legacy_results_remain_unknown():
 from vision import parse_assessment
 raw={'camera_forward':True,'jumpable':False,'notes':'relative estimate',**{name:{'terrain':'dry','confidence':.95,'enemy_risk':.1,'enemy_confidence':.9} for name in ('left','center','right')}}
 result=parse_assessment(raw);assert result.enemy_risk('left')==.1
 raw['left']['enemy_confidence']=.2;assert parse_assessment(raw).enemy_risk('left') is None
 raw['left']['enemy_risk']=float('nan')
 try:parse_assessment(raw)
 except ValueError:pass
 else:raise AssertionError('nonfinite enemy estimate accepted')
 for name in ('left','center','right'):raw[name]={'terrain':'dry','confidence':.95}
 assert parse_assessment(raw).enemy_risk('center') is None


if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):fn();print('ok',name,flush=True)
