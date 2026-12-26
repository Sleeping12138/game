extends RefCounted
## Only the displayed yaw lags behind input. All times use the actor's simulation clock.
const HERO:=1./6.
const MONSTER:=.23
const ACTION:=.10
const ROLL:=.08

var _clock:=-1.
var _yaw:=0.

func reset():
	_clock=-1.
	_yaw=0.

# Axis is the model's local +Z in world space. Re-evaluate the remaining arc
# from the current pose so steering again never queues or restarts a tween.
func sample(axis:Vector3,clock:float,seconds:=MONSTER,until_hit:=INF)->float:
	var dt:=clock-_clock
	var first:=_clock<0. or dt<0.
	if axis.x*axis.x+axis.z*axis.z<.000001:
		if not first:_clock=clock
		return _yaw
	_clock=clock
	var target:=atan2(axis.x,axis.z)
	var gap:=angle_difference(_yaw,target)
	# Pick the same side for an exact reversal across the +/-PI seam.
	if absf(gap)>PI-.00001:gap=PI
	# Keep gradual steering (up to the storm skill’s 6 rad/s) in lockstep.
	if first or until_hit<=0. or absf(gap)<=dt*6.:
		_yaw=target
	elif dt>0.:
		# Invert a cosine ease to find the time left on this arc, then advance
		# by one tick. A short wind-up must finish turning by its first hit.
		var phase:=acos(1.-2.*absf(gap)/PI)/PI
		var left:=phase-dt/seconds
		if is_finite(until_hit):left=minf(left,phase*until_hit/(dt+until_hit))
		_yaw=target-signf(gap)*PI*.5*(1.-cos(PI*maxf(0.,left)))
	return _yaw
