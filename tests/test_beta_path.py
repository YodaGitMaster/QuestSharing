"""Strict full-path cursor and end-to-end delayed-feedback corner clearance."""
import sys,math,collections
from pathlib import Path
sys.path[:0]=[str(Path(__file__).resolve().parent),str(Path(__file__).resolve().parents[1]/'companion')]
from test_windows_navigation import telemetry_game,packet
from navigate import Controller

def simulate(speed,rate,delay,side=1):
 g=telemetry_game();g.run('''ShortestPathForever.API.Guidance=function()
 return {owner=CURRENT,leg=1,index=4,point={map=1429,x=0,y=.2},waypoints={
 {map=1429,x=0,y=0},{map=1429,x=.2,y=0},{map=1429,x=.2,y=.2},{map=1429,x=0,y=.2}}} end''')
 if side<0:
  g.run("local old=ShortestPathForever.API.Guidance; ShortestPathForever.API.Guidance=function() local v=old(); v.point.y=.2-v.point.y; for _,q in ipairs(v.waypoints) do q.y=.2-q.y end;return v end")
 p=Controller();x=facing=0.;y=0. if side>0 else 20.;last=None;queue=collections.deque();worst=0;done=False
 start_y=0 if side>0 else 20
 path=[(0,start_y),(20,start_y),(20,start_y+20*side),(0,start_y+20*side)]
 for i in range(2400):
  now=i*.05
  if i%2==0:
   g.run('CONTROL_X=%.12f;CONTROL_Y=%.12f;CONTROL_FACE=%.12f'%(x,y,facing));queue.append((now+delay,packet(g)))
  while queue and queue[0][0]<=now+1e-9:last=queue.popleft()[1]
  keys,msg=p.step(last,now,toggle=(i==max(4,round(delay/.05)+4)))
  assert not ('W' in keys and keys&{'A','D'})
  facing+=(int('A'in keys)-int('D'in keys))*rate*.05
  if 'W'in keys:x+=speed*math.cos(facing)*.05;y+=speed*math.sin(facing)*.05
  def off(a,b):
   dx,dy=b[0]-a[0],b[1]-a[1];t=max(0,min(1,((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy)))
   return math.hypot(x-a[0]-t*dx,y-a[1]-t*dy)
  worst=max(worst,min(off(a,b) for a,b in zip(path,path[1:])))
  if math.hypot(x,y-(start_y+20*side))<=1:done=True;break
 return done,round(worst,3),round(x,2),round(y,2),msg
def test_lua_and_controller_stay_in_corner_corridor_with_delayed_feedback():
 for side in (-1,1):
  for speed in (3.5,7,14):
   for rate in (math.pi*.5,math.pi,math.pi*1.5):
    for delay in (0,.1,.2):
     result=simulate(speed,rate,delay,side)
     assert result[0] and result[1]<1.25,(side,speed,rate,delay,result)


def test_path_resume_replanning_validation_and_reset():
 g=telemetry_game()
 g.run('''NS.betaPath.reset()
 G={owner="a",leg=1,waypoints={{map=1,x=0,y=0},{map=1,x=.2,y=0},{map=1,x=.2,y=.2}}}
 function QUERY(x,y) return NS.betaPath.target(G,x,y,1,function(map,x,y) return x*100,y*100,map end) end
 ''')
 assert g.eval('QUERY(0,0)')==(20,0)
 assert g.eval('QUERY(19.5,0)')==(20,20)
 # Same copied path preserves its cursor; changed ownership/leg or path reinitializes.
 assert g.eval('QUERY(0,0)')==(20,20)
 g.run('G.leg=2');assert g.eval('QUERY(0,0)')==(20,0)
 g.run('G.owner="b"');assert g.eval('QUERY(20,10)')==(20,20)
 g.run('G.waypoints[2].x=.3');assert g.eval('QUERY(0,0)')==(30,0)
 g.run('NS.betaPath.reset()');assert g.eval('QUERY(30,0)')==(20,20)
 for bad in ('nil','{}','{{map=1,x=0/0,y=0}}','{{map=2,x=.2,y=0}}','{{map=1,x=2,y=0}}'):
  g.run('G.waypoints='+bad);assert g.eval('QUERY(0,0)') is None,bad
 g.run('G.waypoints={{map=1,x=.3,y=.2}}');assert g.eval('QUERY(0,0)')==(30,20)


if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):
   fn();print('ok',name)
