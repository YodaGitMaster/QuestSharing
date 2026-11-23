"""Soft enemy-exposure preference: small checked offsets, strong bias to the yellow route."""
from dataclasses import dataclass
from tuning import T


@dataclass(frozen=True)
class Choice:
    side: object  # 0 keeps route; +1 left; -1 right; None blocks a terrain hazard.
    reason: str


def choose(assessment, packet):
    if not assessment.camera_forward:
        return Choice(0,"Enemy spacing uncertain; keeping the yellow route")
    candidates=[]
    for name,side,bit in (("left",1,16),("right",-1,32)):
        if assessment.clear(name) and packet.mob_plan&(64 if side==1 else 128):
            risk=assessment.enemy_risk(name)
            candidates.append((risk if risk is not None else 1.0,side,name))
    center_terrain,confidence=assessment.sides['center']
    hazard=center_terrain in ('water','drop','obstacle') and confidence>=T.terrain_confidence
    if hazard:
        if candidates:
            risk,side,name=min(candidates)
            return Choice(side,"Forward terrain blocked; taking the closest checked clear side")
        return Choice(None,"Forward terrain hazard; no checked small corridor")
    center_risk=assessment.enemy_risk('center')
    if center_risk is None:
        return Choice(0,"Enemy spacing uncertain; keeping the yellow route")
    # A small lateral detour has a fixed cost; marginal differences never cause weaving.
    ranked=[(risk+.25,side,name) for risk,side,name in candidates if assessment.enemy_risk(name) is not None]
    if ranked:
        score,side,name=min(ranked)
        if center_risk-score>=T.enemy_min_gain:
            return Choice(side,"Small %s detour appears less exposed to enemies"%name)
    return Choice(0,"Keeping the yellow route: gap/preferred corridor or no worthwhile enemy-clearance gain")


class Lane:
    """Follow source-probed entry/parallel/rejoin targets; never exceed the small route corridor."""
    def __init__(self,side,packet,now):
        self.side=side
        self.plan=packet.mob_plan&15
        self.route=packet.route_token
        self.started=now
        self.stage='out'

    def target(self,packet,now):
        from dataclasses import replace
        bit=64 if self.side==1 else 128
        if packet.route_token!=self.route or packet.mob_plan&15!=self.plan or not packet.mob_plan&bit:
            return None,"Enemy detour path changed; stopped to avoid an unchecked shortcut"
        if abs(packet.cross_track)>2.75 or now-self.started>60:
            return None,"Enemy detour corridor/time limit reached; stopped"
        error,distance=(packet.mob_left_error,packet.mob_left_distance) if self.side==1 else (packet.mob_right_error,packet.mob_right_distance)
        exit_stage=bool(packet.mob_plan&(16 if self.side==1 else 32))
        if self.stage=='out' and exit_stage and distance<=.8:self.stage='return'
        if self.stage=='return':error,distance=packet.mob_rejoin_error,packet.mob_rejoin_distance
        if self.stage=='return' and distance<=.8:return None,"done"
        return replace(packet,error=error,distance=distance),None
