extends SceneTree
## Capture the game's actual Knight, sockets, sword, motion library and burst.
const Knight=preload("res://scripts/knight.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
var view:=SubViewport.new()
var cam:=Camera3D.new()
var output:=OS.get_cmdline_user_args()[0]
var bodies:=[]
var dt:=1./60.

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
	for i in 6:
		var k:=Knight.new()
		view.add_child(k)
		k.outfit({})
		k.lamp.visible=false
		bodies.append(k)
		if i>=5:
			k.hide()
			continue
		var f:int=[-1,5,14,20,26][i]
		var lift:float=[.18,2.36,3.07,3.26,3.28][i]
		pose(k,Vector3((i-2)*3.08,lift,0),f,X,true)
	await snap("keyframes")
	view.size=Vector2i(1500,800)
	cam.size=4.8
	cam.position=Vector3(0,1.,12.)
	cam.rotation=Vector3.ZERO
	for i in 6:
		var k=bodies[i]
		k.show()
		pose(k,Vector3((i%3-1)*2.76,1.24 if i<3 else -1.1,0),6 if i<3 else 14,[Z,X,-Z][i%3],false)
	await snap("views")
	for i in 6:
		var k=bodies[i]
		pose(k,Vector3((i%3-1)*2.76,1.24 if i<3 else -1.1,0),[0,6,11,14,21,28][i],(X+.52*Z).normalized(),false)
	await snap("turn")
	if "--film" in OS.get_cmdline_user_args():
		for i in range(1,6): bodies[i].hide()
		view.size=Vector2i(1000,840)
		cam.size=6.42
		cam.position=Vector3(0,2.74,12.)
		for i in 100:
			var t:=i-8
			var f:=t-22
			var rise:=maxf(0.,height(t) if f<0 else height(21)+height(f))
			var p:=Vector3(clampf(t,-4,79)*.045-1.7,rise,0.)
			pose(bodies[0],p,f if rise>0. else -2,X,true,rise>0.)
			await snap("frames/%03d"%i,1)
	view.free()
	quit()

func height(f:int)->float:
	return (f+1)*(8.-10.*dt*f)*dt

func pose(k,at:Vector3,f:int,direction:Vector3,burst:bool,air:=true):
	k.position=at
	k.face=direction
	k.jumps=(1 if f<0 else 2) if air else 0
	k.velocity.y=(8.-20.*dt*(f if f>=0 else maxi(f+22,0))) if air else 0.
	k.avatar.lift=1. if air else 0.
	k.combat_state.air_flip={}
	k.flip_age=f*dt if f>=0 and f<42 else -1.
	k.flip_origin=Vector3(at.x-.045*f,1.65,0.)
	k.pose(dt,true,-1.,false)
	k.shadow.hide()
	if not burst:k.flip_fx.clear()

func snap(label:String,n:=3):
	for i in n: await RenderingServer.frame_post_draw
	var frame:=view.get_texture().get_image()
	if frame.save_png(output.path_join(label+".png"))!=OK:
		quit(1)
