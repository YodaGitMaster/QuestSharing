"""Collision-world integration using actual Lua screen packets and bounded recovery policy."""
import sys,math,collections
from pathlib import Path
sys.path[:0]=[str(Path(__file__).resolve().parent),str(Path(__file__).resolve().parents[1]/'companion')]
from navigate import Controller,Frame
from test_windows_navigation import telemetry_game, packet, ready

def simulate(obstacle,speed=7,rate=math.pi,delay=0,enabled=True,interrupt_phase=None,interrupt_kind="missing",vision=False):
 g=telemetry_game()
 if vision:
  g.run('''function IsSwimming() return false end;function IsFalling() return false end
  NS.betaAvoidance.sample=function() return 176 end
  ShortestPathForever.API.Guidance=function() return {owner=CURRENT,leg=1,index=2,point={map=1429,x=.2,y=0,z=0},waypoints={{map=1429,x=0,y=0,z=0},{map=1429,x=.2,y=0,z=0}}} end''')
 p=Controller(unstuck=enabled,vision=vision);x=y=facing=0.;last=None;queue=collections.deque();moved=False;hits=0;max_attempts=0;maxoff=0
 for i in range(1600):
  now=i*.05
  if i%2==0:
   error=(math.atan2(-y,20-x)-facing+math.pi)%math.tau-math.pi
   g.run("CONTROL_X=%.12f;CONTROL_Y=%.12f;CONTROL_FACE=%.12f"%(x,y,facing))
   queue.append((now+delay,packet(g)))
   moved=False
  while queue and queue[0][0]<=now+1e-9:last=queue.popleft()[1]
  options={}
  if p.recovery.phase=='survey':
   from vision import Assessment
   p.recovery.provide_scene(Assessment(True,{'left':('dry',.95),'center':('obstacle',.95),'right':('water',.95)},False,'fixture estimate'),last,now)
  if interrupt_phase and p.recovery.phase==interrupt_phase:
   if interrupt_kind=="missing":last=None
   elif interrupt_kind=="blocked":last=Frame(last.sequence,2,last.error,last.distance)
   elif interrupt_kind=="focus":options['focused']=False
   else:options['stop']=True
  keys,message=p.step(last,now,**options,toggle=(i==max(4,round(delay/.05)+4)))
  if options or (interrupt_phase and last is None and i>20) or (last and last.flags==2):
   assert not keys and not p.armed and not p.recovery.active
   return False,p.recovery.attempts,maxoff,"interrupted "+message
  assert not (keys&{'A','D'} and keys&{'W','S'})
  assert not {'W','S'}<=keys
  max_attempts=max(max_attempts,p.recovery.attempts)
  facing+=(int('A'in keys)-int('D'in keys))*rate*.05
  distance=(int('W'in keys)-int('S'in keys))*speed*.05
  # Substeps avoid tunnelling across a thin obstacle on a fast mount.
  for j in range(10):
   nx,ny=x+math.cos(facing)*distance/10,y+math.sin(facing)*distance/10
   if obstacle(nx,ny):hits+=1;break
   moved=moved or abs(distance)>0
   x,y=nx,ny
  maxoff=max(maxoff,abs(y))
  if math.hypot(20-x,y)<=.8:return True,max_attempts,maxoff,message
  if i>20 and not p.armed:return False,max_attempts,maxoff,message
 return False,max_attempts,maxoff,'timeout '+message


CIRCLE=lambda x,y:(x-6)**2+y*y<.9**2
WALL=lambda x,y:5<=x<=5.5 and abs(y)<30


def test_actual_lua_feedback_recovers_around_small_obstacle_at_varied_speeds_rates_delays():
 for speed in (2.5,3.5,7,14):
  for rate in (math.pi*.5,math.pi,math.pi*1.5):
   for delay in (0,.1,.2):
    result=simulate(CIRCLE,speed,rate,delay)
    assert result[0] and 1<=result[1]<=2 and result[2]<4,(speed,rate,delay,result)


def test_long_wall_stops_after_bounded_attempts_and_recovery_is_opt_in():
 for speed in (2.5,3.5,7,14):
  for delay in (0,.2):
   result=simulate(WALL,speed=speed,delay=delay)
   assert not result[0] and result[1]<=2 and 'timeout' not in result[3],result
   assert 'stopped' in result[3],result
 result=simulate(CIRCLE,enabled=False)
 assert not result[0] and result[1]==0 and '6 seconds' in result[3],result


def test_no_room_to_back_up_stops_without_blind_detour():
 result=simulate(lambda x,y:abs(x)>.001 or abs(y)>.001)
 assert not result[0] and result[1]==1 and 'no confirmed room' in result[3],result


def test_guard_loss_cancels_every_recovery_phase():
 for phase in ('back','back_wait','turn','side'):
  for kind in ('missing','blocked','focus','stop'):
   result=simulate(CIRCLE,interrupt_phase=phase,interrupt_kind=kind)
   assert result[3].startswith('interrupted'),(phase,kind,result)


def test_episode_and_turn_deadlines_stop_and_manual_start_resets_attempt_budget():
 from recovery import Recovery
 r=Recovery();frame=Frame(1,1,0,20)
 assert r.start(frame,0)
 assert r.step(frame,11)[2]=='failed' and not r.active
 r.reset();r.start(frame,0);r.step(frame,.15);r.step(Frame(2,1,0,21),.46)
 assert r.phase=='turn'
 assert r.step(Frame(3,1,0,21),6.5)[2]=='failed' and not r.active
 p=Controller(unstuck=True);ready(p);p.recovery.attempts=2;p.progress_at=.1
 assert not p.step(Frame(3,1,0,20),2.2)[0] and not p.armed
 assert p.step(Frame(4,1,0,20),2.3,toggle=True)[0]=={'W'}
 assert p.recovery.attempts==0 and not p.recovery.active


def test_vision_estimated_left_detour_with_accepted_api_fixture_rejoins_route():
 for speed in (2.5,7,14):
  for delay in (0,.2):
   result=simulate(CIRCLE,speed=speed,delay=delay,vision=True)
   assert result[0] and 1<=result[1]<=2 and result[2]<4,result


if __name__=='__main__':
 failures=0
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_') and callable(fn):
   try:fn();print('ok',name,flush=True)
   except Exception as error:failures+=1;print('FAIL',name,repr(error),flush=True)
 sys.exit(bool(failures))
