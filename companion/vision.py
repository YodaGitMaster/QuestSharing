"""Local-only scene estimates through Ollama; model output is data, never keyboard commands."""
import base64
import json
import math
import queue
import struct
import threading
import time
import urllib.request
import urllib.error
import zlib
from dataclasses import dataclass, field
from telemetry import Image
from tuning import T

MODEL = "qwen2.5vl:3b"
ENDPOINT = "http://127.0.0.1:11434/api/chat"
# Keep the model in memory between occasional scans; a cold load can take longer than a scan.
KEEP_ALIVE = "30m"
TERRAINS = {"dry", "obstacle", "water", "drop", "unknown"}
SCHEMA = {"type":"object", "additionalProperties":False, "required":["camera_forward","left","center","right","jumpable","notes"], "properties":{
    "camera_forward":{"type":"boolean"}, "jumpable":{"type":"boolean"}, "notes":{"type":"string"},
    **{side:{"type":"object","additionalProperties":False,"required":["terrain","confidence","enemy_risk","enemy_confidence"],"properties":{
        "terrain":{"type":"string","enum":sorted(TERRAINS)},"confidence":{"type":"number","minimum":0,"maximum":1},"enemy_risk":{"type":"number","minimum":0,"maximum":1},"enemy_confidence":{"type":"number","minimum":0,"maximum":1}}} for side in ("left","center","right")}}}
PROMPT = """Assess this World of Warcraft GAME SCENE, not the map, minimap or colored telemetry strip.
The user must face the camera forward along the avatar's heading. Say camera_forward=false if uncertain.
For left/center/right, assess the immediate visible ground corridor ahead of the avatar, not the skyline.
dry means visibly clear dry ground; obstacle means a wall, trunk, rock or solid obstruction;
water means water; drop means a visible ledge or unsafe discontinuity; unknown means you cannot tell.
Do not call grass, shadows or unseen ground certainly clear. Confidence is an estimate, not a guarantee.
Set jumpable=true ONLY for a low obstacle directly on the forward route with visible dry landing ground;
never for walls, water, drops or unseen landings.
Also estimate enemy_risk (0 minimal, 1 dense hostile pack/poor clearance) and enemy_confidence for each corridor.
Use visible hostile red/orange NPC nameplates and creature placement; do not label friendly/neutral units or players as hostile merely by appearance.
Consider spacing between groups: the middle may be best when enemies are on both sides. Hidden enemies and aggro ranges cannot be certified.
If hostility/spacing is unclear use enemy_confidence=0, not a claim of safety. Report uncertainty. Return only the requested JSON."""


@dataclass(frozen=True)
class Assessment:
    camera_forward: bool
    sides: dict
    jumpable: bool
    notes: str
    enemy: dict = field(default_factory=dict)

    def enemy_risk(self,side):
        value=self.enemy.get(side)
        return value[0] if self.camera_forward and value and value[1]>=T.enemy_confidence else None

    def clear(self, side):
        terrain, confidence = self.sides[side]
        return self.camera_forward and terrain == "dry" and confidence >= T.terrain_confidence

    def summary(self):
        return " | ".join("%s: %s %.0f%%" % (name, *self.sides[name][:1], self.sides[name][1]*100)
                          for name in ("left","center","right")) + ("\nEnemy score (estimate): "+", ".join("%s %s"%(n,"unknown" if self.enemy_risk(n) is None else "%.2f"%self.enemy_risk(n)) for n in ("left","center","right")) if self.enemy else "") + "\n" + self.notes


def parse_assessment(value):
    if type(value) is not dict or set(value) != set(SCHEMA['required']):
        raise ValueError("Vision returned missing or unexpected fields")
    if type(value['camera_forward']) is not bool or type(value['jumpable']) is not bool or type(value['notes']) is not str:
        raise ValueError("Invalid vision types")
    sides,enemy = {},{}
    for name in ('left','center','right'):
        row=value[name]
        if type(row) is not dict or set(row) not in ({'terrain','confidence'},{'terrain','confidence','enemy_risk','enemy_confidence'}) or row['terrain'] not in TERRAINS:
            raise ValueError("Invalid terrain estimate")
        confidence=row['confidence']
        if type(confidence) not in (int,float) or not math.isfinite(confidence) or not 0<=confidence<=1:
            raise ValueError("Invalid confidence")
        sides[name]=(row['terrain'],float(confidence))
        if 'enemy_risk' in row:
            for key in ('enemy_risk','enemy_confidence'):
                v=row[key]
                if type(v) not in (int,float) or not math.isfinite(v) or not 0<=v<=1:raise ValueError('Invalid enemy risk estimate')
            enemy[name]=(float(row['enemy_risk']),float(row['enemy_confidence']))
    return Assessment(value['camera_forward'],sides,value['jumpable'],value['notes'].replace('\n',' ')[:300],enemy)


def portrait(image):
    """Centre column, full height, about 9:16: the ground ahead without the side clutter; smaller than the whole screen."""
    width=min(image.width,max(1,round(image.height*T.picture_width)))
    if width>=image.width:return image
    x0=(image.width-width)//2
    rows=[image.bgra[(y*image.width+x0)*4:(y*image.width+x0+width)*4] for y in range(image.height)]
    return Image(width,image.height,b''.join(rows))


