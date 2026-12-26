extends RefCounted
## Distances in metres, times in simulation seconds. One timer drives travel,
## defences, recovery, pose and HUD, including a resume partway through a roll.
const DOUBLE_TAP := .28
const INPUT_BUFFER := .16
const ROLL_BUFFER := INPUT_BUFFER
const RUN_SCALE := 1.6
const BODY_RADIUS := .32
# The starting river sits 0.52 m below the bank. Limit both the exposed
# lip and the total rise from the riverbed when stepping out of the water.
const BANK_ABOVE_WATER := .55
const MAX_BANK_STEP := 1.
const COOLDOWN := .90
const NIGHTMARE_COOLDOWN := 1.20
const DURATION := .54
const DISTANCE := 3.8
const EVADE_START := .06
const EVADE_END := .34

static func cooldown(d:Dictionary) -> float:
	return NIGHTMARE_COOLDOWN if d.get("nightmare",false) else COOLDOWN

static func phase(remaining:float,period:=COOLDOWN) -> float:
	var t := period-remaining
	return t/DURATION if t>=0. and t<DURATION else -1.

static func evading(remaining:float,period:=COOLDOWN) -> bool:
	var t := period-remaining
	return t>=EVADE_START and t<EVADE_END

static func travel(elapsed:float) -> float:
	# Integrate a short launch, quick shoulder roll, then a planted recovery.
	var t := clampf(elapsed/DURATION,0.,1.)
	return DISTANCE*(1.-(1.-t)*(1.-t)*(1.+1.45*t))
