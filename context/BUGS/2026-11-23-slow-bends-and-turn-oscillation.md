# 2026-11-23 — Bendy routes crawl (walk/stop/tap) and fast turn rates oscillate forever

**Status**: solved (simulation, partial speed target); native unverified
**Severity**: medium
**Tags**: navigate.py _steer near bend 25 ms tap 300 ms observe turn pulse walk_speed turn_rate calibration stride oscillation few steps stop

## Symptom
- Observed (sim): zigzag route at 25–35% of run speed, ~5 W releases per bend (looks like "few steps, stop"). With turn rate 1.5π, old controller turned left/right in place for 150 s on gentle curves (4/27 runs never finished; no guard fired).
- Expected: smooth progress inside the 1.25 yd corridor.

## Reproduction
- `/tmp/qs_repro/r3_bends.py` and `/tmp/qs_repro/bench.py` (old vs new, 3 shapes × speeds 3.5/7/14 × rates π/2, π, 1.5π × delays 0/.1/.2).

## Root cause
- Fixed 25 ms taps + 300 ms waits inside 4 yd of every bend (43% of time waiting); uncalibrated turn pulses (min ≈ one 50 ms tick ≥ band width at fast rates) overshoot the ±0.12 rad band forever.
- Trap category: open-loop constants tuned for one speed/rate; boundary (pulse quantization vs dead band).

## Methodology (reusable)
1. Time-budget by phase before tuning (held / stride / turn / waits).
2. Keep proven safety invariants (no W with A/D) and remove waits by measuring: speed from steady moving packets (sequence clock biases toward stopping short), turn rate from heading change after release.
3. Benchmark old vs new across the full parameter grid for both speed and worst corridor deviation.

## Fix
- Files: companion/navigate.py (`_measure_speed`, `_calibrate_turn`, `_near_zone`, stride logic), tests/test_windows_navigation.py (+2 steering tests).

## Verification
- bench: zigzag 25→43%, gentle 38→57% (27/27 finish, was 23/27), square 41→59%; worst corridor 0.68/0.77/1.00 yd. 54-case corner corridor test passes.

## If it shows up again
- Copy diagnostic "Steering calibration": speed far above real run speed means a late game timer (strides get short, safe). Turn rate odd → check A/D bound to turn, not strafe.
