Quest Sharing — experimental Windows keyboard navigation

1. Install Quest Sharing 0.4.40+ and Shortest Path Forever API 2.6+.
2. Install Python 3.8 or later from https://www.python.org/downloads/windows/.
   No Python packages are required.
3. In WoW, use windowed or borderless mode. Open /qs settings > Beta.
   Enable Navigate to my map waypoint and Enable Windows controller data strip.
   A row of fifty-nine colored squares appears near the top-left of the game.
   Update BOTH addon and companion to 0.4.40 for the stricter bend-following behavior.
4. Press M, Ctrl-left-click a destination, and wait for SPF's route and arrow.
5. Close any older navigation companion. Double-click StartNavigation.cmd to open the movable, always-on-top menu.
   Click Start in 5 seconds, then click or Alt-Tab back into WoW before it ends.
   Steering starts only with WoW focused and live usable route feedback.
   The companion uses W to move forward and A/D to turn;
   bind A/D to Turn Left/Turn Right in WoW (not strafe).
   Recovery also needs S bound to Move Backward.
6. Click Stop or press Escape to stop steering; Quit or closing the menu also
   releases keys. F8 is NOT required. Shortcuts default OFF, so the bag binding
   does not need changing. Enable optional shortcuts only with unused WoW keys;
   the game also receives those keys. Change shortcut keys while stopped.
   The panel shows countdown/running status, next-turn distance and heading error.

Optional stuck recovery (off by default):
Check Try to get unstuck (experimental) in this menu before Start.
After 2 seconds without forward position progress, it briefly backs up with S,
checks movement, turns aside and tries a short detour, then follows the route.
Attempts alternate left/right, at most TWO per Start. If backup is blocked,
turning fails or the attempt times out, it stops for manual help. Stop or loss
of usable feedback/focus cancels recovery; configured combat stopping applies.
This reacts AFTER getting stuck; it cannot see walls, trees or cliffs ahead
or guarantee a clear detour. S must be Move Backward, A/D Turn Left/Turn Right.
Update this companion and keep all nine ZIP files together, including recovery.py, vision.py and mobs.py.
To pre-enable the checkbox or enable console-mode recovery, add --unstuck:

  py -3 .\navigate.py --unstuck

PowerShell commands (open PowerShell in the folder containing navigate.py):

  py -3 .\navigate.py

Preview in the menu without sending keys (Quit exits; run one command at a time):

  py -3 .\navigate.py --dry-run

A virtual environment is optional: only Python's standard library is used,
so no pip installs are needed. To use an isolated environment, create it once:

  py -3 -m venv .venv

Then run its Python directly, without activating the environment:

  .\.venv\Scripts\python.exe .\navigate.py

For a preview, add --dry-run to that command. On later runs, skip creation.
StartNavigation.cmd uses py -3 when available; use the explicit .venv command
above to select your isolated environment.
Reference: https://docs.python.org/3/library/venv.html#how-venvs-work

For the original console mode, select unused shortcuts explicitly:

  py -3 .\navigate.py --no-gui --start-key F10 --stop-key F11

In console mode the stop key or Escape exits; in menu mode Escape only stops.
The program starts disarmed and only sends keys while WoW is foreground.
Changing focus, lost/stale data, chat focus, Enter/modifier keys, combat when enabled below,
death, taxi travel or six seconds without position or heading progress stops steering.
Click Start again and return focus to WoW once usable guidance returns.
Clearing the waypoint or turning either Beta switch off stops the feedback.
Do not hold the right mouse button while testing keyboard steering.

To inspect intended keys without sending them, open a command prompt in this
folder and run: StartNavigation.cmd --dry-run

In Settings > Beta, Stop movement in combat defaults ON. Turn it OFF to keep
following an existing measured route while attacked. If already stopped, click
Start again; changing this option never restarts movement automatically.
Starting/changing the route still waits until combat ends. Death/taxi/typing,
missing feedback, lost focus and no progress still stop the controller.

Controller disarmed means stopped: no movement keys are being sent.
Waiting for the Beta data strip means no valid direction/distance packet has
been decoded from the colored squares, so steering cannot start yet.

