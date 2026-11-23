"""Movable, always-on-top Tk navigation controls; no game keybindings required."""
import tkinter as tk
from tkinter import ttk


class NavigationMenu:
    def __init__(self, session, dry_run=False, start_key="F8", stop_key="F9"):
        self.session, self.dry_run = session, dry_run
        self.closed, self.after_id, self.copy_after_id = False, None, None
        self.scan_after_id=None
        self.hidden_for_scan=False
        self.root = tk.Tk()
        self.root.title("Quest Sharing Navigation")
        self.root.attributes("-topmost", True)
        self.root.geometry("480x710+80+80")
        self.root.minsize(480, 650)
        self.root.resizable(True, True)
        self.root.protocol("WM_DELETE_WINDOW", self.close)
        body = ttk.Frame(self.root, padding=16)
        body.pack(fill="both", expand=True)
        ttk.Label(body, text="Waypoint navigation", font=("Segoe UI", 14, "bold")).pack(anchor="w")
        self.mode = tk.StringVar(value="DRY RUN — no keys sent" if dry_run else "STOPPED")
        ttk.Label(body, textvariable=self.mode, font=("Segoe UI", 10, "bold")).pack(anchor="w", pady=(6, 0))
        self.status = tk.StringVar(value=session.message)
        ttk.Label(body, textvariable=self.status, wraplength=400, justify="left").pack(anchor="w", fill="x", pady=8)
        self.feedback = tk.StringVar(value="Waiting for WoW navigation feedback")
        ttk.Label(body, textvariable=self.feedback, wraplength=400, justify="left").pack(anchor="w", fill="x", pady=(0, 8))
        buttons = ttk.Frame(body)
        buttons.pack(fill="x", pady=(0, 12))
        self.start_button = ttk.Button(buttons, text="Start in 5 seconds", command=self.start)
        self.start_button.pack(side="left", expand=True, fill="x", padx=(0, 8))
        self.stop_button = ttk.Button(buttons, text="Stop", command=self.stop)
        self.stop_button.pack(side="left", expand=True, fill="x")
        self.unstuck = tk.BooleanVar(value=session.policy.unstuck_enabled)
        self.unstuck_check = ttk.Checkbutton(body, text="Try to get unstuck (experimental)", variable=self.unstuck)
        self.unstuck_check.pack(anchor="w", pady=(0, 8))
        self.use_vision=tk.BooleanVar(value=session.policy.vision_enabled)
        self.vision_check=ttk.Checkbutton(body,text="Use local vision estimates for recovery",variable=self.use_vision)
        self.vision_check.pack(anchor="w")
        self.avoid_mobs=tk.BooleanVar(value=session.policy.avoid_mobs)
        self.mobs_check=ttk.Checkbutton(body,text="Prefer gaps between hostile mobs (small detours)",variable=self.avoid_mobs)
        self.mobs_check.pack(anchor="w")
        self.camera=tk.BooleanVar(value=session.camera_confirmed)
        self.camera_check=ttk.Checkbutton(body,text="I aligned the camera forward",variable=self.camera)
        self.camera_check.pack(anchor="w")
        self.jump=tk.BooleanVar(value=session.policy.jump_enabled)
        self.jump_check=ttk.Checkbutton(body,text="Try a short jump on the route",variable=self.jump)
        self.jump_check.pack(anchor="w")
        self.look_button=ttk.Button(body,text="Look ahead in 5 seconds (local AI preview)",command=self.look_ahead)
        self.look_button.pack(fill="x",pady=(6,0))
        self.vision_status=tk.StringVar(value=session.vision_status)
        ttk.Label(body,textvariable=self.vision_status,wraplength=440,justify="left").pack(anchor="w",fill="x",pady=6)
        self.shortcuts = tk.BooleanVar(value=False)
        self.shortcut_check = ttk.Checkbutton(body, text="Enable optional keyboard shortcuts", variable=self.shortcuts)
        self.shortcut_check.pack(anchor="w")
        fields = ttk.Frame(body)
        fields.pack(fill="x", pady=6)
        ttk.Label(fields, text="Start/stop").pack(side="left")
        choices = ["F" + str(i) for i in range(1, 13)]
        self.start_key, self.stop_key = tk.StringVar(value=start_key), tk.StringVar(value=stop_key)
        self.start_choice = ttk.Combobox(fields, textvariable=self.start_key, values=choices, state="readonly", width=6)
        self.start_choice.pack(side="left", padx=(8, 16))
        ttk.Label(fields, text="Stop key").pack(side="left")
        self.stop_choice = ttk.Combobox(fields, textvariable=self.stop_key, values=choices, state="readonly", width=6)
        self.stop_choice.pack(side="left", padx=8)
        ttk.Label(body, text="Shortcuts also reach WoW: choose unused keys.\nEscape always stops. Clicking this menu stops movement.",
                  wraplength=400, justify="left").pack(anchor="w", pady=(0, 8))
        footer = ttk.Frame(body)
        footer.pack(fill="x")
        self.copy_button = ttk.Button(footer, text="Copy diagnostics", command=self.copy_diagnostics)
        self.copy_button.pack(side="left")
        ttk.Button(footer, text="Quit", command=self.close).pack(side="right")
        self.render()
        self.after_id = self.root.after(50, self.tick)

    def start(self):
        try:
            if self.shortcuts.get() and self.start_key.get() == self.stop_key.get():
                self.session.stop("Choose different start and stop shortcut keys.")
            elif (self.use_vision.get() or self.avoid_mobs.get()) and not self.camera.get():
                self.session.stop("Align the camera forward and check its confirmation before vision recovery.")
            else:
                self.session.policy.avoid_mobs=self.avoid_mobs.get()
                self.session.policy.vision_enabled=self.use_vision.get() or self.avoid_mobs.get()
                self.session.policy.jump_enabled=self.jump.get()
                self.session.camera_confirmed=self.camera.get()
                self.session.policy.unstuck_enabled = self.unstuck.get() or self.use_vision.get() or self.jump.get() or self.avoid_mobs.get()
                self.session.start()
                if self.use_vision.get() or self.avoid_mobs.get():
                    self.hidden_for_scan=True
                    self.root.withdraw()
        except Exception as exc:
            self.session.message = "Could not start: " + str(exc)
        self.render()

    def stop(self):
        if self.scan_after_id is not None:
            self.root.after_cancel(self.scan_after_id);self.scan_after_id=None
        try:
            self.session.stop()
        except Exception as exc:
            self.session.message = "Stopped; could not release keys: " + str(exc)
        self.render()

    def look_ahead(self):
        self.stop()
        self.session.message="Scene preview in 5 seconds: focus WoW; Escape cancels."
        self.hidden_for_scan=True
        self.root.withdraw()
        self.scan_after_id=self.root.after(5000,self.capture_preview)
        self.render()

    def capture_preview(self):
        self.scan_after_id=None
        try:self.session.look_ahead()
        except Exception as error:self.session.message="Preview failed: "+str(error)
        self.render()

    def render(self):
        running = self.session.policy.armed
        waiting = self.session.start_at is not None
        state = "STARTING" if waiting else "STEERING" if running else "STOPPED"
        self.mode.set(("DRY RUN — " if self.dry_run else "") + state)
        self.status.set(self.session.message)
        packet = self.session.packet
        if packet is not None and packet.flags & 1:
            import math
            self.feedback.set("Next turn: %.1f yd | heading error: %+.0f°" % (packet.distance, math.degrees(packet.error)))
        else:
            self.feedback.set(getattr(self.session.backend, "capture_status", "Waiting for WoW navigation feedback"))
        if self.session.camera_invalidated:
            self.camera.set(False)
            self.session.camera_invalidated=False
        self.vision_status.set(self.session.vision_status)
        busy = running or waiting or self.scan_after_id is not None or self.session.vision_ticket is not None
        if self.hidden_for_scan and not busy:
            self.hidden_for_scan=False
            self.root.deiconify()
        self.start_button.configure(state="disabled" if busy else "normal")
        self.shortcut_check.configure(state="disabled" if busy else "normal")
        self.unstuck_check.configure(state="disabled" if busy else "normal")
        for control in (self.vision_check,self.mobs_check,self.camera_check,self.jump_check,self.look_button):
            control.configure(state="disabled" if busy else "normal")
        key_state = "readonly" if self.shortcuts.get() and not busy else "disabled"
        self.start_choice.configure(state=key_state)
        self.stop_choice.configure(state=key_state)

    def copy_diagnostics(self):
        self.root.clipboard_clear()
        self.root.clipboard_append(self.session.diagnostics())
        self.copy_button.configure(text="Copied")
        if self.copy_after_id is not None:
            self.root.after_cancel(self.copy_after_id)
        self.copy_after_id = self.root.after(2000, lambda: self.copy_button.configure(text="Copy diagnostics"))

    def tick(self):
        if self.closed:
            return
        try:
            self.session.tick(shortcuts=self.shortcuts.get(), start_key=self.start_key.get(), stop_key=self.stop_key.get())
        except Exception as exc:
            try:
                self.session.stop("Stopped: " + str(exc))
            except Exception as release_error:
                self.session.message = "Stopped; input release failed: " + str(release_error)
        self.render()
        self.after_id = self.root.after(50, self.tick)

    def close(self):
        if self.closed:
            return
        self.closed = True
        try:
            self.session.stop("Closed")
        finally:
            if self.after_id is not None:
                self.root.after_cancel(self.after_id)
            if self.copy_after_id is not None:
                self.root.after_cancel(self.copy_after_id)
            if self.scan_after_id is not None:self.root.after_cancel(self.scan_after_id)
            self.root.destroy()

    def run(self):
        try:
            self.root.mainloop()
        finally:
            self.close()


def run(session, **kwargs):
    NavigationMenu(session, **kwargs).run()
