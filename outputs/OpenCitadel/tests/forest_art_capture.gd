extends "res://tests/forest_art_test.gd"
## Optional windowed regression at the game's orthographic pitch and lighting.
## Run with --audio-driver Dummy --resolution 640x360 -s tests/forest_art_capture.gd -- /tmp/your_folder
const VIEW=Vector3(16.,17.68,-16.)
var camera:=Camera3D.new()
var output:String

func capture(label:String,focus:Vector3,size:float):
	camera.size=size
	camera.look_at_from_position(focus+VIEW,focus)
	await RenderingServer.frame_post_draw
	var path:=output.path_join(label+".png")
	verify(root.get_texture().get_image().save_png(path)==OK,path)

func run():
	if OS.get_cmdline_user_args().is_empty() or DisplayServer.get_name()=="headless":
		printerr("This scene requires a graphics driver and output directory")
		quit(1)
		return
	output=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("9cb5e8")
	camera.environment.ambient_light_energy=.57
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,138,0)
	sun.light_color=Color("fff0e4")
	sun.light_energy=1.06
	root.add_child(sun)
	var grass:=MeshInstance3D.new()
	grass.mesh=PlaneMesh.new()
	grass.mesh.size=Vector2(64,64)
	grass.material_override=StandardMaterial3D.new()
	grass.material_override.albedo_color=Color("52744a")
	grass.transform=Transform3D(Basis(Quaternion(Y,Vector3(-.13,1.,.05).normalized())),ORIGIN)
	root.add_child(grass)
	root.add_child(c.player)
	root.add_child(display)
	for i in range(1,16):
		var kind:String=Book.MODELS[i]
		mount(kind)
		var actor:Dictionary=c.actors[kind]
		var p:Vector3=ORIGIN+(X+Z)*((i-1)%5-2)*2.12+(Z-X)*(floorf((i-1)/5.)-1.)*3.51
		p.y=c.world.ground(p)
		actor.body.position=p
		actor.model.pose(Vector3(.94,0.,-.34),.72,0.,0.,0.,0.,0.,c.d.enemies[kind])
		actor.model.contact(c.world,p)
	await capture("forest",ORIGIN+Y*1.23,13.)
	for actor in c.actors.values(): actor.body.hide()
	for id in [1,7,11,18,25,26,28,29,31,33,34,35,36,37,38]:
		var a:=make_cast(id)
		c.state.casts=[a]
		c.actors[a.owner].body.show()
		if id==31:
			c.actors.goblin_guard.body.show()
			c.actors.goblin_guard.body.position=a.point+X*.22
		draw(a,a.peak)
		await capture("skill_%02d"%id,ORIGIN+FACE*(0. if id in [28,35,33,37] else a.dist*.5)+Y*1.1,maxf(5.,a.size))
		c.actors[a.owner].body.hide()
		c.actors.goblin_guard.body.hide()
	print("Forest visuals ",output," errors=",errors)
	quit(1 if errors else 0)
