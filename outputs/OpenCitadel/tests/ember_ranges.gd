extends "res://tests/ember_city.gd"
## Probe the rendered parameters and *actual* HP changes in a mounted game.
## Place the attacker on the flat ring to isolate horizontal boundaries from
## walls, knockback, height and invulnerability. Test those separately below.
const Shape=preload("res://scripts/combat/ember/hit_shapes.gd")
const Style=preload("res://scripts/combat/ember/footprint.gd").Paint
const UP=Vector3.UP
var hub:Vector3
var f:=Vector3(3,0,4).normalized()
var side:=f.cross(UP)
var samples:=0
var attacker:Dictionary
var aim:Vector3
var traced:Array

func set_foot(pos:Vector3):
	app.player.global_position=pos
	d.pos=pos
	app.player.velocity=Vector3.ZERO
	d.hp=70.
	d.roll_cd=0.
	c.state.erase("reaction")
	c.state.knock=Vector3.ZERO
	c.state.art_invincible=false
	c._hero_safe=false

func setup_attack(id:int,n:int,offset:Vector3=Vector3.ZERO):
	attacker=d.enemies.ember_boss.duplicate(true)
	attacker.kind=Book.slug(id)
	attacker.ember_id=id
	attacker.pos=hub
	attacker.face=f
	aim=hub+offset
	set_foot(aim)
	kiln.clear_field()
	kiln.warnings.begin(c.world,aim)
	c.fx.begin()
	kiln.cast(attacker,n,f)
	var a:Dictionary=attacker.move_data
	a.age=a.wind*.73
	var saved=a.duplicate(true)
	kiln.telegraph(attacker,a)
	check(saved==a and attacker.pos==hub and d.hp==70.,"pure windup %d/%d"%[id,n])
	traced=kiln.warnings.records.duplicate(true)
	c.fx.end(1./60.)

func painted(pos:Vector3)->bool:
	for row in traced:
		var s:Vector4=row[2]
		if s.x==Shape.EXCEPT_SAFE:
			if kiln.dist(pos,row[0])<=s.y and not Shape.shelter(attacker.move_data.safe,pos):return true
		elif row[3]!=Style.SAFE and Shape.contains(s,row[0],row[1],pos):return true
	return false

func impact(delta:Vector3,inside:bool,reason:String):
	var at:=aim+delta
	set_foot(at)
	kiln.clear_field()
	c.fx.begin()
	var e:=attacker.duplicate(true)
	var a:Dictionary=e.move_data
	a.age=a.wind
	kiln.act(e,a)
	c.fx.end(1./60.)
	check(painted(at)==inside,reason+" paint "+str(delta))
	check((d.hp<70.)==inside,reason+" damage "+str(delta))
	samples+=1

func sweeps():
	setup_attack(18,1,f*1.8)
	check(traced.size()==1 and traced[0][2].x==Shape.BOX and traced[0][3]==Style.DANGER,"breach rectangle")
	for signum in [-1.,1.]:
		for pad in [-.02,.02]:
			impact(f*signum*(1.92+pad),pad<0.,"whale end")
			impact(side*signum*(1.34+pad),pad<0.,"whale side")
			impact(side*signum*(1.34+pad)+f*1.90,pad<0.,"whale corner")
	setup_attack(24,1)
	for r in [.98,1.02,2.,3.94,3.98]:
		for angle in [-100,-81,-79,0,79,81,100,180]:
			impact(f.rotated(UP,deg_to_rad(angle))*r,r>1. and r<3.96 and abs(angle)<80,"wing")
	setup_attack(19,1)
	for r in [1.48,1.52,3.94,3.98]:
		for dir in [side,-side,f,-f]:
			impact(dir*r,r>1.5 and r<3.96,"execution")
	setup_attack(17,1)
	check(traced.size()==2,"both strike and crack")
	for pad in [-.02,.02]:
		impact(f*1.51+side*(1.4+pad),pad<0.,"hammer")
		impact(f*4.+side*(.485+pad),pad<0.,"crack")
		impact(f*(5.12+pad),pad<0.,"crack end")
	setup_attack(4,2)
	check(traced.size()==2 and traced[0][3]==Style.FIRE,"twin flames")
	for angle in [.58,-.58]:
		var dir:=f.rotated(UP,angle)
		for pad in [-.02,.02]:
			impact(dir*2.5+dir.cross(UP)*(.465+pad),pad<0.,"side jets")
	impact(f*2.5,false,"between jets")
	setup_attack(24,9,3.*f)
	check(traced.size()==3 and traced[0][2].x==Shape.EXCEPT_SAFE and traced[1][3]==Style.SAFE,"two safe cut-outs")
	for i in 2:
		var center:Vector3=attacker.move_data.safe[i]
		var dir:Vector3=(center-hub).normalized()
		impact(center-aim,false,"shelter")
		impact(center-aim+dir*1.54,false,"shelter rim")
		impact(center-aim+dir*1.58,true,"outside shelter")
	impact(hub-aim,true,"between pads")

