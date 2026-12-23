extends "res://tests/movement_test.gd"
## Main scene, private saves, actual keyboard and touch events. Set WEAPON_SHOTS
## to an existing folder for optional in-game captures with a graphical driver.
const Reaction=preload("res://data/hit_reaction.gd")
var shots:=OS.get_environment("WEAPON_SHOTS")

func capture(label:String):
	if shots=="" or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"capture "+label)

func move_to(point:Vector3):
	app.player.position=point+Vector3.UP*.005
	app.player.velocity=Vector3.ZERO
	app.follow(0.,true)

func play():
	app.start(354)
	if shots!="":
		app.set_zoom(.58)
		await frames(150)
	await frames(12)
	var r=app.run
	var c=app.combat
	var d:Dictionary=r.d
	var p=app.player
	# Seed 0 starts below .8. Light and heavy hits must not take a roll.
	r._combat.seed=0
	var initial:int=r._combat.state
	var weapon:Dictionary=d.gear.weapon.duplicate(true)
	var origin:Vector3=p.position
	var axis:Vector3=app.pad.FORWARD
	c.hurt(3.,axis,"contact")
	c.hurt(3.,axis,"contact")
	check(not r.disarmed() and r._combat.state==initial,"no roll before a knockdown")
	c.hurt(3.,axis,"contact")
	check(Reaction.WEAPON_DROP_CHANCE==.8 and r.disarmed() and not p.weapon.visible,"third hit disarms immediately")
	if not r.disarmed(): return
	var at:Vector3=c.state.dropped_weapon
	var node=c.dropped_weapon
	check(node.global_position==at and is_equal_approx(at.y,app.world.ground(at)) and c.rules.dry(at),"weapon planted on dry ground")
	check(at.distance_to(origin)>1.5 and at.distance_to(origin)<3.5,"must approach first")
	check(node.get_node("Embedded").mesh==p.avatar.blade_mesh.mesh and d.gear.weapon==weapon,"same mesh and unchanged item")
	var once:int=r._combat.state
	c.hurt(3.,axis,"heavy",true)
	check(once==r._combat.state and c.dropped_weapon==node,"one roll and one appearance")
	await frames(43)
	await capture("knockdown")
	var then:Vector3=p.position
	move_to(at)
	tap(KEY_E)
	check(r.disarmed() and not c.can_recover_weapon() and app.page()=="","E cannot recover while down")
	move_to(then)
	app.back()
	app.start(0,true)
	c=app.combat
	d=r.d
	p=app.player
	check(app.page()=="pause" and c.dropped_weapon!=null and c.dropped_weapon.global_position==at and not p.weapon.visible and r._combat.state==once,"load without moving or rerolling")
	app.back()
	if shots!="": app.set_zoom(.58)
	await frames(79)
	check(not Reaction.locked(d.combat) and not p.weapon.visible and not c.can_recover_weapon(),"get up empty-handed")
	await capture("approach")
	tap(KEY_TAB)
	await frames(5)
	check(app.page()=="bag" and not app.ui.pack.preview._knight.weapon.visible,"empty hand in equipment preview")
	tap(KEY_TAB)
	if shots!="":
		move_to(at.lerp(origin,.60))
		await frames(6)
		await capture("pickup")
		move_to(then)
	tap(KEY_E)
	tap(KEY_J)
	await frames(12)
	check(r.disarmed() and not c.state.v3.action and c.swing<0.,"out-of-range E and empty-handed sword attack blocked")
	d.skills=[{"id":"spin","level":1,"cd":0.},{"id":"roar","level":1,"cd":0.}]
	var mana:float=d.mp
	check(not r.cast(0) and d.mp==mana and d.skills[0].cd==0. and r.cast(1),"no weapon skill cost, shout remains available")
	d.bag.append(r.make_gear("axe",2))
	var loot:String=r.drop(r.make_gear("hammer",1),at)
	check(not r.equip(0) and not r.wear_drop(loot,true) and not d.objects[loot].used,"weapon swap cannot bypass recovery")
	while d.bag.size()<r.Def.BAG_SIZE: d.bag.append(r.potion("mp"))
	move_to(at.lerp(origin,.57))
	await frames(9)
	check(c.can_recover_weapon() and r.disarmed(),"standing beside weapon never auto-picks it up")
	tap(KEY_E)
	await frames(2)
	check(not r.disarmed() and not c.dropped_weapon and p.weapon.visible,"E removes marker and restores hand")
	check(d.gear.weapon==weapon and d.bag.size()==r.Def.BAG_SIZE and not d.objects[loot].used,"priority over nearby loot even with a full bag")
	tap(KEY_J)
	await frames(10)
	check(c.state.v3.action==1,"first attack after pickup")
	await frames(56)
	check(r.equip(0),"can equip another weapon after recovery")
	p.outfit(d.gear)
	r.earn(100)
	check(r.forge(d.gear.weapon),"upgrade axe before drop")
	weapon=d.gear.weapon.duplicate(true)
	r._combat.seed=4 # First draw is above .8.
	c.hurt(1.,axis,"heavy",true)
	check(Reaction.locked(c.state) and not r.disarmed(),"20 percent branch keeps weapon")
	await frames(178)
	check(p.weapon.visible,"retained weapon visible on recovery")
	r._combat.seed=0
	c.hurt(1.,axis,"heavy",true)
	at=c.state.dropped_weapon
	check(c.dropped_weapon.get_node("Embedded").mesh==p.avatar.axe,"axe uses actual mesh")
	await frames(174)
	var previous:int=r._combat.state
	c.hurt(1.,axis,"heavy",true)
	check(r._combat.state==previous and c.state.dropped_weapon==at,"already disarmed, second knockdown does not duplicate or move weapon")
	await frames(115)
	move_to(at)
	app.pad.bind({"use":KEY_F})
	await frames(3)
	tap(KEY_E)
	check(r.disarmed(),"rebound pickup ignores E")
	tap(KEY_F)
	check(not r.disarmed() and d.gear.weapon==weapon,"rebound key recovers original affixes")
	app.start(0,true)
	check(not app.run.disarmed() and app.run.d.gear.weapon==weapon and not app.combat.dropped_weapon,"autosave after pickup cannot duplicate gear")
	app.back()
	await frames(72)
	app.pad.mobile=true
	app.run._combat.seed=0
	app.combat.hurt(1.,axis,"heavy",true)
	await frames(115)
	move_to(app.combat.state.dropped_weapon)
	await frames(4)
	var button:=Vector2.ZERO
	for item in app.ui.actions:
		if item[1]=="use": button=item[0].get_center()
	check(button!=Vector2.ZERO and app.ui.pick(button)=="use","mobile recovery action available")
	finger(2,button,true)
	finger(2,button,false)
	check(not app.run.disarmed() and app.run.d.gear.weapon==weapon,"one tap recovers held weapon")
	await water_and_arena()
	# Drain real audio playback even when the fixed simulation outruns the mixer.
	if DisplayServer.get_name()!="headless":
		app.set_physics_process(false)
		app.sound.stop_all()
		var deadline:=Time.get_ticks_msec()+350
		while Time.get_ticks_msec()<deadline: await process_frame
	completed=true

func water_and_arena():
	app.pad.mobile=false
	app.pad.bind({})
	app.start(354)
	var c=app.combat
	var r=app.run
	var river:=Vector3(8.65,0.,8.5)
	move_to(c.rules.ground(river))
	await frames(25)
	check(app.player.in_water(),"start in river")
	r._combat.seed=0
	c.hurt(1.,Vector3.RIGHT,"heavy",true)
	var bank:Vector3=c.state.dropped_weapon
	check(c.rules.dry(bank) and bank.distance_to(river)<10.5,"river hit leaves weapon on dry ground nearby")
	await frames(115)
	move_to(bank)
	await frames(5)
	check(c.can_recover_weapon(),"river drop is reachable")
	# Carry no weapon through the seal. The same hilt must remain recoverable.
	var node=c.dropped_weapon
	move_to(c.rules.ground(r.d.layout.boss+Vector3.RIGHT*7.5))
	await frames(4)
	var inside:Vector3=c.state.dropped_weapon
	check(r.d.locked and c.rules.in_bounds(inside,.5) and c.dropped_weapon==node,"arena cannot seal weapon outside")
	move_to(inside)
	tap(KEY_E)
	check(not r.disarmed() and app.player.weapon.visible,"recover in sealed arena")
