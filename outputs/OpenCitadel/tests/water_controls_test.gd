extends "res://tests/movement_test.gd"
## Real keyboard + touch events and the normal adventure movement/combat clock.
const SHOAL := Vector3(4.5,-.6,7.5)
const RIVER := Vector3(8.65,-1.2,8.5)
const BRIDGE := Vector3(1.5,0.,8.5)
const LAKE := Vector3(-27.5,.3,-23.5)
var roll_button := Vector2.ZERO
var jump_button := Vector2.ZERO

func place(pos: Vector3):
	app.clear_actions()
	app.player.position=pos
	app.player.velocity=Vector3.ZERO
	app.player.roll_cooldown=0.
	app.run.d.roll_cd=0.
	app.world._refresh(pos)
	app.world._animate(pos)
	app.follow(0.,true)
	await frames(22)

func button_target(action:String) -> Vector2:
	for pair in app.ui.actions:
		if pair[1]==action: return pair[0].get_center()
	return Vector2.ZERO

func jump_input(touch:bool,down:bool):
	if touch: finger(3,jump_button,down)
	else: key(KEY_K,down)

func jump_controls(prefix:String,pos:Vector3,wet:bool,touch:bool):
	await place(pos)
	var p=app.player
	var y:float=p.position.y
	for attempt in [1,2,3]:
		var speed:float=p.velocity.y
		jump_input(touch,true)
		jump_input(touch,false)
		await frames(1)
		if wet:
			check(p.is_on_floor() and p.jumps==0 and absf(p.position.y-y)<.02 and p.swim.in_water,prefix+" blocked jump "+str(attempt))
		elif attempt<=2:
			check(not p.is_on_floor() and p.jumps==attempt and p.velocity.y>speed,prefix+" bridge jump "+str(attempt))
		else:
			check(p.jumps==2 and p.velocity.y<speed,prefix+" no third jump")
		await frames(4)
	if wet and p.swim.water.level_at(pos)-y>.5:
		# The feet have entered the water, but the capsule is still falling.
		p.position.y=p.swim.water.level_at(pos)-.1
		p.velocity=Vector3.DOWN
		await frames(2)
		check(p.in_water() and not p.is_on_floor() and p.jumps==1,prefix+" immersed before landing")
		jump_input(touch,true)
		jump_input(touch,false)
		await frames(2)
		check(p.velocity.y<0. and p.in_water() and p.jumps==1,prefix+" blocked air jump")

func controls(label:String, pos:Vector3, wet:bool):
	var p=app.player
	for touch in [false,true]:
		app.pad.mobile=touch
		app.ui.queue_redraw()
		await place(pos)
		var prefix:=label+(" stick" if touch else " keys")
		var start:Vector3=p.position
		check(p.is_on_floor() and p.swim.in_water==wet,prefix+" terrain")
		if touch:
			if not wet:
				roll_button=button_target("roll")
				jump_button=button_target("jump")
			check(not roll_button.is_zero_approx() and (button_target("roll")==Vector2.ZERO)==wet,prefix+" roll availability")
			check(not jump_button.is_zero_approx() and (button_target("jump")==Vector2.ZERO)==wet,prefix+" jump availability")
			var center:=Vector2(124,522)
			finger(1,center,true)
			drag(1,center+Vector2.RIGHT*80.)
			drag(1,center)
			await frames(5)
			drag(1,center+Vector2.RIGHT*80.)
		else:
			tap(KEY_D)
			await frames(5)
			key(KEY_D,true)
		await frames(5)
		var actual:float=(p.position-start).slide(Vector3.UP).length()*12.
		var expected:=5. if wet else 8.
		print(prefix," depth=",snappedf(p.swim.water.level_at(start)-start.y,.001)," speed=",snappedf(actual,.001))
		check(absf(actual-expected)<.20 and p.sprinting!=wet and app.pad.running()!=wet,prefix+" double tap speed")
		if touch:
			finger(2,roll_button,true)
			finger(2,roll_button,false)
			finger(1,Vector2.ZERO,false)
		else:
			key(KEY_D,false)
			tap(KEY_L)
		var at:Vector3=p.position
		await frames(6)
		check(Move.evading(app.run.d.roll_cd,p.roll_period)!=wet,prefix+" evasion")
		if wet:
			check(p.roll_cooldown==0. and (p.position-at).slide(Vector3.UP).length()<.025,prefix+" no roll distance or cooldown")
			check(p.swim.in_water and p.swim.afloat==1. and not p.weapon.visible,prefix+" stroke uninterrupted")
		else:
			check(at.distance_to(p.position)>.40 and p.roll_cooldown>0.,prefix+" roll on bridge")
		await jump_controls(prefix,pos,wet,touch)
	app.pad.mobile=false

