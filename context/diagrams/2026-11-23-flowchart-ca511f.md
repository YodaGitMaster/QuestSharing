# flowchart

Captured 2026-11-23T20:59:13.741Z - run r-20261123-215647-9318

```mermaid
flowchart TD
    Menu[menu.py Tuning window] -->|slider moves| T[tuning.py T]
    JSON[(navigation_tuning.json)] <-->|Save / Load / hand edit| T
    T --> Nav[navigate.py steering and stop timers]
    T --> Rec[recovery.py detour]
    T --> Mobs[mobs.py enemy detour]
    T --> Vis[vision.py confidence and picture width]
```
