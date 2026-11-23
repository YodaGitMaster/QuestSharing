"""Dependency repair contracts and cancelled/failed setup must never arm movement."""
import io,json,pathlib,sys,threading,time,types
from unittest.mock import patch
sys.path[:0]=[str(pathlib.Path(__file__).resolve().parents[1]/'companion')]
from vision import MODEL,check_setup
from setup_support import SetupChecker,Cancelled,remediate,run_command
from navigate import Session


class ReadyChecker:
    def __init__(self,error=None):self.result=None;self.progress='Fixture setup ready';self.error=error
    def cancel(self):self.result=None
    def request(self,image,packet,now):self.result=(1,now,packet,'Fixture setup ready',self.error);return 1
    def poll(self):result=self.result;self.result=None;return result


def test_local_model_diagnosis_requires_exact_model_and_vision_capability():
 class Opener:
  def __init__(self,models=None,caps=None):self.models=models;self.caps=caps;self.urls=[]
  def open(self,request,timeout):
   assert timeout==5;self.urls.append(request.full_url)
   if request.full_url.endswith('/tags'):return io.BytesIO(json.dumps({'models':self.models}).encode())
   assert json.loads(request.data)=={'model':MODEL}
   return io.BytesIO(json.dumps({'capabilities':self.caps}).encode())
 good=Opener([{'name':MODEL}],['completion','vision'])
 assert 'vision support' in check_setup(good) and all(u.startswith('http://127.0.0.1:11434/') for u in good.urls)
 for opener,expected in ((Opener([{'name':'qwen3:8b'}],['vision']),'Model missing'),(Opener([{'name':MODEL}],['completion']),'Vision support')):
  try:check_setup(opener)
  except ValueError as error:assert expected in str(error)
  else:raise AssertionError('Invalid model accepted')


def test_healthy_setup_does_not_run_installers():
 assert remediate(threading.Event(),lambda m:None,check=lambda:'ready',runner=lambda *a:(_ for _ in ()).throw(AssertionError()))=='ready'


def test_missing_dependencies_install_exact_ollama_and_one_local_model():
 import setup_support as module
 state={'installed':False,'model':False};commands=[];messages=[]
 def check():
  if not state['model']:raise ValueError('Model missing')
  return 'ready'
 def runner(args,cancel,report):
  commands.append(args)
  if 'install' in args:state['installed']=True
  if 'pull' in args:state['model']=True
 class Opener:
  def open(self,*args,**kwargs):return io.BytesIO(b'{}')
 fake_os=types.SimpleNamespace(name='nt',environ={})
 with patch.object(module,'os',fake_os),patch('shutil.which',return_value='winget.exe'),patch('shutil.disk_usage',return_value=types.SimpleNamespace(free=20*1024**3)),patch('urllib.request.build_opener',return_value=Opener()):
  result=remediate(threading.Event(),messages.append,check=check,runner=runner,find=lambda:'ollama.exe' if state['installed'] else None)
 assert result=='ready' and len(commands)==2
 assert commands[0][:4]==['winget.exe','install','--id','Ollama.Ollama']
 assert '--exact' in commands[0] and commands[1]==['ollama.exe','pull',MODEL]


def test_missing_winget_and_low_disk_give_actionable_errors():
 import setup_support as module
 fake_os=types.SimpleNamespace(name='nt',environ={})
 for winget,free,expected in ((None,20,'App Installer'),('winget',1,'10 GB')):
  with patch.object(module,'os',fake_os),patch('shutil.which',return_value=winget),patch('shutil.disk_usage',return_value=types.SimpleNamespace(free=free*1024**3)):
   try:remediate(threading.Event(),lambda m:None,check=lambda:(_ for _ in ()).throw(ValueError('missing')),find=lambda:None)
   except RuntimeError as error:assert expected in str(error)
   else:raise AssertionError('Missing prerequisite accepted')


def test_install_failure_stays_stopped_and_never_starts_countdown():
 from test_windows_navigation import MenuBackend
 b=MenuBackend();s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker('download failed')
 s.start(now=0);assert s.setup_pending and s.start_at is None and not b.keys
 s.tick(now=.1)
 assert not s.setup_pending and s.start_at is None and not s.policy.armed and not b.keys and 'download failed' in s.message


def test_ai_start_waits_for_setup_then_countdown_and_live_feedback():
 from test_windows_navigation import MenuBackend
 from test_vision import frame
 class Backend(MenuBackend):
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence)
 b=Backend();s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker()
 s.start(now=0);assert s.start_at is None
 s.tick(now=1);assert s.start_at==6 and not b.keys and not s.policy.armed
 s.tick(now=5.9);assert not b.keys
 s.tick(now=6);assert s.policy.armed and b.keys=={'W'}


