Quest Sharing Navigation — Windows companion 0.4.42

Quick start
1. Extract and keep all TEN ZIP files together. Close older companion copies.
   Double-click StartNavigation.cmd. If Python with Tk is missing, the launcher
   installs Python 3.11 for this user through Windows Package Manager (winget).
   No pip packages or virtual environment are needed.
2. Install Quest Sharing and Shortest Path Forever in WoW normally.
   Use windowed/borderless mode. In /qs settings > Beta enable Navigate to my map
   waypoint and Enable Windows controller data strip. Keep the colored row near
   the top-left uncovered. Press M, Ctrl-left-click a destination and wait for
   SPF's route and arrow.
3. The main menu has FOUR buttons: Start, Stop, Diagnostic, Copy diagnostic.
   Start gives you five seconds to click/Alt-Tab back to WoW. Steering needs
   live usable route feedback and WoW focus. W is Move Forward, A/D must be
   Turn Left/Turn Right (not strafe). Recovery needs S as Move Backward.
4. Stop, Escape, or closing the menu releases keys. Explicit Start is required
   to resume. Keyboard shortcuts default off: F8 can remain your bag key.

Diagnostic and automatic remediation
- Diagnostic checks and repairs AI setup WITHOUT starting movement. It shows
  live progress, actionable errors, and a copyable setup/capture/route report.
- Checks the local Ollama service, qwen2.5vl:3b model and vision capability.
  Missing Ollama is installed via winget; the local service is started when
  needed; the shared model is downloaded automatically. Healthy setup is reused.
- AI Start performs the same check BEFORE the five-second countdown. Basic
  navigation needs no AI model. One model serves obstacles and mob estimates.
- First AI setup needs internet and about 3.2 GB for the model plus Ollama.
  Allow at least 10 GB free for a fresh install. Windows may show installer
  prompts. Stop cancels pending work and rejects late results; an installation
  already handed to Windows may finish independently. Installed files remain.
- If App Installer/winget is missing, install Microsoft App Installer from the
  Microsoft Store, then retry. If disk/network/installer permissions block setup,
  follow the Diagnostic instructions. Ollama manual fallback:
  https://ollama.com/download/windows
  PowerShell: ollama pull qwen2.5vl:3b
- Python, Ollama and the model can be installed automatically; WoW/addons/SPF,
  game keybindings, Beta settings and camera alignment remain your game setup.
- AI dependency check and Game checks are separate: a healthy model does not
  hide missing Beta detour/mob settings, ground feedback or camera confirmation.
  Without current WoW feedback, game checks are pending. Copy diagnostic keeps
  the last navigation stop and its packet snapshot even after Diagnostic reruns.
- A dependency pass does NOT validate actual scene recognition/GPU speed.
- After a passing check, setup loads the model into memory once (it stays
  loaded 30 minutes), so the first live scan is not a slow cold start. A failed
  warm-up is reported but does not block Start. Copy diagnostic shows model time.

AI assistance (optional, experimental)
Enable AI assistance: obstacles and nearby mobs in the main menu.
In WoW Beta enable Probe nearby walking detours (SPF API 2.7+) and Watch nearby
hostile mobs; enable enemy nameplates with V. Face the camera forward and check
My camera faces forward. Start waits for setup, then hides the menu for captures.
Escape stops/restores it. Right mouse stops and clears camera confirmation.

Diagnostic contains Advanced options: basic stuck recovery, AI obstacle recovery,
mob spacing, optional short jumping, and unused function-key shortcuts. A stopped
scene preview gives five seconds to focus WoW, then tests screenshot/model inference
without movement. Use this preview before relying on AI. The preview result and
setup log are included by Copy diagnostic.

Basic recovery reacts after two seconds without position progress: short S backup,
turn/detour, then retry the route. At most two attempts per Start; blocked backup,
failed progress or timeout stops for manual help. AI recovery additionally needs
confident visible dry ground and matching nearby SPF path/cost evidence. Water,
drops, unknown/low-confidence ground or stale/changed pose blocks it. Optional
jumping uses a short Space+W pulse on grounded/near-level routes and checks landing.

Enemy checks run only when hostile nameplates are visible (enable them with V),
and again after about 8 yards of real progress or when new enemies appear. The
character stops, waits until the strip shows it at rest, then captures. A slow,
failed or outdated check is skipped and the yellow route continues; only a
confident forward water/drop/obstacle with no checked side corridor stops.
Mob spacing prefers the yellow route. Center gaps win; unclear, marginal or
similarly exposed alternatives keep the route. A clearly better mapped side can
follow a fixed entry/parallel/rejoin corridor about 2.5 yards off the line.
Engagements remain possible: hidden/moving mobs and aggro ranges are uncertain.
This does not target/attack units or guarantee avoiding combat. The addon Stop
movement in combat setting defaults ON; turn it OFF to continue an existing
route through unavoidable combat. Death/typing/focus/feedback guards still apply.

Local-only estimates
Images stay in memory and go only to 127.0.0.1:11434 Ollama. No cloud API/key,
screenshot files or extra Python packages are used. Installation downloads software
and model weights from their distributors. Scans are stopped/occasional, not a
continuous collision detector. SPF path/water-cost matches are useful evidence,
not certified dry land or cliff clearance. Actual model recognition, Windows
installer execution and native WoW movement remain unverified on the development
Mac; begin with a short clear route and a stopped preview.

Troubleshooting
Every stop names its cause, e.g. "SPF is settling a new route", "a WoW text box
has keyboard focus" or "the route ended or another guide owns SPF navigation".
PAUSED = guidance dropped briefly; keys are released and steering resumes if it
returns within 1.5 seconds (needs the updated addon). Combat, death, flight,
typing, route end/failure, an enemy side-lane and Escape still stop at once. Steering measures your run speed and turn rate (see
Copy diagnostic) and finishes each bend with one measured step. The menu hides
while steering if it could cover the strip; Escape stops and restores it.
Disarmed = no keys being sent. Waiting for the Beta data strip = no valid feedback
has been decoded. Keep the upper-left strip uncovered, focus WoW briefly, then
Diagnostic / Copy diagnostic. Both addon Beta switches, an active owned route and
windowed/borderless capture are needed. Update both components; current v4 strip
has 59 colored squares. Resizing/repositioning WoW triggers capture reacquisition.
If Windows blocks input, run WoW and the companion at the same privilege level.

PowerShell in this folder (virtual environment optional; no activation needed):
  py -3 .\navigate.py
  py -3 .\navigate.py --dry-run
Optional environment:
  py -3 -m venv .venv
  .\.venv\Scripts\python.exe .\navigate.py
Console mode (choose unused WoW keys):
  py -3 .\navigate.py --no-gui --start-key F10 --stop-key F11
AI console mode after camera alignment:
  py -3 .\navigate.py --no-gui --avoid-mobs --camera-forward --start-key F10 --stop-key F11
Console shares automatic setup/countdown; Escape/stop key exits console mode.
Source/release: https://github.com/YodaGitMaster/QuestSharing
