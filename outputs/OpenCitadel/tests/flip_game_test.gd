extends "res://tests/water_controls_test.gd"
## Godot --headless --fixed-fps 60 -s tests/flip_game_test.gd
## Inherited test() owns the isolated save slot, normal input path and shutdown.
## Inspect posed joints in world space, independent of whether the action lives
## on the visual root or the armature. Movement and immunity have separate clocks.
const Hit = preload("res://data/hit_reaction.gd")
const STEP := 1./60.
const UP := Vector3.UP

func joint(label:String)->Vector3:
	var bones:Skeleton3D=app.player.avatar.bones
	return bones.to_global(bones.get_bone_global_pose(bones.find_bone(label)).origin)

func torso()->Vector3:
	return (joint("Head")-joint("Hips")).normalized()

func hidden()->bool:
	var p=app.player
	return p.flip_age<0. and (not p.flip_fx or not p.flip_fx.visible)

func active()->bool:
	var p=app.player
	return p.flip_age>=0. and p.flip_fx and p.flip_fx.visible and p.flip_fx.vertices>0

func stroke(touch:bool):
	jump_input(touch,true)
	jump_input(touch,false)

func first_press():
	var p=app.player
	var at:Vector3=p.position
	key(KEY_K,true)
	await frames(9)
	key(KEY_K,true,true)
	await frames(7)
	key(KEY_K,false)
	check(p.jumps==1 and p.velocity.y>0. and p.velocity.y<4. and p.position.y>at.y+1.35,"held K and key echo only jump once")
	check(hidden() and torso().y>.65,"first jump stays upright without burst")
	# Exercise a controller without its second jump permission, before combat
	# requests the next step. This calls the same movement method as drive().
	var speed:float=p.velocity.y
	p.move_step(STEP,Vector3.ZERO,true,5.,false)
	check(p.jumps==1 and p.velocity.y<speed and hidden(),"rejected second jump does not trigger visual action")
	await frames(43)
	check(p.is_on_floor() and p.jumps==0 and hidden(),"ordinary landing has no residual effect")

func spin_and_resume():
	var p=app.player
	tap(KEY_K)
	await frames(14)
	var anchor:Vector3=p.position
	tap(KEY_K)
	await frames(1)
	check(p.jumps==2 and is_equal_approx(p.velocity.y,8.) and active(),"second K launches the flip once")
	check(p.flip_age<=STEP+.00001 and p.flip_origin.is_equal_approx(anchor),"burst anchored at takeoff")
	var launch:float=p.flip_age
	var facing:Vector3=p.face
	var initial:=torso()
	var previous:=atan2(initial.dot(facing),initial.y)
	var turn:=0.
	var front:=0.
	var back_dot:=0.
	var lowest:=1.
	var apex:=0.
	var stable:=true
	var held:=true
	var travelled:=true
	var replayed:=false
	var capsule:CollisionShape3D=p.find_children("*","CollisionShape3D",false,false)[0]
	var old_shape:Transform3D=capsule.transform
	for i in range(1,35):
		if i==4:
			tap(KEY_K)
			tap(KEY_L)
		if i==14:
			var age:float=p.flip_age
			var feet:Vector3=p.position
			var head:=joint("Head")
			var sword:=joint("Weapon.R")
			var speed:Vector3=p.velocity
			tap(KEY_ESCAPE)
			await frames(7)
			check(app.page()=="pause" and p.flip_age==age and head.is_equal_approx(joint("Head")) and active(),"pause freezes the turn and burst")
			app.action("home")
			app.action("continue")
			p=app.player
			capsule=p.find_children("*","CollisionShape3D",false,false)[0]
			check(app.page()=="pause" and p.jumps==2 and is_equal_approx(age,p.flip_age) and p.flip_origin.is_equal_approx(anchor) and active(),"resume keeps air jump, VFX origin and progress")
			print("Reload delta feet=",feet.distance_to(p.position)," velocity=",speed.distance_to(p.velocity)," head=",head.distance_to(joint("Head"))," sword=",sword.distance_to(joint("Weapon.R")))
			check(feet.is_equal_approx(p.position) and speed.is_equal_approx(p.velocity) and head.distance_to(joint("Head"))<.04 and sword.distance_to(joint("Weapon.R"))<.05,"resume reconstructs inverted body and weapon")
			app.back()
			tap(KEY_K)
			replayed=true
		await frames(1)
		var dir:=torso()
		var angle:=atan2(dir.dot(facing),dir.y)
		turn+=wrapf(angle-previous,-PI,PI)
		previous=angle
		if i<14: front=maxf(front,dir.dot(facing))
		if i>14: back_dot=minf(back_dot,dir.dot(facing))
		lowest=minf(lowest,dir.y)
		apex=maxf(apex,p.position.y-anchor.y)
		stable=stable and p.global_basis.y.dot(UP)>.999 and capsule.transform.is_equal_approx(old_shape) and capsule.global_basis.y.dot(UP)>.999
		held=held and joint("Weapon.R").distance_to(p.weapon.global_position)<.01 and p.weapon.visible
		travelled=travelled and p.jumps==2 and absf(p.velocity.y-(8.-20.*i*STEP))<.003 and p.roll_cooldown==0. and absf(p.flip_age-launch-i*STEP)<.001 and p.flip_origin.is_equal_approx(anchor)
	print("Flip orientation degrees=",rad_to_deg(turn)," front=",front," vertical=",lowest," back=",back_dot," height=",apex)
	check(replayed and travelled and absf(apex-1.6667)<.02,"third jump and airborne L have no effect, trajectory unchanged after resume")
	check(absf(turn-TAU)<.32 and front>.4 and lowest<-.5 and back_dot<-.4 and torso().y>.65,"head travels forward, below hips, backward and upright")
	check(stable and held,"capsule stays upright and sword stays on Weapon.R")
	await frames(11)
	check(p.position.y>anchor.y and hidden(),"aerial effects expire before ordinary landing")
	await frames(23)
	check(p.is_on_floor() and p.jumps==0 and hidden() and torso().y>.65,"double-jump landing fully resets")