def test_diagnostic_repairs_in_basic_mode_without_arming_or_countdown():
 from test_windows_navigation import MenuBackend
 s=Session(MenuBackend());s.setup_checker=ReadyChecker()
 s.check_setup(ai=True,now=0);assert s.setup_pending
 s.tick(now=1);assert not s.policy.armed and s.start_at is None and not s.setup_pending
 assert 'Fixture setup ready' in s.setup_status and 'Python:' in s.diagnostics()


def test_basic_start_needs_no_model_or_installer():
 from test_windows_navigation import MenuBackend
 s=Session(MenuBackend());s.start(now=0)
 assert s.start_at==5 and not s.setup_pending and 'no Ollama/model required' in s.setup_status


def test_stop_discards_late_setup_completion():
 from test_windows_navigation import MenuBackend
 gate=threading.Event()
 checker=SetupChecker(lambda cancel,report:(gate.wait(1),'ready')[1])
 s=Session(MenuBackend(),vision=True,camera=True);s.setup_checker=checker
 s.start(now=0);s.stop();gate.set()
 for _ in range(100):
  s.tick(now=1)
  if not checker.busy:break
  time.sleep(.001)
 assert not checker.busy and not s.setup_pending and s.start_at is None and not s.policy.armed and not s.backend.keys


def test_cancelled_installer_command_does_not_spawn():
 event=threading.Event();event.set()
 with patch('subprocess.Popen',side_effect=AssertionError('should not spawn')):
  try:run_command(['never'],event,lambda m:None)
  except Cancelled:pass
  else:raise AssertionError('Cancellation ignored')


def test_running_command_cancel_terminates_child_and_service_host_is_local():
 from setup_support import run_command
 event=threading.Event()
 class Process:
  returncode=None
  stdout=io.BytesIO(b'progress\n')
  terminated=False
  def poll(self):event.set();return self.returncode
  def terminate(self):self.terminated=True;self.returncode=-1
  def wait(self,timeout):return self.returncode
 p=Process()
 with patch('subprocess.Popen',return_value=p) as spawn:
  try:run_command(['ollama','pull',MODEL],event,lambda m:None)
  except Cancelled:pass
  else:raise AssertionError('Cancellation ignored')
 assert p.terminated and spawn.call_args.kwargs['env']['OLLAMA_HOST']=='127.0.0.1:11434'


def test_ai_start_explains_missing_game_probe_setting_before_movement():
 from test_windows_navigation import MenuBackend
 from test_vision import frame
 class Backend(MenuBackend):
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence,context=12)
 b=Backend();s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker()
 s.start(now=0)
 for i in range(102):s.tick(now=i*.05)
 assert not s.policy.armed and not b.keys and 'Probe nearby walking detours' in s.message


def test_missing_service_is_started_locally_before_model_pull():
 import setup_support as module
 state={'model':False};commands=[]
 def check():
  if not state['model']:raise ValueError('missing')
  return 'ready'
 def runner(args,cancel,report):commands.append(args);state['model']=True
 class Opener:
  calls=0
  def open(self,*args,**kwargs):
   self.calls+=1
   if self.calls==1:raise OSError('offline')
   return io.BytesIO(b'{}')
 opener=Opener()
 fake_os=types.SimpleNamespace(name='nt',environ={'LOCALAPPDATA':'/tmp'})
 with patch.object(module,'os',fake_os),patch('shutil.disk_usage',return_value=types.SimpleNamespace(free=20*1024**3)),patch('urllib.request.build_opener',return_value=opener),patch('subprocess.Popen') as spawn:
  assert remediate(threading.Event(),lambda m:None,check=check,runner=runner,find=lambda:'ollama.exe')=='ready'
 assert spawn.call_args.args[0]==['ollama.exe','serve']
 assert spawn.call_args.kwargs['env']['OLLAMA_HOST']=='127.0.0.1:11434'
 assert commands==[['ollama.exe','pull',MODEL]]


def test_failed_model_download_is_not_reported_ready():
 import setup_support as module
 class Opener:
  def open(self,*args,**kwargs):return io.BytesIO(b'{}')
 def failure(*args):raise RuntimeError('network download failed')
 fake_os=types.SimpleNamespace(name='nt',environ={})
 with patch.object(module,'os',fake_os),patch('shutil.disk_usage',return_value=types.SimpleNamespace(free=20*1024**3)),patch('urllib.request.build_opener',return_value=Opener()):
  try:remediate(threading.Event(),lambda m:None,check=lambda:(_ for _ in ()).throw(ValueError('missing')),runner=failure,find=lambda:'ollama.exe')
  except RuntimeError as error:assert 'network download failed' in str(error)
  else:raise AssertionError('Download failure ignored')


