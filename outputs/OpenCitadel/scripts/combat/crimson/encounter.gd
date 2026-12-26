extends "res://scripts/combat/forest.gd"
## Shared ownership and spatial rules for the fourth floor.
const Patterns=preload("res://scripts/combat/crimson/patterns.gd")
const ASH=Color("ffe2a1")
const RED=Color("ff5e54")
const JADE=Color("a8fbe2")
const ROOTED=[4,5,12,20]
const CERAMIC=Color("dbf8ff")
const GATE=Vector3(-.70710678,0.,.70710678)
var part_name:=""
var part_id:=""
var part_position:=Vector3.INF
var fading:=[]
var barrier:StaticBody3D
var effects

func attach(combat):
	super(combat)
	s.merge({"court_lock":"","lock_time":0.,"lock_owner":"","release_grace":0.,
		"court_last":hero.global_position,"motion_time":0.,"opening":0.,"clearing":3. if d.boss_dead else 0.})
	effects=preload("res://scripts/combat/crimson/rites.gd").new()
	c.add_child(effects)
	effects.setup(self)

func init_actor(e:Dictionary):
	super(e)
	if not e.has("court_version") and e.mode in ["wind","recover"]:
		e.merge({"wind":0.,"mode":"idle","age":0.,"volumes":[],"special":"","strike":0.,"action_code":0},true)
	e.merge({"court_version":2,"court_id":Stats.stats(e.kind).id,"volumes":[],"move_index":0,
		"next_move":0,"steps":0.,"special":"","action_code":0,"prepare":1.,"finish":1.,
		"release_end":1.,"phase_hits":0,"seal_time":0.,"blooms":0,"dirge":0.,"eddy":0.,"travel":ZERO,
		"cooldown":{},"chain":-1,"mask":0,"turn":0.,"tear_time":0.,"spent_tears":{},"heat":0,
		"breaks":0,"still":0.,"ink_time":0.,"beached":0.,"false_time":0.,"crumple":0.,"porcelain":0.,"flow":0.,
		"scars":[],"buds":[],"grip_delay":0.,"rear_time":0.,"rear_used":false,"stamp_time":0.,
		"scattered":false,"marching":false,"paired":false,"black":e.pos,"white":e.pos,"history":{"black":[],"white":[]},"linked":"",
		"intro":0,"shore_next":false,"fall_pose":"","steps_taken":0.,"seen_beats":{},
		"stagger_pose":0.,"cut_window":0.,"seal_index":-1,"glow":0.,"tracking":false})
	if e.court_id==11 and not e.has("moonlit") and world:
		e.moonlit=landing(e.home,X,1.32,.91)
	if e.court_id==18 and not e.paired:
		var side:=Y.cross(e.face)
		if side.is_zero_approx():side=X
		e.black=e.pos-side*.73
		e.white=e.pos+side*.73
		e.paired=true

func in_bounds(p:Vector3,pad:=0.)->bool:
	return flat(p-d.layout.boss).length()<=d.layout.arena_radius-pad+EPS

func bounded_position(pos:Vector3)->Vector3:
	if not d.locked:return pos
	var delta:Vector3=pos-d.layout.boss
	return d.layout.boss+flat(delta).limit_length(d.layout.arena_radius-Motion.BODY_RADIUS)+Y*delta.y

func controlled(kind:String)->bool:
	return s.lock_time>0. and s.court_lock==kind

func control(e:Dictionary,kind:String,time:float):
	if c.run.armored() or s.lock_time>0. or s.release_grace>0. or s.get("art_invincible",false):return
	s.lock_owner=e.id
	s.court_lock=kind
	s.lock_time=time
	if kind=="stun":
		if c.warrior:c.warrior.cancel()
		if c.arts:
			c.arts.end(false)
			c.arts.clear_queue()
	if kind=="bind":s.bind_at=hero.global_position

func free_control():
	if s.court_lock!="":s.release_grace=2.
	s.lock_time=0.
	s.court_lock=""
	s.lock_owner=""

