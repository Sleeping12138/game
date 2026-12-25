extends "res://tests/crimson_combat.gd"
## Isolated migration and perimeter replay. Optionally point CRIMSON_OLD_COURT
## to an unexpanded, pre-boss fourth-floor preview. Never write the source.
const Run=preload("res://scripts/run/run.gd")
const World=preload("res://scripts/world/world.gd")
const Outer=preload("res://scripts/world/crimson/perimeter.gd")

func explored(snapshot:Dictionary)->Dictionary:
	var cells:={}
	for tile in snapshot.layout.tiles:
		if snapshot.seen.has(tile.id):cells[tile.cell]=true
	return cells

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	var source:=OS.get_environment("CRIMSON_OLD_COURT")
	var old:={}
	var seed_value:=354
	if not source.is_empty():
		for file in ["profile.sav","run.sav"]:
			check(DirAccess.copy_absolute(source.path_join(file),temp.get_current_dir().path_join(file))==OK,file)
		var legacy:=Run.new(temp.get_current_dir())
		check(legacy.restore() and not legacy.d.layout.has("court_expansion"),"legacy save")
		old=legacy.d
		seed_value=old.seed
	await boot()
	app.start_crimson(seed_value)
	await frames(5)
	if not app.live:
		check(false,"enter court "+app.toast)
		await close_game()
		quit(1)
		return
	bind_game()
	if not old.is_empty():
		check(app.page()=="pause" and d.run_id==old.run_id,"same run paused")
		for key in ["hp","seed","kills","level","gold","gear","bag","defeated","choices","pos","objects"]:
			check(d[key]==old[key],"retained "+key)
		for id in old.enemies:
			var e:Dictionary=old.enemies[id]
			if not e.dead:
				check(d.enemies[id].hp==e.hp and d.enemies[id].pos==e.pos,"prior actor "+id)
		var cells:=explored(d)
		for cell in explored(old):
			check(cells.has(cell),"survey retained by coordinate "+str(cell))
		check(d.layout.validation.inner_walkable==old.layout.validation.walkable,"preserve original land")
		for entry in old.layout.spawns:
			check(d.layout.spawns.has(entry),"preserve encounter "+entry.id)
		app.back()
	var snapshot:Dictionary=d.layout
	check(World.upgrade_crimson(d) and is_same(d.layout,snapshot),"no repeat migration")
	check(Run.valid_crimson_layout(d.layout) and d.layout.spawns.size()==42,"42 unique actors")
	var corrupt:Dictionary=d.layout.duplicate()
	corrupt.spawns=d.layout.spawns.duplicate()
	corrupt.spawns[23]=corrupt.spawns[22]
	check(not Run.valid_crimson_layout(corrupt),"duplicate patrol rejected")
	corrupt.spawns[23]=d.layout.spawns[23].duplicate()
	corrupt.spawns[23].kind="crimson_22"
	check(not Run.valid_crimson_layout(corrupt),"forged boss rejected")
	var forged:="court_road_99"
	d.enemies[forged]={"id":forged,"kind":"crimson_01","rank":0,"owner":"","dead":true}
	check(not app.run.kill(forged,"crimson_01",0,hero.position),"unregistered patrol cannot pay")
	d.enemies.erase(forged)
	for index in [0,5,8,12,16,19]:
		var enemy:Dictionary=d.enemies[Outer.actor_id(index)]
		await visit(enemy,3.4)
		if enemy.court_id in [5,12]:
			hero.position=c.rules.shore_drop(enemy)+Vector3.UP*.038
			app.world.tick(.4,hero)
			hero.face=c.flat(enemy.pos-hero.position).normalized()
			d.pos=hero.position
			d.face=hero.face
			tick(2)
		check(c.actors.has(enemy.id) and app.world.visible_at(hero.position),"streamed patrol "+str(index))
		check(not d.locked and not hero.in_water(),"dry approach "+str(index))
		if graphics:await picture("road-%02d"%index)
	var unit:Dictionary=d.enemies[Outer.actor_id(19)]
	var twin:Dictionary=d.enemies[unit.kind]
	var prior_hp:float=twin.hp
	var before:int=d.kills
	c._damage_enemy(unit,unit.max_hp*2.)
	tick(80)
	check(unit.dead and d.kills==before+1 and d.defeated.has(unit.id) and twin.hp==prior_hp,"independent kill")
	var at:Vector3=hero.position
	check(app.save(),"save outside")
	await close_game()
	await boot()
	app.start_crimson(seed_value)
	await frames(6)
	bind_game()
	check(app.page()=="pause" and d.pos==at and d.defeated.has(unit.id) and d.kills==before+1,"restore outside")
	check(not c.actors.has(unit.id) and d.enemies[twin.id].hp==prior_hp,"no respawn or linked damage")
	check(not app.run.kill(unit.id,unit.kind,0,at),"no double reward after restore")
	await close_game()
	print("Crimson expansion checks=",checks," failures=",failed," area=",snapshot.validation)
	quit(int(failed>0))