func compare_resume(label:String):
	var points:={}
	for name in ["Head","Weapon.R","Hips","Foot.R","Foot.L","Hand.L"]:
		points[name]=joint(name)
	var age:float=app.player.flip_age
	var origin:Vector3=app.player.flip_origin
	app.action("pause")
	app.start(0,true)
	var error:=0.
	for name in points:
		error=maxf(error,joint(name).distance_to(points[name]))
	print("Flip ",label," reloaded at ",age," s, worst joint error ",error," m")
	check(app.page()=="pause" and active() and is_equal_approx(age,app.player.flip_age) and origin.is_equal_approx(app.player.flip_origin),label+" restores burst clock and anchor")
	check(error<.02,label+" restores mixed idle, jump and stride pose")
	app.back()

func edge_reloads():
	# Trigger a very early double jump while blending into a sprint.
	tap(KEY_D)
	key(KEY_D,true)
	tap(KEY_K)
	await frames(2)
	tap(KEY_K)
	await frames(1)
	key(KEY_D,false)
	check(active() and app.player.flip_age<.025 and app.player.jumps==2,"rapid second impulse while running")
	compare_resume("launch")
	await frames(33)
	check(active() and app.player.flip_age>.51 and torso().y>.65,"leaves persist after torso returns upright")
	compare_resume("tail")
	await frames(25)
	check(hidden() and app.player.is_on_floor() and app.player.jumps==0,"tail resume ends without a second launch")
	await center()

func early_landing():
	# Force contact early without changing the jump or animation clocks.
	var p=app.player
	tap(KEY_K)
	await frames(10)
	tap(KEY_K)
	key(KEY_A,true)
	await frames(10)
	key(KEY_A,false)
	check(active() and p.position.distance_to(p.flip_origin)>.7 and p.flip_fx.global_position.distance_to(p.flip_origin)<.01,"burst remains fixed while the warrior moves away")
	p.position.y=app.world.ground(p.position)+.015
	p.velocity=Vector3.DOWN*2.
	await frames(3)
	check(p.is_on_floor() and p.jumps==0 and hidden() and torso().y>.65,"early contact resets flip and effects immediately")
	await center()

func ground_roll():
	var p=app.player
	tap(KEY_L)
	await frames(12)
	check(Move.evading(p.roll_cooldown,p.roll_period) and p.rig.basis.y.y<-.3 and hidden(),"ground roll still grants its normal evasion without air burst")
	tap(KEY_K)
	await frames(2)
	check(p.jumps==0 and p.is_on_floor() and hidden(),"ground roll cannot spawn a jump")
	await finish_roll()
	await center()

