# sequenceDiagram

Captured 2026-11-23T13:35:22.499Z - run r-20261123-142454-0be7

## sequenceDiagram

```mermaid
sequenceDiagram
    participant Strip as WoW strip (10 Hz)
    participant Sess as Session.tick
    participant Ctl as Controller
    participant AI as Local model
    Note over Strip,Sess: Player walking, W held
    Strip->>Sess: packet, already 100–200 ms old
    Ctl->>Ctl: new nameplate or bend → start mob scan
    Sess->>AI: capture now, saved pose = that old packet ← BUG F1
    Sess->>Strip: W released, player slides ~1 yd further
    AI-->>Sess: result
    Sess->>Ctl: saved pose ≠ current pose (>0.3 yd) → "stale" → DISARM ← BUG F1
```

## stateDiagram-v2

```mermaid
stateDiagram-v2
    [*] --> Disarmed
    Disarmed --> Steering : Start + 5 s
    Steering --> Disarmed : one 100 ms packet without guidance ← BUG F3
    Steering --> Scan : mob check / stuck
    Scan --> Disarmed : stale pose, model >10 s, model error ← BUG F1/F2
    Scan --> Steering : keep route / side lane
```
