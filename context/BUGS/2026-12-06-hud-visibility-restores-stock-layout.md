# 2026-12-06 — HUD visibility restores stock layout

**Status**: solved in mocks, live verification pending
**Severity**: medium
**Tags**: ActionBars.lua, combat swap, main spell bar, duplicate HUD, PlayerFrame, utility row

## Symptom
- A low main bar overlaps the exploration shortcuts when the old show-main option is on. Turning off combat swap restores the stock PlayerFrame and changes XP and extra-bar placement.
- Expected. Show or hide the same main row while exploring and preserve a readable utility row with enabled extras above.

## Reproduction
- Load the previous 0.4.49 ZIP with the custom layout enabled and main Y 10. Show the main row while exploring to overlap shortcuts. Turn off the previous combat swap option and check native PlayerFrame visibility and XP's parent.

## Root cause
- One legacy setting controlled bar visibility and switched the implementation between custom and stock components. The shortcut and main rows used independent vertical positions without an overlap floor.
- Trap category. State ownership and conflicting layout coordinates.

## Methodology
1. Reproduce both visibility switches using packaged bytes.
2. Compare parent chains, anchor coordinates and effective visibility in each state.
3. Migrate to one visibility flag. Retain holder ownership and measure the shortcut and orb footprints when laying out other rows.

## Fix
- ActionBars.lua, PlayerHUD.lua, Core.lua, Settings.lua and extracted action bar tests.

## Verification
- Mock tests cover both legacy saved choices, display opt-out, the combat transition, narrow screen shortcut wrapping, and stacked extra bars.

## If it shows up again
- Check that the addon layout is enabled, then inspect effective frame visibility and parents before changing visual styling.
