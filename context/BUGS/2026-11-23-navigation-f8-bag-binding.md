# 2026-11-23 — Required F8 conflicts with WoW bags

**Status**: solved
**Severity**: medium
**Tags**: companion navigate.py menu.py F8 bags hotkey focus countdown

## Symptom
- Observed: user reports “f8 open the bags”; companion0.4.32 requires F8 to start and has no clickable menu.
- Expected: navigation can start/stop from a visible interface without requiring a key already bound in WoW.
- Environment: Windows, WoW with F8 bag binding; actual game report from user, controller observation path verified in source/test.

## Reproduction
- F8 is polled through GetAsyncKeyState, an observer that cannot consume the key; WoW receives its normal binding too.
- Read-only wow-fish inspection disconfirms the idea that its listener suppresses keys: keys.py explicitly says it only observes. Its menu and configurable/disableable shortcuts provide the usable alternative.

## Root cause
- Hardcoded mandatory activation shortcut shares a key with game actions, and no button activation path existed.
- Trap category: env/config (application and game keybinding conflict).

## Methodology (reusable)
1. Separate observing a shortcut from consuming/rebinding it; do not promise game bindings changed.
2. Inspect the requested working reference's real window, session controller and key hooks.
3. Provide Start/Stop buttons through the same policy as shortcuts; allow time for deliberate refocus because overlay clicks remove WoW focus.
4. Test countdown cancellation, Alt-Tab, missing-focus expiry, default F8 exclusion and Stop release, plus actual Tk widget callbacks/layout.

## Fix
- companion/menu.py clickable topmost Tk panel; companion/navigate.py shared Session with5s countdown, optional shortcuts off by default and configurable console flags. No WoW binding changes; pressing F8 still has its game action unless user changes that binding.
- Packager/settings/docs updated for menu.py and menu controls.
- Workaround: no.

## Verification
- Windows policy/protocol/menu-flow19/19 pass; actual Tk Start/Stop/default-shortcut/duplicate-key/layout/close checks pass on Mac.
- Native Windows capture/input and real WoW movement remain unverified; full-suite/build/release outcome in state.md.

| Wanted | Done | Match |
|---|---|---|
| Start without mandatory F8 | Visible Start countdown with optional shortcuts off | Yes |
| Stop or close safely | Cancel countdown and release owned keys | Yes |
| Respect game focus | Countdown allows Alt-Tab; only arm with focused game/live data | Yes |

| Quality check | Result |
|---|---|
| Only companion/settings/docs/packager scope | Pass |
| F8 requirement removed | Pass: default observer excludes F8/F9 |
| Existing controller/data guards retained | Pass: regression suite |
| No game binding or fishing project edits | Pass |

## If it shows up again
- Confirm user runs the menu version, not old console-only code. Optional shortcuts still reach WoW; leave them off or choose unused keys.
