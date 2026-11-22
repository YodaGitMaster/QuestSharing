# 2026-11-23 — Visible navigation strip unreadable

**Status**: workaround
**Severity**: medium
**Tags**: BetaTelemetry.lua companion/navigate.py telemetry.py Waiting for the Beta data strip controller disarmed Windows capture RGB scale GDI

## Symptom
- Observed: user reports “waiting for the beta data strip controlled disarmed” with both Beta switches on, visible colored squares and windowed/borderless WoW.
- Expected: live packets decode and Start can arm when route/focus are usable.
- Environment: exact Windows framebuffer unavailable; development Mac only.

## Reproduction
- Rasterize actual Lua v1 packet at client21,17 or with12px cells; old fixed8,8/8px sampler misses it.
- Change a valid rendered channel by one level; old exact RGB decoder rejects it.
- Control: original exact location/size/colors decodes correctly.

## Root cause
- Verified defect: capture assumed an exact physical pixel layout and RGB bytes rather than validating a located rendered marker. Five separate GetPixel calls could also span packet updates (risk, not reproduced).
- Exact cause on user's Windows client remains unconfirmed; diagnostic output is needed if the robust reader still fails.
- Trap category: env/config and type vs runtime mismatch (rendered pixels versus source RGB bytes).

## Methodology (reusable)
1. Confirm strip visibility and window mode before blaming addon settings or SPF.
2. Feed actual Lua packets through an image rasterizer; vary position, integer/fractional scale and displayed colors independently, preserving a clean control.
3. Reject permissive byte guessing: coarse binary colors carry bits and CRC16 validates the complete payload.
4. Capture one bounded region, search/copy marker geometry, cache only validated locations; cached loss returns missing data before rescanning to disarm movement.
5. Mock Windows ABI sizes, client-origin translation, bitmap deselection before GetDIBits and handle cleanup on every partial failure; report remaining native limitations explicitly.

## Fix
- Files: QuestSharing/BetaTelemetry.lua; companion/telemetry.py, navigate.py, menu.py; tests/test_telemetry_capture.py, test_windows_navigation.py; tools/build_windows_companion.py; docs/version/continuity.
- Protocolv2 uses30 tiles (240x8), CRC16 and tolerant binary RGB. New companion reads legacyv1 too; update both downloads forv2.
- Copy diagnostics provides capture status, last packet and focus/controller state without console commands.
- Workaround: yes for real-client report pending; see context/decisions.md Robust visible-strip capture.

## Verification
- Raster/capture8cases and Windows policy/protocol/menu19cases pass; invalid packets and partial/blank images reject; geometry/cache loss disarm before reacquisition; allocated GDI resources released on success/failure.
- Native Tk mapped controls/layout, Copy diagnostics and Start/Stop/close pass on Mac. All67Lua5.1 and3Python modules compile.
- Full75-suite run passes; reproducible addon69files + companion6files built, published and downloaded/source-byte verified. Release https://github.com/YodaGitMaster/QuestSharing/releases/tag/v0.4.34; commit12d01141ed07de1e3a13a83d3b9dfaed1c54de13.
- Physical Windows capture/input and real game movement remain pending; reproduced defects fixed, user's live symptom not yet confirmed resolved.

## If it shows up again
- Use Copy diagnostics after briefly focusing WoW. Distinguish capture API error, no marker, decoded blocked flags, or stale sequence before changing steering.
- Check matching addon/companion versions, uncovered top-left region, foreground game and color processing; never bypass CRC/freshness guards.
