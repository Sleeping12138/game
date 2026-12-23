extends "res://tests/combat_test.gd"
## Run with --headless --fixed-fps 60 -s tests/forest_duels.gd.
## Independent level-one encounters on the fixture pad. Only supply movement,
## jump and ordinary attack input. The controller and combat own all hitboxes.
const Knight=preload("res://scripts/knight.gd")
const Book=preload("res://forest_skills/book.gd")
const Stats=preload("res://data/enemies.gd")
class Stick extends RefCounted:
	var input:=Vector3.ZERO
	var presses:={}
	func move()->Vector3: return input
	func running()->bool: return false

var stick:=Stick.new()
var jumps:=0
var observed:={}
var phases:={}
var art_frames:=0
var ranged:=false
var ghost_seen:=false

func prepare(kind:String)->Dictionary:
	await fixture()
	# Swap the fixture's bare capsule for the playable controller. This also
	# adds a real floor for its single jump, gravity and landing checks.
	hero.free()
	hero=Knight.new()
	arena.add_child(hero)
	c.player=hero
	c.rules.hero=hero
	hero.bind_combat(c.state)
	hero.outfit(d.gear)
	var platform:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	collider.shape.size=Vector3(100.,1.,100.)
	platform.add_child(collider)
	platform.position=-UP*.5
	arena.add_child(platform)
	var center:Vector3=map.boss_at if kind=="morgas" else Vector3(-8.,0.,-8.)
	hero.position=center-Z*(7.3 if ranged else 4.5)
	hero.face=Z
	d.face=Z
	d.pos=hero.position
	var enemy:Dictionary=c.spawn_enemy(kind,kind,center)
	await physics_frame
	await physics_frame
	return enemy

func _walk(e:Dictionary)->Vector3:
	var toward:=Combat.flat(e.pos-hero.position)
	var gap:=toward.length()
	var approach:=toward.normalized()
	var chase:=approach if gap>1.28 or hero.face.dot(approach)<.55 else Vector3.ZERO
	# On the second arena run, back out into open space at the third bell.
	# Keep the locked return lane clear and attack from its flank.
	if ranged and e.mode=="phase" and e.phase==3:
		var inward:=Combat.flat(map.boss_at-e.pos).normalized()
		if inward.is_zero_approx(): inward=X
		return (inward*5.7+toward).normalized()
	var a:Dictionary=c.rules.active(e)
	if a.is_empty(): return chase
	observed[a.id]=true
	var u:float=a.t-a.wind
	var lateral:=UP.cross(a.face)
	var offset:Vector3=hero.position-a.origin
	var cross_track:=offset.dot(lateral)
	if cross_track<0.: lateral=-lateral
	if a.id in [40,42,44,54]:
		var end:float=2.*a.beat+.18 if a.id==42 else .70 if a.id==40 else .18
		if u<end and a.face.dot(-approach)>-.16:
			return (lateral+approach*clampf(gap-.92,-.4,.74)).normalized()
	if a.id in [41,45,46,48,55] and u<a.flight+(.66 if a.id==46 else .48+a.flight if a.id==55 else 0.):
		if absf(cross_track)<1.48: return lateral
	if a.id==49 and u<.1: return approach
	if a.id in [16,28,35,47,50,56]:
		var until:float=gap/(8. if a.id==35 else 5.)-u
		if a.id==56 and until<0.: until+=1.12*clampf(ceilf(-until/1.12),1.,2.)
		if until>0. and until<.29 and hero.is_on_floor():
			stick.presses.jump=true
			jumps+=1
	elif a.id==36 and u<.35:
		if absf(cross_track)>1.08 and absf(cross_track)<3.65:
			return -lateral if absf(cross_track)<2.55 else lateral
	elif a.id in [1,4,20,27,29,51] and u<a.flight+.19:
		if Combat.flat(hero.position-a.point).length()<1.8: return lateral
	elif a.id in [3,7,11,12,13,17,19,22,30,34,38]:
		var until:float=a.flight+(.1 if a.id!=38 else 1.2+a.dist/8.)
		if u<until and absf(cross_track)<1.55: return lateral
	elif a.id==6 and u<.18:
		if gap<2.38: return -approach
		return Vector3.ZERO
	elif a.id in [5,8,9,10,14,15,21,23,24,33,37] and u<(1.28 if a.id==37 else .18):
		var front:Vector3=-a.face if a.id==23 else a.face
		if front.dot(-approach)>.06:
			var tangent:=UP.cross(-approach)
			# Circle toward the open side when a sweep pins the knight against the wall.
			if e.rank==2 and not c.world.in_arena(hero.position+tangent):
				tangent=-tangent
			return (tangent+approach*clampf(gap-1.,-.3,.8)).normalized()
	return chase

func duel(kind:String):
	var enemy:=await prepare(kind)
	var previous_frames:=art_frames
	var start_gear:Dictionary=d.gear.duplicate(true)
	var start_stats:Dictionary=d.base.duplicate()
	jumps=0
	observed.clear()
	phases.clear()
	for i in 60*100:
		if enemy.dead or d.hp<=0.: break
		stick.presses.clear()
		stick.input=_walk(enemy)
		var speed:float=r.stats().speed*(.75 if c.state.web>0. else 1.)
		hero.drive(DT,stick,speed,r.double_jump(),true)
		d.face=hero.face
		d.roll_cd=hero.roll_cooldown
		d.pos=hero.position
		sim(1,true)
		phases[enemy.phase]=true
		for f in c.forest_view.active.values():
			if f.vertices>0: art_frames+=1
			if f.id==38 and f.ghost and f.ghost.visible: ghost_seen=true
	var ordinary:bool=d.skills.is_empty() and d.ult==0. and d.gear==start_gear and d.gear.weapon.id=="rust" and d.base==start_stats and r.double_jump()
	var clear:bool=art_frames>previous_frames and enemy.dead and d.hp>0 and d.kills==1 and d.defeated.has(kind) and c.forest_view.active.is_empty()
	if kind=="morgas": clear=clear and d.boss_dead and not d.locked and phases.size()==3
	if ranged: clear=clear and observed.has(34) and observed.has(38) and ghost_seen
	check(ordinary and clear,"%s  hero_hp=%.1f  enemy_hp=%.1f  time=%.2f  jumps=%d  skills=%s"%[Stats.TYPES[kind].name,d.hp,enemy.hp,d.elapsed,jumps,observed.keys()])

func test():
	for kind in Book.MODELS.slice(1): await duel(kind)
	ranged=true
	ghost_seen=false
	await duel("morgas")
	print("FOREST DUELS checks=%d failed=%d art_frames=%d"%[checks,failures,art_frames])
	arena.free()
	quit(1 if failures else 0)
