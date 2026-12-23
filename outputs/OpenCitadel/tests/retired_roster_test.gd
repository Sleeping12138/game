extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/retired_roster_test.gd
## Exercise both sides of migration without opening a real player slot.
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const POPULATION = World.Plan.Forest.FIELD_COUNT + 1
const RETIRED = ["slime","guard","archer","bat","mushroom","knight","mage","boss"]
var checks := 0
var failed := 0

func _initialize():
	verify.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func mount(run: Run) -> Combat:
	var scene := Node3D.new()
	root.add_child(scene)
	var world = World.new()
	scene.add_child(world)
	world.setup(run)
	var hero := CharacterBody3D.new()
	scene.add_child(hero)
	hero.position = run.d.pos
	var combat = Combat.new()
	scene.add_child(combat)
	combat.setup(run,world,hero)
	return combat

func check_reinforcements(run: Run, previous_count: int, won: bool):
	run.new_game(354)
	var c := mount(run)
	var d := run.d
	# Keep the old field slots and shrine. Put the hero on a proposed new
	# spawn to exercise the arrival exclusion on both generations of saves.
	var original: Array = d.layout.spawns.slice(0,previous_count)
	original.append(d.layout.spawns.back())
	d.pos = d.layout.spawns[previous_count].pos
	d.safe_pos = d.pos
	for s in d.layout.spawns.slice(previous_count,-1):
		d.enemies.erase(s.id)
	if previous_count==48:
		d.layout.erase("forest_target")
		for e in d.enemies.values():
			e.erase("patrol_leg")
			e.erase("patrol_pause")
	else:
		# A previous reinforcement pass has already added 24 patrols.
		d.layout.forest_target = previous_count
		d.enemies.forest_01.patrol_leg = 7
		d.enemies.forest_01.patrol_pause = .6
	d.layout.spawns = original.duplicate(true)
	d.enemies.forest_01.hp -= 7.
	d.enemies.forest_01.pos += Vector3.RIGHT*.2
	var defeated_id: String = original[previous_count-1].id if previous_count==72 else "forest_00"
	d.enemies.erase(defeated_id)
	d.defeated[defeated_id] = true
	d.kills = 1
	if won:
		d.boss_dead = true
		d.enemies.morgas.dead = true
		d.defeated.morgas = true
		d.kills += 1
	c.get_parent().free()
	check(run.save() and run.restore() and run.d.layout.spawns.size()==original.size(), "read previous forest population")
	check(run.d.layout.get("forest_target",0)==(72 if previous_count==72 else 0), "read previous reinforcement marker")
	# Prime the immutable terrain cache with the old roster before world setup.
	check(run.save(), "cache previous layout")
	d = run.d
	var progress := [d.pos,d.safe_pos,d.hp,d.gold,d.xp,d.kills,hash(d.layout.tiles),hash(d.objects),hash(d.defeated)]
	var guard: Dictionary = d.enemies.forest_01.duplicate(true)
	c = mount(run)
	var seated: Array = d.layout.spawns.duplicate(true)
	check(progress==[d.pos,d.safe_pos,d.hp,d.gold,d.xp,d.kills,hash(d.layout.tiles),hash(d.objects),hash(d.defeated)], "keep terrain and progress")
	var survivor: Dictionary = d.enemies.forest_01
	check(survivor.hp==guard.hp and survivor.pos==guard.pos and survivor.home==guard.home, "keep wounded guard in place")
	check(survivor.has("patrol_leg") and survivor.has("patrol_pause"), "initialize patrol state on old guards")
	if previous_count==72:
		check(survivor.patrol_leg==guard.patrol_leg and survivor.patrol_pause==guard.patrol_pause, "retain patrol progress")
	check(not d.enemies.has(defeated_id), "never respawn defeated IDs")
	check(seated.slice(0,previous_count)==original.slice(0,previous_count) and seated.back()==original.back(), "preserve existing homes and shrine")
	check(seated.size()==POPULATION and d.enemies.size()==POPULATION-1, "add ordinary enemies once")
	check(seated.slice(previous_count,-1).all(func(s): return s.pos.distance_to(d.pos)>8. and Combat.Stats.TYPES[s.kind].rank==0), "ordinary reinforcements avoid returning hero")
	if won:
		check(d.boss_dead and d.enemies.morgas.dead and run.can_exit_floor() and c.world.active(d.objects.portal), "keep shrine cleared and portal open")
	c.get_parent().free()
	check(run.save() and run.restore() and run.d.layout.spawns==seated, "persist updated roster past terrain cache")
	check(run.d.layout.get("forest_target",0)==World.Plan.Forest.FIELD_COUNT, "persist updated reinforcement marker")
	c = mount(run)
	check(run.d.layout.spawns==seated and run.d.enemies.size()==seated.size()-1, "no duplicate reinforcements on reload")
	check(run.d.defeated.has(defeated_id) and not run.d.enemies.has(defeated_id), "defeated patrol still absent on reload")
	c.get_parent().free()
	return true

