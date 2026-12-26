extends Node3D
## Re-entrant fixed-step geometry. No timers or callbacks outside combat.tick.
const Book=preload("roster.gd")
const Motion=preload("res://data/movement.gd")
const U=Vector3.UP
const HOT=Color("ff7a26")
const GOLD=Color("ffdf76")
const RED=Color("f83d19c0")
const TELL=Color("ffd490b9")
const ASH=Color("967772ba")
const PINS=["plume_circle","plume_fork","plume_gem"]
const S=preload("hit_shapes.gd")
const Board=preload("footprint.gd")
const Hue=Board.Paint
var warnings:=Board.new()
var wing:=preload("wing_fx.gd").new()
var c
var d:Dictionary
var fx
var field:Dictionary
var falls:Array=[]
var dt:float
func hero()->Vector3:return c.player.global_position
func ground(q:Vector3)->Vector3:return c.rules.ground(q)
func flat(v:Vector3)->Vector3:return Vector3(v.x,0.,v.z)
func dist(a:Vector3,b:Vector3)->float:return flat(a-b).length()
func dry(q:Vector3)->bool:return c.rules.dry(q) and (not d.locked or c.rules.in_bounds(q,.43))
func sight(a:Vector3,b:Vector3)->bool:
	return absf(a.y-b.y)<1.82 and c.clear_line(a+U*.81,b+U*.81)
func evading()->bool:
	return Motion.evading(d.roll_cd,Motion.cooldown(d)) or c.state.get("art_invincible",false)
func hit(origin:Vector3,key:String,damage:float,push:=0.,low:=false,accent:=true)->bool:
	if damage<=0. or c._hero_safe or c.world.is_safe(origin) or not sight(origin,hero()):return false
	if low and hero().y>ground(hero()).y+.48:return false
	var face:=flat(hero()-origin).normalized()
	var before:float=d.hp
	c.hurt(damage,face,key)
	if d.hp>=before:return false
	if accent:c.accents.landed(300+int(Book.stats(key).get("id",0)),hero(),face)
	if not c.run.armored() and push!=0.:
		displace(face*push)
	return true

func displace(delta:Vector3):
	if c.run.armored() or evading():return
	var count:=maxi(1,ceili(delta.length()/.125))
	for j in count:
		var next:=ground(hero()+delta/count)
		if not dry(next) or absf(next.y-ground(hero()).y)>.32:break
		if not dry(ground(next+delta.normalized()*.48)):break
		if not c._displace(delta/count):break

func stride(e:Dictionary,dir:Vector3,meters:float)->bool:
	var count:=maxi(1,ceili(meters/.14))
	for j in count:
		if not c.rules.walk(e,dir*meters/count):return false
	e.moving=true
	e.stride=fposmod(e.stride+meters*.61,1.)
	return true

func lane(origin:Vector3,face:Vector3,size:Vector2)->bool:
	return S.contains(S.lane(size),origin,face,hero())

func swipe(e:Dictionary,aim:Vector3,size:Vector3,power:float,push:=0.)->bool:
	c.accents.fire_cut(e,aim,size)
	return strike_sector(e,aim,size,power,push)

func strike_sector(e:Dictionary,aim:Vector3,size:Vector3,power:float,push:=0.)->bool:
	return S.contains(S.sector(size),e.pos,aim,hero()) and hit(e.pos,e.kind,power,push,false,e.ember_id!=24 or size!=S.WING)

func elev(e:Dictionary)->Vector3:return e.pos+U*.42
func thrust(e:Dictionary,dir:Vector3,size:Vector2,power:float,push:=0.)->bool:
	c.accents.fire_thrust(e,dir,size)
	return lane(e.pos,dir,size) and hit(e.pos,e.kind,power,push)

func place_mark(e:Dictionary,q:Vector3,r:float,delay:float,damage:float,style:="mark"):
	var p:=ground(q)
	if not dry(p):return
	field.zones.append({"key":e.kind,"owner":e.id,"at":p,"r":r,"t":delay,"duration":delay,"damage":damage,"style":style})

func trail(e:Dictionary,p:Vector3):
	if not dry(p):return
	place_mark(e,p,.4,2.,3.,"fire")
	field.zones.back().dir=e.face

