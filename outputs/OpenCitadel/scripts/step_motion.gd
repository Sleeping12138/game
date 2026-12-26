extends RefCounted
## Shared gait and melee support on short risers. Physics and jumps use
## the original capsule. Reuse the shadow ray to distinguish steps from drops.
const Motion=preload("res://data/movement.gd")
var supported:=false
var _previous:=Vector3.INF
var _tread:=-INF
var _height:=0.
var _speed:=0.
var _descending:=false
var _melee_rise:=false

# Combat needs this answer after movement but BEFORE a strike can lunge.
# Keep the query read-only. Only update() at the final position commits a tick.
enum Contact { NONE, LANDED, CONTINUOUS }

func contact(hero:CharacterBody3D,dt:float,hit:Dictionary,limit:float,wet:bool)->Contact:
	if wet or hit.is_empty() or hit.normal.y<.72 or hero.velocity.y>.01:return Contact.NONE
	var at:=hero.global_position
	var floor_y:float=hit.position.y
	var grounded:=hero.is_on_floor()
	# At a sprint the centre may cross the next tread while the rounded
	# capsule is still settling. Bound each riser independently of this gap.
	var max_gap:=limit*(2. if _descending else 1.)+(.04 if grounded else .012)
	var gap:=absf(at.y-floor_y)
	if gap>max_gap:return Contact.NONE
	# Bridge only adjacent walkable surfaces, never the end of a real fall.
	if supported and dt>0. and _previous.distance_squared_to(at)<.36 \
			and absf(floor_y-_tread)<=limit+.012 and absf(at.y-_previous.y)<=limit+.012:
		return Contact.CONTINUOUS
	return Contact.LANDED if grounded and gap<.04 else Contact.NONE

func update(hero:CharacterBody3D,dt:float,hit:Dictionary,limit:float,wet:bool,melee:=false)->float:
	var at:=hero.global_position
	var support:=contact(hero,dt,hit,limit,wet)
	var dy:=at.y-_previous.y
	var continuous:=dt>0. and _previous.distance_squared_to(at)<.36
	var residual:=_height-_previous.y if continuous else 0.
	_previous=at
	var floor_y:float=hit.position.y if not hit.is_empty() else -INF
	var delta:=floor_y-_tread if is_finite(_tread) else 0.
	_tread=floor_y
	supported=support!=Contact.NONE
	if support!=Contact.CONTINUOUS:
		_descending=false
		_melee_rise=false
		# Takeoff keeps its exact arc. Only release a pre-existing step offset.
		var offset:=0. if wet else move_toward(residual,0.,dt*3.)
		_height=at.y+offset
		_speed=0.
		return offset

	# Start descending when the foot crosses the lip. The round capsule can
	# stay on the upper edge for several ticks, then drop under gravity.
	if delta<-.018:_descending=true
	if dy>.018 or delta>.018 or absf(at.y-floor_y)<.008:_descending=false
	var goal:=maxf(floor_y,at.y-Motion.BODY_RADIUS*.5) if _descending else at.y
	# The final swing can end before the capsule settles on the lip.
	# Ease up until the centre crosses the edge or the floor is stable.
	if melee and dy>.018:_melee_rise=true
	if _descending or at.y-floor_y<=.018 or (hero.is_on_floor() and absf(dy)<.002):
		_melee_rise=false
	if _melee_rise:
		goal=minf(goal,maxf(_height,floor_y)+.012)
	if absf(_height-goal)<.002 and absf(_speed)<.04:
		_height=goal
		_speed=0.
	else:
		# Closed-form critically damped response. Keep velocity between stair
		# treads so a new step never restarts the whole animation.
		var pace:=Vector2(hero.velocity.x,hero.velocity.z).length()
		var rate:=clampf(14.+2.3*pace,19.,36.)
		var error:=_height-goal
		var drive:=_speed+rate*error
		var decay:=exp(-rate*dt)
		_height=goal+(error+drive*dt)*decay
		_speed=(_speed-rate*drive*dt)*decay
	return _height-at.y
