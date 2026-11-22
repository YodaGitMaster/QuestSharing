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