func projectile(e:Dictionary,dir:Vector3,size:Vector3,power:float,mark:="",low:=false):
	field.shots.append({"key":e.kind,"owner":e.id,"at":e.pos,"from":e.pos,"dir":dir,"left":size.x,"speed":size.z,"power":power,"width":size.y,"mark":mark,"low":low,"hit":false})

func wave(e:Dictionary,speed:float,power:float,gap:Vector3=Vector3.ZERO):
	field.waves.append({"at":e.pos,"key":e.kind,"owner":e.id,"r":.24,"speed":speed,"gap":gap,"power":power,"hit":false})

func clear_field():
	wing.reset()
	for k in ["shots","zones","waves","links","embers"]:field[k].clear()
	field.hits.clear()

# Projectiles and delayed areas outlive their cast. Use the original owner,
# including after a reload, without suppressing the actual fire, shots or waves.
func _boss_source(event:Dictionary)->bool:
	return d.enemies.get(event.owner,{}).get("rank",0)==2

func obstacles():
	for box in field.zones.duplicate():
		box.t-=dt
		var pos:Vector3=box.at
		var preview:=_boss_source(box)
		var kind:String=box.style
		var inside:bool=dist(hero(),pos)<box.r+S.MARK_PAD
		var r:float=box.r
		if kind=="fire":
			# Two angular flames over the hoof-shaped ground decal share the combat mesh.
			var axis:Vector3=box.get("dir",Vector3.BACK)
			var side:=axis.cross(U)
			var age:float=box.t
			var flicker:=sin(pos.x*3.7+pos.z*4.1+age*13.)
			var h:=minf(1.,age*4.)*(.48+.146*flicker)
			var center:=pos+U*.073
			if preview:warnings.draw_area(pos,axis,S.ring(r+S.MARK_PAD),Hue.FIRE,clampf(age*3.,0.,1.))
			fx.arc(center+U*.014,.276,.073,GOLD if age>.25 else ASH,axis,2.36)
			for v:Vector3 in [side,axis]:
				var crown:=center+U*h-axis*.167+side*flicker*.066
				fx.quad(center-v*.187,center+v*.164,crown+v*.047-U*.156,crown,Color("ff5512d8"))
				fx.quad(center-v*.135+U*.02,center+v*.12+U*.02,crown.lerp(center,.43),center-v*.075+U*.156,GOLD)
			if inside and field.burn<=0. and hit(pos,box.key,3.,0.,true):field.burn=.5
		elif kind=="cage":
			var dir:Vector3=box.gap
			var rim:=S.ring(r+S.CAGE_HALF,r-S.CAGE_HALF,-S.CAGE_COS)
			if preview:warnings.draw_area(pos,-dir,rim,Hue.CONTROL,1.)
			for j in range(1,6):
				var point:=pos+dir.rotated(U,j*TAU/6.)*r
				fx.arc(point+U*.53,.181,.16,GOLD)
				fx.arc(point+U*.28,.263,.22,HOT)
			if S.contains(rim,pos,-dir,hero()) and field.cage<=0. and hit(pos,box.key,9.):field.cage=1.
		elif kind=="safe":
			if preview:
				for safe in box.safe:warnings.draw_area(safe,S.AXIS,S.ring(S.SANCTUARY),Hue.SAFE,1.)
				fx.arc(pos+U*.064,7.8,.128,HOT)
			inside=not S.shelter(box.safe,hero())
		elif kind=="seal":
			inside=S.contains(S.square(r),pos,S.AXIS,hero())
			if preview:warnings.draw_area(pos,S.AXIS,S.square(r),Hue.DANGER,1.-box.t/5.85,pos)
		elif kind=="vortex":
			var angle:float=(3.-box.t)*.58*box.spin
			var q:=ground(pos+box.dir.rotated(U,angle)*(3.-box.t)*2.02)
			c.accents.fire_spiral(q,box.dir,3.-box.t,box.spin)
			if preview:warnings.draw_area(q,S.AXIS,S.ring(S.WHIRL_R),Hue.FIRE,1.)
			if not dry(q) or (dist(hero(),q)<S.WHIRL_R and hit(q,box.key,9.)):box.t=0.
		else:
			if preview:
				var level:float=1.-box.t/maxf(.001,box.get("duration",1.))
				warnings.draw_area(pos,S.AXIS,S.ring(r+S.MARK_PAD),Hue.FIRE,level,pos)
			if kind=="bomb":fx.arc(pos+U*.33,.285,.285,GOLD)
		if box.t>0.:continue
		field.zones.erase(box)
		if kind in ["fire","cage","vortex"]:continue
		fx.burst(pos+U*.147,HOT,16)
		c.accents.fire_zone(box,pos)
		if inside:hit(pos,box.key,box.damage)
		if kind=="bomb":
			for target in c.near:
				if target.dead or target.rank==2 or target.ember_id==26 or dist(target.pos,pos)>r or not sight(pos,target.pos):continue
				c._damage_enemy(target,12.,false,false,0,c.DamageKind.SECONDARY)

