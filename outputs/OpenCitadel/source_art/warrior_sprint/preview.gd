extends SceneTree
## Capture the game's actual Knight, sockets, sword, motion library and sprint.
const Knight=preload("res://scripts/knight.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
var view:=SubViewport.new()
var cam:=Camera3D.new()
var output:=OS.get_cmdline_user_args()[0]
var bodies:=[]

func _initialize(): run.call_deferred()
func _process(delta:float)->bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,delta)
	return false

func run():
	view.own_world_3d=true
	view.size=Vector2i(1800,720)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_4X
	root.add_child(view)
	view.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=6.2
	cam.look_at_from_position(Vector3(0,5.75,13.),Vector3(0,2.65,0.),Y)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("142536")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("deedff")
	env.ambient_light_energy=.8
	cam.environment=env
	for i in 2:
		var light:=DirectionalLight3D.new()
		view.add_child(light)
		light.rotation_degrees=Vector3(-47,-32,0) if not i else Vector3(-28,144,0)
		light.light_color=Color("fff0d8") if not i else Color("9edfff")
		light.light_energy=1.28 if not i else 1.1
	view.size=Vector2i(1680,840)
	cam.size=4.35
	cam.position=Vector3(0,.95,12.)
	cam.rotation=Vector3.ZERO
	for i in 6:
		var k:=Knight.new()
		view.add_child(k)
		k.outfit({})
		k.lamp.visible=false
		k.sprinting=true
		k.avatar.sprint=1.
		k.avatar.gait=1.
		bodies.append(k)
		pose(k,Vector3((i%3-1)*2.86,1.12 if i<3 else -1.02,0),18 if i<3 else 38,[Z,X,-Z][i%3])
	await snap("views")
	for i in 6:
		pose(bodies[i],Vector3((i%3-1)*2.86+.33,1.12 if i<3 else -1.02,0),[5,11,18,25,31,38][i],(X+.31*Z).normalized())
	await snap("keyframes")
	for i in range(1,6):bodies[i].hide()
	view.size=Vector2i(1080,720)
	cam.size=2.01
	cam.look_at_from_position(Vector3(0,2.42,12.),Vector3(0,1.02,0.),Y)
	for i in 40:
		pose(bodies[0],Vector3(.39,0,0),i,(X+.305*Z).normalized())
		if i==18:await snap("sprint")
		if "--film" in OS.get_cmdline_user_args():await snap("frames/%03d"%i,2)
	view.free()
	quit()

func pose(k,at:Vector3,f:int,direction:Vector3):
	k.position=at
	k.face=direction
	k.avatar.stride=f*TAU/40.
	k.pose(0.,true,-1.,false)
	k.shadow.hide()

func snap(label:String,n:=3):
	for i in n:await RenderingServer.frame_post_draw
	var frame:=view.get_texture().get_image()
	if frame.save_png(output.path_join(label+".png"))!=OK:quit(1)
