# 2026-11-23 — Companion tuning dependency omitted from ZIP

**Status**: solved
**Severity**: high
**Tags**: tuning.py, build_windows_companion.py, ModuleNotFoundError, clean install, v0.4.44, test_tuning.py

## Symptom
- Observed: extracted v0.4.44 companion fails `import navigate` with `ModuleNotFoundError: No module named 'tuning'`, reached through recovery.py.
- Expected: extracted release starts with only its shipped files.
- Environment: upstream cutpdf tag 5958d98; new tuning.py exists in source but not the companion builder allowlist.

## Reproduction
- Build in memory, extract to a fresh temporary folder, and invoke Python with -I and only that folder added to sys.path; import navigate.

## Root cause
- New runtime dependency was omitted from both package and syntax-check allowlists; source-checkout tests masked it through import paths.
- Trap category: environment/config boundary; source visibility differed from a clean installation.

## Methodology (reusable)
1. Search prior reports and compare new imports against explicit package contents.
2. Reproduce actual startup import from an extracted ZIP in an isolated subprocess, not the repository.
3. Add the clean-package regression first; observe the same missing tuning error.
4. Add tuning.py to package/syntax allowlists, leaving runtime unchanged.
5. Rebuild and repeat the isolated import; verify complete artifact source bytes and CRC before publishing.

## Fix
- Files changed: tools/build_windows_companion.py, tests/test_tuning.py; README eleven-file count and release/continuity notes.
- Commit / PR: QuestSharing v0.4.44 release tag (derived from upstream 5958d98; upstream tag retained).
- Workaround? no.

## Verification
- test_tuning.py: 5 checks pass, including clean extracted-package import (failed before patch).
- Artifact test separately reproduced old all-tools expectation against seven documented exclusions; test_extras.py updated to exact selected folders/absent exclusions and 46/46 pass.
- Full release suite and archive identity results are recorded in state.md.

## If it shows up again
- Add new runtime modules to every package/compile allowlist. Test isolated imports from the real ZIP so repository files cannot hide missing dependencies.