func missiles():
	for b in field.shots.duplicate():
		var delta:=minf(b.left,b.speed*dt)
		var q:=ground(b.at+b.dir*delta)
		var blocked:=not dry(q) or not sight(b.at,q)
		if not blocked:
			var seg:=Geometry3D.get_closest_point_to_segment(flat(hero()),flat(b.at),flat(q))
			if not b.hit and (seg-flat(hero())).length()<b.width+S.SHOT_PAD and field.hits.get(b.mark,0)<(2 if b.mark.begins_with("nova") else 1):
				if hit(b.at,b.key,b.power,0.,b.low):
					if b.mark!="":field.hits[b.mark]=field.hits.get(b.mark,0)+1
					b.hit=true
					if b.key=="infernal_succubus":d.enemies[b.owner].charm=1.5
			b.at=q
			b.left-=delta
			if not b.hit and _boss_source(b):warnings.draw_area(q,b.dir,S.ring(b.width+S.SHOT_PAD),Hue.LIGHT,1.)
			var x:=q+U*(.33 if b.low else .91)
			c.accents.fire_shot(b,x)
		if blocked or b.left<=.001 or (b.hit and b.key not in ["copper_ballista","arsenal_coffer"]):
			field.shots.erase(b)
			if b.key=="arsenal_coffer" and b.mark.begins_with("cast"):
				field.embers.append([b.at,b.from,b.owner])
	for b in field.embers:fx.arc(b[0]+U*.35,.184,.133,ivory())
	for ring in field.waves.duplicate():
		ring.r+=ring.speed*dt
		var has_gap:bool=ring.gap!=Vector3.ZERO
		c.accents.fire_ring(ring)
		if not ring.hit:
			var dir:Vector3=-ring.gap if has_gap else S.AXIS
			var rim:=S.ring(ring.r+S.WAVE_HALF,ring.r-S.WAVE_HALF,-S.WAVE_COS if has_gap else -1.)
			if _boss_source(ring):warnings.draw_area(ring.at,dir,rim,Hue.FIRE,1.)
			if S.contains(rim,ring.at,dir,hero()):ring.hit=hit(ring.at,ring.key,ring.power,0.,true)
		if ring.r>13.:field.waves.erase(ring)

func ivory()->Color:return Color("ffeece")
func chains():
	for link in field.links.duplicate():
		link.t-=dt
		var start:Vector3=link.a
		var end:Vector3=link.b
		var age:float=link.lifetime-link.t
		if link.get("slide",false):
			var step:Vector3=link.dir*minf(2.,age*2.1)
			start+=step
			end+=step
		if not sight(start,end):
			field.links.erase(link)
			continue
		var preview:=_boss_source(link)
		if age>=link.delay:
			fx.beam(start+U*.41,end+U*.41,.077,HOT)
			c.accents.tether(300+int(Book.stats(link.key).id),start,end,age)
		elif preview:fx.beam(start+U*.41,end+U*.41,.077,TELL)
		var near:=Geometry3D.get_closest_point_to_segment(flat(hero()),flat(start),flat(end))
		if preview and not link.hit:
			warnings.draw_area(start,flat(end-start).normalized(),S.strip(dist(start,end),S.CHAIN_R),Hue.CONTROL,age/maxf(.001,link.delay))
		if not link.hit and age>=link.delay and (near-flat(hero())).length()<S.CHAIN_R:
			link.hit=hit(ground(near),link.key,link.damage,0.,true)
		if link.t<=0.:field.links.erase(link)
