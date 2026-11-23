"""Manual steering/correction tuning: one shared table, saved as JSON, adjustable while WoW runs.

Everything reads `T.<key>` at the moment it decides, so a slider change applies on the next tick.
Defaults equal the previously hard-coded values; unknown or out-of-range JSON entries are ignored/clamped.
"""
import json
import math
import os

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "navigation_tuning.json")

# key: (default, minimum, maximum, step, group, label, what it does)
SPEC = {
    "heading_tolerance": (.12, .03, .5, .01, "Corrections", "Heading sensitivity (rad)",
        "Heading error that triggers a turn. Lower = corrects more often and more finely; higher = lets the heading drift."),
    "turn_strength": (.85, .4, 1.2, .01, "Corrections", "Turn strength",
        "Share of the measured turn applied per correction. Lower = gentle, may need several; higher = overshoots."),
    "turn_max_seconds": (.6, .1, 1.0, .05, "Corrections", "Longest single turn (s)",
        "Cap on one A/D hold after the turn rate is measured."),
    "first_turn_max_seconds": (.15, .03, .4, .01, "Corrections", "Longest first turn (s)",
        "Cap on A/D holds before the turn rate is measured."),
    "correction_wait": (.30, .1, .8, .05, "Corrections", "Wait after a correction (s)",
        "Pause to read fresh feedback after each correction. Lower = adjusts more often; too low reacts to stale data."),
    "corner_zone": (4, 2, 8, .5, "Approach", "Slow-down distance (yd)",
        "Distance to the next turn where it switches from holding W to short strides."),
    "stride_fraction": (.8, .4, 1, .05, "Approach", "Stride length near a turn",
        "Share of the remaining distance covered per stride. Lower = stops shorter."),
    "arrive_distance": (.65, .3, 2, .05, "Approach", "Arrival distance (yd)",
        "Distance at which the route point counts as reached."),
    "stuck_after": (2, 1, 6, .5, "Safety", "Try recovery after stuck (s)",
        "Seconds without progress before backing up / detouring."),
    "stuck_stop_after": (6, 3, 20, 1, "Safety", "Stop after no progress (s)",
        "Seconds without position progress before the run stops."),
    "heading_stop_after": (6, 3, 20, 1, "Safety", "Stop after no turning (s)",
        "Seconds without heading change while turning before the run stops (check turn bindings)."),
    "fall_grace": (.8, .2, 3, .1, "Safety", "Falling grace (s)",
        "How long the falling flag must stay on before AI/jump mode stops. Raise it if it stops for no reason."),
    "guidance_grace": (1.5, .5, 5, .5, "Safety", "Guidance loss grace (s)",
        "How long a short route-guidance dropout may pause before stopping."),
    "detour_yards": (2.25, 1, 6, .25, "Recovery", "Side detour length (yd)",
        "Length of the short sidestep after backing up."),
    "enemy_cooldown": (6, 2, 30, 1, "Enemies", "Enemy check cooldown (s)",
        "Minimum seconds between enemy checks."),
    "enemy_check_progress": (8, 2, 30, 1, "Enemies", "Yards between enemy checks",
        "Route progress needed before the same pack is checked again."),
    "enemy_min_gain": (.10, .02, .5, .01, "Enemies", "Enemy detour benefit needed",
        "Lower risk a side must offer over the middle before a detour is taken. Higher = detours rarer."),
    "terrain_confidence": (.85, .5, .99, .01, "AI vision", "Terrain confidence needed",
        "Model confidence needed to call ground clear. Higher = safer but refuses more often."),
    "enemy_confidence": (.75, .3, .99, .01, "AI vision", "Enemy confidence needed",
        "Model confidence needed before its enemy estimate is used."),
    "picture_width": (9 / 16, .25, 1, .01, "AI vision", "Picture width (of height)",
        "Centred portrait sent to the model: width as a fraction of window height. 1.0+ = nearly the whole screen."),
}
GROUPS = []
for _key, _row in SPEC.items():
    if _row[4] not in GROUPS:
        GROUPS.append(_row[4])


class Tuning:
    def __init__(self):
        self.reset()
        self.mtime = None

    def reset(self):
        for key, row in SPEC.items():
            setattr(self, key, row[0])

    def values(self):
        return {key: getattr(self, key) for key in SPEC}

    def set(self, key, value):
        default, low, high = SPEC[key][:3]
        value = float(value)
        if not math.isfinite(value):
            value = default
        setattr(self, key, min(high, max(low, value)))

    def update(self, data):
        """Apply a JSON-like dict; returns the keys that were ignored."""
        ignored = []
        for key, value in (data.items() if isinstance(data, dict) else ()):
            if key in SPEC and type(value) in (int, float):
                self.set(key, value)
            else:
                ignored.append(str(key))
        return ignored

    def save(self, path=None):
        path = path or PATH
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as handle:
            json.dump({k: round(v, 4) for k, v in self.values().items()}, handle, indent=2)
        os.replace(tmp, path)
        self.mtime = os.path.getmtime(path)
        return path

    def load(self, path=None):
        """Load the JSON file; missing file keeps current values. Returns a status message."""
        path = path or PATH
        if not os.path.exists(path):
            return "No saved tuning yet; using defaults."
        try:
            with open(path, "r", encoding="utf-8") as handle:
                data = json.load(handle)
        except (OSError, ValueError) as error:
            return "Could not read tuning file (%s); keeping current values." % error
        self.reset()
        ignored = self.update(data)
        self.mtime = os.path.getmtime(path)
        return "Loaded tuning" + ("; ignored: " + ", ".join(ignored) if ignored else "") + "."

    def changed_on_disk(self, path=None):
        """True when the file was edited after we last saved/loaded it (hand edits apply live)."""
        path = path or PATH
        try:
            return os.path.getmtime(path) != self.mtime
        except OSError:
            return False


T = Tuning()