func in_channel()->bool:
	var boss:Dictionary=d.enemies.get("crimson_boss",{})
	if not d.locked or boss.is_empty():return false
	for g in boss.scars:
		if Patterns.contains(g,hero.global_position):return true
	return false

func shove(dir:Vector3,amount:float):
	if c.run.armored() or s.get("art_invincible",false) or s.rolling or s.lock_time>0.:return
	var parts:=maxi(1,ceili(amount/.11))
	for k in parts:
		var q:=ground(hero.global_position+dir*amount/parts)
		if not dry(q) or world.is_safe(q) or absf(q.y-world.ground(hero.global_position))>max_step:break
		c._nudge_player(dir*amount/parts)

func knock_scale(e:Dictionary)->float:
	return 0. if e.court_id in ROOTED or e.court_id==18 else super(e)

func launch_enemy(e:Dictionary,height:float,direction:Vector3)->bool:
	if knock_scale(e)<=0.:return false
	return super(e,height,direction)

func walk(e:Dictionary,delta:Vector3)->bool:
	if e.court_id in ROOTED or e.phase==3 or e.mode in ["wind","recover"]:return false
	var was:Vector3=e.pos
	if not super(e,delta):return false
	if e.court_id==18:
		for key in ["black","white"]:
			var q:=ground(e[key]+e.pos-was)
			if path_clear(e[key],q,.2):e[key]=q
		sync_pair(e)
	return true

func sync_pair(e:Dictionary):
	place(e,e.black.lerp(e.white,.5))

func path_clear(a:Vector3,b:Vector3,r:=.24)->bool:
	if not dry(b) or world.is_safe(b):return false
	if d.locked and not in_bounds(b,.08):return false
	if not d.locked and not d.boss_dead and in_bounds(b):return false
	if not c.clear_line(a+Y*.69,b+Y*.69):return false
	var axis:=flat(b-a).normalized()
	var side:=Y.cross(axis)*r
	for offset in [side,-side]:
		if d.locked and not in_bounds(b+offset,.04):return false
		if not c.clear_line(a+offset+Y*.61,b+offset+Y*.61):return false
	var n:=maxi(1,ceili(flat(b-a).length()/.3))
	var h:float=world.ground(a)
	for k in range(1,n+1):
		var q:=ground(a.lerp(b,float(k)/n))
		if absf(q.y-h)>max_step+.015 or not dry(q):return false
		if not dry(ground(q+side)) or not dry(ground(q-side)):return false
		h=q.y
	return true

func landing(p:Vector3,axis:Vector3,dist:float,minimum:=.6,r:=.29)->Vector3:
	for length in [dist,maxf(minimum,dist*.8),minimum]:
		for angle in [0.,.34,-.34,.69,-.69,1.1,-1.1,1.65,-1.65,2.17,-2.17,PI]:
			var q:=ground(p+axis.rotated(Y,angle)*length)
			if path_clear(p,q,r):return q
	return p

func _has_sight(e:Dictionary)->bool:
	return world.visible_at(e.pos) and c.clear_line(e.pos+Y*.77,hero.global_position+Y*.77)

func _part(e:Dictionary,key:String,p:Vector3,r:float,h:float)->Dictionary:
	var hit:=e.duplicate()
	hit.court_owner=e
	hit.zone=key
	hit.pos=p
	hit.shape={"r":r,"h":h}
	return hit

func recipients(tip:Vector3,area:bool)->Array:
	var out:=[]
	for e in c.near:
		if e.dead:continue
		match e.court_id:
			18:
				var black:=_part(e,"black",e.black,.51,2.16)
				var white:=_part(e,"white",e.white,.43,2.95)
				var prefer:bool=flat(e.black-tip).length_squared()<flat(e.white-tip).length_squared()
				if area and e.linked!="" and e.mode=="wind" and e.action_code==1803:prefer=e.linked=="white"
				out.append_array([black,white] if prefer else [white,black])
			17:
				if e.false_time<=0.:out.append(e)
				else:
					var gown:=_part(e,"gown",e.decoy,.49,2.4)
					# Area skills may cut through the empty fabric to hit the owner.
					if area or e.pos.distance_squared_to(tip)<e.decoy.distance_squared_to(tip):out.append_array([e,gown])
					else:out.append_array([gown,e])
			20:
				for k in e.buds.size():
					if e.buds[k].alive:out.append(_part(e,"bud"+str(k),e.buds[k].p,.45,1.25))
				out.append(_part(e,"petals",e.pos,1.86,Stats.stats(e.kind).h))
			22:
				out.append(e)
				if e.porcelain>0.:out.append(_part(e,"mirror",e.mirror,.84,3.36))
			3:
				out.append(_part(e,"legs",e.pos,.39,1.03) if e.has("landing") else e)
			13:
				out.append(_part(e,"head",e.pos,.59,2.14) if e.get("scattered",false) else e)
			_:out.append(e)
	return out

