Quest Sharing — experimental Windows keyboard navigation

1. Install Quest Sharing 0.4.32+ and Shortest Path Forever API 2.6+.
2. Install Python 3.8 or later from https://www.python.org/downloads/windows/.
   No Python packages are required.
3. In WoW, use windowed or borderless mode. Open /qs settings > Beta.
   Enable Navigate to my map waypoint and Enable Windows controller data strip.
   A small row of colored squares appears 8 pixels from the top-left of the game.
4. Press M, Ctrl-left-click a destination, and wait for SPF's route and arrow.
5. Double-click StartNavigation.cmd. Return focus to WoW, then press F8.
   The companion uses W to move forward and Left/Right arrow keys to turn;
   those keys must have their normal movement bindings in WoW.
6. F8 toggles steering. F9 or Escape exits and releases movement keys.

PowerShell commands (open PowerShell in the folder containing navigate.py):

  py -3 .\navigate.py

Preview without sending keys (F9 exits; run one command at a time):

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

The program starts disarmed and only sends keys while WoW is foreground.
Changing focus, lost/stale data, chat focus, Enter/modifier keys, combat,
death, taxi travel or six seconds without position or heading progress stops steering.
Refocus WoW and press F8 to start again once usable guidance returns.
Clearing the waypoint or turning either Beta switch off stops the feedback.
Do not hold the right mouse button while testing keyboard steering.

To inspect intended keys without sending them, open a command prompt in this
folder and run: StartNavigation.cmd --dry-run

If it says Waiting for the Beta data strip, check both Beta switches, windowed
mode and that no other window covers the upper-left game corner. Display color
processing/HDR can prevent exact pixel decoding; the controller then stays
disarmed. If Windows blocks input, use matching privilege levels for WoW and
the companion; do not change Windows security settings.

This controller follows SPF's current measured walking leg. It does not jump,
fight, click dialogs, take transport or recover by blindly walking into walls.
At the next turn it may pause until SPF advances its guidance target.

The protocol and steering logic are tested with Lua/Python and simulated
movement. Native Windows screen capture/input and real WoW movement have NOT
been verified on the development Mac; first test a short, clear path.
