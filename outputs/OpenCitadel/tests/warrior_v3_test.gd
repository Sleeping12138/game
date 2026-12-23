extends "res://tests/movement_test.gd"
## Actual input, scene, run stats, forest enemies, terrain, pause and serialization.
## Uses the inherited test-only save folder. No player profile is accessed.
var p
var c
var d
var s
var foe
var strike_hp:float
var loadout:float
var pictures:=OS.get_environment("FIELD_V3_SHOTS")
const MAX_HP=900.
func connect_game():
	p=app.player
	c=app.combat
	d=app.run.d
	s=c.state.v3
	foe=d.enemies.get("v3_qa")
func target(kind="goblin_guard",at:=Vector3(0,0,1.58)):
	if d.enemies.has("v3_qa"):
		c._retire("v3_qa")
		d.enemies.erase("v3_qa")
	foe=c.spawn_enemy("v3_qa",kind,at)
	foe.max_hp=MAX_HP
	foe.hp=MAX_HP
	# Disable decision making while calibrating hits. Body, armor and
	# other reactions, including launch and gravity, are still simulated.
	foe.wait=70.
	strike_hp=MAX_HP
func reset():
	c.warrior.cancel()
	app.pad.clear()
	app.stop=0.
	p.position=Vector3.UP*.02
	p.face=Vector3.BACK
	p.velocity=Vector3.ZERO
	d.face=p.face
	if d.enemies.has("v3_qa"):
		c._retire("v3_qa")
		d.enemies.erase("v3_qa")
	await frames(8)
func capture(tag:String):
	if pictures.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.force_draw(false,1./60.)
	root.get_texture().get_image().save_png(pictures.path_join(tag+".png"))
func check_damage(mult:float,tag:String):
	var hit:float=strike_hp-foe.hp
	check(absf(hit-loadout*mult)<.01,tag+" damage %.4f / %.4f"%[hit,loadout*mult])
	strike_hp=foe.hp
func combo_timing():
	# Same starter gear, target, tap window and 60 Hz clock as the approved preview.
	await reset()
	p.face=Vector3.BACK.rotated(Vector3.UP,.46)
	target("goblin_guard",p.face*1.58)
	foe.face=-p.face
	var queued:=0
	var damage_frames:=[]
	var last_hp:float=foe.hp
	var end_tick:=0
	var rates:=[]
	tap(KEY_J)
	for tick in range(1,130):
		await physics_frame
		if not s.action:
			end_tick=tick
			break
		if s.action>rates.size():rates.append(s.speed)
		if foe.hp<last_hp:
			damage_frames.append(tick)
			last_hp=foe.hp
		if s.action<=3 and s.phase>=.58 and queued!=s.action:
			queued=s.action
			tap(KEY_J)
	check(rates==[1.3,1.3,1.3,1.3],"normal attacks use 130% speed exactly once")
	check(damage_frames==[9,27,46,66],"four hit frames including hit stop %s"%[damage_frames])
	check(end_tick==95,"chain finishes on tick %d / 95"%end_tick)

func combo():
	await reset()
	target()
	loadout=app.run.stats().atk*100./106.
	var seq=[]
	var queued:=-1
	var saved:=false
	var jumped:=false
	var angle:=0.
	var peak:=0.
	var backhand:=0.
	var pics:={}
	tap(KEY_J)
	for i in 240:
		await physics_frame
		if s.action and (seq.is_empty() or seq.back()!=s.action):seq.append(s.action)
		if s.action in [1,2,3,4] and s.phase>(.49 if s.action!=4 else .22) and not pics.has(s.action):
			pics[s.action]=true
			capture("strike"+str(s.action))
		if s.action==2 and s.phase>.26 and s.phase<.7:
			var b:Skeleton3D=p.avatar.bones
			var arm=b.get_bone_global_pose(b.find_bone("UpperArm.R")).origin
			var elbow=b.get_bone_global_pose(b.find_bone("Forearm.R")).origin
			var fore=(b.get_bone_global_pose(b.find_bone("Hand.R")).origin-elbow).normalized()
			var axis=b.get_bone_global_pose(b.find_bone("Weapon.R")).basis.y
			backhand=maxf(backhand,rad_to_deg((arm-elbow).slide(fore).angle_to(axis.slide(fore))))
		if s.action in [1,2,3] and s.phase>=.58 and s.serial!=queued:
			queued=s.serial
			check_damage(1.,"tap "+str(s.action))
			tap(KEY_J)
			tap(KEY_J)
		if s.action==4 and s.chase>0. and not saved and app.stop<=0.:
			check_damage(1.,"launcher")
			saved=true
			var instance=s.serial
			var height=foe.lift
			app.action("pause")
			app.start(0,true)
			connect_game()
			if not pictures.is_empty():app.set_zoom(.55)
			check(s.serial==instance and s.chase>0. and foe.has("v3_air") and is_equal_approx(foe.lift,height) and c.state.hit.has(foe.id),"restore launched foe, window and hit list")
			app.back()
		if s.chase>0. and s.chase<.27 and not jumped:
			jumped=true
			tap(KEY_K)
		elif jumped and not p.is_on_floor() and s.action==0 and not s.used:tap(KEY_J)
		if s.action==6:
			angle=maxf(angle,s.angle)
			if not pics.has(6) and s.angle>TAU:
				capture("wheel")
				pics[6]=true
		peak=maxf(peak,foe.lift)
		if jumped and p.is_on_floor() and not s.action and not foe.has("v3_air"):break
	print("ACTUAL COMBO ",seq," enemy peak ",peak," wrist ",backhand," turns ",angle/TAU)
	check(seq==[1,2,3,4,6] and saved and peak>1.3,"four hit chain into one air attack")
	check(backhand>0. and backhand<60.,"right hand V006 projection")
	check(angle/TAU>2.98 and p.is_on_floor() and foe.lift<.01,"air chase and landing")
	check_damage(1.,"all wheel rotations")
	check(d.mp==d.base.mp,"no mana used")
	await frames(18)
