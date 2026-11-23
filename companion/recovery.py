"""Opt-in, bounded recovery from confirmed missing movement; no obstacle or terrain vision."""
import math


class Recovery:
    MAX_ATTEMPTS = 2

    def __init__(self):
        self.reset()

    def cancel(self):
        self.phase = None
        self.pulse_keys = set()

    def reset(self):
        self.attempts = 0
        self.cancel()

    @property
    def active(self):
        return self.phase is not None

    def start(self, packet, now):
        if self.attempts >= self.MAX_ATTEMPTS:
            return False
        self.attempts += 1
        self.side = 1 if self.attempts == 1 else -1
        self.phase, self.started = "back", now
        self.start_distance = packet.distance
        self.until = now + .15
        self.moved = False
        return True

    def step(self, packet, now):
        label = "Recovery %d/2: " % self.attempts
        if now - self.started > 10:
            self.cancel()
            return set(), label + "timed out; stopped for manual help", "failed"
        if packet.distance <= .65:
            self.cancel()
            return set(), label + "route point reached", "done"
        if self.phase == "back":
            if now < self.until:
                return {"S"}, label + "backing up briefly", "running"
            self.back_seconds = now - self.started
            self.phase, self.until = "back_wait", now + .30
        if self.phase == "back_wait":
            if now < self.until:
                return set(), label + "checking backup movement", "running"
            backed = packet.distance - self.start_distance
            if not .15 <= backed <= 5:
                self.cancel()
                return set(), label + "no confirmed room to back up; stopped", "failed"
            self.speed = max(2, min(20, backed / self.back_seconds))
            self.phase, self.turn_started = "turn", now
            self.until = self.observe_until = 0
            self.pulse_keys = set()
        if self.phase == "turn":
            if now - self.turn_started > 6:
                self.cancel()
                return set(), label + "could not turn; stopped", "failed"
            # Left detour faces 60 degrees left of the route bearing (negative heading error).
            delta = (packet.error + self.side * math.pi / 3 + math.pi) % math.tau - math.pi
            if now < self.until:
                return set(self.pulse_keys), label + "turning aside", "running"
            if now < self.observe_until:
                return set(), label + "checking turn feedback", "running"
            if abs(delta) > .12:
                self.pulse_keys = {"A" if delta > 0 else "D"}
                self.until = now + min(.15, max(.025, abs(delta) / math.pi * .7))
                self.observe_until = self.until + .30
                return set(self.pulse_keys), label + "turning aside", "running"
            self.phase = "side"
            # Estimate a short 2.25-yard detour using the measured backup speed.
            self.remaining = min(1.2, max(.10, 2.25 / self.speed))
            self.until = self.observe_until = 0
            self.pulse_started = None
            self.moved = False
        if self.phase == "side":
            self.moved = self.moved or bool(packet.flags & 4)
            if self.pulse_started is not None:
                if now < self.until:
                    return {"W"}, label + "trying a short detour", "running"
                self.remaining -= now - self.pulse_started
                self.pulse_started = None
                self.observe_until = now + .30
            if now < self.observe_until:
                return set(), label + "checking detour movement", "running"
            if self.remaining > .001:
                self.pulse_started = now
                self.until = now + min(.10, self.remaining)
                return {"W"}, label + "trying a short detour", "running"
            moved = self.moved
            self.cancel()
            return set(), label + ("detour attempted; checking the route" if moved else "detour blocked; checking the other side"), "done"
        return set(), label + "checking movement", "running"
