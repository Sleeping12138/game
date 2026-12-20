extends "res://tests/movement_test.gd"
## Real keyboard + touch events and the normal adventure movement/combat clock.
const SHOAL := Vector3(4.5,-.6,7.5)
const RIVER := Vector3(8.65,-1.2,8.5)
const BRIDGE := Vector3(1.5,0.,8.5)
const LAKE := Vector3(-27.5,.3,-25.5)
var roll_button := Vector2.ZERO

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

func roll_target() -> Vector2:
	for pair in app.ui.actions:
		if pair[1]=="roll": return pair[0].get_center()
	return Vector2.ZERO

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
			if not wet: roll_button=roll_target()
			check(not roll_button.is_zero_approx() and (roll_target()==Vector2.ZERO)==wet,prefix+" button availability")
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
		check(Move.evading(app.run.d.roll_cd)!=wet,prefix+" evasion")
		if wet:
			check(p.roll_cooldown==0. and (p.position-at).slide(Vector3.UP).length()<.025,prefix+" no roll distance or cooldown")
			check(p.swim.in_water and p.swim.afloat==1. and not p.weapon.visible,prefix+" stroke uninterrupted")
		else:
			check(at.distance_to(p.position)>.40 and p.roll_cooldown>0.,prefix+" roll on bridge")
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
		check(Move.phase(app.run.d.roll_cd)<0. and not Move.evading(app.run.d.roll_cd),"no roll on entry frame")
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

func restore_wet_roll():
	# Simulate a save made by a version that allowed rolling in the river.
	await place(RIVER)
	app.run.d.roll_cd=.75
	app.player.velocity=Vector3.RIGHT*8.
	app.action("pause")
	app.start(0,true)
	var p=app.player
	check(app.page()=="pause" and p.swim.in_water and p.swim.afloat==1. and not p.weapon.visible,"load water pose")
	check(Move.phase(app.run.d.roll_cd)<0. and p.roll_cooldown==app.run.d.roll_cd,"loaded roll has no active frames")
	var at:Vector3=p.position
	app.back()
	await frames(8)
	check(p.position.distance_to(at)<.03 and not Move.evading(app.run.d.roll_cd),"no displacement after resume")

func play():
	app.start(354)
	await frames(20)
	await controls("bridge",BRIDGE,false)
	await controls("shoal",SHOAL,true)
	await controls("river",RIVER,true)
	await shoreline()
	await restore_wet_roll()
	ProjectSettings.set_setting("terrain/preset",1)
	app.start(12)
	await frames(20)
	await controls("lake",LAKE,true)
	completed=true
