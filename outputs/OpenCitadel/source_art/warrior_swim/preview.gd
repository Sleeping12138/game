extends SceneTree
## Capture the actual runtime animation library on the original Godot skin.
const GOLD=preload("res://assets/warrior/Warrior_Axe_Idle.glb")
const WATER=preload("res://assets/warrior/Swim.res")
var view:=SubViewport.new()
var camera:=Camera3D.new()
var output:=OS.get_cmdline_user_args()[0]
var actors:=[]
var animators:=[]
func _initialize(): run.call_deferred()
func _process(dt:float)->bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,dt)
	return false
func run():
	view.own_world_3d=true
	view.size=Vector2i(1152,800)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=4.8
	camera.position=Vector3(0,1.,12.)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("172838")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c3d9ff")
	env.ambient_light_energy=.83
	camera.environment=env
	var light:=DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees=Vector3(-47,-28,0)
	light.light_color=Color("fff0df")
	light.light_energy=1.28
	for i in 6:
		var hero:=GOLD.instantiate()
		view.add_child(hero)
		actors.append(hero)
		hero.get_node("Vanguard/Skeleton3D/BattleAxe").visible=false
		var animator:AnimationPlayer=hero.get_node("AnimationPlayer")
		animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		animator.add_animation_library("Water", WATER)
		animators.append(animator)
	for label in ["Wade","Swim","Tread","Emerge"]:
		var animator:AnimationPlayer=animators[0]
		animator.play("Water/"+label)
		animator.advance(0.)
		var skel:Skeleton3D=actors[0].get_node("Vanguard/Skeleton3D")
		for j in 31:
			animator.seek(animator.current_animation_length*j/30.,true)
			if j%10==0:
				print(label," ",j," Hips ",skel.get_bone_global_pose(skel.find_bone("Hips")).origin," head ",skel.get_bone_global_pose(skel.find_bone("Head")).origin," hand ",skel.get_bone_global_pose(skel.find_bone("Hand.R")).origin)
	for i in 6:
		actors[i].position=Vector3((i%3-1)*2.25,1.33 if i<3 else -.83,0)
		actors[i].rotation.y=[0.,-PI/2,PI][i%3]
		pose(i,"Tread" if i<3 else "Swim",.085)
	await snap("views")
	camera.size=4.75
	for i in 6:
		actors[i].rotation.y=-1.07
		pose(i,"Swim",i/6.)
	await snap("stroke")
	for i in 6:
		var a := i%3
		actors[i].position.y=1. if i<3 else -1.12
		actors[i].rotation.y=-.92
		pose(i,"Wade" if i<3 else "Emerge",a*.36+.08 if i<3 else a*.45)
	await snap("bank")
	view.free()
	quit()
func pose(i:int,label:String,phase:float):
	var animator:AnimationPlayer=animators[i]
	animator.play("Water/"+label)
	animator.advance(0.)
	animator.seek(animator.current_animation_length*phase,true)
func snap(label:String):
	for i in 3: await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	if image.save_png(output.path_join(label+".png"))!=OK: quit(1)
