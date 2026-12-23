extends RefCounted
## The actor dictionary is the only saved state. e.pos is a walkable anchor;
## e.lift keeps the hurt capsule and model together above that anchor.
const Stats=preload("res://data/enemies.gd")
const UP=Vector3.UP
const ZERO=Vector3.ZERO
const EPS=.00001
const GRAVITY=20.
const MAX_STEP=.16
var c

func attach(combat):
	c=combat

func mobile(e:Dictionary)->bool:
	if e.dead or not c.actors.has(e.id) or c.rules.knock_scale(e)<=0.: return false
	# Frog leaps and flying dives may briefly cross a void. Their existing
	# cast must keep carrying them to dry land; no skill may drop them there.
	if e.skill in [1,4,17,20,51]: return c.rules.dry(c.rules.ground(e.pos))
	return true

func displaced(e:Dictionary)->bool:
	return e.pull>0. or e.down>0. or e.grace>0. or e.glide>0. or e.fall>0. or e.v!=ZERO or e.lift>EPS

# A new V3 launcher, disengagement and death all retire prior skill motion.
func release(e:Dictionary,reset_pose:bool=false):
	e.v=ZERO
	e.pull=0.
	e.down=0.
	e.fall=0.
	e.grace=0.
	e.glide=0.
	if reset_pose:
		e.stun=0.
		e.lift=Stats.TYPES[e.kind].get("lift",0.)
		e.poise=100.
		e.guard_break=0.
		c.rules.sync_air_shape(e)

# Detached arrows, eggs, wards and webs keep their own timeline. Interrupt
# only the caster and windups. Preserve the altitude of a jumping attacker.
func stagger(e:Dictionary,seconds:float):
	if not mobile(e): return
	var rules=c.rules
	var anchor:Vector3=rules.ground(e.pos)
	if not rules.dry(anchor): return
	var lift:=maxf(0.,e.pos.y+e.lift-anchor.y)
	var cast:Dictionary=rules.active(e)
	if cast.get("released",false) and cast.id in rules.SHOTS: e.cast=0
	if e.has("v3_air"):
		e.v=e.v3_air.drift+UP*e.v3_air.vy
		e.erase("v3_air")
	rules.interrupt(e,seconds*(.65 if e.rank else 1.))
	e.follow=0
	e.stride=0.
	e.lift=lift
	rules.place(e,anchor)
	rules.sync_air_shape(e)

func impulse(e:Dictionary,dir:Vector3,speed:float,up:float,down:float=0.):
	if not mobile(e): return
	stagger(e,.15)
	release(e)
	var profile:Dictionary=c.rules.AIR_PROFILE.get(e.kind,{})
	var scale:=sqrt(1.-float(profile.get("resist",.5 if e.rank else 0.)))
	e.v=dir*speed*c.rules.knock_scale(e)+UP*up*scale
	e.fall=down*(.53 if e.rank else 1.)

func pull(e:Dictionary,where:Vector3,duration:float):
	if not mobile(e): return
	stagger(e,duration+.13)
	release(e)
	e.pull=maxf(EPS,duration)
	e.to=e.pos.lerp(where,c.rules.knock_scale(e))

func _rise(e:Dictionary,dy:float):
	var body:CharacterBody3D=c.actors[e.id].body
	var hit:=KinematicCollision3D.new()
	if body.test_move(body.global_transform,UP*dy,hit):
		dy=clampf(hit.get_travel().y,0.,dy)
		e.v.y=minf(0.,e.v.y)
	e.lift+=dy
	c.rules.sync_air_shape(e)

func _stride(e:Dictionary,delta:Vector3)->bool:
	var rules=c.rules
	var next:Vector3=rules.ground(e.pos+delta)
	# Streamed terrain, water, steep banks, safe zones and the boss seal
	# follow the same traversal rules as voluntary monster movement.
	if not rules.can_walk(e,next): return false
	var lift:=maxf(0.,e.pos.y+e.lift-next.y)
	if e.lift>EPS:
		var body:CharacterBody3D=c.actors[e.id].body
		var tx:=body.global_transform
		if body.test_move(tx,delta): return false
		# Leave a clear column all the way down. Do not sail over a low
		# obstacle and then teleport through it when gravity takes over.
		if lift>EPS and body.test_move(tx.translated(delta),-UP*lift): return false
	else:
		lift=0.
	rules.place(e,next)
	e.lift=lift
	rules.sync_air_shape(e)
	return true

func transport(e:Dictionary,delta:Vector3):
	if not mobile(e): return
	if delta.y>EPS: _rise(e,delta.y)
	var side:=delta.slide(UP)
	if side.length_squared()>EPS*EPS:
		var count:=maxi(1,ceili(side.length()/MAX_STEP))
		for i in count:
			if not _stride(e,side/count):
				e.v=UP*e.v.y
				e.pull=0.
				break
	if delta.y<0.:
		e.lift=maxf(0.,e.lift+delta.y)
		c.rules.sync_air_shape(e)
	if e.lift<=EPS and e.v.y<=0. and e.grace<=0. and e.pull<=0.:
		e.down=e.fall
		e.stun=maxf(e.stun,.08)
		e.fall=0.
		e.lift=0.
		e.v=ZERO
		e.glide=0.
		c.rules.sync_air_shape(e)

# Called once per active actor before normal navigation / attack selection.
func advance(e:Dictionary,dt:float)->bool:
	if e.guard_break>0.:
		if e.guard_break>=1.-EPS and mobile(e): stagger(e,.72)
		e.guard_break=maxf(0.,e.guard_break-dt)
		if e.guard_break<=EPS:
			e.guard_break=0.
			e.poise=100.
	if e.has("v3_air") or not displaced(e): return false
	if e.down>0.:
		e.down=maxf(0.,e.down-dt)
		return true
	var delta:Vector3
	if e.pull>0.:
		delta=(e.to-e.pos).slide(UP)*minf(1.,dt/e.pull)
		e.pull=maxf(0.,e.pull-dt)
	else:
		if e.grace>0.:
			e.grace=maxf(0.,e.grace-dt)
			e.v.y=0.
			delta=e.v*dt
		elif e.glide>0.:
			e.glide=maxf(0.,e.glide-dt)
			e.v.y=clampf(e.v.y-dt*2.,-.37,.3)
			delta=e.v*dt
		else:
			# Midpoint integration keeps the apex independent of refresh rate.
			delta=(e.v-UP*(.5*GRAVITY*dt))*dt
			e.v.y-=GRAVITY*dt
	transport(e,delta)
	return true

func pose(e:Dictionary,model):
	if e.guard_break>0.:
		var height:float=Stats.TYPES[e.kind].h*Stats.visual_scale(e.kind)
		c.fx.arc(e.pos+UP*(e.lift+height+.29),.48,.08,c.fx.STEEL,e.face.rotated(UP,e.clock*9.),3.9)
	if e.down<=0.: return
	var k:=smoothstep(0.,.16,e.down)
	model.figure.rotation.x+=k*1.41
	model.figure.position.y+=k*Stats.TYPES[e.kind].r*Stats.visual_scale(e.kind)*.8
	model.bar.position.y*=1.-k*.4
