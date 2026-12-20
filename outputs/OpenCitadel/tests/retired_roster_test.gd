extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/retired_roster_test.gd
## Exercise both sides of migration without opening a real player slot.
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const Combat = preload("res://scripts/combat/combat.gd")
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

func verify():
	var folder := "user://tests/retired_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var run = Run.new(folder)
	run.new_game(354)
	var d = run.d
	var scene := Node3D.new()
	root.add_child(scene)
	var world = World.new()
	scene.add_child(world)
	world.setup(run)
	var hero := CharacterBody3D.new()
	scene.add_child(hero)
	hero.position = d.pos
	var combat = Combat.new()
	scene.add_child(combat)
	combat.setup(run,world,hero)
	check(d.layout.spawns.size()==49 and d.enemies.size()==49, "new forest roster")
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
	print("Retired roster checks=%d failures=%d" % [checks,failed])
	quit(int(failed>0))
