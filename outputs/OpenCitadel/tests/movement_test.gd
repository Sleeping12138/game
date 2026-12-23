extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/movement_test.gd
## The test uses the normal game event path, with a private save folder.
const Main=preload("res://scripts/main.gd")
const Move=preload("res://data/movement.gd")
var app
var checks:=0
var failures:=0
var completed:=false

func _initialize():
	test.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if ok: print("PASS ",label)
	else:
		failures+=1
		printerr("FAIL ",label)

func key(code:Key,pressed:bool,echo:=false):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=pressed
	e.echo=echo
	root.push_input(e,true)

func tap(code:Key):
	key(code,true)
	key(code,false)

func frames(n:int):
	for i in n: await physics_frame

func finish_roll():
	# Include the first frame on which a fresh roll would be accepted.
	await frames(ceili(app.player.roll_cooldown*Engine.physics_ticks_per_second)+1)

func finger(id:int,point:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=point
	e.pressed=down
	root.push_input(e,true)

func drag(id:int,point:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=point
	root.push_input(e,true)

func center():
	app.clear_actions()
	app.player.position=Vector3.UP*.02
	app.player.velocity=Vector3.ZERO
	await frames(6)

func reload_jump():
	app.action("pause")
	app.start(0,true)
	app.back()

func default_jumps():
	check(app.run.double_jump() and app.run.d.passives.is_empty() and not app.run.d.gear.has("feet"),"new hero has a double jump without gear")
	key(KEY_K,true)
	await frames(12)
	key(KEY_K,true,true)
	await frames(4)
	key(KEY_K,false)
	check(app.player.jumps==1 and app.player.velocity.y>0. and app.player.velocity.y<4.,"first frame takeoff and held key use one jump")
	reload_jump()
	check(app.player.jumps==1,"save keeps first jump")
	tap(KEY_K)
	await frames(16)
	check(app.player.jumps==2 and app.player.position.y>2.5,"second press after resume launches again")
	reload_jump()
	var speed:float=app.player.velocity.y
	tap(KEY_K)
	await frames(1)
	check(app.player.jumps==2 and app.player.velocity.y<speed,"reload cannot grant a third jump")
	await frames(60)
	check(app.player.is_on_floor() and app.player.jumps==0,"landing resets jump count")
	reload_jump()
	tap(KEY_K)
	await frames(1)
	check(app.player.jumps==1 and app.player.velocity.y>0.,"jump immediately after grounded resume counts as first")
	await frames(55)

func play():
	var pad=app.pad
	pad.bind({"attack":KEY_L})
	check(pad.keys.attack==KEY_L and pad.keys.roll!=KEY_L,"pre-upgrade custom L is preserved")
	pad.bind({})
	check(pad.keys.roll==KEY_L and pad.keys.jump==KEY_K and pad.keys.ult==KEY_SPACE,"L / K / Space defaults")
	app.action("settings")
	await frames(4)
	var found:=false
	for pair in app.ui.actions:
		if pair[1]=="key/roll":
			found=app.ui.pick(pair[0].get_center())=="key/roll"
	check(found,"roll listed in bindings")
	app.action("key/roll")
	tap(KEY_K)
	check(app.conflict=="jump","reject duplicate K")
	tap(KEY_ESCAPE)
	app.action("key/roll")
	tap(KEY_R)
	var restored=Main.Run.new(app.save_folder)
	check(pad.key_title("roll")=="R" and restored.settings.keys.roll==KEY_R,"saved remap and prompt")
	app.action("defaults")
	check(pad.keys.roll==KEY_L,"restore L")
	app.back()
	app.start(354)
	await default_jumps()
	await frames(8)
	var p=app.player
	var start:Vector3=p.position
	key(KEY_W,true)
	await frames(5)
	key(KEY_W,true,true)
	key(KEY_W,true)
	await frames(7)
	var walk:=start.distance_to(p.position)
	check(not p.sprinting and absf(walk-1.)<.02,"hold + key echo remains at 5 m/s (12 frames %.3f m)"%walk)
	key(KEY_W,false)
	await center()
	for code in [KEY_W,KEY_A,KEY_S,KEY_D]:
		tap(code)
		await frames(7)
		start=p.position
		key(code,true)
		await frames(12)
		var dist:=start.distance_to(p.position)
		check(p.sprinting and absf(dist-1.6)<.02,"double %s runs at 8 m/s (12 frames %.3f m)"%[OS.get_keycode_string(code),dist])
		key(code,false)
		await frames(1)
		check(not p.sprinting and p.velocity.length()<.05,"release stops running")
		await center()
	tap(KEY_A)
	await frames(18)
	key(KEY_A,true)
	await frames(1)
	check(not p.sprinting,"late repeat stays walking")
	key(KEY_A,false)
	tap(KEY_W)
	key(KEY_D,true)
	await frames(1)
	check(not p.sprinting,"different direction does not start sprint")
	key(KEY_D,false)
	tap(KEY_W)
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	key(KEY_W,true)
	await frames(2)
	check(not p.sprinting,"pause clears tap memory")
	key(KEY_W,false)
	tap(KEY_D)
	key(KEY_D,true)
	key(KEY_W,true)
	start=p.position
	await frames(9)
	check(p.sprinting and absf(start.distance_to(p.position)-1.2)<.02,"diagonal sprint normalized")
	key(KEY_D,false)
	await frames(1)
	check(not p.sprinting and absf(p.velocity.length()-5.)<.02,"held second direction returns to walk")
	key(KEY_W,false)
	await center()
	pad.bind({"left":KEY_F,"roll":KEY_R})
	tap(KEY_F)
	key(KEY_F,true)
	await frames(6)
	check(p.sprinting and p.face.dot(-pad.view_axes.x)>.999,"rebound movement double tap")
	key(KEY_F,false)
	tap(KEY_L)
	await frames(1)
	check(p.roll_cooldown==0.,"old key inactive after remap")
	start=p.position
	tap(KEY_R)
	await frames(12)
	check(Move.evading(app.run.d.roll_cd,p.roll_period) and p.position.distance_to(start)>1.,"stationary remapped roll uses last facing")
	check(p.rig.basis.y.y<-.3 and p.body.basis.y.y>.99,"visual somersault, upright capsule")
	var stored=app.run.d.roll_cd
	tap(KEY_ESCAPE)
	await frames(20)
	check(p.roll_cooldown==stored and not pad.running(),"pause freezes roll and clears held inputs")
	app.action("home")
	await frames(2)
	app.action("continue")
	p=app.player
	check(app.page()=="pause" and is_equal_approx(p.roll_cooldown,stored) and p.rig.basis.y.y<-.3,"save, reload and restore exact roll progress")
	app.back()
	pad.bind({})
	await frames(25)
	check(p.position.distance_to(start-pad.view_axes.x*Move.DISTANCE)<.035 and p.rig.transform.is_equal_approx(Transform3D.IDENTITY),"resume lands at 3.8 m without repeated displacement")
	var recovery:float=app.run.d.roll_cd
	tap(KEY_L)
	await frames(4)
	check(recovery>0. and is_equal_approx(app.run.d.roll_cd,recovery-4./Engine.physics_ticks_per_second),"recovery blocks second roll")
	await finish_roll()
	await center()
	tap(KEY_K)
	await frames(4)
	tap(KEY_L)
	await frames(8)
	check(p.position.y>1. and p.roll_cooldown==0.,"no midair roll")
	await frames(46)
	check(p.is_on_floor(),"jump lands")
	tap(KEY_J)
	await frames(2)
	check(app.combat.swing>0.,"J initiates attack")
	var d=app.run.d
	d.energy=100
	d.skills=[{"id":"wave","level":1,"cd":0.}]
	key(KEY_D,true)
	key(KEY_L,true)
	key(KEY_D,false)
	key(KEY_A,true)
	tap(KEY_SPACE)
	tap(KEY_K)
	tap(KEY_U)
	await frames(13)
	check(p.face.dot(pad.view_axes.x)>.999 and p.position.dot(pad.view_axes.x)>1. and p.is_on_floor(),"lock roll direction from press even on immediate turn")
	check(d.energy==100 and d.skills[0].cd==0. and d.ult==0. and app.combat.swing<0.,"roll cancels swing and blocks skill, jump and ultimate")
	key(KEY_A,false)
	await frames(23)
	tap(KEY_J)
	await frames(2)
	check(app.combat.state.next>0. and app.combat.swing<0.,"cancel does not reset attack interval or resume old hits")
	await finish_roll()
	check(p.roll_cooldown==0.,"holding L cannot loop rolls")
	key(KEY_L,false)
	await center()
	var wall:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(.15,3,4)
	col.shape=box
	wall.add_child(col)
	# Set the test wall perpendicular to W+D in the current view.
	var roll_dir:Vector3=(pad.view_axes.x-pad.view_axes.z).normalized()
	wall.basis=Basis(-roll_dir,Vector3.UP,Vector3.UP.cross(roll_dir))
	wall.position=roll_dir*1.5+Vector3.UP
	app.arena.add_child(wall)
	await frames(2)
	key(KEY_D,true)
	key(KEY_W,true)
	tap(KEY_L)
	key(KEY_D,false)
	key(KEY_W,false)
	await frames(36)
	var travel:Vector3=wall.basis.inverse()*p.position
	check(travel.x < -1. and travel.x > -1.14 and absf(travel.z)<.02,"capsule stops against a thin solid wall (%s)"%travel)
	wall.free()
	await finish_roll()
	await center()
	pad.mobile=true
	app.ui.queue_redraw()
	await frames(6)
	var origin:=Vector2(124,522)
	finger(1,origin,true)
	drag(1,origin+Vector2.UP*80.)
	drag(1,origin)
	await frames(5)
	drag(1,origin+Vector2.UP*80.)
	await frames(4)
	check(p.sprinting and p.face.dot(-pad.view_axes.z)>.99,"touch joystick double push")
	var point:=Vector2.ZERO
	for pair in app.ui.actions:
		if pair[1]=="roll": point=pair[0].get_center()
	check(point!=Vector2.ZERO and app.ui.pick(point)=="roll","touch roll control hittable")
	finger(2,point,true)
	finger(2,point,false)
	await frames(11)
	check(p.roll_cooldown>.6 and not p.sprinting and Move.evading(d.roll_cd,p.roll_period),"second finger rolls while stick held")
	await frames(24)
	check(p.sprinting and absf(p.velocity.length()-8.)<.02,"held movement resumes after roll")
	finger(1,origin,false)
	await frames(2)
	check(not p.sprinting and pad.fingers.is_empty(),"touch release stops sprint")
	await finish_roll()
	pad.mobile=false
	tap(KEY_SPACE)
	await frames(8)
	check(d.energy==0 and d.ult>4.99 and app.combat.arts.id==16,"Space still triggers ultimate after landing")
	tap(KEY_L)
	await frames(12)
	check(p.body.scale.is_equal_approx(Vector3.ONE) and not Move.evading(d.roll_cd,p.roll_period) and app.combat.arts.id==16,"storm locks roll and retains normal scale")
	var before=d.hp
	p.position.y=-6.
	await frames(1)
	check(before-d.hp==app.world.FALL_DAMAGE and p.position.y>=0.,"fall rescue and damage still apply")
	completed=true

func test():
	app=Main.new()
	app.test_mode=true
	app.save_folder="user://motion_test_"+str(Time.get_ticks_usec())
	root.add_child(app)
	await physics_frame
	await play()
	check(completed,"reached end")
	app.set_physics_process(false)
	app.sound.stop_all()
	# The audio mixer runs on wall time even when tests use --fixed-fps.
	var drain:=Time.get_ticks_msec()+320
	await create_timer(.32,true,false,true).timeout
	while Time.get_ticks_msec()<drain:await process_frame
	app.free()
	await process_frame
	print("movement checks=",checks," failures=",failures)
	quit(int(failures>0))