If it says Waiting for the Beta data strip, check both Beta switches, windowed
mode and that no other window covers the upper-left game corner. The companion
automatically locates the row within the top-left 1024x192 pixels and tolerates
small color shifts and display scaling; every packet must pass a CRC check.
After focusing WoW briefly, click Copy diagnostics in the menu and paste the
text when reporting a remaining problem. It includes capture status and last
packet details, without screenshots or a console command.
If Windows blocks input, use matching privilege levels for WoW and the
companion; do not change Windows security settings.

This controller follows the full measured SPF walk, reaching bends within one
yard instead of using the arrow's early bend advancement. It turns in place
before walking; short steps and feedback pauses near corners are expected.
Update both addon and companion: old companions stop too far from strict bends.
Basic navigation uses SPF geometry; optional local vision adds scene estimates.
It jumps only with the optional route-jump setting; it does not
fight, click dialogs, take transport or search indefinitely for a way through a wall.
It pauses after movement pulses to read updated direction/position feedback.

The protocol, steering, countdown/focus guards and real Tk buttons/layout are
tested with Lua/Python and simulated movement. Native Windows screen capture/input and real WoW movement have NOT
been verified on the development Mac; first test a short, clear path.

LOCAL VISION / GUARDED JUMP (optional experimental prototype)
Update BOTH addon and companion to 0.4.40 (new 59-tile telemetry); keep nine files together.
Install Ollama for Windows: https://ollama.com/download/windows
Start Ollama, allow several GB free space, then download the ~3.2GB model:

  ollama pull qwen2.5vl:3b

No extra Python packages/API key. Images are in memory, sent only to the local
127.0.0.1:11434 Ollama service; this companion saves no screenshots/cloud uploads.
In addon Beta, enable Probe nearby walking detours (SPF API2.7+). Its paired
waterWalking off/on path-cost checks are evidence, not proof of dry safe terrain.

Face the camera forward. First try Look ahead in 5 seconds: menu hides, focus
WoW, stopped scene capture runs locally, then the menu returns with estimates.
To try recovery, check Use local vision estimates for recovery and I aligned
the camera forward; optionally check Try a short jump on the route, then Start.
The menu stays hidden to avoid covering captures; ESCAPE STOPS AND RESTORES IT.
Right-mouse camera control stops and clears confirmation; align/confirm again.

Model estimates need >=85% reported confidence AND matching 2D/path-cost checks.
Water/drop/unknown, changed pose/route, stale scans or data/guard loss stop recovery.
The brief jump follows the current route only with known grounded/near-level
height data, then checks landing. Missing heights skip jumping. No certified
cliff/water/collision guarantee; two attempts per Start. Real model/WoW accuracy
is unverified here. This scans on request/when stuck, not continuously.
Preview first to warm the model; auto motion rejects scene results over10s old.

Optional console launch after aligning camera (normal menu uses its checkboxes):
  py -3 .\navigate.py --no-gui --unstuck --local-vision --camera-forward --jump-recovery --start-key F10 --stop-key F11

SOFT ENEMY AVOIDANCE (optional, not an aggro guarantee)
Enable addon Beta > Watch nearby hostile mobs and Probe nearby walking detours;
turn enemy nameplates on with V. Check Prefer gaps between hostile mobs
(small detours), align/confirm camera, then Start. Needs the same local model.

It looks before nearby enemies, compares enemy exposure on route/left/right,
and favors the yellow route. A center gap or marginal/unavoidable exposure
keeps the route; only a clearly better checked side earns a small detour.
Offset/parallel/rejoin targets stay about2.5yd from the yellow line, then return.
The local/API estimate can miss hidden/moving mobs; enemy distance/aggro cannot
be guaranteed. Some engagements are expected. Stop movement in combat remains
your separate addon choice. This never targets or attacks anything.
Update BOTH components; nine files now include mobs.py. New source/codec tests
and simulated offset/rejoin checks pass; actual WoW/model avoidance unverified.
Console equivalent after camera alignment:
  py -3 .\navigate.py --no-gui --avoid-mobs --camera-forward --start-key F10 --stop-key F11