func charge_checks():
	for ticks in [21,56,112]:
		await reset()
		target()
		key(KEY_J,true)
		await frames(ticks)
		check(s.charging and s.action==0 and foe.hp==MAX_HP,"hold no damage "+str(ticks))
		var mult=lerpf(1.4,2.2,clampf((ticks/60.-.35)/1.15,0.,1.))
		if ticks==112:
			check(is_equal_approx(s.ratio,1.),"full charge waits")
			capture("charge")
		key(KEY_J,false)
		await frames(2)
		check(s.action==5,"release heavy only")
		check(is_equal_approx(s.speed,1.) and is_equal_approx(c.state.period,.76),"heavy timing unchanged")
		await frames(27)
		if ticks==112:capture("heavy")
		await frames(42)
		check_damage(mult,"heavy "+str(ticks))
	await reset()
	target()
	app.pad.touch(8,"attack",Vector2(1174,610))
	await frames(40)
	var e=InputEventScreenTouch.new()
	e.index=8
	e.position=Vector2(1174,610)
	e.canceled=true
	root.push_input(e,true)
	await frames(54)
	check(not s.action and not s.charging and foe.hp==MAX_HP,"cancelled finger has no attack")
	key(KEY_J,true)
	await frames(34)
	app.push("pause")
	app.back()
	key(KEY_J,false)
	await frames(40)
	check(foe.hp==MAX_HP and not s.action and not s.charging,"no delayed heavy on pause")
func contact_checks():
	await reset()
	target()
	var bystander=c.spawn_enemy("v3_side","goblin_guard",Vector3(.78,0.,1.14))
	bystander.wait=9.
	tap(KEY_J)
	await frames(32)
	check_damage(1.,"one hit per target")
	check(is_equal_approx(bystander.max_hp-bystander.hp,loadout),"independent second target")
	c._retire(bystander.id)
	d.enemies.erase(bystander.id)
	await frames(58)
	check(s.combo==0,"combo times out")
	await reset()
	target("goblin_guard",Vector3(0,0,-1.3))
	tap(KEY_J)
	await frames(37)
	check(foe.hp==MAX_HP,"no rear auto-target")
	await reset()
	target()
	var barrier=StaticBody3D.new()
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(3.,3.,.16)
	barrier.add_child(col)
	app.arena.add_child(barrier)
	barrier.position=Vector3(0,1.4,.86)
	await frames(3)
	key(KEY_J,true)
	await frames(94)
	key(KEY_J,false)
	await frames(57)
	check(foe.hp==MAX_HP,"wall blocks edge and shockwave")
	barrier.free()
	await reset()
	target("stone_giant")
	check(not c.rules.launch_enemy(foe,1.82,p.face) and not foe.has("v3_air"),"stone giant cannot be launched")
	await reset()
	target()
	tap(KEY_J)
	await frames(15)
	var hp=foe.hp
	app.action("pause")
	app.start(0,true)
	connect_game()
	app.back()
	await frames(46)
	check(hp<MAX_HP and is_equal_approx(foe.hp,hp),"save mid-swing does not re-hit")
	await reset()
	var previous=s.serial
	for i in 300:
		if not s.action and s.serial==previous:tap(KEY_J)
		if s.serial>=previous+8:break
		if s.phase>.56 and not c.warrior.buffered:tap(KEY_J)
		await physics_frame
	check(s.serial==previous+8 and s.action==4,"12341234 buffered cycle")
	await frames(45)

func movement():
	await reset()
	tap(KEY_K)
	await frames(14)
	tap(KEY_K)
	await frames(2)
	tap(KEY_J)
	await frames(5)
	check(p.jumps==2 and s.action==6 and s.turns==4 and p.flip_age<0.,"double jump -> four turns replaces flip")
	check(is_equal_approx(s.speed,1.) and is_equal_approx(c.warrior.spec.speed,1.),"wheel speed unchanged")
	var serial=s.serial
	var angle=0.
	var resumed=false
	for i in 85:
		await physics_frame
		if s.angle>TAU and not resumed:
			var old:float=s.angle
			app.action("pause")
			app.start(0,true)
			connect_game()
			check(is_equal_approx(old,s.angle) and s.used and s.turns==4,"wheel resume")
			app.back()
			resumed=true
			tap(KEY_J)
		angle=maxf(angle,s.angle)
	check(resumed and angle/TAU>3.99 and s.serial==serial and p.is_on_floor() and not s.used and p.rig.transform.is_equal_approx(Transform3D.IDENTITY),"one aerial attack, reset on ground")
	await reset()
	tap(KEY_J)
	await frames(6)
	tap(KEY_L)
	await frames(4)
	check(s.action==0 and p.roll_cooldown>0. and c.state.next>0.,"roll interrupts committed attack")
	await finish_roll()
	await reset()
	tap(KEY_J)
	await frames(12)
	c.hurt(4.,Vector3.ZERO,"qa",true)
	await frames(1)
	check(not s.action and s.clip.is_empty() and not s.combo,"knockdown reset")
func play():
	app.start(354)
	connect_game()
	if not pictures.is_empty():app.set_zoom(.55)
	await frames(6)
	d.base.crit=0.
	check(c.warrior!=null and p.avatar.last_blade=="rust" and not app.world.is_safe(p.position),"field warrior and starter sword")
	await combo_timing()
	await combo()
	await charge_checks()
	await contact_checks()
	await movement()
	completed=true

