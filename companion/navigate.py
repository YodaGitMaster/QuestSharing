"""Quest Sharing Windows steering companion; standard library only, starts disarmed."""
import argparse
import math
import os
import time
import sys
from telemetry import Frame, decode_colors, Image, locate_strip, SCAN_WIDTH, SCAN_HEIGHT
from recovery import Recovery
from vision import Scout
from setup_support import SetupChecker
from mobs import choose as choose_mob_corridor, Lane
from tuning import T

# Addon reason codes, sent in the context byte of packets without usable guidance.
GUIDANCE_REASONS = {
    1: "Beta navigation or the controller strip is off",
    2: "in combat (Beta > Stop movement in combat is on)",
    3: "the character is dead or a ghost",
    4: "on a flight path",
    5: "a WoW text box has keyboard focus",
    6: "Shortest Path Forever guidance is unavailable",
    7: "the route ended or another guide owns SPF navigation",
    8: "SPF paused this route",
    9: "SPF found no walking route",
    10: "SPF is previewing a new route",
    11: "SPF is settling a new route",
    12: "the current SPF leg is not a measured walk yet",
    13: "the SPF guidance point is invalid",
    14: "player position unavailable or on another map",
    15: "route points could not be placed on this map",
    16: "player facing unavailable",
    17: "addon guidance error",
}
# Only explicit SPF/position transients may pause; everything else (player/game decisions, older
# addons that send no reason) stops at once as before.
TRANSIENT_REASONS = frozenset(range(10, 18))


def guidance_reason(packet):
    if packet.protocol >= 3 and packet.context in GUIDANCE_REASONS:
        return GUIDANCE_REASONS[packet.context]
    return "game paused (combat, death, taxi or typing)" if packet.flags & 2 else "no usable walking guidance"


def transient_guidance_loss(packet):
    return not packet.flags & 2 and packet.protocol >= 3 and packet.context in TRANSIENT_REASONS


