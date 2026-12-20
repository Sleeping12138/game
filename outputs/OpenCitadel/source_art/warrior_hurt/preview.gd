extends SceneTree
## Capture the actual runtime animation library on the original Godot skin.
const GOLD=preload("res://assets/warrior/Warrior_Axe_Idle.glb")
const REACTIONS=preload("res://assets/warrior/Hurt.res")
var view:=SubViewport.new()
var camera:=Camera3D.new()
var output:=OS.get_cmdline_user_args()[0]
var actors:=[]
var animators:=[]
var lids:=[]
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
		animator.add_animation_library("Hurt", REACTIONS)
		animators.append(animator)
		var rig:Skeleton3D=hero.get_node("Vanguard/Skeleton3D")
		var head:=BoneAttachment3D.new()
		rig.add_child(head)
		head.bone_name="Head"
		var eyes:=MeshInstance3D.new()
		head.add_child(eyes)
		eyes.mesh=REACTIONS.get_meta(&"lids")
		eyes.transform=rig.get_bone_global_rest(rig.find_bone("Head")).affine_inverse()
		lids.append(eyes)
	for label in ["HitLight","HitHeavy","Stagger","Knockdown","StandUp","Death"]:
		for j in 31:
			pose(0,label,j/30.)
			var skel:Skeleton3D=actors[0].get_node("Vanguard/Skeleton3D")
			if j%10==0:
				print(label," ",j," Hips ",skel.get_bone_global_pose(skel.find_bone("Hips")).origin," head ",skel.get_bone_global_pose(skel.find_bone("Head")).origin," hand ",skel.get_bone_global_pose(skel.find_bone("Hand.R")).origin)
	for i in 6:
		actors[i].position=Vector3((i%3-1)*2.25,1.28 if i<3 else -.66,0)
		actors[i].rotation.y=[0.,-PI/2,PI][i%3]
		pose(i,"HitHeavy" if i<3 else "Knockdown",.25 if i<3 else 1.)
	await snap("views")
	camera.look_at_from_position(Vector3(7,8.65,7),Vector3(0,.77,0),Vector3.UP)
	camera.size=4.82
	for i in 6:
		actors[i].rotation.y=-.18
		actors[i].position=camera.basis.x*(i%3-1)*2.21+Vector3(-1.,0,-1.)*(1.27 if i<3 else -1.17)
		pose(i,["HitLight","HitHeavy","Stagger","Knockdown","Knockdown","Death"][i],[.2,.23,.95,.42,1.,1.][i])
	await snap("hits")
	for i in 6:
		pose(i,"StandUp",i/5.)
	await snap("rise")
	view.free()
	quit()
func pose(i:int,label:String,phase:float):
	var animator:AnimationPlayer=animators[i]
	lids[i].visible=label in ["Death","Knockdown"] or (label=="StandUp" and phase<.1) or (label=="HitHeavy" and phase>.1 and phase<.5) or (label=="Stagger" and phase>.55)
	animator.play("Hurt/"+label)
	animator.advance(0.)
	animator.seek(animator.current_animation_length*phase,true)
func snap(label:String):
	for i in 3: await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	if image.save_png(output.path_join(label+".png"))!=OK: quit(1)
