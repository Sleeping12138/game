extends RefCounted
var elapsed:=0.
var turns:=1
var flight:=0.
var period:=.175
var speed:=0.
var prep:=.10
var recover:=.08
var easing:=0.
var angle:=0.
const PREP=.10
const RETURN=.08

func plan(body:CharacterBody3D,attack):
	var start=body.global_position+Vector3.UP*.05
	var query=PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*20,1)
	var floor_hit=body.get_world_3d().direct_space_state.intersect_ray(query)
	var h=maxf(0.,body.position.y-floor_hit.position.y) if floor_hit else 10.
	var vy=body.velocity.y
	flight=(vy+sqrt(vy*vy+40.*h))/20.
	prep=minf(PREP,maxf(.08,flight-.608))
	recover=minf(RETURN,maxf(.04,flight-.647))
	# Limit turns by real flight time. No gravity changes or extra jump impulse.
	var budget=maxf(0.,flight-prep-recover-.025)
	var requested=360./maxf(1.,attack.degrees_per_second*attack.speed)
	var fastest=requested*.84
	var cap=attack.max_turns if flight>=.85 else mini(3,attack.max_turns)
	turns=clampi(floori((budget+.00001)/fastest),0,cap)
	period=minf(requested,budget/turns) if turns else requested
	easing=.11
	angle=0.
	speed=0.
	elapsed=0.

func sample(t:float,attack)->float:
	elapsed=t
	if turns==0:
		return attack.active.x*.94*smoothstep(0.,prep,t)
	var spin=clampf((t-prep)/period,0.,turns)
	# Ease into each turn, preserving its exact arc length and total time.
	angle=TAU*spin-easing*sin(TAU*spin)
	speed=360./period*(1.-easing*cos(TAU*spin)) if spin>0. and spin<turns else 0.
	if t<=prep:return attack.active.x*t/prep
	if spin<turns:return lerpf(attack.active.x,attack.active.y,spin/turns)
	return minf(1.,attack.active.y+(1.-attack.active.y)*(t-prep-period*turns)/recover)
