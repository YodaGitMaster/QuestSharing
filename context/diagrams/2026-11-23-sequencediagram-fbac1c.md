# sequenceDiagram

Captured 2026-11-23T15:12:43.928Z - run r-20261123-161221-19e0

```mermaid
sequenceDiagram
    participant Ctl as Companion
    participant AI as Local model
    Note over Ctl: Walking, enemy nameplate appears
    Ctl->>AI: OLD: picture taken while still moving ← BUG 1
    AI-->>Ctl: result
    Ctl->>Ctl: OLD: "stale or position changed" → STOP ← BUG 1
    Ctl->>Ctl: OLD: model >10 s or error → STOP ← BUG 2
    Note over Ctl: NEW: stop, wait until at rest, then take the picture
    Ctl->>AI: picture at rest
    AI-->>Ctl: result (slow or failed → skip the check, keep walking)
```
