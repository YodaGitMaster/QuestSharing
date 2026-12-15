# 2026-12-15 — Dark square behind General
**Status**: solved in mocks
**Severity**: low
**Tags**: ChatStyle.lua General ChatFrame1Tab ActiveMiddle
## Symptom
- Top chat tabs retained native artwork over a dark rectangle.
## Reproduction
- Load native Middle and ActiveMiddle parent keys. Inspect tab overlay children.
## Root cause
- UI structure mismatch. Global lookup missed parent keys. The input inset added a fill and four borders.
## Methodology (reusable)
- Count overlay textures independently of native textures. Check both parent keys and legacy global names. Exclude tabs from inset decoration and preserve hover and glow.
## Fix
- QuestSharing_ChatVisibility/ChatStyle.lua and tests/test_release_flows.py. Local, no workaround.
## Verification
- Regression failed before patch. Both mocks now show one underline, with native texture restoration on disable. 58 installed and 4 theme tests passed.
## If it shows up again
- Inspect ChatTabArtTemplate parent keys and active textures for the installed game build.