func heavy(ordinary:bool,cut:int,instance:Dictionary)->bool:
	if ordinary:return cut==5 or (c.warrior!=null and c.warrior.s.action==5)
	return cut in [8,14] or instance.get("heavy",false)

func select_part(part:Dictionary,ordinary:bool,cut:int,instance:Dictionary)->bool:
	part_id=""
	part_name=""
	if not part.has("court_owner"):return not part.dead
	var e:Dictionary=part.court_owner
	if e.dead:return false
	var key:String=part.zone
	if key=="gown":
		c.fx.burst(part.pos+Y,ASH,6)
		return false
	if key=="mirror" and e.porcelain<=0.:return false
	if key.begins_with("bud"):
		var k:=int(key.right(1))
		if k>=e.buds.size() or not e.buds[k].alive:return false
		if heavy(ordinary,cut,instance):_wilt(e)
		else:
			e.buds[k].alive=false
			c.fx.burst(part.pos+Y*.56,JADE,9)
			return false
	part_id=e.id
	part_name=key
	part_position=part.pos
	return true

func _wilt(e:Dictionary):
	for bud in e.buds:
		if bud.alive:c.fx.burst(bud.p+Y*.55,JADE,7)
		bud.alive=false

func _break(e:Dictionary,seconds:float,pose:String):
	interrupt(e,seconds)
	e.stagger_pose=seconds
	e.fall_pose=pose
	e.wait=seconds
	c.fx.burst(e.pos+Y,ASH,10)

func shore_drop(e:Dictionary)->Vector3:
	var closest:Vector3=e.home
	var cost:=INF
	for z in range(-3,4):
		for x in range(-3,4):
			var p:=ground(e.home+Vector3(x,0.,z))
			if not dry(p) or absf(p.y-e.home.y)>.45:continue
			var distance:=p.distance_squared_to(e.home)+.1*p.distance_squared_to(hero.global_position)
			if distance>=cost or not c.clear_line(e.home+Y*.67,p+Y*.65):continue
			if not dry(ground(p+X*.45)) or not dry(ground(p-X*.45)):continue
			cost=distance
			closest=p
	return closest

# Telegraphs revisit the same vertices throughout the wind-up. The floor's
# ground is static, but active water parcels and wave heights are live.
# Exact planar keys only. Never write presentation data into saved volumes.
const MAX_SAMPLES:=4096
var _elevations:Dictionary[Vector2,float]={}

func _surface(p:Vector3)->Vector3:
	var key:=Vector2(p.x,p.z)
	if _elevations.has(key):
		p.y=_elevations[key]
	else:
		p.y=world.ground(p)
		if _elevations.size()>=MAX_SAMPLES:_elevations.clear()
		_elevations[key]=p.y
	if water and water.covers_feet(p+Y*.02):p.y=water.calc_water_height(p)
	return p+Y*.105

func _line(a:Vector3,b:Vector3,half_width:float,color:Color):
	var n:=maxi(1,ceili(flat(b-a).length()/.56))
	var start:=_surface(a)
	for i in range(1,n+1):
		var end:=_surface(a.lerp(b,float(i)/n))
		c.fx.beam(start,end,half_width,color)
		start=end

