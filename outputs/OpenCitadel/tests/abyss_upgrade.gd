extends SceneTree
## Recreate pre-combat campaign saves using the map-only generator. No user
## profiles, no prebuilt binary fixtures and no rewriting a save on failure.
const World=preload("res://scripts/world/world.gd")
const Run=preload("res://scripts/run/run.gd")
const Main=preload("res://scenes/main.tscn")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		failures+=1

func _initialize():test.call_deferred()

func migrate(seed_value:int,centre:bool):
	var tmp:=DirAccess.create_temp("dusk_mine_legacy")
	var save_dir:=tmp.get_current_dir()
	var r:=Run.new(save_dir)
	r.new_azure_preview(seed_value)
	check(World.prepare_azure(r.d) and r.d.layout.spawns.is_empty(),"old terrain")
	var old=r.d
	old.forest_clear={"flawless":true,"kills":19,"elapsed":120.}
	old.kills=19
	old.elapsed=154.
	old.seen[0]=true
	old.objects.cache_a.used=true
	old.bag.append(r.potion("hp"))
	old.pos=old.layout.boss if centre else old.layout.spawn
	old.safe_pos=old.pos
	var drop=r.drop(r.potion("mp"),old.pos)
	check(r.save(),"write legacy")
	var app=Main.instantiate()
	app.save_folder=save_dir
	app.test_mode=true
	root.add_child(app)
	await process_frame
	app.start(0,true)
	app.set_physics_process(false)
	var d:Dictionary=app.run.d
	check(d.layout.get("abyss",false) and d.enemies.has("abyss_boss") and d.enemies.size()==d.layout.spawns.size(),"old roster")
	check(app.page()=="pause" and not d.locked and not app.world.in_arena(d.pos) and not app.world.in_arena(d.safe_pos),"resume outside sealed chamber")
	check(d.seen.has(0) and d.objects.cache_a.used and d.objects[drop].item==old.objects[drop].item and not app.world.in_arena(d.objects[drop].pos),"discoveries and loot")
	for key in ["gear","bag","gold","hp","level","kills","elapsed","run_id","seed","forest_clear"]:
		check(old[key]==d[key],"unchanged "+key)
	var seats=d.layout.spawns.duplicate(true)
	app.back()
	for i in 18:
		await physics_frame
		app._physics_process(1./60.)
	check(d.hp==old.hp and not d.locked and app.combat.aggro_count==0,"safe on return")
	check(app.save(),"persist migration")
	app.start(0,true)
	check(app.run.d.layout.spawns==seats and app.run.d.enemies.size()==seats.size(),"no second population")
	app.sound.stop_all()
	app.free()
	await process_frame

func test():
	await migrate(354,true)
	await migrate(145,false)
	print("Legacy campaigns checks=",checks," failures=",failures)
	quit(int(failures>0))