class Controller:
    """Pure feedback policy, also exercised by the offline movement simulation."""
    def __init__(self, unstuck=False, vision=False, jump=False, avoid_mobs=False):
        self.unstuck_enabled = unstuck or vision or jump or avoid_mobs
        self.vision_enabled = vision or avoid_mobs
        self.jump_enabled = jump
        self.recovery = Recovery()
        self.mob_recovery=Recovery(kind="Enemy check")
        self.mob_lane=None
        self.fall_since=None
        self.avoid_mobs=avoid_mobs
        self.mob_cooldown=0
        self.mob_seen_token=None
        self.mob_anchor_distance=None
        self.mob_progress=0
        self.mob_last_route=self.mob_last_distance=None
        self.mob_status="Enemy avoidance off"
        self.armed = False
        self.paused_at = None
        self.sequence = None
        self.changed_at = None
        self.live_frames = 0
        self.progress_at = None
        self.turn_at = None
        self.turn_error = None
        self.pulse_until = 0
        self.observe_until = 0
        self.pulse_keys = set()
        self.pulse_started = None
        self.holding = False
        self.speed_window = []
        # Measured from live feedback; None until calibrated, then strides/turns use them.
        self.walk_speed = None
        self.turn_rate = None
        self.turn_sample = None

    def _clear_motion(self):
        self.turn_at = self.turn_error = None
        self.pulse_until = self.observe_until = 0
        self.pulse_keys = set()
        self.pulse_started = None
        self.holding = False
        self.turn_sample = None

    def stop(self, reason):
        self.recovery.cancel()
        self.mob_recovery.cancel()
        self.mob_lane=None
        self.armed = False
        self.paused_at = None
        self.progress_at = None
        self._clear_motion()
        return set(), reason

    def _pause(self, now):
        """Release keys and drop short plans. Route, calibration and the stuck watchdogs survive the pause."""
        self.paused_at = now
        self.recovery.cancel()
        if self.mob_recovery.active:
            self.mob_status = "Enemy check cancelled by a guidance pause; keeping the yellow route"
        self.mob_recovery.cancel()
        watch = self.progress_at, self.turn_at, self.turn_error
        self._clear_motion()
        self.progress_at, self.turn_at, self.turn_error = watch

    def _resume(self, now):
        # Paused time does not count toward the stuck timers, but repeated gaps cannot restart them.
        paused = now - self.paused_at
        self.paused_at = None
        if self.progress_at is not None:
            self.progress_at += paused
        if self.turn_at is not None:
            self.turn_at += paused

    @property
    def active_recovery(self):
        return self.mob_recovery if self.mob_recovery.active else self.recovery

    def step(self, packet, now, focused=True, toggle=False, stop=False):
        if stop:
            return self.stop("Stopped")
        if not focused:
            self.live_frames = 0
            return self.stop("Focus WoW; controller disarmed")
        if packet is None:
            self.live_frames = 0
            return self.stop("Waiting for the Beta data strip; controller disarmed")
        if not (math.isfinite(packet.error) and math.isfinite(packet.distance)):
            return self.stop("Invalid direction data; controller disarmed")
        if self.changed_at is None or now - self.changed_at > 0.75:
            self.live_frames = 0
        if self.sequence != packet.sequence:
            delta = (packet.sequence - self.sequence) % 65536 if self.sequence is not None else 1
            if delta > 32767:
                self.sequence = packet.sequence
                self.live_frames = 0
                return self.stop("Telemetry restarted; controller disarmed")
            self.sequence = packet.sequence
            self.changed_at = now
            self.live_frames += 1
        if self.changed_at is None or now - self.changed_at > 0.75:
            return self.stop("Telemetry stopped updating; controller disarmed")
        if not packet.flags & 1 or packet.flags & 2:
            reason = guidance_reason(packet)
            if self.armed and transient_guidance_loss(packet) and self.mob_lane is None:
                if self.paused_at is None:
                    self._pause(now)
                if now - self.paused_at <= T.guidance_grace:
                    return set(), "Paused: %s; resumes if guidance returns within %.1f s" % (reason, T.guidance_grace)
                return self.stop("Guidance lost for over %.1f s: %s; controller disarmed" % (T.guidance_grace, reason))
            return self.stop("Stopped: %s; controller disarmed" % reason)
        if self.paused_at is not None:
            self._resume(now)
        if self.avoid_mobs and (packet.protocol<4 or not packet.flags&64):
            return self.stop("Enable Beta > Watch nearby hostile mobs with both updated components")
        if self.vision_enabled or self.jump_enabled:
            if packet.protocol<3 or not packet.context&4:
                return self.stop("Vision/jump recovery needs updated addon and known ground state")
            if packet.context&1:
                return self.stop("Swimming detected; controller disarmed")
            if not packet.context&2:
                self.fall_since=None
            elif self.recovery.phase not in ("jump","jump_wait"):
                # IsFalling() flickers on slopes and small bumps: only a fall that lasts is a stop.
                if self.fall_since is None:self.fall_since=now
                if now-self.fall_since>T.fall_grace:
                    return self.stop("Falling detected; controller disarmed")
                return set(),"Falling briefly; waiting %.1f s before stopping"%T.fall_grace
        if toggle:
            if self.armed:
                return self.stop("Stopped; use Start to begin again")
            if self.live_frames < 2:
                return set(), "Waiting for live telemetry before starting"
            self.armed = True
            self.recovery.reset()
            self.recovery.vision_mode=self.vision_enabled
            self.recovery.jump_enabled=self.jump_enabled
            self.recovery.enemy_preference=self.avoid_mobs
            self.mob_recovery.reset()
            self.mob_cooldown=0
            self.mob_seen_token=None
            self.mob_anchor_distance=None
            self.mob_progress=0
            self.mob_last_route=self.mob_last_distance=None
        if not self.armed:
            return set(), "Ready: use Start, then focus WoW; Escape stops steering"
        if self.mob_lane is not None:
            target,problem=self.mob_lane.target(packet,now)
            if problem=="done":
                self.finish_mob_scan("Rejoined the yellow route after a small enemy detour",now)
                return set(),self.mob_status
            if problem:return self.stop(problem)
            keys,message=self._steer(target,now,lane=True)
            return keys,"Small enemy detour: "+message
        if self.mob_recovery.active:
            return self._mob_step(packet,now)
        if self.recovery.active:
            return self._recover(packet, now)
        # Count real progress along the route; a new bend alone is not a reason to look again.
        if self.mob_last_route==packet.route_token and self.mob_last_distance is not None:
            self.mob_progress+=max(0,self.mob_last_distance-packet.distance)
        self.mob_last_route,self.mob_last_distance=packet.route_token,packet.distance
        moved_on=self.mob_anchor_distance is None or self.mob_progress>=T.enemy_check_progress
        new_pack=packet.enemy_token!=self.mob_seen_token
        look_due=new_pack or (moved_on and now>=self.mob_cooldown+T.enemy_cooldown)
        # Only seen hostile nameplates trigger a check; unknown visibility gets a game-check warning instead.
        observed=bool(packet.flags&8)
        if self.avoid_mobs and packet.flags&64 and not packet.flags&(8|16):
            self.mob_status="Enemy visibility unknown: enable enemy nameplates with V; no enemy checks"
        if self.avoid_mobs and observed and packet.flags&64 and packet.distance>3 and abs(packet.error)<=T.heading_tolerance and now>=self.mob_cooldown and look_due:
            self.mob_recovery.reset();self.mob_recovery.vision_mode=True
            self.mob_recovery.start(packet,now)
            self.mob_seen_token=packet.enemy_token
            self.mob_anchor_distance=packet.distance
            self.mob_progress=0
            self.mob_cooldown=now+T.enemy_cooldown
            self.mob_status="Stopping to check a small route corridor before nearby enemies"
            self._clear_motion()
            return self._mob_step(packet,now)
        return self._steer(packet,now)

    def _near_zone(self):
        """Distance at which a moving player stops and finishes the bend in measured strides."""
        z = T.corner_zone
        return z if self.walk_speed is None else min(z, max(2, self.walk_speed * .45 + 1))

    def _measure_speed(self, packet, now):
        """Forward speed from a steady aligned W hold. The 10 Hz packet sequence is the clock: a late
        game timer only overstates speed, which shortens strides (stop short, never past the bend)."""
        if not self.holding:
            self.speed_window = []
            return
        window = self.speed_window
        if window and window[-1][1] == packet.sequence:
            return
        if not packet.flags & 4 or (window and (packet.distance > window[-1][0] or packet.route_token != window[-1][2])):
            window.clear()
            return
        window.append((packet.distance, packet.sequence, packet.route_token))
        del window[1:-7]
        # Skip the first moving packet: its sample interval includes the start of motion.
        if len(window) >= 4:
            first, last = window[1], window[-1]
            speed = (first[0] - last[0]) / (((last[1] - first[1]) % 65536) * .1)
            if 1 <= speed <= 40:
                self.walk_speed = speed if self.walk_speed is None else self.walk_speed * .7 + speed * .3

    def _calibrate_turn(self, packet, now):
        """Turn rate from the heading change one feedback window after a turn pulse was released."""
        sample = self.turn_sample
        if sample is None or sample[1] is None or now < self.observe_until:
            return
        self.turn_sample = None
        error, held, token = sample
        if held < .02 or packet.route_token != token:
            return
        change = abs((packet.error - error + math.pi) % math.tau - math.pi)
        if change < .05:
            return
        rate = change / held
        if .5 <= rate <= 15:
            self.turn_rate = rate if self.turn_rate is None else (self.turn_rate + rate) / 2

    def _steer(self,packet,now,lane=False):
        if packet.distance <= T.arrive_distance:
            self.progress_at = None
            self.turn_at = self.turn_error = None
            self.holding = False
            return set(), "At the route point; waiting for updated guidance"
        self._calibrate_turn(packet, now)
        self._measure_speed(packet, now)
        keys = set()
        if now < self.pulse_until:
            keys = set(self.pulse_keys)
        else:
            if self.pulse_started is not None:
                # Keys are released now: record how long the turn was actually held.
                if self.turn_sample is not None and self.turn_sample[1] is None:
                    self.turn_sample = (self.turn_sample[0], now - self.pulse_started, self.turn_sample[2])
                self.pulse_started = None
            if now >= self.observe_until:
                duration = 0
                if abs(packet.error) > T.heading_tolerance:
                    self.holding = False
                    if self.turn_rate is None:
                        duration = min(T.first_turn_max_seconds, max(.025, abs(packet.error) / math.pi * .7))
                    else:
                        # Calibrated: one sized turn, minus half a 20 Hz input tick.
                        duration = min(T.turn_max_seconds, max(.025, T.turn_strength * abs(packet.error) / self.turn_rate - .02))
                    self.pulse_keys = {"A" if packet.error > 0 else "D"}
                    self.turn_sample = (packet.error, None, packet.route_token)
                elif packet.distance <= self._near_zone():
                    if self.holding:
                        # Arriving at speed: stop and read the real remaining distance first.
                        self.holding = False
                        self.observe_until = now + T.correction_wait
                    else:
                        remaining = packet.distance - .55
                        if self.walk_speed is None or remaining <= .1:
                            duration = .025
                        else:
                            # One measured stride to just short of the bend instead of many taps.
                            duration = min(.5, max(.025, T.stride_fraction * remaining / self.walk_speed))
                        self.pulse_keys = {"W"}
                else:
                    if not self.holding:
                        self.holding = True
                    keys = {"W"}
                if duration:
                    self.pulse_until = now + duration
                    self.pulse_started = now
                    # Allow a fresh 10 Hz sample and up to 200 ms of display/capture delay.
                    self.observe_until = self.pulse_until + T.correction_wait
                    keys = set(self.pulse_keys)
        if abs(packet.error) > T.heading_tolerance:
            if self.turn_at is None or self.turn_error is None or abs(packet.error - self.turn_error) > 0.015:
                self.turn_at, self.turn_error = now, packet.error
            elif now - self.turn_at > T.heading_stop_after:
                return self.stop("No heading progress for %d seconds;" % T.heading_stop_after + " stopped, check turn-key bindings")
        else:
            self.turn_at = self.turn_error = None
        if abs(packet.error) <= T.heading_tolerance:
            if self.progress_at is None or packet.flags & 4:
                self.progress_at = now
            elif lane and now-self.progress_at>T.stuck_after:
                return self.stop("Small enemy detour blocked; stopped for manual help")
            elif self.unstuck_enabled and now - self.progress_at > T.stuck_after:
                if not self.recovery.start(packet, now):
                    return self.stop("Still blocked after two recovery attempts; stopped for manual help")
                self._clear_motion()
                return self._recover(packet, now)
            elif now - self.progress_at > T.stuck_stop_after:
                return self.stop("No position progress for %d seconds; stopped, use Start to retry" % T.stuck_stop_after)
        else:
            self.progress_at = None
        return keys, "Steering with W and A/D; Stop or Escape releases movement"


    def _recover(self, packet, now):
        keys, message, outcome = self.recovery.step(packet, now)
        if outcome == "failed":
            return self.stop(message)
        if outcome == "done":
            self.progress_at = now
            self._clear_motion()
        return keys, message


    def finish_mob_scan(self,message,now):
        self.mob_lane=None
        self.mob_recovery.cancel()
        self.mob_cooldown=now+T.enemy_cooldown
        self.mob_status=message
        self.progress_at=now
        self._clear_motion()

    def _mob_step(self,packet,now):
        keys,message,outcome=self.mob_recovery.step(packet,now)
        self.mob_status=message
        if outcome=="failed":
            # A confident terrain hazard without a checked side still stops; enemy spacing itself is only a preference.
            if self.mob_recovery.hard_stop:return self.stop(message)
            reason=message.split(": ",1)[-1].replace("; stopped","")
            self.finish_mob_scan("Enemy check skipped (%s); keeping the yellow route"%reason,now)
            return set(),self.mob_status
        if outcome=="done":self.finish_mob_scan(message,now)
        return keys,"Enemy spacing: "+message


