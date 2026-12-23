extends SceneTree
## godot --headless --fixed-fps 60 -s tests/upgrade_forest_test.gd
const Upgrade=preload("res://scripts/run/upgrade_forest.gd")
const Run=preload("res://scripts/run/run.gd")
const World=preload("res://scripts/world/world.gd")
const Combat=preload("res://scripts/combat/combat.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Motion=preload("res://data/movement.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize():
	verify.call_deferred()

func mount(world:World,run:Run):
	var hero:=CharacterBody3D.new()
	world.add_child(hero)
	var combat:=Combat.new()
	world.add_child(combat)
	combat.setup(run,world,hero)

func verify():
	var path:="user://tests/forest_upgrade_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var run:=Run.new(path)
	run.new_game(354)
	var d:=run.d
	d.erase("nightmare")
	var plan:=World.Plan.new()
	d.layout=plan.generate(354,null,false)
	d.objects=plan.objects
	var world:=World.new()
	root.add_child(world)
	world.setup(run)
	mount(world,run)
	world.free()
	d.seen[123]=true
	run.earn(47)
	d.bag.append(run.potion("hp"))
	d.objects.tablet.used=true
	d.enemies.forest_01.hp=32.
	d.enemies.forest_02.hp=d.enemies.forest_02.max_hp*.25
	d.enemies.morgas.hp=195.
	d.enemies.morgas.max_hp=390.
	d.enemies.morgas.phase=2
	d.combat.reaction={"kind":"down","age":2.}
	d.roll_cd=.7
	var elite_ids:={}
	for s in d.layout.spawns:
		if s.kind in Nightmare.BLESSINGS: elite_ids[s.kind]=s.id
	d.defeated[elite_ids.stone_giant]=true
	d.enemies.erase(elite_ids.stone_giant)
	d.enemies[elite_ids.broodmother].dead=true
	var progress:=[d.pos,d.safe_pos,d.hp,d.gold,d.bag,d.seen,d.objects,d.combat,d.layout.tiles,d.layout.spawns]
	check(run.save() and run.restore() and run.save(),"prime the old map cache")
	d=run.d
	var cached:Dictionary=d.layout
	Upgrade.upgrade(d)
	world=World.new()
	root.add_child(world)
	world.setup(run)
	Upgrade.bind_guardians(d)
	check(d.nightmare and not is_same(cached,d.layout) and not cached.has("guardians"),"new cache identity")
	check(progress==[d.pos,d.safe_pos,d.hp,d.gold,d.bag,d.seen,d.objects,d.combat,d.layout.tiles,d.layout.spawns],"retain map, exploration, loot and hit protection")
	check(d.enemies.forest_00.tutorial and d.enemies.forest_01.tutorial and d.enemies.forest_01.hp==32.,"tutorial health")
	var mob:Dictionary=d.enemies.forest_02
	check(mob.max_hp==Combat.Stats.TYPES[mob.kind].hp*1.7 and mob.hp==mob.max_hp*.25,"wounded monster")
	check(d.enemies.morgas.max_hp==1150. and d.enemies.morgas.hp==575. and d.enemies.morgas.phase==2,"wounded boss keeps phase")
	check(Motion.evading(d.roll_cd,Motion.cooldown(d)) and is_equal_approx(d.roll_cd,1.),"retain roll frame")
	check(Nightmare.remaining(d)==2 and d.enemies[elite_ids.briar_rider].guardian,"only living guardians bless")
	mount(world,run)
	check(not d.enemies.has(elite_ids.stone_giant) and d.enemies[elite_ids.broodmother].dead,"no resurrection")
	world.free()
	check(run.save() and run.restore() and run.d.layout.guardians==d.layout.guardians,"updated map persisted")
	d=run.d
	var snapshot:=d.duplicate(true)
	Upgrade.upgrade(d)
	Upgrade.bind_guardians(d)
	check(d==snapshot,"repeat resume preserves ongoing nightmare")
	d.erase("forest_balance")
	d.enemies.morgas.max_hp=850.
	d.enemies.morgas.hp=425.
	d.roll_cd=.65
	Upgrade.upgrade(d)
	check(d.enemies.morgas.hp==575. and d.roll_cd==.65 and d.layout.guardians==snapshot.layout.guardians,"earlier nightmare keeps health ratio and roll timer")
	# Earlier saves only acquire their first forest roster during World.setup.
	var early:={"layout":{"open_field":true},"enemies":{},"defeated":{},"boss_dead":false,"roll_cd":.3}
	Upgrade.upgrade(early)
	early.layout.spawns=d.layout.spawns
	Upgrade.bind_guardians(early)
	check(early.layout.guardians==elite_ids and not Motion.evading(early.roll_cd,Motion.cooldown(early)),"late roster and roll recovery")
	d.nightmare=false
	d.boss_dead=true
	d.enemies.morgas.dead=true
	d.roll_cd=0.
	Upgrade.upgrade(d)
	Upgrade.bind_guardians(d)
	check(d.roll_cd==0. and d.enemies.morgas.dead and run.can_exit_floor() and Nightmare.remaining(d)==0,"keep cleared shrine")
	for slot in ["run","profile"]: run._store.clear(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Forest upgrade checks=",checks," failures=",failures)
	quit(int(failures>0))
