# stateDiagram-v2

Captured 2026-11-23T15:08:45.529Z - run r-20261123-151016-4000

```mermaid
stateDiagram-v2
    [*] --> Disarmed
    Disarmed --> Steering : Start + 5 s
    Steering --> Paused : short SPF gap (settling, preview, unmeasured leg…)
    Paused --> Steering : guidance back within 1.5 s
    Paused --> Disarmed : still lost after 1.5 s (reason shown)
    Steering --> Disarmed : combat, death, flight, typing, route end, Escape, focus lost, stuck
    Steering --> EnemyCheck : hostile nameplates seen
    EnemyCheck --> Steering : picture taken at rest; slow or failed check keeps the route
    EnemyCheck --> Disarmed : confident water, drop or obstacle ahead
```