func shoreline():
	var p=app.player
	# A running start and an active land roll both cross the same bank.
	for rolling in [false,true]:
		await place(Vector3(4.5,-.30,4.37))
		if rolling:
			p.face=Vector3.BACK
			tap(KEY_L)
		else:
			tap(KEY_W)
			key(KEY_W,true)
			key(KEY_A,true)
		await frames(2)
		check((p.roll_cooldown>0. if rolling else p.sprinting),"dry start")
		for i in 32:
			if p.swim.in_water: break
			await physics_frame
		check(p.swim.in_water and not p.sprinting and not app.pad.running(),"cancel sprint on entry")
		check(Move.phase(app.run.d.roll_cd,p.roll_period)<0. and not Move.evading(app.run.d.roll_cd,p.roll_period),"no roll on entry frame")
		if rolling:
			var at:Vector3=p.position
			var hp:float=app.run.d.hp
			app.combat.hurt(1.,Vector3.ZERO,"contact")
			await frames(8)
			check(app.run.d.hp<hp and (p.position-at).slide(Vector3.UP).length()<.02,"water cancels roll protection and travel")
		else:
			await frames(5)
			check(absf(p.velocity.slide(Vector3.UP).length()-5.)<.02,"held direction keeps swimming")
	# Double-tapping while leaving the ford cannot queue a sprint on shore.
	await place(Vector3(4.5,-.6,5.68))
	tap(KEY_S)
	key(KEY_S,true)
	key(KEY_D,true)
	await frames(18)
	check(not p.swim.in_water and not p.sprinting and not app.pad.running(),"no queued sprint on exit")
	key(KEY_D,false)
	key(KEY_S,false)
	tap(KEY_S)
	key(KEY_S,true)
	await frames(2)
	check(p.sprinting,"fresh double tap after exit")
	key(KEY_S,false)
	for touch in [false,true]:
		app.pad.mobile=touch
		await place(Vector3(4.5,-.6,5.68))
		var prefix:="stick" if touch else "keys"
		check(p.in_water(),prefix+" start in ford")
		jump_input(touch,true)
		if touch:
			var center:=Vector2(124,522)
			finger(1,center,true)
			drag(1,center+Vector2(60,60))
		else:
			key(KEY_S,true)
			key(KEY_D,true)
		# Stop in the middle of the first dry tile, before the next step up.
		await frames(12)
		if touch:
			finger(1,Vector2.ZERO,false)
			check(button_target("jump")==jump_button,prefix+" jump re-enabled")
		else:
			key(KEY_S,false)
			key(KEY_D,false)
		check(not p.in_water() and p.is_on_floor() and p.jumps==0,prefix+" no queued jump on exit")
		jump_input(touch,false)
		await frames(1)
		jump_input(touch,true)
		jump_input(touch,false)
		await frames(2)
		check(not p.is_on_floor() and p.velocity.y>0. and p.jumps==1,prefix+" fresh jump after exit")
	app.pad.mobile=false

func restore_wet_roll():
	# Simulate a save made by a version that allowed rolling in the river.
	await place(RIVER)
	app.run.d.roll_cd=app.player.roll_period-.15
	app.player.velocity=Vector3.RIGHT*8.
	app.action("pause")
	app.start(0,true)
	var p=app.player
	check(app.page()=="pause" and p.swim.in_water and p.swim.afloat==1. and not p.weapon.visible,"load water pose")
	check(Move.phase(app.run.d.roll_cd,p.roll_period)<0. and p.roll_cooldown==app.run.d.roll_cd,"loaded roll has no active frames")
	var at:Vector3=p.position
	app.back()
	await frames(8)
	check(p.position.distance_to(at)<.03 and not Move.evading(app.run.d.roll_cd,p.roll_period),"no displacement after resume")
	# A pre-change save could also contain an upward jump below the surface.
	p.position.y+=.1
	p.jumps=1
	p.velocity.y=8.
	app.action("pause")
	app.start(0,true)
	p=app.player
	check(p.in_water() and p.swim.in_water and p.velocity.y==0.,"old underwater jump cannot launch on load")
	app.back()
	tap(KEY_K)
	await frames(10)
	check(p.is_on_floor() and p.in_water() and p.position.distance_to(at)<.03,"resume sinks back to riverbed")

func play():
	app.start(354)
	await frames(20)
	await controls("bridge",BRIDGE,false)
	await controls("shoal",SHOAL,true)
	await controls("river",RIVER,true)
	await shoreline()
	await restore_wet_roll()
	ProjectSettings.set_setting("terrain/preset",1)
	app.start(35)
	await frames(20)
	await controls("lake",LAKE,true)
	completed=true