func verify():
	var folder := "user://tests/retired_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var run = Run.new(folder)
	run.new_game(354)
	var combat := mount(run)
	var d = run.d
	var scene := combat.get_parent()
	var world = combat.world
	var hero := combat.player
	check(d.layout.spawns.size()==POPULATION and d.enemies.size()==POPULATION, "new forest roster")
	for kind in RETIRED:
		check(combat.spawn_enemy("legacy",kind,hero.position).is_empty(), "retired spawn "+kind)
	await physics_frame
	hero.position = d.layout.boss
	world.tick(1./60,hero)
	combat.tick(1./60,false)
	check(combat.actors.has("morgas") and combat.fighting, "forest encounter")
	check(combat.find_children("*","CharacterBody3D",true,false).filter(func(body): return body.process_mode!=Node.PROCESS_MODE_DISABLED).size()==combat.actors.size(), "one body per awake actor")
	check(d.locked and not world.active(d.objects.portal) and not run.can_exit_floor(), "live encounter gates portal")
	check(not d.boss_dead and not d.angel and d.kills == 0, "no implied win")
	# Recreate the serialized fields that used to survive a pause during an encounter.
	d.layout.spawns.clear()
	d.enemies.clear()
	d.pos = hero.position
	d.locked = true
	d.flawless = true
	for kind in RETIRED:
		var record = {"id":kind,"kind":kind,"pos":hero.position}
		d.layout.spawns.append(record.duplicate())
		d.enemies[kind] = record
		d.combat.hit[kind] = true
		d.combat.contacts[kind] = true
	d.combat.cause = "archer"
	d.combat.knock = Vector3.BACK
	d.combat.sequence = 3
	d.combat.boss_cause = ""
	d.combat.bolts = [{"kind":"arrow"},{"kind":"orb"}]
	combat.project("wave",hero.position+Vector3.UP,Vector3.RIGHT,12.,5.6,1.5,"")
	d.combat.bolts.back().arena = true
	d.combat.bolts.back().hit["guard"] = true
	run.earn(37)
	var before := [d.hp,d.gold,d.xp,d.kills,d.pos,d.objects.portal.pos]
	check(run.save(), "write legacy snapshot")
	scene.free()
	var resumed = Run.new(folder)
	check(resumed.restore(), "read legacy snapshot")
	d = resumed.d
	check(before == [d.hp,d.gold,d.xp,d.kills,d.pos,d.objects.portal.pos], "preserve progress and position")
	check(not d.locked and not d.flawless and not d.boss_dead and not d.angel_rolled, "clear unfinished lock")
	check(d.enemies.is_empty() and d.layout.spawns.is_empty(), "discard retired actors")
	check(d.combat.hit.is_empty() and d.combat.contacts.is_empty(), "clear old targets")
	check(d.combat.cause == "" and d.combat.knock == Vector3.ZERO, "clear old knockback")
	check(d.combat.bolts.size()==1 and d.combat.bolts[0].kind=="wave" and d.combat.bolts[0].hit.is_empty() and not d.combat.bolts[0].has("arena"), "keep only hero wave")
	check(resumed.save() and resumed.restore() and resumed.d.layout.spawns.is_empty() and not resumed.can_exit_floor(), "clean on second load")
	check(not resumed.end_run("portal") and resumed.profile.history.is_empty() and resumed.profile.unlocks.is_empty(), "portal grants no legacy rewards")
	# A previously earned win and its gear remain valid in an old save.
	resumed.new_game(14)
	resumed.d.boss_dead = true
	resumed.d.flawless = true
	resumed.d.angel = true
	resumed.d.bag.append(resumed.make_gear("royal",3))
	check(resumed.save() and resumed.restore() and resumed.d.boss_dead and resumed.d.angel and resumed.d.flawless and resumed.d.bag.back().id=="royal", "historical win and gear")
	for count in [48,72]:
		check(check_reinforcements(resumed,count,false)==true, "unfinished forest check completed, previous field count %d" % count)
		check(check_reinforcements(resumed,count,true)==true, "cleared forest check completed, previous field count %d" % count)
	print("Retired roster checks=%d failures=%d" % [checks,failed])
	quit(int(failed>0))
