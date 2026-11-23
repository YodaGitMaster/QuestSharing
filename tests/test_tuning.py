"""Manual tuning: JSON round trip, clamping, bad files, hot reload and real effect on the controller."""
import json,os,pathlib,sys,tempfile,time
sys.path[:0]=[str(pathlib.Path(__file__).resolve().parents[1]/'companion')]
import tuning
from tuning import Tuning,SPEC,T
from navigate import Controller
from telemetry import Frame

def frame(seq=1,distance=20,error=0,flags=1|4,context=4+8):
 return Frame(seq,flags,error,distance,3,context,1)

def test_extracted_windows_companion_imports_without_checkout_files():
 import importlib.util,io,subprocess,zipfile
 root=pathlib.Path(__file__).resolve().parents[1]
 spec=importlib.util.spec_from_file_location('companion_package',root/'tools/build_windows_companion.py')
 package=importlib.util.module_from_spec(spec);spec.loader.exec_module(package)
 version,data=package.build()
 with tempfile.TemporaryDirectory() as directory:
  with zipfile.ZipFile(io.BytesIO(data)) as archive:
   assert archive.testzip() is None
   archive.extractall(directory)
  folder=pathlib.Path(directory)/'QuestSharing-WindowsNavigation'
  assert (folder/'VERSION.txt').read_text().strip()==version
  result=subprocess.run([sys.executable,'-I','-c',
   'import sys;sys.path.insert(0,sys.argv[1]);import navigate,tuning;assert navigate.T is tuning.T',str(folder)],
   cwd=directory,capture_output=True,text=True)
  assert result.returncode==0,result.stderr

def test_defaults_match_old_constants_and_roundtrip():
 t=Tuning();assert t.heading_tolerance==.12 and t.fall_grace==.8 and t.correction_wait==.30
 p=os.path.join(tempfile.mkdtemp(),'t.json');t.set('turn_strength',.5);t.save(p)
 u=Tuning();assert 'Loaded' in u.load(p) and u.turn_strength==.5
 assert set(json.load(open(p)))==set(SPEC)

def test_out_of_range_unknown_and_broken_files_are_safe():
 t=Tuning();t.set('fall_grace',99);assert t.fall_grace==SPEC['fall_grace'][2]
 t.set('fall_grace',float('nan'));assert t.fall_grace==SPEC['fall_grace'][0]
 assert t.update({'nope':1,'turn_strength':'x','corner_zone':3})==['nope','turn_strength'] and t.corner_zone==3
 p=os.path.join(tempfile.mkdtemp(),'bad.json');open(p,'w').write('{oops')
 assert 'Could not read' in t.load(p) and t.corner_zone==3
 assert 'No saved' in t.load(p+'x')

def test_hand_edit_is_detected():
 p=os.path.join(tempfile.mkdtemp(),'t.json');t=Tuning();t.save(p);assert not t.changed_on_disk(p)
 time.sleep(.02);json.dump({'fall_grace':2},open(p,'w'));os.utime(p,(time.time()+5,time.time()+5))
 assert t.changed_on_disk(p) and 'Loaded' in t.load(p) and t.fall_grace==2 and not t.changed_on_disk(p)

def test_sensitivity_changes_when_controller_corrects():
 old=T.heading_tolerance
 try:
  c=Controller();c.step(frame(1),0);c.step(frame(2),.1,toggle=True)
  T.set('heading_tolerance',.5)
  keys,_=c.step(frame(3,error=.3),.2)
  assert 'A' not in keys and 'D' not in keys,'wide tolerance: no correction for .3 rad'
  T.set('heading_tolerance',.05)
  c=Controller();c.step(frame(1),0);c.step(frame(2),.1,toggle=True)
  keys,_=c.step(frame(3,error=.3),.2)
  assert 'A' in keys,'tight tolerance corrects the same error'
 finally:T.set('heading_tolerance',old)

if __name__=='__main__':
 for name,fn in sorted(list(globals().items())):
  if name.startswith('test_'):fn();print('ok',name)
