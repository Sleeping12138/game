extends "res://tests/abyss_play.gd"
## Enter the campaign through the forest portal, using a temporary save.
## Run with Godot 4.8, --headless --fixed-fps 60 -s tests/azure_scenery.gd.
const Scenery=preload("res://scripts/world/azure/atelier.gd")

func rendered(kind:String)->bool:
	var scenery=app.world._landscape.scenery
	for i in 3:
		var batch:MultiMeshInstance3D=scenery.batches[kind+str(i)]
		if batch.visible and batch.multimesh.visible_instance_count>0:return true
	return false

func arrive(at:Vector3):
	hero.position=at
	hero.velocity=Vector3.ZERO
	app.world.tick(.4,hero)
	app.follow(0.,true)

func ready_to_play():
	app.set_physics_process(false)
	var scenery=app.world._landscape.scenery
	check(scenery.root.get_parent()==app.world,"scene belongs to the current floor")
	check(scenery.batches.size()==Scenery.MODELS.size()*3,"three batches per model")
	check(scenery.root.find_children("*","CollisionObject3D",true,false).is_empty(),"visuals have no physics")
	check(scenery.root.find_children("*","Light3D",true,false).is_empty(),"no extra real lights")
	for name in Scenery.MODELS:
		var last_count:=2147483647
		for level in 3:
			var batch:MultiMeshInstance3D=scenery.batches[name+str(level)]
			var mesh:=batch.multimesh.mesh as ArrayMesh
			var indices:int=mesh.surface_get_array_index_len(0)
			check(mesh.get_surface_count()==1 and indices>0 and indices<last_count,name+" LOD "+str(level))
			check(batch.material_override==scenery.shader and batch.multimesh.use_custom_data,name+" material")
			last_count=indices
	for key in ["pigment","relief","orm","lightmap"]:
		check(scenery.shader.get_shader_parameter(key) is Texture2D,key)
	var projection=app.world._landscape.stone.get_shader_parameter("reflection_map")
	check(projection is Texture2D and projection==app.world._landscape.water._surface.get_shader_parameter("reflection_map"),"shared reflection map")
	var snap:Dictionary=d.layout.duplicate(true)
	var roster:Dictionary=d.enemies.duplicate(true)
	for quality in [0,1,2]:
		app.world.set_environment_quality(quality)
		check(scenery.tier==quality and scenery.shader.get_shader_parameter("quality")==quality,"quality "+str(quality))
		check(rendered("crystal"),"entry crystal")
		check(not rendered("orrery"),"no distant boss ring")
	for k in d.layout.regions:
		var p:Vector2=d.layout.regions[k].view
		var site:=Vector3(p.x,0,p.y)
		site.y=app.world.ground(site)+.02
		arrive(site)
		if k=="heart":check(rendered("orrery") and rendered("zodiac"),"boss ring and dial")
		if k=="grove":check(rendered("canopy"),"giant mushrooms")
		if k=="mine":check(rendered("hoist") and rendered("walk"),"hoist and walkway")
		if k=="lode":check(rendered("amethyst"),"veins")
	check(snap==d.layout and roster==d.enemies,"scenery never mutates layout or roster")
	for id in ["shop","forge","master","altar"]:
		if not d.objects.has(id):continue
		var point:Vector3=d.objects[id].pos
		arrive(point)
		check(rendered(id),"visible on approach "+id)
		if id=="altar":
			run.earn(100)
			check(run.accept(id),"make offering")
			app.world.tick(.02,hero)
			check(not rendered(id),"ring hidden without moving")
			check(app.save(),"save offering")
			app.start(0,true)
			bind_floor()
			app.set_physics_process(false)
			arrive(point)
			check(d.objects[id].used and not rendered(id),"consumed ring stays hidden on resume")
		# The master is still inside the visibility radius at the spawn.
		var far:Vector3=d.layout.spawn
		if far.distance_to(point)<=31.:far=d.layout.boss
		check(far.distance_to(point)>31.,"outside the draw radius "+id)
		arrive(far)
		check(not rendered(id),"culled after leaving "+id)
	check(d.objects.has("altar") or seed_value!=354,"default seed must test offering")
	await finish_checks()

