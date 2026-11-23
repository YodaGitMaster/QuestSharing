"""Four-button navigation menu; diagnostics contains setup and advanced controls."""
import tkinter as tk
from tkinter import ttk


class NavigationMenu:
    def __init__(self, session, dry_run=False, start_key="F8", stop_key="F9"):
        self.session,self.dry_run=session,dry_run
        self.closed=False
        self.after_id=self.copy_after_id=self.scan_after_id=None
        self.hidden_for_scan=False
        self.diagnostic_window=None
        self.root=tk.Tk()
        self.root.title('Quest Sharing Navigation')
        self.root.attributes('-topmost',True)
        self.root.geometry('480x410+80+80')
        self.root.minsize(440,390)
        self.root.protocol('WM_DELETE_WINDOW',self.close)
        body=ttk.Frame(self.root,padding=16)
        body.pack(fill='both',expand=True)
        ttk.Label(body,text='Waypoint navigation',font=('Segoe UI',14,'bold')).pack(anchor='w')
        self.mode=tk.StringVar(value='STOPPED')
        ttk.Label(body,textvariable=self.mode,font=('Segoe UI',10,'bold')).pack(anchor='w',pady=(8,0))
        self.status=tk.StringVar(value=session.message)
        ttk.Label(body,textvariable=self.status,wraplength=440,justify='left').pack(fill='x',pady=8)
        self.feedback=tk.StringVar()
        ttk.Label(body,textvariable=self.feedback,wraplength=440,justify='left').pack(fill='x',pady=(0,8))
        self.ai=tk.BooleanVar(value=session.policy.vision_enabled)
        self.ai_check=ttk.Checkbutton(body,text='AI assistance: obstacles and nearby mobs',variable=self.ai,command=self.set_ai)
        self.ai_check.pack(anchor='w')
        self.camera=tk.BooleanVar(value=session.camera_confirmed)
        self.camera_check=ttk.Checkbutton(body,text='My camera faces forward',variable=self.camera)
        self.camera_check.pack(anchor='w')
        ttk.Label(body,text='Set a waypoint in WoW. Start gives you 5 seconds to return.\nEscape stops. Diagnostic installs missing AI requirements.',wraplength=440,justify='left').pack(fill='x',pady=10)
        actions=ttk.Frame(body)
        actions.pack(fill='x',side='bottom')
        self.start_button=ttk.Button(actions,text='Start',command=self.start)
        self.stop_button=ttk.Button(actions,text='Stop',command=self.stop)
        self.diagnostic_button=ttk.Button(actions,text='Diagnostic',command=self.diagnostic)
        self.copy_button=ttk.Button(actions,text='Copy diagnostic',command=self.copy_diagnostics)
        for i,button in enumerate((self.start_button,self.stop_button,self.diagnostic_button,self.copy_button)):
            button.grid(row=i//2,column=i%2,sticky='ew',padx=3,pady=4)
        actions.columnconfigure(0,weight=1);actions.columnconfigure(1,weight=1)
        self.unstuck=tk.BooleanVar(value=session.policy.unstuck_enabled)
        self.use_vision=tk.BooleanVar(value=session.policy.vision_enabled)
        self.avoid_mobs=tk.BooleanVar(value=session.policy.avoid_mobs)
        self.jump=tk.BooleanVar(value=session.policy.jump_enabled)
        self.shortcuts=tk.BooleanVar(value=False)
        self.start_key=tk.StringVar(value=start_key);self.stop_key=tk.StringVar(value=stop_key)
        self.vision_status=tk.StringVar(value=session.vision_status)
        self.setup_status=tk.StringVar(value=session.setup_status)
        self.advanced_controls=[]
        self.render()
        self.after_id=self.root.after(50,self.tick)

    def set_ai(self):
        self.use_vision.set(self.ai.get());self.avoid_mobs.set(self.ai.get())
        self.unstuck.set(self.ai.get())
        self.render()

    def apply_options(self):
        self.session.policy.avoid_mobs=self.avoid_mobs.get()
        self.session.policy.vision_enabled=self.use_vision.get() or self.avoid_mobs.get()
        self.session.policy.jump_enabled=self.jump.get()
        self.session.policy.unstuck_enabled=self.unstuck.get() or self.session.policy.vision_enabled or self.jump.get()
        self.session.camera_confirmed=self.camera.get()

    def start(self):
        try:
            self.apply_options()
            if self.shortcuts.get() and self.start_key.get()==self.stop_key.get():
                self.session.stop('Choose different start and stop shortcut keys in Diagnostic.')
            elif self.session.policy.vision_enabled and not self.camera.get():
                self.session.stop('Face the camera forward and check its confirmation before Start.')
            else:self.session.start()
        except Exception as error:self.session.message='Could not start: '+str(error)
        self.render()

    def stop(self):
        if self.scan_after_id is not None:
            self.root.after_cancel(self.scan_after_id);self.scan_after_id=None
        try:self.session.stop()
        except Exception as error:self.session.message='Stopped; could not release keys: '+str(error)
        self.render()

    def diagnostic(self):
        self.stop()
        self.apply_options()
        if self.diagnostic_window is None or not self.diagnostic_window.winfo_exists():
            self.diagnostic_window=tk.Toplevel(self.root)
            self.diagnostic_window.title('Navigation diagnostic and repair')
            self.diagnostic_window.protocol('WM_DELETE_WINDOW',self.diagnostic_window.withdraw)
            self.diagnostic_window.geometry('560x650')
            self.diagnostic_window.attributes('-topmost',True)
            panel=ttk.Frame(self.diagnostic_window,padding=12);panel.pack(fill='both',expand=True)
            ttk.Label(panel,text='Automatic AI setup and repair',font=('Segoe UI',12,'bold')).pack(anchor='w')
            ttk.Label(panel,text='Checks Ollama and the vision model; installs missing requirements.\nFirst setup downloads about 3.2 GB plus Ollama. Stop cancels setup.\nWindows may show an installer prompt. No screenshots go to the cloud.',wraplength=520,justify='left').pack(fill='x',pady=8)
            self.diagnostic_text=tk.Text(panel,height=13,wrap='word',state='disabled')
            self.diagnostic_text.pack(fill='both',expand=True)
            advanced=ttk.LabelFrame(panel,text='Advanced options',padding=8);advanced.pack(fill='x',pady=8)
            self.advanced_controls=[]
            for text,var in (('Basic stuck recovery',self.unstuck),('AI obstacle recovery',self.use_vision),('Prefer small gaps between mobs',self.avoid_mobs),('Try a short jump',self.jump),('Enable unused function-key shortcuts',self.shortcuts)):
                control=ttk.Checkbutton(advanced,text=text,variable=var)
                control.pack(anchor='w');self.advanced_controls.append(control)
            fields=ttk.Frame(advanced);fields.pack(fill='x')
            choices=['F'+str(i) for i in range(1,13)]
            ttk.Label(fields,text='Start / stop keys').pack(side='left')
            self.key_choices=[]
            for var in (self.start_key,self.stop_key):
                control=ttk.Combobox(fields,textvariable=var,values=choices,state='readonly',width=6)
                control.pack(side='left',padx=8);self.key_choices.append(control)
            self.look_button=ttk.Button(advanced,text='Stopped scene preview (5 seconds)',command=self.look_ahead)
            self.look_button.pack(fill='x',pady=6);self.advanced_controls.append(self.look_button)
        self.diagnostic_window.deiconify();self.diagnostic_window.lift()
        self.session.check_setup(ai=True)
        self.render()

    def look_ahead(self):
        self.stop()
        self.session.message='Scene preview in 5 seconds: focus WoW; Escape cancels.'
        self.hidden_for_scan=True
        self.hide()
        self.scan_after_id=self.root.after(5000,self.capture_preview)
        self.render()

    def hide(self):
        self.root.withdraw()
        if self.diagnostic_window is not None and self.diagnostic_window.winfo_exists():self.diagnostic_window.withdraw()

    def capture_preview(self):
        self.scan_after_id=None
        try:self.session.look_ahead()
        except Exception as error:self.session.message='Preview failed: '+str(error)
        self.render()

    def render(self):
        running=self.session.policy.armed
        waiting=self.session.start_at is not None
        checking=self.session.setup_pending
        paused=running and self.session.policy.paused_at is not None
        self.mode.set(('DRY RUN — ' if self.dry_run else '')+('SETUP' if checking else 'STARTING' if waiting else 'PAUSED' if paused else 'STEERING' if running else 'STOPPED'))
        self.status.set(self.session.message)
        packet=self.session.packet
        if packet is not None and packet.flags&1:
            import math
            self.feedback.set('Next turn: %.1f yd | heading: %+.0f°'%(packet.distance,math.degrees(packet.error)))
        else:self.feedback.set(getattr(self.session.backend,'capture_status','Focus WoW to read the route.'))
        if self.session.camera_invalidated:
            self.camera.set(False);self.session.camera_invalidated=False
        self.vision_status.set(self.session.vision_status);self.setup_status.set(self.session.setup_status)
        busy=running or waiting or checking or self.scan_after_id is not None or self.session.vision_ticket is not None
        if (waiting or running) and not self.hidden_for_scan and ((waiting and self.session.policy.vision_enabled) or self.covers_strip()):
            self.hidden_for_scan=True;self.hide()
        if self.hidden_for_scan and not busy:
            self.hidden_for_scan=False;self.root.deiconify()
        for control in (self.start_button,self.diagnostic_button,self.ai_check,self.camera_check,*self.advanced_controls):
            control.configure(state='disabled' if busy else 'normal')
        if self.diagnostic_window is not None and self.diagnostic_window.winfo_exists():
            for control in self.key_choices:control.configure(state='readonly' if self.shortcuts.get() and not busy else 'disabled')
            text=self.session.diagnostics()
            if self.diagnostic_text.get('1.0','end-1c')!=text:
                self.diagnostic_text.configure(state='normal');self.diagnostic_text.delete('1.0','end');self.diagnostic_text.insert('1.0',text);self.diagnostic_text.configure(state='disabled')

    def covers_strip(self):
        """True when this always-on-top menu may hide the colored strip the companion reads from the screen."""
        if self.session.focused and self.session.packet is None:return True
        last=getattr(self.session.backend,'last_strip',None)
        if not last or last[1] is None:return False
        hint,geometry=last
        cells={4:59,3:35,2:30}.get(hint.protocol,5)
        left,top=geometry[0]+hint.x,geometry[1]+hint.y
        right,bottom=left+cells*hint.size,top+hint.height
        try:x,y,w,h=self.root.winfo_rootx(),self.root.winfo_rooty(),self.root.winfo_width(),self.root.winfo_height()
        except tk.TclError:return False
        return x<right and left<x+w and y<bottom and top<y+h

    def copy_diagnostics(self):
        self.root.clipboard_clear();self.root.clipboard_append(self.session.diagnostics())
        self.copy_button.configure(text='Copied')
        if self.copy_after_id is not None:self.root.after_cancel(self.copy_after_id)
        self.copy_after_id=self.root.after(2000,lambda:self.copy_button.configure(text='Copy diagnostic'))

    def tick(self):
        if self.closed:return
        try:self.session.tick(shortcuts=self.shortcuts.get(),start_key=self.start_key.get(),stop_key=self.stop_key.get())
        except Exception as error:
            try:self.session.stop('Stopped: '+str(error))
            except Exception as release_error:self.session.message='Stopped; input release failed: '+str(release_error)
        self.render()
        self.after_id=self.root.after(50,self.tick)

    def close(self):
        if self.closed:return
        self.closed=True
        try:self.session.stop('Closed')
        finally:
            for handle in (self.after_id,self.copy_after_id,self.scan_after_id):
                if handle is not None:self.root.after_cancel(handle)
            self.root.destroy()

    def run(self):
        try:self.root.mainloop()
        finally:self.close()


def run(session,**kwargs):NavigationMenu(session,**kwargs).run()
