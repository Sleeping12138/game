extends RefCounted
## Only the offscreen 3D target changes. Ignore the first frame after a pause,
## isolated hitches and OS suspensions. Hold levels to avoid resize oscillation.
const HEIGHTS=[360,306,270]
var tier=0
var frames=0
var late=0
var window_ms=0.
var recovery_ms=0.
var changes=0

func height() -> int:
	return HEIGHTS[tier]

func observe(ms:float) -> bool:
	if ms<=0. or ms>500.:
		frames=0
		late=0
		window_ms=0.
		recovery_ms=0.
		return false
	frames+=1
	late+=int(ms>20.)
	window_ms+=ms
	if window_ms<1200. or frames<12: return false
	var before=tier
	if late*5>=frames or window_ms>frames*19.:
		tier=mini(tier+1,HEIGHTS.size()-1)
		recovery_ms=0.
	elif late*20<frames and window_ms<=frames*17.2:
		recovery_ms+=window_ms
		if recovery_ms>=12000.:
			tier=maxi(tier-1,0)
			recovery_ms=0.
	else:
		recovery_ms=0.
	frames=0
	late=0
	window_ms=0.
	if before==tier: return false
	changes+=1
	return true
