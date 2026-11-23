"""Windows dependency diagnosis/remediation, isolated from keyboard control."""
import os
import pathlib
import queue
import re
import shutil
import subprocess
import threading
import time
from vision import MODEL, check_setup, warm_up


class Cancelled(RuntimeError):
    pass


def run_command(args, cancel, report, timeout=1800):
    """No shell; drain output without blocking the Tk/UI or cancellation thread."""
    if cancel.is_set():raise Cancelled('Setup cancelled')
    process=subprocess.Popen(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                             creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0),
                             env={**os.environ,'OLLAMA_HOST':'127.0.0.1:11434'})
    lines=queue.Queue()
    def drain():
        try:
            for line in iter(lambda:process.stdout.read(512),b''):
                lines.put(line.decode('utf-8','replace').replace('\r',' ').strip()[-400:])
        except (ValueError,OSError):pass
        finally:process.stdout.close()
    threading.Thread(target=drain,daemon=True).start()
    deadline=time.monotonic()+timeout
    try:
        while process.poll() is None:
            if cancel.wait(.1):raise Cancelled('Setup cancelled')
            if time.monotonic()>deadline:raise RuntimeError('Installation timed out; retry Diagnostic.')
            # Keep UI progress bounded, including noisy model download output.
            latest=None
            while True:
                try:latest=lines.get_nowait()
                except queue.Empty:break
            if latest:report(latest)
        if process.returncode:raise RuntimeError('Setup command failed (exit %s). Check network/Windows installer permissions; retry Diagnostic or install Ollama from https://ollama.com/download/windows'%process.returncode)
    finally:
        if process.poll() is None:
            process.terminate()
            try:process.wait(timeout=3)
            except subprocess.TimeoutExpired:process.kill()
        # The reader owns the pipe: closing here could block on an installer child
        # that inherited stdout and is still finishing after winget was cancelled.


def ollama_path():
    found=shutil.which('ollama')
    if found:return found
    local=os.environ.get('LOCALAPPDATA','')
    candidate=pathlib.Path(local)/'Programs'/'Ollama'/'ollama.exe'
    return str(candidate) if local and candidate.is_file() else None


def remediate(cancel, report, check=check_setup, runner=run_command, find=ollama_path):
    """Install only when diagnosis fails; existing working installations are untouched."""
    try:return check()
    except Exception as error:report(str(error))
    if cancel.is_set():raise Cancelled('Setup cancelled')
    if os.name!='nt':raise RuntimeError('Automatic setup runs on the Windows PC running WoW.')
    exe=find()
    if not exe:
        winget=shutil.which('winget')
        if not winget:raise RuntimeError('Windows App Installer/winget is missing. Install App Installer from Microsoft Store, then retry Diagnostic. Ollama: https://ollama.com/download/windows')
        if shutil.disk_usage(os.environ.get('LOCALAPPDATA',str(pathlib.Path.home()))).free<10*1024**3:
            raise RuntimeError('Free at least 10 GB on the Windows system drive, then retry Diagnostic.')
        report('Installing Ollama with Windows Package Manager...')
        runner([winget,'install','--id','Ollama.Ollama','--exact','--silent','--accept-package-agreements','--accept-source-agreements','--disable-interactivity'],cancel,report)
        exe=find()
        if not exe:raise RuntimeError('Ollama installation did not expose ollama.exe. Restart this tool and retry Diagnostic.')
    if cancel.is_set():raise Cancelled('Setup cancelled')
    # Existing service is reused. Start the local server only when its HTTP endpoint is unavailable.
    import urllib.request
    from vision import NoRedirect
    try:
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
        with opener.open('http://127.0.0.1:11434/api/tags',timeout=2):pass
        reachable=True
    except Exception:reachable=False
    if not reachable:
        report('Starting the local Ollama service...')
        subprocess.Popen([exe,'serve'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,
                         creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0),
                         env={**os.environ,'OLLAMA_HOST':'127.0.0.1:11434'})
        for _ in range(40):
            if cancel.wait(.25):raise Cancelled('Setup cancelled')
            try:
                with opener.open('http://127.0.0.1:11434/api/tags',timeout=1):pass
                break
            except Exception:continue
        else:raise RuntimeError('Ollama did not start. Open Ollama from Windows Start, then retry Diagnostic.')
    try:return check()
    except Exception:pass
    if shutil.disk_usage(os.environ.get('LOCALAPPDATA',str(pathlib.Path.home()))).free<4*1024**3:
        raise RuntimeError('Free at least 4 GB for the vision model, then retry Diagnostic.')
    report('Downloading/verifying '+MODEL+' (about 3.2 GB; first setup can take several minutes)...')
    runner([exe,'pull',MODEL],cancel,report)
    if cancel.is_set():raise Cancelled('Setup cancelled')
    return check()


def remediate_and_warm(cancel, report, repair=remediate, warm=warm_up):
    """Healthy setup, then load the model so the first scene check is not slowed by a cold start."""
    result=repair(cancel, report)
    if cancel.is_set():raise Cancelled('Setup cancelled')
    report('Loading the vision model into memory (the first load can take a minute)...')
    try:loaded=warm()
    except Exception as error:
        return result+' Model warm-up failed (%s); the first scene check may be slow.'%error
    if cancel.is_set():raise Cancelled('Setup cancelled')
    return result+' '+loaded


class SetupChecker:
    """Single cancellable worker; cancelled/stale completions cannot start navigation."""
    def __init__(self, repair=remediate_and_warm):
        self.repair=repair
        self.generation=0
        self.busy=False
        self.results=queue.Queue()
        self.cancelled=threading.Event()
        self.progress=''
        self.log=[]

    def cancel(self):
        self.generation+=1
        self.cancelled.set()

    def request(self,image,packet,now):
        if self.busy:return None
        self.generation+=1
        ticket=self.generation
        self.busy=True
        self.log=[]
        self.progress='Diagnosing local AI setup...'
        self.cancelled=threading.Event()
        cancelled=self.cancelled
        def report(message):
            if ticket==self.generation:
                message=re.sub(r'\x1b\[[0-?]*[ -/]*[@-~]','',str(message))[-500:]
                self.progress=message
                self.log.append(message)
                del self.log[:-60]
        def work():
            result=error=None
            try:
                result=self.repair(cancelled,report)
                report(result)
            except Exception as exc:
                error=str(exc)
                report(error)
            self.results.put((ticket,now,packet,result,error))
        threading.Thread(target=work,daemon=True).start()
        return ticket

    def poll(self):
        try:value=self.results.get_nowait()
        except queue.Empty:return None
        self.busy=False
        return value if value[0]==self.generation else None
