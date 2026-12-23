extends SceneTree
## Main scene, isolated save and actual physics clock. The desktop and touch
## bindings are covered by warrior_ui_test.gd.
var app
var checks := 0
var failures := 0

func _initialize(): test.call_deferred()

func check(valid: bool, label: String):
	checks += 1
	if not valid:
		failures += 1
		printerr("FAIL ",label)

func step(frames: int):
	for i in frames: await physics_frame

func visit():
	app.find_nearby()
	app.action("use")
	if app.page()=="nearby": app.action("object/master")
	check(app.page()=="master" and app.current=="master","visit master")
	check(app.ui._master_label()==Vector2.INF,"no nameplate on lesson page")
	app.action("master_select/spin")

func test():
	var folder := "user://tests/teacher_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	app = load("res://scenes/main.tscn").instantiate()
	app.test_mode = true
	app.save_folder = folder
	root.add_child(app)
	await process_frame
	app.action("choose")
	app.start(354)
	await step(6)
	var d: Dictionary = app.run.d
	var actor: Node3D = app.world._props.master.get_node("WarriorMaster")
	var player: AnimationPlayer = actor.player
	var site: Vector3 = d.objects.master.pos
	var spawn: Vector3 = app.player.position
	check(actor.is_visible_in_tree() and actor.model.scene_file_path==actor.ACTOR.resource_path,"artist asset at spawn")
	check(actor.find_children("*","CollisionObject3D",true,false).is_empty(),"visual adds no collision")
	check(actor.global_position.distance_to(site)<.05 and actor.global_basis.z.dot(app.pad.view_axes.z)>.8,"grounded and facing camera")
	var rigs := actor.find_children("*","Skeleton3D",true,false)
	check(rigs.size()==1 and rigs[0].find_bone("weapon_socket")>=0,"one rig and staff socket")
	for clip in ["idle","greet","teach"]:
		check(player.has_animation(clip),"clip "+clip)
	check(player.current_animation=="idle" and player.current_animation_position>0.,"live idle")
	check(d.skills.is_empty() and "master" not in app.nearby,"no free skill or remote teaching")
	var label: Vector2 = app.ui._master_label()
	check(Rect2(Vector2.ZERO,app.ui.size).encloses(Rect2(label-Vector2(49,15),Vector2(98,30))),"name visible at spawn")
	var resolution: Vector2i = app.viewport.size
	app.world.set_environment_quality(app.EnvironmentQuality.LOW)
	app.viewport.size = Vector2i(Vector2(resolution)*(270./resolution.y))
	await step(3)
	check(actor.is_visible_in_tree() and app.ui._master_label().distance_to(label)<2.,"same name at low quality and 270p")
	app.viewport.size = resolution
	d.combat.dropped_weapon=site
	check(app.ui._master_label()==Vector2.INF,"weapon recovery takes priority")
	d.combat.erase("dropped_weapon")
	app.orbit_camera(Vector2(90,0))
	await step(3)
	check(app.ui._master_label()!=label,"name follows rotating camera")
	app.reset_camera()
	var before_map := player.current_animation_position
	app.action("map")
	await step(3)
	check(app.ui._master_label()==Vector2.INF and player.current_animation_position==before_map,"map hides nameplate and holds pose")
	app.back()
	app.player.position=site+Vector3.RIGHT*1.55
	await step(12)
	check(player.current_animation=="greet","approach greeting")
	visit()
	var t := player.current_animation_position
	app.action("master_learn/spin")
	await step(8)
	check(d.skills.is_empty() and t==player.current_animation_position,"failed lesson keeps game frozen")
	app.back()
	await step(ceili(player.get_animation("greet").length*60.)+8)
	check(player.current_animation=="idle","failed lesson never teaches or loops greeting")
	var price: int = app.run.SKILLS.spin.price
	app.run.earn(price)
	visit()
	app.action("master_learn/spin")
	await step(5)
	check(d.skills.size()==1 and d.skills[0].id=="spin" and d.gold==0,"paid for one slot")
	check(player.current_animation=="idle","teach waits for return to play")
	app.back()
	await step(4)
	check(player.current_animation=="teach","teacher demonstrates the skill")
	t = player.current_animation_position
	app.push("pause")
	await step(9)
	check(player.current_animation=="teach" and player.current_animation_position==t,"pause freezes teaching")
	app.back()
	await step(ceili(player.get_animation("teach").length*60.)+9)
	check(player.current_animation=="idle","return to idle")
	app.player.position=spawn
	await step(6)
	app.player.position=site+Vector3.RIGHT*1.55
	await step(5)
	check(player.current_animation=="greet","greet again after leaving")
	check(app.save(),"save lesson")
	app.start(354,true)
	var restored: Dictionary = app.run.d
	check(restored.skills.size()==1 and restored.skills[0].id=="spin" and restored.objects.master.pos==site,"restore learned skill and seat")
	app.back()
	await step(5)
	var new_player: AnimationPlayer = app.world._props.master.get_node("WarriorMaster").player
	check(new_player.current_animation!="teach","no repeated lesson on load")
	app.set_physics_process(false)
	app.sound.stop_all()
	app.free()
	var dir := DirAccess.open(folder)
	if dir:
		for f in dir.get_files(): dir.remove(f)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("Master model checks=",checks," failures=",failures)
	quit(int(failures>0))
