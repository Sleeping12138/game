extends SceneTree
## A disposable second-floor start for local acceptance. The same portal,
## floor preparation, equipment rules, skill bar and main scene as a real run.
## Neither this script nor the trial is included in export presets.
const Main=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/world.gd")
const Stats=preload("res://data/enemies.gd")
var folder:=DirAccess.create_temp("dusk_abyss_field")
var app
var run
var d:Dictionary
var hero
var c
var seed_value:=354
var checks:=0
var failures:=0
var args:=OS.get_cmdline_user_args()

func _initialize():
	for a in args:
		if a.begins_with("--seed="):seed_value=int(a.get_slice("=",1))
	_start.call_deferred()

func check(value:bool,note:String):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",note)

func bind_floor():
	hero=app.player
	c=app.combat
	run=app.run
	d=run.d

func _start():
	if not folder:
		printerr("A temporary profile could not be created.")
		quit(1)
		return
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=folder.get_current_dir()
	root.add_child(app)
	await process_frame
	app.start(seed_value)
	bind_floor()
	check(d.floor==1 and d.enemies.has("morgas"),"forest initialized")
	# Earn a small first-floor kit using the same choices as the forest play test.
	run.give_xp(19*run.Def.XP[0])
	while d.pending>0:run.choose("atk")
	for item in ["gloves","legs","helm","plate","boots"]:
		check(run.wear_drop(run.drop(run.make_gear(item,0),hero.position)),"equipment "+item)
	run.earn(run.SKILLS.spin.price)
	check(run.study("spin"),"train spin")
	for k in 2:check(run.pickup(run.drop(run.potion("hp"),hero.position)),"healing")
	var portal:Vector3=d.objects.portal.pos
	d.enemies.morgas.dead=true
	check(run.kill("morgas","morgas",2,portal,1.),"forest portal")
	while d.pending>0:run.choose("atk")
	hero.position=portal
	app.world.tick(.02,hero)
	app.find_nearby()
	app.interact("portal")
	app.action("portal")
	bind_floor()
	check(d.floor==2 and d.layout.get("abyss",false) and c.abyss!=null,"campaign mine")
	if failures>0:
		quit(1)
		return
	print("Mine seed=",d.seed," roster=",d.enemies.size()," hero level=",d.level," hp=",d.hp," boss hp=",d.enemies.abyss_boss.hp)
	await physics_frame
	await ready_to_play()

func ready_to_play():
	if "--check" not in args:return
	for i in 20:await physics_frame
	check(d.floor==2 and app.live and not d.locked and not c.fighting and d.hp>0.,"safe entry")
	await finish_checks()

func finish_checks():
	app.set_physics_process(false)
	app.sound.stop_all()
	if DisplayServer.get_name()!="headless":
		# Allow the audio thread to release the last active streams.
		var until:=Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until:await process_frame
	app.free()
	await process_frame
	print("Mine field checks=",checks," failures=",failures)
	quit(int(failures>0))