def png(image):
    """Downsample BGRA to an in-memory RGB PNG; no screenshot files or extra packages."""
    step=max(1, math.ceil(max(image.width/960,image.height/540)))
    width,height=len(range(0,image.width,step)),len(range(0,image.height,step))
    rows=bytearray()
    for y in range(0,image.height,step):
        rows.append(0)
        for x in range(0,image.width,step):
            p=(y*image.width+x)*4
            rows.extend((image.bgra[p+2],image.bgra[p+1],image.bgra[p]))
    def chunk(kind,data):
        return struct.pack('!I',len(data))+kind+data+struct.pack('!I',zlib.crc32(kind+data)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('!2I5B',width,height,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(rows)))+chunk(b'IEND',b'')


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):
        raise urllib.error.URLError("Vision redirects are disabled: screenshots must stay local")


def check_setup(opener=None):
    """Read-only local service/model checks; never install or download anything."""
    opener=opener or urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    def call(path,body=None):
        request=urllib.request.Request("http://127.0.0.1:11434"+path,
            None if body is None else json.dumps(body).encode(),{'Content-Type':'application/json'})
        with opener.open(request,timeout=5) as response:raw=response.read(1024*1024+1)
        if len(raw)>1024*1024:raise ValueError('Ollama setup response too large')
        return json.loads(raw)
    try:
        tags=call('/api/tags')
        models=tags.get('models') if isinstance(tags,dict) else None
        if not isinstance(models,list):raise ValueError('Invalid Ollama model list')
        if not any(isinstance(m,dict) and MODEL in (m.get('name'),m.get('model')) for m in models):
            raise ValueError('Model missing. In PowerShell run: ollama pull '+MODEL)
        details=call('/api/show',{'model':MODEL})
        capabilities=details.get('capabilities') if isinstance(details,dict) else None
        if not isinstance(capabilities,list) or 'vision' not in capabilities:
            raise ValueError('Vision support not confirmed. Update Ollama and run: ollama pull '+MODEL)
    except urllib.error.HTTPError as error:
        raise ValueError('Ollama setup request failed (HTTP %s). Update/restart Ollama and retry.'%error.code) from error
    except (urllib.error.URLError,TimeoutError,OSError) as error:
        raise ValueError('Ollama unavailable. Install/open Ollama for Windows, then retry setup.') from error
    return 'Ollama running; '+MODEL+' installed with vision support. Scene accuracy is not tested.'


def warm_up(opener=None, timeout=180):
    """Load the model into memory once (empty prompt), so the first live scene check is not a cold start."""
    opener=opener or urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    body={'model':MODEL,'keep_alive':KEEP_ALIVE,'stream':False}
    request=urllib.request.Request("http://127.0.0.1:11434/api/generate",json.dumps(body).encode(),{'Content-Type':'application/json'})
    started=time.monotonic()
    with opener.open(request,timeout=timeout) as response:raw=response.read(1024*1024+1)
    if len(raw)>1024*1024:raise ValueError('Model warm-up response too large')
    value=json.loads(raw)
    if not isinstance(value,dict) or value.get('done') is not True:raise ValueError('Model warm-up did not finish')
    return 'Vision model loaded in %.1f s.'%(time.monotonic()-started)


def analyze(image, opener=None):
    body={'model':MODEL,'stream':False,'format':SCHEMA,'options':{'temperature':0},'keep_alive':KEEP_ALIVE,
          'messages':[{'role':'user','content':PROMPT,'images':[base64.b64encode(png(portrait(image))).decode('ascii')]}]}
    request=urllib.request.Request(ENDPOINT,json.dumps(body).encode(),{'Content-Type':'application/json'})
    opener=opener or urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    with opener.open(request,timeout=30) as response:
        raw=response.read(1024*1024+1)
    if len(raw)>1024*1024:raise ValueError('Vision response too large')
    value=json.loads(raw)
    if value.get('done') is not True:raise ValueError('Vision response is incomplete')
    return parse_assessment(json.loads(value['message']['content']))


class Scout:
    """One daemon request; generation invalidation prevents a late result restarting movement."""
    def __init__(self, analyzer=analyze):
        self.analyzer,self.generation,self.busy,self.results=analyzer,0,False,queue.Queue()
        self.last_seconds=None

    def cancel(self):self.generation+=1

    def request(self,image,packet,now):
        if self.busy:return None
        self.generation+=1;ticket=self.generation;self.busy=True
        def work():
            result,error=None,None
            started=time.monotonic()
            try:result=self.analyzer(image)
            except Exception as exc:error=str(exc)
            if ticket==self.generation:self.last_seconds=time.monotonic()-started
            self.results.put((ticket,now,packet,result,error))
        threading.Thread(target=work,daemon=True).start()
        return ticket

    def poll(self):
        try:value=self.results.get_nowait()
        except queue.Empty:return None
        self.busy=False
        return value if value[0]==self.generation else None