func projectiles():
	setup_attack(24,2,3.*f)
	check(traced.size()==5,"five feather corridors")
	for j in traced.size():
		var dir:Vector3=traced[j][1]
		check(is_equal_approx(traced[j][2].z,.416),"projectile sweep radius")
		for pad in [-.02,.02]:
			kiln.clear_field()
			var pos:Vector3=hub+dir*4.+dir.cross(UP)*(.416+pad)
			set_foot(pos)
			c.fx.begin()
			var a:Dictionary=attacker.move_data.duplicate(true)
			a.age=a.wind
			kiln.act(attacker,a)
			var b:Dictionary=kiln.field.shots[j]
			check(b.dir.is_equal_approx(dir),"feather direction")
			for frame in 64:kiln.missiles()
			check((d.hp<70.)==(pad<0.) and painted(pos)==(pad<0.),"feather hit "+str(j)+" "+str(pad))
			if pad>0.:
				check(absf(kiln.dist(b.at,hub)-traced[j][2].y)<.002 and not b.hit,"miss reaches advertised endpoint")
			else:
				check(b.hit and kiln.dist(b.at,hub)<4.2 and b not in kiln.field.shots,"impact consumes feather")
			samples+=1
			c.fx.end(1./60.)
	setup_attack(24,5,f*3.)
	check(traced.size()==1 and is_equal_approx(traced[0][2].z,1.14),"dive width")
	for pad in [-.02,.02]:
		kiln.clear_field()
		set_foot(hub+f*3.+side*(1.14+pad))
		var e:=attacker.duplicate(true)
		var a:Dictionary=e.move_data
		c.fx.begin()
		for j in 42:
			a.age=a.wind+j/60.
			kiln.act(e,a)
		check((d.hp<70.)==(pad<0.) and painted(app.player.position)==(pad<0.),"dive contact")
		check(absf(kiln.dist(hub,e.pos)-traced[0][2].y)<.003,"restricted dive path")
		samples+=1
		c.fx.end(1./60.)
		c.rules.place(attacker,hub)

	# The rear semicircle belongs to the launch point even after the first
	# movement step. It must not be lost between two physics snapshots.
	for pad in [-.02,.02]:
		kiln.clear_field()
		set_foot(hub-f*(1.14+pad))
		var e:=attacker.duplicate(true)
		var a:Dictionary=e.move_data
		a.age=a.wind
		c.fx.begin()
		kiln.act(e,a)
		check((d.hp<70.)==(pad<0.) and painted(app.player.position)==(pad<0.),"dive takeoff cap "+str(pad))
		samples+=1
		c.fx.end(1./60.)
		c.rules.place(attacker,hub)

