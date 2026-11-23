"""Local vision contract, in-memory screenshots, guarded jump and estimated route-side selection."""
import base64,io,json,math,pathlib,struct,sys,time,zlib
sys.path[:0]=[str(pathlib.Path(__file__).resolve().parents[1]/'companion')]
from vision import parse_assessment,png,analyze,Scout,portrait
from telemetry import Frame,Image,decode_colors
from navigate import Controller
from recovery import Recovery

def assessment(left='dry',center='obstacle',right='water',jump=False,camera=True):
 return parse_assessment({'camera_forward':camera,'jumpable':jump,'notes':'estimate',**{n:{'terrain':v,'confidence':.95} for n,v in zip(('left','center','right'),(left,center,right))}})

def frame(seq=1,distance=20,error=0,context=4+8+16+32+128,token=1):
 return Frame(seq,1,error,distance,3,context,token)

def test_png_local_request_schema_and_strict_estimates():
 image=Image(2,1,bytes((1,2,3,255,4,5,6,255)));data=png(image)
 assert data.startswith(b'\x89PNG')
 size=struct.unpack('!I',data[33:37])[0]
 assert zlib.decompress(data[41:41+size])==bytes((0,3,2,1,6,5,4))
 value={'camera_forward':True,'jumpable':False,'notes':'estimate',**{n:{'terrain':'dry','confidence':.9} for n in ('left','center','right')}}
 class Opener:
  def open(self,request,timeout):
   assert request.full_url=='http://127.0.0.1:11434/api/chat' and timeout==30
   body=json.loads(request.data)
   assert body['stream'] is False and body['format']['additionalProperties'] is False
   assert base64.b64decode(body['messages'][0]['images'][0])==png(portrait(image))
   return io.BytesIO(json.dumps({'done':True,'message':{'content':json.dumps(value)}}).encode())
 assert analyze(image,Opener()).clear('left')
 for bad in ({},dict(value,extra='keys'),dict(value,camera_forward='yes'),dict(value,left={'terrain':'dry','confidence':float('nan')})):
  try:parse_assessment(bad)
  except (ValueError,TypeError):pass
  else:raise AssertionError(bad)
 assert not assessment(camera=False).clear('left')

def test_vision_selects_only_clear_mapped_side_and_rejects_unknown_water_drop():
 r=Recovery();r.vision_mode=True;r.start(frame(),0)
 r.provide_scene(assessment(),frame(),1)
 assert r.phase=='back' and r.side==1
 for terrain in ('water','drop','unknown','obstacle'):
  r=Recovery();r.vision_mode=True;r.start(frame(),0)
  r.provide_scene(assessment(left=terrain),frame(),1)
  assert r.step(frame(),1)[2]=='failed'
 r=Recovery();r.vision_mode=True;r.start(frame(context=12),0)
 r.provide_scene(assessment(),frame(context=12),1)
 assert r.step(frame(context=12),1)[2]=='failed','visual confidence alone cannot approve an unmapped side'

def test_guarded_jump_is_one_short_pulse_and_waits_for_landing():
 p=Controller(jump=True)
 p.step(frame(1),0);p.step(frame(2),.1,toggle=True)
 keys,msg=p.step(frame(3),2.2)
 assert keys=={'SPACE','W'} and p.recovery.phase=='jump'
 assert not p.step(frame(4,context=14),2.3)[0] and p.armed
 assert not p.step(frame(5,distance=19.5),2.9)[0] and not p.recovery.active
 assert p.step(frame(6,distance=19.5),3)[0]=={'W'}
 p=Controller(jump=True);p.step(frame(),0);p.step(frame(2),.1,toggle=True)
 assert not p.step(frame(3,context=13),.2)[0] and not p.armed,'swimming blocks jump mode'
 p=Controller(jump=True);p.step(frame(),0);p.step(frame(2),.1,toggle=True)
 assert not p.step(frame(3,context=14),.2)[0] and p.armed,'a brief IsFalling flicker only pauses'
 assert not p.step(frame(4,context=14),1.2)[0] and not p.armed,'a lasting fall blocks movement'
 p=Controller(jump=True);p.step(frame(),0);p.step(frame(2),.1,toggle=True)
 p.step(frame(3,context=14),.2);p.step(frame(4,context=12),.4);p.step(frame(5,context=14),1.2)
 assert p.armed,'the fall timer restarts once the avatar lands'

