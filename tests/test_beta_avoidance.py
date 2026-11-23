"""Public SPF query contracts: water-cost evidence, corridor bounds, late answers and refusal."""
from test_windows_navigation import telemetry_game,packet

SETUP='''
NS.betaAvoidance.reset();NS.db.betaVisionProbes=true
TIME=0;function GetTime() return TIME end
C_Map.GetMapPosFromWorldPos=function(map,p,override) return override,CreateVector2D((p.x+100)/200,(p.y+100)/200) end
C_Map.GetWorldPosFromMapPos=function(map,p) return 0,CreateVector2D(p.x*200-100,p.y*200-100) end
ShortestPathForever.API.NavVersion=function() return "test-nav" end
Q={};CANCELLED=0
ShortestPathForever.API.WalkPath=function(owner,a,b,callback,opts)
 Q[#Q+1]={owner=owner,a=a,b=b,callback=callback,water=opts.waterWalking}
 return function() CANCELLED=CANCELLED+1 end
end
-- Probes start only after three still samples (about 0.3 s at rest); moving samples run once.
function SAMPLE(x,token,moved)
 local r
 for _=1,(moved and 1 or 3) do r=NS.betaAvoidance.sample(ShortestPathForever.API,{point={map=1429}},x or 0,0,0,20,0,token or 1,moved) end
 return r
end
function ANSWER(mode)
 for _,q in ipairs(Q) do
  local a,b=q.a,q.b
  local yards=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)*200
  local c={map=b.map,x=b.x,y=b.y}
  if mode=="snap" then c.y=c.y+.02 end
  q.callback({waypoints={a,c},yards=(mode=="water" and not q.water) and yards*1.5 or yards,navVersion=mode=="version" and "other" or "test-nav"})
 end
end
'''

def game():
 g=telemetry_game();g.run(SETUP);return g

def test_both_sides_match_after_ten_independent_water_option_queries():
 g=game();assert g.eval('SAMPLE()')==192
 assert g.eval('#Q')==10
 assert g.eval('(function() local n=0 for _,q in ipairs(Q) do if q.water then n=n+1 end end return n end)()')==5
 g.run('ANSWER()');assert g.eval('SAMPLE()')==176
 assert 'water/drop still visual estimates' in g.eval('NS.betaAvoidance.status()')

def test_water_cost_difference_bad_snap_and_wrong_navigation_version_reject():
 for mode in ('water','snap','version'):
  g=game();g.eval('SAMPLE()');g.run('ANSWER("'+mode+'")')
  assert g.eval('SAMPLE()')==128,mode

def test_moving_or_route_change_cancels_jobs_and_ignores_late_answers():
 for change in ('SAMPLE(1,1,true)','SAMPLE(0,2,true)'):
  g=game();g.eval('SAMPLE()');assert g.eval(change)==128
  assert g.eval('CANCELLED')==10
  g.run('ANSWER()');assert g.eval(change)==128

def test_timeout_combat_missing_api_and_disabled_setting_do_not_approve():
 g=game();g.eval('SAMPLE()');g.run('TIME=5')
 assert g.eval('SAMPLE()')==128 and g.eval('CANCELLED')==10
 for extra in ('COMBAT=true','ShortestPathForever.API.WalkPath=nil'):
  g=game();g.run(extra);assert g.eval('SAMPLE()')==128 and g.eval('#Q')==0
 g=game();g.eval('SAMPLE()');g.run('NS.db.betaVisionProbes=false')
 assert g.eval('SAMPLE()')==0 and g.eval('CANCELLED')==10

def test_new_packet_carries_ground_swim_fall_and_route_height():
 g=telemetry_game()
 g.run('''function IsSwimming() return SWIM end;function IsFalling() return FALL end
 ShortestPathForever.API.Guidance=function() return {owner=CURRENT,leg=1,index=2,
 point={map=1429,x=.2,y=0,z=0},waypoints={{map=1429,x=0,y=0,z=0},{map=1429,x=.2,y=0,z=0}}} end''')
 f=packet(g);assert f.protocol==4 and f.context==12
 g.run('SWIM=true;FALL=true');assert packet(g).context==15

def test_transient_loading_can_retry_without_old_answers_approving_motion():
 g=game();g.run('SAVED=ShortestPathForever.API.WalkPath;ShortestPathForever.API.WalkPath=function() return nil,"loading" end')
 g.eval('SAMPLE()');assert g.eval('SAMPLE()')==128
 g.run('TIME=3;ShortestPathForever.API.WalkPath=SAVED')
 assert g.eval('SAMPLE()')==192 and g.eval('#Q')==10
 g.run('ANSWER()');assert g.eval('SAMPLE()')==176


def test_losing_route_ownership_cancels_pending_probe_jobs():
 g=game();g.eval('SAMPLE()');g.run('CURRENT="OtherGuide"')
 assert not packet(g).flags&1
 assert g.eval('CANCELLED')==10
 g=game();g.eval('SAMPLE()');g.run('ShortestPathForever.API.Guidance=function() error("loading") end')
 assert not packet(g).flags&1 and g.eval('CANCELLED')==10



def test_probes_wait_for_three_still_samples_and_movement_resets_the_count():
 g=game()
 call='NS.betaAvoidance.sample(ShortestPathForever.API,{point={map=1429}},0,0,0,20,0,1,%s)'
 g.eval(call%'false');g.eval(call%'false');assert g.eval('#Q')==0,'short turn/step pause'
 g.eval(call%'true');g.eval(call%'false');g.eval(call%'false');assert g.eval('#Q')==0,'moving restarts the count'
 assert g.eval(call%'false')==192 and g.eval('#Q')==10


if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):fn();print('ok',name)
