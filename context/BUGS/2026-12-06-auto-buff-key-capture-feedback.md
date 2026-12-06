# 2026-12-06 — Auto Buffs key selection feedback and binding loss

**Status**: solved in mocks, native confirmation pending
**Severity**: medium
**Tags**: AutoBuffs.lua, Settings.lua, Buff cast key, SetBindingClick, GetBindingAction

## Symptom
- Selecting an occupied key returned the setting to the old label without an on-screen reason. A failed write that reported success could also erase the previous key.
- Expected. Confirm a new key only when the game assigns it and explain any refusal in Settings.
- Environment. Extracted 0.4.48 packages in both Lua 5.1 client mocks. The native player's exact failure was not observed.

## Reproduction
- Assign a key to an existing WoW command. Open the real Settings capture row and press the key. The only refusal message goes to chat.
- Start with a working buff key. Make the write report success without changing the bindings. Try a different key. The original code removed the old key.

## Root cause
- The key setter used the write's return value as confirmation and reported failure only through chat.
- Trap category. Missing postcondition verification and feedback outside the active UI.

## Methodology
1. Drive the actual capture frame's key event from an installed ZIP.
2. Compare occupied-key, successful-key and simulated unverified-write paths.
3. Check the resulting binding before clearing the previous one and display the outcome inside Settings.

## Fix
- AutoBuffs.lua, Settings.lua and extracted-install coverage in tests/test_auto_buffs.py. Local 0.4.49.

## Verification
- Modern and legacy mock tests cover successful capture, occupied keys, a silent write refusal and the previous key, direct binding fallback, and clearing.

## If it shows up again
- Check Buff key status and compare GetBindingAction with the expected secure click action. Check native casting separately from binding capture.
