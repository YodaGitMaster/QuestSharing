# 2026-12-07 — Chat input remains visible

**Status**: solved in mocks, live validation pending
**Tags**: ChatVisibility.lua, ChatFrame1EditBox, ChatFrameUtil.ActivateChat

## Reproduction and root cause
- Load the 0.4.49 ZIP with ChatFrame1 and its edit box as separate UIParent children. Hide chat and observe that the edit box stays shown.
- The hide loop handled frames, tabs and controls without enumerating edit boxes.

## Fix and verification
- Discover named and attached edit boxes and the active input. Hide and clear their focus. Guard activation while hidden and leave inputs unfocused when restoring windows.
- Extracted-install tests verify both edit-box shapes and an attempted reopen while hidden. Native keyboard focus behavior remains pending.