def function_key(name):
    if name not in {"F" + str(i) for i in range(1, 13)}:
        raise ValueError("Choose a function key from F1 to F12.")
    return 0x70 + int(name[1:]) - 1


class Session:
    """One start/stop and feedback path shared by menu buttons and console shortcuts."""
    def __init__(self, backend, unstuck=False, vision=False, jump=False, camera=False, avoid_mobs=False):
        self.backend, self.policy = backend, Controller(unstuck=unstuck or vision or jump,vision=vision,jump=jump,avoid_mobs=avoid_mobs)
        self.camera_confirmed=camera
        self.camera_invalidated=False
        self.start_at = None
        self.packet = None
        self.keys = set()
        self.message = "Stopped. Set a waypoint, then click Start in 5 seconds."
        self.emergency = False
        self.last_packet = None
        self.focused = False
        self.scout=Scout()
        self.vision_ticket=None
        self.vision_status="Local vision is off; Look ahead runs a stopped preview."
        self.preview=False
        self.setup_checker=SetupChecker()
        self.setup_pending=False
        self.setup_then_start=False
        self.setup_status="AI setup not checked. Basic navigation needs no model."
        self.last_navigation_stop="None recorded in this session."
        self.rest_sequence=None
        self.rest_count=0

    def game_checks(self):
        packet=self.packet
        issues=[]
        if packet is None:
            issues.append("Focus WoW to read current route feedback; enable Beta waypoint navigation and controller strip, then set a waypoint.")
        elif not packet.flags&1 or packet.flags&2:
            # The context byte holds a reason code here, not ground/probe bits.
            issues.append("Walking guidance is unusable: "+guidance_reason(packet)+".")
        else:
            if self.policy.vision_enabled:
                if packet.protocol<3:issues.append("Update both addon and companion for AI route feedback.")
                if not packet.context&4:issues.append("AI ground state unavailable; update the addon and check Beta navigation status in WoW.")
                if not packet.context&128:issues.append("Enable Beta > Probe nearby walking detours (SPF API 2.7+).")
                if packet.context&1:issues.append("Swimming: AI movement is stopped.")
                if packet.context&2:issues.append("Falling: AI movement requires stable ground.")
            if self.policy.avoid_mobs and (packet.protocol<4 or not packet.flags&64):
                issues.append("Enable Beta > Watch nearby hostile mobs with updated components; enable enemy nameplates with V.")
            elif self.policy.avoid_mobs and not packet.flags&(8|16):
                issues.append("Enemy visibility unknown: enable enemy nameplates with V, or enemy checks are skipped.")
        if self.policy.vision_enabled and not self.camera_confirmed:
            issues.append("Align the camera forward and confirm it before AI Start.")
        return issues

    def game_status(self):
        issues=self.game_checks()
        return "Needs attention: "+" ".join(issues) if issues else "Reported game requirements match; live focus/freshness are checked on Start."

    def record_navigation_stop(self,reason):
        packet=self.packet
        self.last_navigation_stop=reason+(" [v%d seq=%d flags=%d context=%d route=%d]"%(packet.protocol,packet.sequence,packet.flags,packet.context,packet.route_token) if packet else " [no current route packet]")

    def diagnostics(self):
        packet = self.last_packet
        checks=["Python: "+sys.version.split()[0],
                "Live game/route checks run again after the Start countdown."]
        if packet is not None and self.packet is None:
            checks.append("Last packet below is historical; focus WoW to refresh current game checks.")
        return ("Quest Sharing navigation diagnostic\n"+"Game checks: "+self.game_status()+"\n"+"\n".join(checks)+"\n"
                + "Game focused at last poll: " + str(self.focused) + "\n"
                + "Capture: " + getattr(self.backend, "capture_status", "No capture details") + "\n"
                + ("Last packet: v%d seq=%d flags=%d context=%d route=%d" % (packet.protocol, packet.sequence, packet.flags,packet.context,packet.route_token)
                   if packet is not None else "Last packet: none decoded") + "\n"
                + "Controller: " + ("armed" if self.policy.armed else "disarmed") + "\n"
                + "AI dependency check: "+self.setup_status+"\n"
                + "Last navigation stop: "+self.last_navigation_stop+"\n"
                + "Setup log:\n"+"\n".join(getattr(self.setup_checker,"log",[]))+"\n"
                + "Vision: "+self.vision_status+"\n"
                + "Enemy preference: "+self.policy.mob_status+"\n"
                + "Recovery: " + ("enabled" if self.policy.unstuck_enabled else "off")
                + ", attempts=%d/2, phase=%s\n" % (self.policy.recovery.attempts, self.policy.active_recovery.phase or "idle")
                + "Steering calibration: speed %s, turn rate %s\n" % (
                    "%.1f yd/s" % self.policy.walk_speed if self.policy.walk_speed else "not measured",
                    "%.2f rad/s" % self.policy.turn_rate if self.policy.turn_rate else "not measured")
                + "Status: " + self.message)

    def stop(self, reason="Stopped"):
        if self.policy.armed:self.record_navigation_stop(reason)
        self.setup_checker.cancel()
        self.setup_pending=False
        self.setup_then_start=False
        self.scout.cancel()
        self.vision_ticket=None
        self.preview=False
        self.start_at = None
        self.keys, self.message = self.policy.stop(reason)
        self.backend.apply(set())

    def check_setup(self, start=False, now=None, ai=False):
        self.stop("Checking setup; no movement.")
        if not (self.policy.vision_enabled or ai):
            self.setup_status="Basic mode: no Ollama/model required. Live WoW feedback is checked on Start."
            self.message=self.setup_status
            if start:self.start_at=(time.monotonic() if now is None else now)+5
            return
        self.setup_status="Checking local Ollama and vision model..."
        self.message=self.setup_status
        ticket=self.setup_checker.request(None,None,time.monotonic() if now is None else now)
        if ticket is None:
            self.setup_status=self.message="Previous setup check still finishing; retry shortly."
            return
        self.setup_pending=True
        self.setup_then_start=start

    def start(self, now=None):
        self.check_setup(start=True,now=now)
        if self.start_at is not None:self.message="Starting in 5 seconds: click back into WoW."

    def _scan(self,hwnd,now):
        if not hwnd:raise RuntimeError("Focus WoW for the scene capture")
        self.backend.apply(set())
        ticket=self.scout.request(self.backend.capture(hwnd,full=True),self.packet,now)
        if ticket is None:raise RuntimeError("Previous local scan still finishing")
        self.vision_ticket=ticket
        self.vision_status="Analyzing locally with qwen2.5vl:3b; no movement during recovery scan."

    def _at_rest(self, now, survey):
        """Capture only once two fresh packets show no movement, so the saved pose is where the player stopped."""
        packet=self.packet
        if packet is not None and packet.sequence!=self.rest_sequence:
            self.rest_sequence=packet.sequence
            self.rest_count=self.rest_count+1 if not packet.flags&4 else 0
        if self.rest_count>=2:return True
        if now-survey.started>3:survey.scene_error="the character did not come to rest for the scene capture; stopped"
        return False

    def look_ahead(self):
        self.stop("Stopped for a local scene preview")
        hwnd=self.backend.window()
        self.packet=self.backend.read(hwnd) if hwnd else None
        self._scan(hwnd,time.monotonic())
        self.preview=True

    def tick(self, now=None, shortcuts=False, start_key="F8", stop_key="F9"):
        real_clock = now is None
        now = time.monotonic() if now is None else now
        start_vk, stop_vk = function_key(start_key), function_key(stop_key)
        if shortcuts and start_vk == stop_vk:
            self.stop("Start and stop shortcuts must use different keys.")
            return
        toggle, self.emergency, interrupt = self.backend.hotkeys(
            start_vk if shortcuts else None, stop_vk if shortcuts else None)
        if getattr(self.backend,"camera_moved",False):
            self.camera_confirmed=False
            self.camera_invalidated=True
        # Alt-Tab during the countdown is expected; no movement is armed yet.
        if self.emergency or (interrupt and not self.setup_pending and (self.start_at is None or now >= self.start_at)):
            self.stop("Stopped by Escape/stop key" if self.emergency else "Stopped by chat/modifier key")
            return
        if toggle and (self.policy.armed or self.start_at is not None or self.setup_pending):
            self.stop()
            return
        hwnd = self.backend.window()
        self.focused = bool(hwnd)
        self.packet = self.backend.read(hwnd) if hwnd else None
        if real_clock:
            now = time.monotonic()
        if self.packet is not None:
            self.last_packet = self.packet
        if toggle:
            self.start(now)
            toggle=False
        setup_result=self.setup_checker.poll()
        if setup_result and self.setup_pending:
            _,_,_,report,error=setup_result
            resume=self.setup_then_start
            self.setup_pending=False
            self.setup_then_start=False
            if error:
                self.setup_status="Setup needs attention: "+error
                self.stop(self.setup_status)
                return
            self.setup_status=report
            self.message="AI dependencies ready. Game checks: "+self.game_status()
            if resume:
                self.start_at=now+5
                self.message="AI dependencies ready. Starting in 5 seconds: focus WoW for live game checks."
        if self.setup_pending:
            self.setup_status=getattr(self.setup_checker,'progress','') or "Diagnosing local AI setup..."
            self.message=self.setup_status
            self.backend.apply(set())
            return
        if self.start_at is not None and now >= self.start_at:
            self.start_at = None
            toggle = True
        if toggle and self.policy.vision_enabled and self.packet and self.packet.flags&1 and not self.packet.flags&2 and not self.packet.context&128:
            self.stop("Enable Beta > Probe nearby walking detours for AI assistance, then Start again.")
            return
        if toggle and self.policy.vision_enabled and not self.camera_confirmed:
            self.stop("Forward camera confirmation was cleared; align and confirm before Start")
            return
        result=self.scout.poll()
        if result:
            ticket,captured,pose,assessment,error=result
            self.vision_ticket=None
            if error:
                self.vision_status="Local vision inference failed: "+error+". Dependency availability and scene inference are separate checks."
                if self.policy.active_recovery.phase=="survey":self.policy.active_recovery.scene_error="local vision inference failed: "+error+"; stopped"
            else:
                self.vision_status=assessment.summary()
                seconds=getattr(self.scout,"last_seconds",None)
                if seconds is not None:self.vision_status+="\nModel time: %.1f s"%seconds
                if self.policy.active_recovery.phase=="survey":
                    if not pose or not self.packet or now-captured>10 or pose.route_token!=self.packet.route_token or abs(pose.distance-self.packet.distance)>.3 or abs(pose.error-self.packet.error)>.12:
                        self.policy.active_recovery.scene_error="scene estimate is stale or position changed; stopped"
                    elif self.policy.mob_recovery.active:
                        if now-captured>3 or pose.enemy_token!=self.packet.enemy_token:
                            self.policy.finish_mob_scan("Enemy estimate changed/aged; keeping the yellow route",now)
                        else:
                            choice=choose_mob_corridor(assessment,self.packet)
                            if choice.side is None:
                                self.policy.mob_recovery.scene_error=choice.reason
                                self.policy.mob_recovery.hard_stop=True
                            elif choice.side==0:self.policy.finish_mob_scan(choice.reason,now)
                            else:
                                self.policy.mob_recovery.cancel()
                                self.policy.mob_lane=Lane(choice.side,self.packet,now)
                                self.policy.mob_status=choice.reason
                    else:self.policy.recovery.provide_scene(assessment,self.packet,now)
            self.preview=False
        was_armed=self.policy.armed
        was_active=was_armed or toggle
        keys,message=self.policy.step(self.packet, now, focused=bool(hwnd), toggle=toggle)
        if self.vision_ticket is not None and not self.preview and self.policy.active_recovery.phase!="survey":
            # Survey skipped, paused or stopped: drop its pending scan so the next survey can capture.
            self.scout.cancel()
            self.vision_ticket=None
        self.keys=keys
        if was_armed and not self.policy.armed:self.record_navigation_stop(message)
        # Keep a diagnostic/stop instruction readable across idle feedback polls.
        if was_active or self.start_at is not None:self.message=message
        survey=self.policy.active_recovery
        if survey.phase=="survey" and self.packet and self.packet.context&64:
            self.vision_status="Stopped while SPF checks nearby path/cost candidates."
        if survey.phase=="survey" and self.vision_ticket is None and not survey.scene_error:
            if self._at_rest(now,survey) and not (self.packet and self.packet.context&64) and not self.scout.busy:
                if not self.camera_confirmed:survey.scene_error="forward camera not confirmed; stopped"
                else:
                    try:self._scan(hwnd,now)
                    except Exception as error:
                        if survey is self.policy.mob_recovery:
                            survey.scene_error="vision capture failed: %s; stopped"%error
                        else:
                            self.record_navigation_stop("Vision capture failed: "+str(error))
                            self.keys,self.message=self.policy.stop("Vision capture failed: "+str(error))
        else:
            self.rest_sequence,self.rest_count=None,0
        if self.start_at is not None:
            self.keys = set()
            self.message = "Starting in %d seconds: click back into WoW." % max(1, math.ceil(self.start_at - now))
        if self.keys and not self.backend.is_focused(hwnd):
            self.record_navigation_stop("Focus changed; controller disarmed")
            self.keys, self.message = self.policy.stop("Focus changed; controller disarmed")
        self.backend.apply(self.keys)


