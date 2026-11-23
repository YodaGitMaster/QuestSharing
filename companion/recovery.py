"""Bounded recovery from missing movement, with optional local estimates and mapped-side checks."""
import math
from tuning import T


class Recovery:
    MAX_ATTEMPTS = 2

    def __init__(self, kind=None):
        # kind labels status/stop text; the enemy check is not a stuck-recovery attempt.
        self.kind = kind
        self.reset()

    def cancel(self):
        self.phase = None
        self.pulse_keys = set()

    def reset(self):
        self.attempts = 0
        self.vision_mode = False
        self.jump_enabled = False
        self.used_sides = set()
        self.enemy_preference = False
        self.hard_stop = False
        self.cancel()

    @property
    def active(self):
        return self.phase is not None

    def start(self, packet, now):
        if self.attempts >= self.MAX_ATTEMPTS:
            return False
        self.attempts += 1
        self.side = 1 if self.attempts == 1 else -1
        self.phase, self.started = ("survey" if self.vision_mode else "back"), now
        self.route_token=packet.route_token
        self.scene_error=None
        self.hard_stop=False
        self.approved_side=None
        self.back_started=now
        self.back_seconds=0
        self.back_extensions=0
        if not self.vision_mode and self.jump_enabled and self.jump_allowed(packet):
            self.phase="jump"
            self.jump_started=now
        self.start_distance = packet.distance
        self.until = now + (.05 if self.phase=="jump" else .15)
        self.moved = False
        return True

    def jump_allowed(self, packet):
        return packet.protocol>=3 and packet.context&4 and packet.context&8 and not packet.context&3 and packet.distance>2

    def provide_scene(self, assessment, packet, now, preferred_side=None):
        if self.phase!="survey":return
        choices=[(-(assessment.enemy_risk(name) if assessment.enemy_risk(name) is not None else 1) if self.enemy_preference else 0,assessment.sides[name][1],side) for name,side,bit in (("left",1,16),("right",-1,32))
                 if assessment.clear(name) and packet.context&bit and side not in self.used_sides and (preferred_side is None or side==preferred_side)]
        self.approved_side=max(choices)[2] if choices else None
        if not assessment.camera_forward or packet.protocol<3 or not packet.context&4 or packet.context&3:
            self.scene_error="camera/ground state is uncertain; stopped"
        elif self.jump_enabled and self.jump_allowed(packet) and assessment.jumpable and assessment.sides['center'][0] in ('dry','obstacle') and assessment.sides['center'][1]>=T.terrain_confidence:
            self.phase,self.started,self.jump_started="jump",now,now
            self.until=now+.05
            self.start_distance=packet.distance
        elif self.approved_side is not None:
            self._begin_back(packet,now)
        else:
            self.scene_error="no clear visual direction with a matching SPF path/cost check; stopped"

    def _begin_back(self,packet,now):
        self.phase,self.started,self.back_started="back",now,now
        self.start_distance=packet.distance
        self.back_seconds=0
        self.back_extensions=0
        self.until=now+.15
        if self.approved_side is not None:
            self.side=self.approved_side
            self.used_sides.add(self.side)

    def step(self, packet, now):
        label = self.kind + ": " if self.kind else "Recovery %d/2: " % self.attempts
        if self.vision_mode and packet.route_token!=self.route_token:
            self.cancel()
            return set(),label+"route changed; checking its new direction","done"
        if self.phase=="survey":
            if self.scene_error or now-self.started>35:
                self.cancel()
                return set(),label+(self.scene_error or "local vision timed out; stopped"),"failed"
            return set(),label+"stopped while local vision checks the scene","running"
        if now - self.started > 10:
            self.cancel()
            return set(), label + "timed out; stopped for manual help", "failed"
        if packet.distance <= .65:
            self.cancel()
            return set(), label + "route point reached", "done"
        if self.phase=="jump":
            if now<self.until:return {"W","SPACE"},label+"one short jump along the route","running"
            self.phase="jump_wait"
        if self.phase=="jump_wait":
            if packet.context&1 or now-self.jump_started>1.5:
                self.cancel()
                return set(),label+"jump/landing could not be confirmed; stopped","failed"
            if now-self.jump_started<.6 or packet.context&2:
                return set(),label+"checking landing and route progress","running"
            if self.start_distance-packet.distance>=.2:
                self.cancel()
                return set(),label+"jump made route progress","done"
            if self.vision_mode and self.approved_side is None:
                self.cancel()
                return set(),label+"jump did not clear the obstruction; no approved detour","failed"
            self._begin_back(packet,now)
        if self.phase == "back":
            if now < self.until:
                return {"S"}, label + "backing up briefly", "running"
            self.back_seconds += now - self.back_started
            self.phase, self.until = "back_wait", now + .30
        if self.phase == "back_wait":
            if now < self.until:
                return set(), label + "checking backup movement", "running"
            backed = packet.distance - self.start_distance
            if not .15 <= backed <= 5:
                self.cancel()
                return set(), label + "no confirmed room to back up; stopped", "failed"
            self.speed = max(2, min(20, backed / self.back_seconds))
            if self.vision_mode and backed<1.1 and self.back_extensions<2:
                self.back_extensions+=1
                self.phase,self.back_started="back",now
                self.until=now+min(.3,(1.2-backed)/self.speed)
                return {"S"},label+"retracing the checked route behind","running"
            if self.vision_mode and backed<.9:
                self.cancel()
                return set(),label+"checked backup distance not reached; stopped","failed"
            self.phase, self.turn_started = "turn", now
            self.until = self.observe_until = 0
            self.pulse_keys = set()
        if self.phase == "turn":
            if now - self.turn_started > 6:
                self.cancel()
                return set(), label + "could not turn; stopped", "failed"
            # Left detour faces 60 degrees left of the route bearing (negative heading error).
            delta = (packet.error + self.side * (math.pi/4 if self.vision_mode else math.pi/3) + math.pi) % math.tau - math.pi
            if now < self.until:
                return set(self.pulse_keys), label + "turning aside", "running"
            if now < self.observe_until:
                return set(), label + "checking turn feedback", "running"
            if abs(delta) > T.heading_tolerance:
                self.pulse_keys = {"A" if delta > 0 else "D"}
                self.until = now + min(T.first_turn_max_seconds, max(.025, abs(delta) / math.pi * .7))
                self.observe_until = self.until + T.correction_wait
                return set(self.pulse_keys), label + "turning aside", "running"
            self.phase = "side"
            # Estimate a short 2.25-yard detour using the measured backup speed.
            self.remaining = min(1.2, max(.10, T.detour_yards / self.speed))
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
                self.observe_until = now + T.correction_wait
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