func fields():
	setup_attack(21,4)
	for dir in [side,-side,f,-f]:
		for r in [2.44,2.48,2.92,2.96]:
			kiln.clear_field()
			kiln.field.cage=0.
			set_foot(hub+dir*r)
			var a:Dictionary=attacker.move_data.duplicate(true)
			a.age=a.wind
			c.fx.begin()
			kiln.act(attacker,a)
			kiln.obstacles()
			var inside:bool=dir!=side and r>2.46 and r<2.94
			check((d.hp<70.)==inside and painted(app.player.position)==inside,"cage and escape")
			samples+=1
			c.fx.end(1./60.)
	for kind in ["seal","mark","fire","chain","wave","gap","early_gap"]:
		for pad in [-.02,.02]:
			var offset:Vector3
			var expected:bool=pad<0.
			kiln.clear_field()
			kiln.warnings.begin(c.world,hub)
			c.fx.begin()
			kiln.field.burn=0.
			match kind:
				"seal":
					kiln.place_mark(attacker,hub,.8,0.,9.,kind)
					offset=Vector3(.79,0.,.8+pad)
				"fire","mark":
					kiln.place_mark(attacker,hub,.4,.01,9.,kind)
					offset=f*(.52+pad)
				"chain":
					kiln.link(attacker,hub+side*2.,hub-side*2.,0.,9.)
					offset=f*(.315+pad)
				_:
					kiln.wave(attacker,4.,9.,f)
					if kind!="early_gap":kiln.field.waves[0].r=2.-4./60.
					offset=side*(2.39+pad) if kind=="wave" else f.rotated(UP,acos(.927)-pad)*(.15 if kind=="early_gap" else 2.)
			set_foot(hub+offset)
			kiln.obstacles()
			kiln.chains()
			kiln.missiles()
			traced=kiln.warnings.records.duplicate(true)
			check((d.hp<70.)==expected and painted(app.player.position)==expected,kind+" rim "+str(pad))
			samples+=1
			c.fx.end(1./60.)
	kiln.clear_field()
	c.fx.begin()
	set_foot(hub+f+UP*.57)
	kiln.place_mark(attacker,hub+f,.4,1.,3.,"fire")
	kiln.obstacles()
	check(d.hp==70.,"jump clears low hazard")
	set_foot(hub+f)
	d.roll_cd=kiln.Motion.cooldown(d)-.16
	kiln.obstacles()
	check(d.hp==70.,"roll clears fire")
	set_foot(hub+f)
	kiln.obstacles()
	check(d.hp<70.,"landed inside fire")
	c.fx.end(1./60.)

func drawn_tread(at:Vector3)->bool:
	# Ground geometry is a list of independent rectangles. Shader shape tests
	# are covered separately. Check for an actual absence of vertices in cover.
	var vertices:PackedVector3Array=kiln.warnings.xyz
	for i in range(0,vertices.size(),4):
		var lo:=vertices[i]
		var hi:=vertices[i+2]
		if at.x>=lo.x and at.x<=hi.x and at.z>=lo.z and at.z<=hi.z:return true
	return false

func wall():
	# Exercise an actual layer-1 collider and projectiles, not a fake raycast.
	var blocker:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(4.,3.,.28)
	shape.shape=box
	blocker.add_child(shape)
	app.world.add_child(blocker)
	blocker.global_position=hub+f*2.+UP
	blocker.look_at(hub+UP)
	await physics_frame
	await physics_frame
	setup_attack(24,1,f*3.)
	check(drawn_tread(hub+f*1.4) and not drawn_tread(aim),"sweep clips a wall in the actual decal mesh")
	c.fx.begin()
	attacker.move_data.age=attacker.move_data.wind
	kiln.act(attacker,attacker.move_data)
	check(d.hp==70.,"no sweep through wall")
	c.fx.end(1./60.)
	setup_attack(12,1,f*3.)
	check(traced.size()==1 and traced[0][2].y<2. and traced[0][2].y>1.53,"wall shortens warning")
	var a:Dictionary=attacker.move_data
	a.age=a.wind
	c.fx.begin()
	kiln.act(attacker,a)
	var b:Dictionary=kiln.field.shots.front()
	for j in 54:kiln.missiles()
	check(d.hp==70. and not painted(aim) and kiln.field.shots.is_empty(),"wall blocks shot")
	check(absf(kiln.dist(b.at,hub)-traced[0][2].y)<.001,"same last unobstructed segment")
	c.fx.end(1./60.)
	blocker.queue_free()
	await physics_frame
	await physics_frame
	setup_attack(12,1,f*3.)
	check(traced.size()==1 and traced[0][2].y>6.,"next cast forgets wall")
	setup_attack(24,1,f*3.)
	check(drawn_tread(aim),"sweep recovers covered geometry")
	c.fx.begin()
	attacker.move_data.age=attacker.move_data.wind
	kiln.act(attacker,attacker.move_data)
	check(d.hp<70.,"same position vulnerable after wall is removed")
	c.fx.end(1./60.)

func verify():
	await boot()
	hub=d.layout.boss
	visit(hub+f*3.)
	await frames(3)
	check(d.locked and c.actors.has("ember_boss"),"live arena")
	kiln.warnings.trace=true
	sweeps()
	projectiles()
	fields()
	await wall()
	kiln.warnings.begin(c.world,hub)
	check(kiln.warnings.records.is_empty(),"no stale marks")
	await close_scene()
	print("Ember footprint HP samples=",samples," checks=",checks," failed=",failed)
	quit(int(failed>0))