func _trace(e:Dictionary,v:Dictionary,hit:bool):
	if e.rank!=2:return
	var p:Vector3=v.p
	var axis:Vector3=v.axis
	var side:=Y.cross(axis)
	var end:Vector3=p+axis*v.reach
	var frac:=clampf(1.-(v.at-e.age)/e.prepare,0.,1.)
	var tint:=ASH if hit else RED.lerp(ASH,.23+frac*.70)
	if v.has("tag"):tint=JADE if v.tag in ["repair","grow","seal"] else ASH
	var fill:=Color(RED if not hit and not v.has("tag") else tint,.16+.17*frac)
	if v.has("curve"):
		for k in 14:
			var x0:float=v.reach*k/14.
			var x1:float=v.reach*(k+1)/14.
			var a0:=p+axis*x0+side*Patterns.bend(v,x0)
			var b0:=p+axis*x1+side*Patterns.bend(v,x1)
			_line(a0,b0,v.span,fill)
			for signum in [-1.,1.]:
				_line(a0+side*v.span*signum,b0+side*v.span*signum,.052,tint)
		return
	if v.has("span"):
		_line(p,end,v.span,fill)
		var offset:Vector3=side*v.span
		_line(p-offset,end-offset,.053,tint)
		_line(p+offset,end+offset,.053,tint)
		_line(end-offset,end+offset,.054,tint)
		var front:=p.lerp(end,frac)
		_line(front-offset,front+offset,.044,ASH)
		return
	var pos:=_surface(p)
	var width:float=v.reach-v.inner
	var moon:bool=e.action_code in [2209,2211] or v.has("opening")
	# On the court the moon has a fixed, open aisle. Draw the two edges
	# and omit the safe geometry from the filled ring.
	if moon:
		var open:float=v.get("opening",1.2)
		var count:=96
		for i in count:
			var a:float=TAU*i/count
			var b:float=TAU*(i+1)/count
			var da:=axis.rotated(Y,a)
			var db:=axis.rotated(Y,b)
			var ra:=_inner_edge(v.inner,v.reach,a,open)
			var rb:=_inner_edge(v.inner,v.reach,b,open)
			if is_equal_approx(ra,v.reach) and is_equal_approx(rb,v.reach):continue
			c.fx.quad(pos+da*ra,pos+da*v.reach,pos+db*v.reach,pos+db*rb,Color(RED,.24+.24*frac))
			c.fx.beam(pos+da*v.reach,pos+db*v.reach,.064,tint)
			if minf(ra,rb)>.001:c.fx.beam(pos+da*ra,pos+db*rb,.058,tint)
			c.fx.beam(pos+da*lerpf(ra,v.reach,frac),pos+db*lerpf(rb,v.reach,frac),.055,ASH)
		for sign_dir in [-1.,1.]:
			var off:Vector3=side*open*sign_dir
			_line(p+off,end+off,.055,JADE)
		return
	var segments:=maxi(8,ceili(v.angle*v.reach*5.))
	var first:=axis.rotated(Y,-v.angle)
	var disk:bool=v.inner==0.
	var outer:=_surface(p+first*v.reach)
	var inner:=pos if disk else _surface(p+first*v.inner)
	var ring:=Color(ASH,.83)
	var stroke:=minf(.042,width*.2)
	if v.angle<PI-.001:c.fx.beam(inner,outer,.047,tint)
	for i in segments:
		var dir:=axis.rotated(Y,v.angle*(2.*(i+1)/segments-1.))
		var a:=_surface(p+dir*v.reach)
		var b:=pos if disk else _surface(p+dir*v.inner)
		c.fx.quad(inner,outer,a,b,fill)
		c.fx.beam(outer,a,.059,tint)
		if v.inner>0.:c.fx.beam(inner,b,.055,tint)
		if not hit:c.fx.beam(inner.lerp(outer,frac),b.lerp(a,frac),stroke,ring)
		inner=b
		outer=a
	if v.angle<PI-.001:c.fx.beam(inner,outer,.047,tint)

func _inner_edge(inner:float,outer:float,a:float,open:float)->float:
	if cos(a)<0.:return inner
	return clampf(open/maxf(absf(sin(a)),.001),inner,outer)