def test_vision_picture_is_a_centre_portrait():
 w,h=32,18;px=b''.join(bytes((x,y,0,255)) for y in range(h) for x in range(w))
 out=portrait(Image(w,h,px))
 assert (out.width,out.height)==(10,18) and out.bgra[:2]==bytes((11,0))

def test_scene_route_change_and_late_worker_results_cannot_start_movement():
 r=Recovery();r.vision_mode=True;r.start(frame(),0)
 assert r.step(frame(token=2),.1)[2]=='done' and not r.active
 gate=__import__('threading').Event()
 scout=Scout(lambda image:(gate.wait(.5),assessment())[1])
 scout.request(Image(1,1,bytes(4)),frame(),0);scout.cancel();gate.set()
 for _ in range(100):
  result=scout.poll()
  if not scout.busy:break
  time.sleep(.001)
 assert result is None and not scout.busy

def test_palette_v2_remains_supported_after_v3_extension():
 import binascii
 data=[2,1,0,1,0,128,200,0];crc=binascii.crc_hqx(bytes(data),0xffff)
 data +=[crc%256,crc//256]
 bits=''.join(format(v,'08b') for v in data)+'0'
 colors=[(255,0,255),(0,255,255),(255,255,0)]+[tuple(int(v)*255 for v in bits[i:i+3]) for i in range(0,81,3)]
 assert decode_colors(colors).protocol==2

def test_async_session_scan_approves_only_current_pose_and_guard_loss_releases_keys():
 from navigate import Session
 from test_windows_navigation import MenuBackend
 class Backend(MenuBackend):
  def __init__(self):super().__init__();self.captures=0
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence)
  def capture(self,hwnd,full=False):assert full;self.captures+=1;return Image(2,2,bytes(16))
 b=Backend();session=Session(b,vision=True,camera=True);session.scout=Scout(lambda image:assessment())
 from test_navigation_setup import ReadyChecker
 session.setup_checker=ReadyChecker()
 session.start(now=0)
 for i in range(145):
  session.tick(now=i*.05)
  if session.vision_ticket is not None:break
 assert session.policy.recovery.phase=='survey' and not b.keys and b.captures==1
 for j in range(100):
  time.sleep(.001);session.tick(now=i*.05+.05+j*.001)
  if session.policy.recovery.phase!='survey':break
 assert b.keys=={'S'} and session.policy.recovery.side==1
 b.focus=False;session.tick(now=i*.05+.2)
 assert not b.keys and not session.policy.armed and not session.policy.recovery.active


def test_stale_scene_and_camera_mouse_control_block_recovery():
 from navigate import Session,Windows
 from test_windows_navigation import MenuBackend,ready
 class Backend(MenuBackend):
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence)
 b=Backend();session=Session(b,vision=True,camera=True);session.policy.step(frame(1),0);session.policy.step(frame(2),.1,toggle=True);b.sequence=2
 session.policy.recovery.start(frame(),0)
 session.scout.generation=1;session.scout.busy=True;session.vision_ticket=1
 session.scout.results.put((1,0,frame(),assessment(),None))
 session.tick(now=20)
 assert not b.keys and not session.policy.armed and 'stale' in session.message
 class API:
  def GetAsyncKeyState(self,key):return 0x8000 if key==2 else 0
 w=Windows.__new__(Windows);w.user=API();w.old_keys=set()
 assert w.hotkeys(None,None)==(False,False,True)


def test_camera_change_during_countdown_cannot_arm_vision_mode():
 from navigate import Session
 from test_windows_navigation import MenuBackend
 class Backend(MenuBackend):
  camera_moved=True
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence)
 from test_navigation_setup import ReadyChecker
 b=Backend();s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker();s.start(now=0)
 s.tick(now=0);b.camera_moved=False;s.tick(now=5)
 assert not s.policy.armed and not b.keys and s.start_at is None and 'camera' in s.message.lower()


def test_palette_v3_still_decodes_and_auto_locates_after_v4_extension():
 import binascii
 from test_telemetry_capture import raster
 from telemetry import locate_strip
 data=[3,1,0,1,0,128,200,0,12,7];crc=binascii.crc_hqx(bytes(data),0xffff)
 data +=[crc%256,crc//256]
 bits=''.join(format(v,'08b') for v in data)
 colors=[(255,0,255),(0,255,255),(255,255,0)]+[tuple(int(v)*255 for v in bits[i:i+3]) for i in range(0,96,3)]
 f,hint=locate_strip(raster(colors))
 assert f.protocol==3 and f.context==12 and f.route_token==7 and hint.protocol==3


if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):fn();print('ok',name)
