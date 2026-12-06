# 2026-12-06 — Native micro menu escapes combat holder

**Status**: solved in mocks, live confirmation pending
**Severity**: medium
**Tags**: ActionBars.lua, MicroMenu, MicroMenuContainer, ResetMicroMenuPosition, combat swap

## Symptom
- Observed in a reproduction based on Forever FrameXML. After the secure driver shows the spell bars, resetting the native menu position brings character and talents back.
- Expected. Only spell controls from the customizable rows remain visible in normal combat.
- Environment. Lua 5.1 extracted-install mock using the Forever menu ownership flow.

## Reproduction
- Enable combat swap. Enter combat and simulate the native MainActionBar show callback resetting MicroMenu to MicroMenuContainer. Inspect the parent chain.

## Root cause
- The addon hid MicroMenu through a custom parent. The native MainActionBar show callback reparented MicroMenu to MicroMenuContainer.
- Trap category. Scope and lifecycle.

## Methodology
1. Follow the native show callback to ResetMicroMenuPosition in Forever FrameXML.
2. Reproduce the parent reassignment in the extracted package mock and confirm that it escapes the secure visibility holder.
3. Wrap MicroMenuContainer when available so native resets keep the menu under the hidden holder. Retain the MicroMenu fallback for clients without a container.

## Fix
- ActionBars.lua and its extracted-install checks. Local 0.4.48.

## Verification
- Modern and classic mock tests reproduce the native reset after entering combat and verify the container remains hidden, spell holders are shown and disabling the layout restores native parents. Native game confirmation is pending.

## If it shows up again
- Recheck the menu parent chain and native override layout during normal combat and vehicle transitions.
