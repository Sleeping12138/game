extends SceneTree
## godot --headless --fixed-fps 60 --path outputs/OpenCitadel -s tests/floor_visitors_test.gd
## Each seed gets a separate temporary save. Visit real streaming sites, including the lesson scene.
const Main = preload("res://scenes/main.tscn")
const Book = preload("res://scripts/warrior_skills/book.gd")
const CAST := {2:["taideng","lingshi"],3:["tongli","yuelie"],4:["feixiao","xuanji"]}
var checks := 0
var errors := 0
var app
var folder: DirAccess
var d: Dictionary

func _initialize():
	run_cases.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",label)

func wait_frames(n: int):
	for i in n: await physics_frame

func start_floor(level: int):
	folder = DirAccess.create_temp("visitor")
	app = Main.instantiate()
	app.test_mode = true
	app.save_folder = folder.get_current_dir()
	root.add_child(app)
	await wait_frames(4)
	match level:
		2: app.start_azure(354)
		3: app.start_ember(354)
		4: app.start_crimson(354)
	d = app.run.d
	await wait_frames(16)
	check(app.live and d.floor == level, "load floor %s" % level)
	app.lasting = 0.
	app.toast = ""

func approach(site: Vector3, offset: Vector3, frames := 12):
	app.pad.clear()
	var target := site + offset
	target.y = app.world.ground(target) + .02
	app.player.position = target
	app.player.velocity = Vector3.ZERO
	app.player.face = -offset.normalized()
	d.face = app.player.face
	app.world.tick(.4,app.player)
	app.follow(0.,true)
	await wait_frames(frames)
	app.find_nearby()

func try_lesson(actor):
	check(app.lesson.motion.master.model.scene_file_path == actor.model.scene_file_path, "same master in lesson")
	var motion = app.lesson.motion
	for j in range(1,16):
		app.action("master_select/"+Book.IDS[j])
		check(app.lesson.move == j, "lesson %d" % j)
		var point: Vector3 = motion.tip()
		var moved := false
		var valid := true
		for frame in 11:
			motion.sample(j,motion.duration(j)*(frame+1)/12.)
			moved = moved or point.distance_to(motion.tip()) > .06
			valid = valid and motion.tip().is_finite() and motion.grip().is_finite()
			for sample_pos in [motion.grip(),motion.tip()]:
				valid = valid and -app.lesson.lens.to_local(sample_pos).z > app.lesson.lens.near
			for joint in motion.joints:
				valid = valid and motion.sk.get_bone_global_pose(joint).is_finite()
		check(moved and valid,"finite lesson motion %d" % j)
	app.action("master_select/spin")
	var balance: int = d.gold
	app.action("master_learn/spin")
	check(d.skills.size()==1 and d.skills[0].id=="spin" and d.gold==balance-app.run.SKILLS.spin.price,"learn once")
	app.action("master_learn/spin")
	check(d.skills.size()==1 and d.gold==balance-app.run.SKILLS.spin.price, "no duplicate charge")

func try_shop(actor):
	var gold: int = d.gold
	var slot: int = 3
	var price: int = app.run.price(d.stock[slot])
	var refund: int = app.run.sale_price(d.stock[slot])
	var count: int = d.bag.size()
	app.action("select/3")
	d.gold = 0
	app.action("buy")
	check(not actor._traded and d.bag.size()==count and d.gold==0, "no reward gesture on failed purchase")
	d.gold = gold
	app.action("buy")
	check(d.bag.size()==count+1 and d.gold==gold-price, "purchase")
	check(actor._traded,"queue trade after purchase")
	app.action("source/bag")
	app.action("select/"+str(count))
	app.action("sell")
	check(d.bag.size()==count and d.gold==gold-price+refund, "sale")

func visit(level: int, key: String):
	var shop := key=="shop"
	var slug: String = CAST[level][0 if shop else 1]
	var clip := "trade" if shop else "teach"
	var site: Vector3 = d.objects[key].pos
	print("Visiting ",slug," at ",site)
	var front := Vector3(1.,0.,-.3).normalized()
	await approach(site, front*4.9, 8)
	var actor = app.world._props[key].get_node("TravelingMerchant" if shop else "WarriorMaster")
	var anim: AnimationPlayer = actor.player
	check(actor.model.scene_file_path.ends_with("/"+slug+".glb"), "model "+slug)
	check(actor.model.get_node("Armature/Skeleton3D").find_bone("weapon_socket")>=0,"hand socket "+slug)
	check(actor.is_visible_in_tree() and actor.global_position.distance_to(site)<.05,"site "+slug)
	check(actor.find_children("*","CollisionObject3D",true,false).is_empty(),"visual only")
	if shop and level==3: check(is_equal_approx(actor.position.y,.031), "boots rest on market rug")
	check(anim.has_animation(clip) and anim.current_animation=="idle" and anim.current_animation_position>0., "idle "+slug)
	await approach(site, front*1.72, 22)
	check(key in app.nearby, "reachable "+slug)
	check(anim.current_animation=="greet","welcome "+slug)
	check(actor.global_basis.z.dot((app.player.position-site).normalized())>.93, "faces hero "+slug)
	app.interact(key)
	await wait_frames(2)
	check(app.page()==key and app.current==key, "open "+slug)
	if app.page()!=key: return
	var t := anim.current_animation_position
	if shop: try_shop(actor)
	else: try_lesson(actor)
	await wait_frames(3)
	check(anim.current_animation_position==t, "pause in modal "+slug)
	app.back()
	await wait_frames(4)
	check(anim.current_animation==clip, "play "+clip+" "+slug)
	check(actor.is_visible_in_tree(), "restore actor "+slug)
	await wait_frames(ceili(anim.get_animation(clip).length*60)+8)
	check(anim.current_animation=="idle", "return to idle "+slug)
	await approach(site, front*4.9, 5)
	await approach(site, front*1.67, 6)
	check(anim.current_animation=="greet","return visit "+slug)

func dispose():
	app.set_physics_process(false)
	app.sound.stop_all()
	var until := Time.get_ticks_msec()+460
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	app.free()
	await process_frame

func run_cases():
	for level in CAST:
		await start_floor(level)
		app.run.earn(2400)
		await visit(level,"shop")
		await visit(level,"master")
		var gold: int = d.gold
		var location: Vector3 = d.objects.master.pos
		check(app.save(),"save")
		app.start(354,true)
		if app.page()=="pause":app.back()
		await wait_frames(6)
		d=app.run.d
		check(d.floor==level and d.gold==gold and d.skills.size()==1, "progress restored")
		check(d.objects.master.pos==location, "same saved master site")
		if app.world._props.has("master"):
			var actor=app.world._props.master.get_node("WarriorMaster")
			check(actor.model.scene_file_path.ends_with("/"+CAST[level][1]+".glb"),"model after reload")
		else:check(false,"missing master after reload")
		await dispose()
	print("FLOOR VISITORS ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
