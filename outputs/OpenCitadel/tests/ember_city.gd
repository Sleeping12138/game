extends "res://tests/ember_encounters.gd"
## The bridge is real terrain for combat, map, movement and restore. Check the
## loaded static bodies rather than just the generation grid at the arena.
const Bridge=preload("res://scripts/world/ember/bridge.gd")
const Kit=preload("res://scripts/world/ember/kit.gd")

func snap(label:String):
	if not graphics:return
	app.lasting=0.
	app.follow(0.,true)
	app.ui.queue_redraw()
	app.draw_once()
	await frames(6)
	await shot("OpenCitadel-ember-city-"+label)

func advance(n:int):
	for i in n:
		await physics_frame
		app._physics_process(1./60.)

func close_scene():
	app.sound.stop_all()
	app.free()
	await frames(6)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	check(d.layout.ember_city==2 and d.layout.ember_encounters and d.enemies.size()==49,"combat city")
	check(d.layout.districts.size()==28 and d.objects.size()>=7,"districts and sites")
	check(d.layout.tiles.all(func(t):return not t.decor.any(func(a):return a.kind=="obelisk")),"no decorative pillars")
	for id in [15,22]:
		var source=kiln.support_fire(d.enemies["kiln_%02d"%id],4. if id==15 else 7.)
		check(source.is_finite(),"working fire source "+str(id))
	await snap("court")
	var bank:Vector3=d.objects.cache_b.pos
	var start:=bank+Vector3.BACK*(Bridge.NEAR_END-.8)
	var end:=bank+Vector3.BACK*(Bridge.FAR_END+.8)
	var mid:=start.lerp(end,.5)
	var span=app.world._landscape.city.span
	visit(bank+Vector3(1.55,0.,-2.34))
	await advance(5)
	await snap("island")
	check(not span.lowered and app.world.ground(mid)<-.7 and not c.rules.continuous(start,end),"raised bridge breaks enemy path")
	visit(bank+Vector3.BACK*Bridge.PLATE_Z)
	await advance(35)
	check(span.phase>0. and not span.lowered and not span.deck.collision_layer and not c.rules.dry(c.rules.ground(mid)),"no premature collision")
	await advance(70)
	check(span.lowered and span.deck.collision_layer==1 and c.rules.continuous(start,end),"lowered bridge joins banks")
	var saved=Run.new(temp.get_current_dir())
	check(saved.restore() and saved.d.get("ember_drawbridge",false),"pressure plate autosave")
	await close_scene()
	await boot()
	check(app.page()=="pause" and d.get("ember_drawbridge",false),"resume open")
	app.back()
	span=app.world._landscape.city.span
	check(span.lowered and span.deck.collision_layer==1 and c.rules.continuous(start,end),"restored dry path")
	var hp=d.hp
	app.pad.stick=app.pad.view_xy(Vector3.BACK)
	await advance(53)
	app.pad.stick=Vector2.ZERO
	await advance(3)
	check(app.player.is_on_floor() and absf(app.player.position.y-span.surface())<.01,"on bridge")
	await snap("bridge")
	app.pad.stick=app.pad.view_xy(Vector3.BACK)
	await advance(57)
	app.pad.stick=Vector2.ZERO
	check(app.player.position.z>end.z and d.hp==hp and app.player.is_on_floor(),"crossed on foot")
	visit(d.objects.forge.pos+Kit.NEAR*4.7)
	await snap("forge")
	var center:Vector3=d.layout.boss
	app.player.face=-Kit.NEAR
	visit(center+Kit.NEAR*10.6-Kit.R*5.46)
	await advance(7)
	check(not d.locked and app.player.is_on_floor(),"dry approach before seal")
	await snap("approach")
	visit(center+Kit.NEAR*4.5)
	await advance(3)
	check(d.locked and d.enemies.ember_boss.aggro,"boss at heart")
	var body=app.player
	for j in 64:
		var rim:Vector3=center+Vector3.BACK.rotated(Vector3.UP,j*TAU/64.)*(d.layout.arena_radius-.34)
		var transform:Transform3D=body.global_transform
		transform.origin=rim+Vector3.UP*.052
		check(not body.test_move(transform,Vector3.DOWN*.035),"unobstructed seal arc "+str(j))
	await advance(90)
	await snap("fight")
	await close_scene()
	print("Ember city checks=",checks," failures=",failed)
	quit(int(failed>0))