def test_cancel_does_not_wait_for_background_installer_pipe_to_close():
 event=threading.Event();release=threading.Event();lock=threading.Lock()
 class Pipe:
  def read(self,size):
   with lock:release.wait(1)
   return b''
  def close(self):
   with lock:pass
 class Process:
  returncode=None;stdout=Pipe()
  def poll(self):event.set();return self.returncode
  def terminate(self):self.returncode=-1
  def wait(self,timeout):return self.returncode
 start=time.monotonic()
 try:
  with patch('subprocess.Popen',return_value=Process()):
   try:run_command(['winget','install'],event,lambda m:None)
   except Cancelled:pass
  assert time.monotonic()-start<.5
 finally:release.set()


def test_healthy_model_diagnostic_cannot_hide_missing_game_requirements():
 from test_windows_navigation import MenuBackend
 from test_vision import frame
 class Backend(MenuBackend):
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence,context=12)
 s=Session(Backend(),vision=True,camera=True);s.setup_checker=ReadyChecker()
 s.check_setup(ai=True,now=0);s.tick(now=.1)
 assert 'Probe nearby walking detours' in s.message
 assert not s.message.startswith('Setup passed.')
 assert 'Game checks:' in s.diagnostics()
 assert s.start_at is None and not s.policy.armed


def test_diagnostic_preserves_the_stop_reason_even_when_dependencies_pass():
 from test_windows_navigation import MenuBackend
 from test_vision import frame
 class Backend(MenuBackend):
  context=140
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence,context=self.context)
 b=Backend();s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker()
 s.start(now=0)
 for i in range(102):s.tick(now=i*.05)
 assert s.policy.armed
 b.context=136;s.tick(now=5.2)
 assert not s.policy.armed and not b.keys and 'known ground state' in s.message
 s.check_setup(ai=True,now=5.3);s.tick(now=5.4)
 report=s.diagnostics()
 assert 'Last navigation stop:' in report and 'known ground state' in report
 assert 'context=136' in report


def test_model_ready_without_game_feedback_is_pending_not_all_good():
 from test_windows_navigation import MenuBackend
 b=MenuBackend();b.focus=False
 s=Session(b,vision=True,camera=True);s.setup_checker=ReadyChecker()
 s.check_setup(ai=True,now=0);s.tick(now=.1)
 assert 'Focus WoW' in s.message and 'AI dependencies ready' in s.message
 assert not s.policy.armed and s.start_at is None


def test_inference_failure_is_not_misreported_as_missing_model():
 from test_windows_navigation import MenuBackend
 from test_vision import frame
 class Backend(MenuBackend):
  def read(self,hwnd):self.sequence+=1;return frame(self.sequence)
 b=Backend();s=Session(b,vision=True,camera=True)
 s.setup_status='Ollama running; model installed with vision support.'
 s.policy.step(frame(1),0);s.policy.step(frame(2),.1,toggle=True);b.sequence=2
 s.policy.recovery.start(frame(2),.1)
 s.scout.generation=1;s.scout.busy=True;s.vision_ticket=1
 s.scout.results.put((1,.1,frame(2),None,'out of memory'))
 s.tick(now=.2)
 assert not b.keys and not s.policy.armed
 assert 'out of memory' in s.message and 'out of memory' in s.last_navigation_stop
 assert 'pull qwen' not in s.vision_status and 'start Ollama' not in s.vision_status



def test_setup_loads_the_model_once_and_warm_up_failure_is_not_fatal():
 from setup_support import remediate_and_warm
 messages=[]
 result=remediate_and_warm(threading.Event(),messages.append,repair=lambda c,r:'Ollama ready.',warm=lambda:'Vision model loaded in 2.0 s.')
 assert result=='Ollama ready. Vision model loaded in 2.0 s.' and any('Loading the vision model' in m for m in messages)
 def broken():raise TimeoutError('timed out')
 result=remediate_and_warm(threading.Event(),messages.append,repair=lambda c,r:'Ollama ready.',warm=broken)
 assert 'warm-up failed' in result and 'timed out' in result
 cancel=threading.Event();cancel.set()
 try:remediate_and_warm(cancel,messages.append,repair=lambda c,r:'Ollama ready.',warm=lambda:'loaded')
 except Cancelled:pass
 else:raise AssertionError('cancelled setup must not report ready')


def test_warm_up_request_is_local_and_keeps_the_model_loaded():
 from vision import warm_up,KEEP_ALIVE
 class Opener:
  def open(self,request,timeout):
   assert request.full_url=='http://127.0.0.1:11434/api/generate' and timeout==180
   body=json.loads(request.data)
   assert body=={'model':MODEL,'keep_alive':KEEP_ALIVE,'stream':False},'empty prompt only loads the model'
   return io.BytesIO(json.dumps({'done':True,'done_reason':'load'}).encode())
 assert warm_up(Opener()).startswith('Vision model loaded in')
 class Unfinished:
  def open(self,request,timeout):return io.BytesIO(json.dumps({'done':False}).encode())
 try:warm_up(Unfinished())
 except ValueError:pass
 else:raise AssertionError('unfinished warm-up accepted')


if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):fn();print('ok',name,flush=True)
