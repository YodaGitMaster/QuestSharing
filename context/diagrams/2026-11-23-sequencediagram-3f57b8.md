# sequenceDiagram

Captured 2026-11-23T19:33:58.926Z - run r-20261123-203018-f440

```mermaid
sequenceDiagram
    participant Lua as BetaTelemetry.lua
    participant C as Controller.step
    participant V as vision.analyze
    Lua->>C: packet (context&2 = IsFalling)
    C->>C: BEFORE: stop at once ← BUG
    C->>C: NOW: stop only after 0.8 s of falling
    C->>V: full-screen capture
    V->>V: BEFORE: whole window sent ← too big
    V->>V: NOW: centred 9:16 portrait, full height
```
