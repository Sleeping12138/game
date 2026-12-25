extends SceneTree
## Run with --headless for geometry and clock tests. Omit --headless to
## compare actual shader output. Add -- /absolute/dir to save render probes.
const Grass := preload("res://scripts/environment/grass.gd")
const Terraces := preload("res://scripts/world/terraces.gd")
const Soil := preload("res://scripts/world/soil.gdshader")
var failures := 0
var checks := 0

func _initialize():
	test.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func test():
	var grass := Grass.new(1.7, 2)
	var soil := ShaderMaterial.new()
	soil.shader = Soil
	grass.bind_soil(soil)
	var depth := PackedFloat32Array()
	depth.resize(100)
	depth.fill(-.52)
	for i in 8: depth[i+11] = .17
	var t := {"pos": Vector3(40,0,0), "kind":"field", "seed":354, "biome":"moss",
			"depth":depth, "deck":Rect2(37,0,1,2)}
	var tile := Node3D.new()
	tile.position = t.pos
	root.add_child(tile)
	Terraces.new().paint(tile,t,soil,true)
	grass.tick(0., t.pos)
	grass.build(tile,t)
	var patch := tile.get_node("Grass") as MultiMeshInstance3D
	var batch := patch.multimesh
	var count := batch.instance_count
	check(count > 10 and count <= Grass.CANDIDATES, "clump budget")
	check(tile.find_children("*","CollisionObject3D",true,false).is_empty(), "purely visual")
	var nearest := Vector3(100.,0.,0.)
	# The headless renderer can return dummy transforms. Inspect the
	# actual CPU upload there, and check the GPU transforms when available.
	var data := grass._scatter(t)
	check(data.size()==count*16 and data==grass._scatter(t), "deterministic placement")
	for i in count:
		var p := Vector3(data[16*i+3],data[16*i+7],data[16*i+11])
		if DisplayServer.get_name() != "headless":
			check(p.is_equal_approx(batch.get_instance_transform(i).origin), "GPU transform")
		check(p.z >= -2.78 and not t.deck.grow(.44).has_point(Vector2(p.x+40,p.z)), "shore and bridge clearance")
		if p.length_squared() < nearest.length_squared(): nearest = p
	var clearing := grass._scatter(t, range(100))
	check(clearing.is_empty(), "no grass on reserved meadow cells")
	var flooded := t.duplicate(true)
	flooded.depth.fill(.21)
	check(grass._scatter(flooded).is_empty(), "no grass underwater")
	var sizes := []
	for tier in 3:
		grass.set_quality(tier)
		sizes.append(batch.visible_instance_count)
	check(sizes[0] > 0 and sizes[0] < sizes[1] and sizes[1] < sizes[2] and sizes[2] == count, "live quality")
	grass.density = .5
	check(batch.visible_instance_count == ceili(count*.5), "density")
	grass.density = 1.
	var away: Vector3 = t.pos + Vector3(40.,0.,0.)
	var contact: Vector3 = t.pos + nearest
	grass.tick(.25,away)
	check(batch.visible_instance_count < count, "distance reduction")
	grass.tick(1.,contact)
	grass.tick(1.05,contact+Vector3.RIGHT)
	var trace: Vector3 = grass.material.get_shader_parameter("trail")
	check(trace.x > contact.x and trace.x < contact.x+1., "bending trail")
	grass.tick(1.05,contact+Vector3.RIGHT)
	check(grass.material.get_shader_parameter("trail") == trace, "pause freezes response")
	check(grass.material.get_shader_parameter("elapsed") == soil.get_shader_parameter("elapsed"), "receiver clocks match")
	grass.tick(2.,contact+Vector3.RIGHT)
	check(grass.material.get_shader_parameter("trail").distance_to(contact+Vector3.RIGHT)<.001, "spring back")
	if DisplayServer.get_name() != "headless":
		await probe(grass,soil,contact,away,t.pos)
	print("Grass checks=",checks," visible at each quality=",sizes," failed=",failures)
	tile.free()
	quit(int(failures>0))

func frame(grass, mode: int, time: float, feet: Vector3, label: String) -> Image:
	grass.set_debug(mode)
	grass.tick(time, feet)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		DirAccess.make_dir_recursive_absolute(args[0])
		image.save_png(args[0].path_join(label+".png"))
	return image

func changed(a: Image, b: Image) -> int:
	var n := 0
	for y in range(0,a.get_height(),2):
		for x in range(0,a.get_width(),2):
			if a.get_pixel(x,y) != b.get_pixel(x,y): n += 1
	return n

func probe(grass, soil: ShaderMaterial, contact: Vector3, away: Vector3, center: Vector3):
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.
	camera.look_at_from_position(center + Vector3(16.,17.68,-16.),center)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("9cb5e8")
	camera.environment.ambient_light_energy = .57
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-55,138,0)
	sun.light_color = Color("fff0e4")
	sun.light_energy = 1.06
	await frame(grass,0,0.,contact+Vector3.UP*4.,"meadow")
	soil.set_shader_parameter("clouds_enabled", false)
	var wind := await frame(grass,1,0.,contact+Vector3.UP*4.,"wind")
	var paused := await frame(grass,1,0.,contact+Vector3.UP*4.,"paused")
	check(changed(wind,paused)==0,"stationary game clock freezes wind")
	var gust := await frame(grass,1,.7,contact+Vector3.UP*4.,"gust")
	check(changed(wind,gust)>20,"visible wind animation")
	grass.material.set_shader_parameter("wind_speed", 0.)
	var normal := await frame(grass,2,1.,contact+Vector3.UP*4.,"airborne")
	var pressed := await frame(grass,2,1.,contact,"pressed")
	var released := await frame(grass,2,2.,contact+Vector3.UP*4.,"released")
	check(changed(normal,pressed)>12,"foot contact")
	check(changed(normal,released)==0,"full recovery at zero wind speed")
	soil.set_shader_parameter("clouds_enabled", true)
	var cloud_a := await frame(grass,3,2.,away,"cloud_a")
	var cloud_b := await frame(grass,3,6.,away,"cloud_b")
	check(changed(cloud_a,cloud_b)>50,"moving cloud shadow")
	sun.free()
	camera.free()