func touch_and_water():
	var p=app.player
	app.pad.mobile=true
	app.ui.queue_redraw()
	await place(BRIDGE)
	jump_button=button_target("jump")
	check(not jump_button.is_zero_approx() and app.ui.pick(jump_button)=="jump","touch jump button visible on bridge")
	stroke(true)
	await frames(9)
	check(p.jumps==1 and hidden(),"touch first jump")
	var anchor:Vector3=p.position
	stroke(true)
	await frames(5)
	check(p.jumps==2 and active() and p.flip_origin.is_equal_approx(anchor),"touch second jump launches burst")
	var age:float=p.flip_age
	var velocity:float=p.velocity.y
	stroke(true)
	await frames(2)
	check(p.jumps==2 and p.flip_age>age and p.velocity.y<velocity,"touch third jump rejected")
	# Enter the river while the burst is still alive, before touching the bed.
	p.position=RIVER
	p.position.y=p.swim.water.level_at(RIVER)-.12
	p.velocity=Vector3.DOWN
	await frames(3)
	check(p.in_water() and p.swim.in_water and hidden(),"water entry clears airborne effect")
	await place(RIVER)
	check(button_target("jump").is_zero_approx(),"submerged jump button hidden")
	for touch in [true,false]:
		stroke(touch)
		await frames(4)
		check(p.in_water() and p.jumps==0 and hidden(),"water rejects jump, touch="+str(touch))
	app.pad.mobile=false
	await place(Vector3.ZERO)

func air_combat():
	var p=app.player
	tap(KEY_K)
	await frames(10)
	tap(KEY_K)
	await frames(6)
	check(active() and not Move.evading(app.run.d.roll_cd,p.roll_period),"air flip grants no roll immunity")
	tap(KEY_J)
	await frames(3)
	check(app.combat.swing>0. and p.jumps==2 and p.velocity.y>0. and p.weapon.visible,"J attacks while rising")
	var hp:float=app.run.d.hp
	app.combat.hurt(6.,Vector3.ZERO,"contact",true)
	await frames(8)
	check(app.run.d.hp<hp and Hit.locked(app.combat.state) and app.combat.swing<0.,"airborne knockdown overrides attack")
	check(hidden(),"knockdown clears burst and rotation")
	await frames(119)
	check(p.is_on_floor() and p.jumps==0 and not Hit.locked(app.combat.state) and torso().y>.65 and hidden(),"recovered on ground with no stale rotation")

func blade_sweep():
	# As in warrior_motion_test.gd, compare the starter sword's tip against
	# the actual combat arc. Exercise all attack phases at each turn sample.
	var knight=Main.Hero.new()
	app.arena.add_child(knight)
	var hero=knight.avatar
	var flip=knight.flip_motion
	hero.lift=1.
	var error:=0.
	var forward:=true
	for n in 31:
		var last:=-INF
		var t:=STEP*n
		for i in 25:
			flip.clear_pose()
			var f:=i/24.
			var k:=lerpf(hero.HIT.SWING_BEGIN,hero.HIT.SWING_END,f)
			hero.animate(0.,false,true,8.-20.*t,k,0.)
			flip.sample(t,k)
			var grip:Transform3D=hero.bones.get_bone_global_pose(hero.index["Weapon.R"])
			var tip:=grip.origin+grip.basis.y*1.11
			var angle:=atan2(tip.x,tip.z)
			forward=forward and tip.z>.45 and angle>last
			error=maxf(error,absf(lerpf(-.88,.88,f)-angle))
			last=angle
	knight.free()
	print("Flip 775 sword samples, max angular error ",rad_to_deg(error)," deg")
	check(forward and error<deg_to_rad(5.),"sword sweeps forward along the active hit arc")

func play():
	app.start(354)
	await frames(8)
	check(app.run.double_jump() and app.player.avatar!=null and app.player.is_on_floor(),"default warrior and grounded start")
	if not "flip_age" in app.player:
		check(false,"second-jump presentation unavailable")
		completed=true
		return
	await first_press()
	await spin_and_resume()
	await edge_reloads()
	await early_landing()
	await ground_roll()
	await touch_and_water()
	await air_combat()
	blade_sweep()
	completed=true