class Windows:
    SCANS = {"SPACE": (0x39, False), "S": (0x1F, False), "W": (0x11, False), "A": (0x1E, False), "D": (0x20, False)}

    def __init__(self, dry_run=False):
        import ctypes as ct
        from ctypes import wintypes as wt
        self.ct, self.wt = ct, wt
        self.user = ct.WinDLL("user32", use_last_error=True)
        self.gdi = ct.WinDLL("gdi32", use_last_error=True)
        self.kernel = ct.WinDLL("kernel32", use_last_error=True)
        self.held, self.dry_run, self.old_keys = set(), dry_run, set()
        self.strip_hint, self.capture_geometry = None, None
        self.last_strip = None
        self.capture_status = "No game image captured yet; focus WoW briefly, then copy diagnostics."

        class Mouse(ct.Structure):
            _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("mouseData", wt.DWORD),
                        ("dwFlags", wt.DWORD), ("time", wt.DWORD), ("extra", ct.c_size_t)]

        class Keyboard(ct.Structure):
            _fields_ = [("vk", wt.WORD), ("scan", wt.WORD), ("flags", wt.DWORD),
                        ("time", wt.DWORD), ("extra", ct.c_size_t)]

        class Body(ct.Union):
            _fields_ = [("mouse", Mouse), ("keyboard", Keyboard)]

        class Input(ct.Structure):
            _fields_ = [("kind", wt.DWORD), ("body", Body)]

        self.Input, self.Keyboard = Input, Keyboard
        assert ct.sizeof(Input) in (28, 40), "Unexpected Windows INPUT layout"
        self.user.SendInput.argtypes = (wt.UINT, ct.POINTER(Input), ct.c_int)
        self.user.SendInput.restype = wt.UINT
        self.user.GetForegroundWindow.restype = wt.HWND
        self.user.GetWindowThreadProcessId.argtypes = (wt.HWND, ct.POINTER(wt.DWORD))
        self.user.ClientToScreen.argtypes = (wt.HWND, ct.POINTER(wt.POINT))
        self.user.GetDC.argtypes = (wt.HWND,)
        self.user.GetDC.restype = wt.HDC
        self.user.ReleaseDC.argtypes = (wt.HWND, wt.HDC)
        self.user.GetClientRect.argtypes = (wt.HWND, ct.POINTER(wt.RECT))
        self.gdi.CreateCompatibleDC.argtypes = (wt.HDC,)
        self.gdi.CreateCompatibleDC.restype = wt.HDC
        self.gdi.CreateCompatibleBitmap.argtypes = (wt.HDC, ct.c_int, ct.c_int)
        self.gdi.CreateCompatibleBitmap.restype = wt.HANDLE
        self.gdi.SelectObject.argtypes = (wt.HDC, wt.HANDLE)
        self.gdi.SelectObject.restype = wt.HANDLE
        self.gdi.BitBlt.argtypes = (wt.HDC, ct.c_int, ct.c_int, ct.c_int, ct.c_int, wt.HDC, ct.c_int, ct.c_int, wt.DWORD)
        self.gdi.GetDIBits.argtypes = (wt.HDC, wt.HANDLE, wt.UINT, wt.UINT, ct.c_void_p, ct.c_void_p, wt.UINT)
        self.gdi.DeleteObject.argtypes = (wt.HANDLE,)
        self.gdi.DeleteDC.argtypes = (wt.HDC,)
        self.kernel.OpenProcess.argtypes = (wt.DWORD, wt.BOOL, wt.DWORD)
        self.kernel.OpenProcess.restype = wt.HANDLE
        self.kernel.QueryFullProcessImageNameW.argtypes = (wt.HANDLE, wt.DWORD, wt.LPWSTR, ct.POINTER(wt.DWORD))
        self.kernel.CloseHandle.argtypes = (wt.HANDLE,)
        self.user.GetAsyncKeyState.argtypes = (ct.c_int,)
        self.user.GetAsyncKeyState.restype = wt.SHORT
        try:
            self.user.SetProcessDpiAwarenessContext.argtypes = (ct.c_void_p,)
            if not self.user.SetProcessDpiAwarenessContext(ct.c_void_p(-4)):
                self.user.SetProcessDPIAware()
        except AttributeError:
            self.user.SetProcessDPIAware()
        # Console close/Ctrl+C can terminate Python before its main finally block runs.
        callback_type = ct.WINFUNCTYPE(wt.BOOL, wt.DWORD)

        def console_close(_event):
            try:
                self.apply(set())
            except Exception:
                pass
            return False

        self.close_callback = callback_type(console_close)
        self.kernel.SetConsoleCtrlHandler.argtypes = (callback_type, wt.BOOL)
        self.kernel.SetConsoleCtrlHandler(self.close_callback, True)

    def hotkeys(self, start_key=0x77, stop_key=0x78):
        keys = {key for key in (start_key, stop_key, 0x1B, 0x0D, 0x10, 0x11, 0x12, 0x02)
                if key is not None
                if self.user.GetAsyncKeyState(key) & 0x8000}
        toggle = start_key in keys and start_key not in self.old_keys
        exit_now = 0x1B in keys or (stop_key is not None and stop_key in keys)
        interrupt = bool(keys & {0x0D, 0x10, 0x11, 0x12, 0x02})  # chat, modifiers or manual camera control
        self.camera_moved = 0x02 in keys
        self.old_keys = keys
        return toggle, exit_now, interrupt

    def is_focused(self, hwnd):
        return bool(hwnd) and self.user.GetForegroundWindow() == hwnd

    def window(self):
        ct, wt = self.ct, self.wt
        hwnd = self.user.GetForegroundWindow()
        if not hwnd:
            return None
        pid = wt.DWORD()
        self.user.GetWindowThreadProcessId(hwnd, ct.byref(pid))
        process = self.kernel.OpenProcess(0x1000, False, pid.value)
        if not process:
            return None
        try:
            size = wt.DWORD(32768)
            path = ct.create_unicode_buffer(size.value)
            if not self.kernel.QueryFullProcessImageNameW(process, 0, path, ct.byref(size)):
                return None
            name = os.path.basename(path.value).lower()
            return hwnd if name in {"wow.exe", "wowclassic.exe", "wowf.exe"} else None
        finally:
            self.kernel.CloseHandle(process)

    def capture(self, hwnd, full=False):
        point = self.wt.POINT(0, 0)
        rect = self.wt.RECT()
        if not self.user.ClientToScreen(hwnd, self.ct.byref(point)) or not self.user.GetClientRect(hwnd, self.ct.byref(rect)):
            raise RuntimeError("Cannot read the WoW client rectangle")
        width, height = min(SCAN_WIDTH, rect.right - rect.left), min(SCAN_HEIGHT, rect.bottom - rect.top)
        if width < 1 or height < 1:
            raise RuntimeError("WoW client area is empty or minimized")
        if full:
            width, height = rect.right - rect.left, rect.bottom - rect.top
            if width * height > 16000000: raise RuntimeError("Game window too large for a vision scan")
        geometry = point.x, point.y, width, height
        if not full and geometry != self.capture_geometry:
            self.strip_hint, self.capture_geometry = None, geometry
        dc = self.user.GetDC(None)
        if not dc:
            raise RuntimeError("Windows did not provide a screen capture context")
        memory, bitmap, previous = None, None, None
        try:
            memory = self.gdi.CreateCompatibleDC(dc)
            bitmap = self.gdi.CreateCompatibleBitmap(dc, width, height)
            if not memory or not bitmap:
                raise RuntimeError("Windows could not allocate the capture bitmap")
            previous = self.gdi.SelectObject(memory, bitmap)
            if not previous or previous == self.ct.c_void_p(-1).value:
                previous = None
                raise RuntimeError("Windows could not select the capture bitmap")
            if not self.gdi.BitBlt(memory, 0, 0, width, height, dc, point.x, point.y, 0x40CC0020):
                raise RuntimeError("Windows screen copy failed; use windowed/borderless mode")
            # GetDIBits requires the bitmap to be deselected from the memory DC.
            restored = self.gdi.SelectObject(memory, previous)
            if not restored or restored == self.ct.c_void_p(-1).value:
                raise RuntimeError("Windows could not restore the screen capture context")
            previous = None

            class Header(self.ct.Structure):
                _fields_ = [("size", self.wt.DWORD), ("width", self.wt.LONG), ("height", self.wt.LONG),
                            ("planes", self.wt.WORD), ("bits", self.wt.WORD), ("compression", self.wt.DWORD),
                            ("image_size", self.wt.DWORD), ("xppm", self.wt.LONG), ("yppm", self.wt.LONG),
                            ("used", self.wt.DWORD), ("important", self.wt.DWORD)]

            class BitmapInfo(self.ct.Structure):
                _fields_ = [("header", Header), ("palette", self.wt.DWORD * 1)]

            info = BitmapInfo()
            info.header.size = self.ct.sizeof(Header)
            info.header.width, info.header.height = width, -height
            info.header.planes, info.header.bits = 1, 32
            buffer = self.ct.create_string_buffer(width * height * 4)
            if self.gdi.GetDIBits(dc, bitmap, 0, height, buffer, self.ct.byref(info), 0) != height:
                raise RuntimeError("Windows could not read captured pixels")
            return Image(width, height, buffer.raw)
        finally:
            if previous and memory:
                self.gdi.SelectObject(memory, previous)
            if bitmap:
                self.gdi.DeleteObject(bitmap)
            if memory:
                self.gdi.DeleteDC(memory)
            self.user.ReleaseDC(None, dc)

    def read(self, hwnd):
        try:
            old_hint = self.strip_hint
            image = self.capture(hwnd)
            if old_hint is not None and self.strip_hint is None:
                self.capture_status = "Game window moved/resized; stopping before re-detecting the strip."
                return None
            # On a lost cached strip return immediately, so steering is disarmed before a full scan.
            packet, hint = locate_strip(image, self.strip_hint, search=self.strip_hint is None)
            self.strip_hint = hint
            if packet is None:
                self.capture_status = "No valid strip in top-left %dx%d; update both downloads and keep the squares uncovered." % (image.width, image.height)
            else:
                # Screen position of the last decoded strip, so the menu can step out of its way.
                self.last_strip = (hint, self.capture_geometry)
                self.capture_status = "Strip v%d found at (%d,%d), %.2f-pixel cells, capture %dx%d." % (
                    packet.protocol, hint.x, hint.y, hint.size, image.width, image.height)
            return packet
        except Exception as exc:
            self.strip_hint = None
            self.capture_status = "Screen capture error: " + str(exc)
            return None

    def send(self, name, down):
        scan, extended = self.SCANS[name]
        item = self.Input()
        item.kind = 1
        item.body.keyboard = self.Keyboard(0, scan, 0x8 | (0x1 if extended else 0) | (0 if down else 0x2), 0, 0)
        if not self.dry_run and self.user.SendInput(1, self.ct.byref(item), self.ct.sizeof(item)) != 1:
            raise RuntimeError("Windows blocked keyboard input; run WoW and the companion at the same privilege level.")

    def apply(self, keys):
        for name in sorted(self.held - keys):
            self.send(name, False)
            self.held.discard(name)
        for name in sorted(keys - self.held):
            self.send(name, True)
            self.held.add(name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="read telemetry and print desired keys without pressing them")
    parser.add_argument("--avoid-mobs",action="store_true",help="prefer small mapped corridors with lower estimated enemy exposure")
    parser.add_argument("--local-vision", action="store_true", help="local Ollama estimates during recovery; requires --camera-forward")
    parser.add_argument("--jump-recovery", action="store_true", help="try a bounded jump along a grounded, near-level route")
    parser.add_argument("--camera-forward", action="store_true", help="confirm camera faces forward for local vision estimates")
    parser.add_argument("--unstuck", action="store_true", help="enable two bounded recovery attempts per Start")
    parser.add_argument("--no-gui", action="store_true", help="console mode with function-key shortcuts instead of the menu")
    choices = ["F" + str(i) for i in range(1, 13)]
    parser.add_argument("--start-key", choices=choices, default="F8", help="optional start/stop shortcut")
    parser.add_argument("--stop-key", choices=choices, default="F9", help="optional emergency-stop shortcut")
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Run this companion on the Windows PC running WoW.")
    if args.start_key == args.stop_key:
        parser.error("Start and stop shortcuts must use different keys.")
    if (args.local_vision or args.avoid_mobs) and not args.camera_forward:
        parser.error("Align the camera forward, then confirm with --camera-forward.")
    print(T.load(), flush=True)
    backend = Windows(args.dry_run)
    session = Session(backend, unstuck=args.unstuck,vision=args.local_vision,jump=args.jump_recovery,camera=args.camera_forward,avoid_mobs=args.avoid_mobs)
    print("Quest Sharing Windows navigation — starts DISARMED.", flush=True)
    if args.no_gui:
        print("Console mode: %s starts/stops; %s or Escape exits. Choose unused WoW keys."
              % (args.start_key, args.stop_key), flush=True)
    else:
        print("Enable both Beta switches and set a waypoint. Use the menu; shortcuts are off by default.", flush=True)
    if args.dry_run:
        print("DRY RUN: no keyboard input will be sent.", flush=True)
    previous = None
    try:
        if not args.no_gui:
            try:
                from menu import run
                return run(session, dry_run=args.dry_run, start_key=args.start_key, stop_key=args.stop_key)
            except ImportError as exc:
                raise SystemExit("The menu needs Tk from the normal Python installer; use --no-gui for console mode. " + str(exc))
        while True:
            session.tick(shortcuts=True, start_key=args.start_key, stop_key=args.stop_key)
            if session.emergency:
                break
            keys, message = session.keys, session.message
            notice = (message, tuple(sorted(keys)))
            if notice != previous:
                print(message + (" [" + ", ".join(sorted(keys)) + "]" if args.dry_run else ""), flush=True)
                previous = notice
            time.sleep(0.05)
    except KeyboardInterrupt:
        pass
    finally:
        session.stop()
        print("Stopped; movement keys released.", flush=True)


if __name__ == "__main__":
    main()
