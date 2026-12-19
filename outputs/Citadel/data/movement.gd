extends RefCounted
## Distances in metres, times in simulation seconds. One timer drives travel,
## defences, recovery, pose and HUD, including a resume partway through a roll.
const DOUBLE_TAP := .28
const RUN_SCALE := 1.6
const COOLDOWN := .90
const DURATION := .54
const DISTANCE := 3.8
const EVADE_START := .06
const EVADE_END := .34

static func phase(remaining:float) -> float:
	var t := COOLDOWN-remaining
	return t/DURATION if t>=0. and t<DURATION else -1.

static func evading(remaining:float) -> bool:
	var t := COOLDOWN-remaining
	return t>=EVADE_START and t<EVADE_END

static func travel(elapsed:float) -> float:
	# Integrate a short launch, quick shoulder roll, then a planted recovery.
	var t := clampf(elapsed/DURATION,0.,1.)
	return DISTANCE*(1.-(1.-t)*(1.-t)*(1.+1.45*t))
