extends "res://tests/crimson_combat.gd"
## Exercise the installed GLBs, streaming and material bindings in a disposable run.
## godot --path outputs/OpenCitadel --headless --fixed-fps 60 -s tests/crimson_scenery.gd
const Kit=preload("res://scripts/world/crimson/court_lod.gd")

func find_part(kit:Kit,key:String)->Array:
	for row in kit.batches:
		if row[1]==key and row[0].get_ref()!=null:return row
	return []

func verify():
	await boot()
	for file in ["LOD0.glb","LOD1.glb","LOD2.glb","normal.png","pigment.png","metal.png"]:
		check(not ResourceLoader.has_cached(Kit.ASSETS+file),"title does not load "+file)
	app.start_crimson(354)
	await frames(6)
	bind_game()
	var land=app.world._landscape
	var kit:Kit=land.library
	check(kit.meshes.size()==28,"complete environment kit")
	check(kit.signs.size()==8 and kit.flowers.size()==4,"outer links and pools")
	check(kit.material.get_shader_parameter("districts")==land.stone.get_shader_parameter("districts"),"shared seasonal atlas")
	check(land.water._surface.get_shader_parameter("canopy")==land.stone.get_shader_parameter("canopy"),"shared reflected silhouettes")
	for key in kit.meshes:
		var tiers:Array=kit.meshes[key]
		check(tiers.size()==3,"three LODs for "+key)
		var prev:=2147483647
		for mesh:ArrayMesh in tiers:
			var indices:int=mesh.surface_get_array_index_len(0)
			check(mesh.get_surface_count()==1 and indices>0 and indices<=prev,"indexed surface "+key)
			prev=indices
	app.world.set_environment_quality(2)
	var entry:Vector3=d.layout.spawn
	var tree:=find_part(kit,"god_tree")
	check(not tree.is_empty() and not find_part(kit,"bell_gate").is_empty(),"entrance landmarks")
	if tree.is_empty():
		await close_game()
		quit(1)
		return
	for tile in kit.parcels.values():
		var node=tile[0].get_ref()
		if node and node.visible and not tile[1].is_empty():
			node.hide()
			check(not kit.origin.is_finite(),"hidden tile triggers re-batch")
			node.show()
			break
	if not kit.mobile:
		var sequence:=[0,0,0,1,1,1,2,2,2,1,1,0]
		for cycle in 2:
			var step:=0
			for radius in [8.,12.48,13.,14.,20.8,21.6,23.1,21.4,19.6,18.5,12.3,11.2]:
				kit.update(3.,tree[3]+Vector3.RIGHT*radius,0.,0.,0.)
				check(tree[0].get_ref().mesh==kit.meshes.god_tree[sequence[step]],"tree LOD "+str(radius))
				step+=1
	for tier in [0,1,2]:
		app.world.set_environment_quality(tier)
		check(kit.autumn.multimesh.visible_instance_count==[10,24,42][tier],"leaf quality "+str(tier))
		check(land.veils[6].get_shader_parameter("detailed")== (tier>0),"mist quality "+str(tier))
		check((tier!=0 or tree[2]>0) and not kit.metrics.is_empty(),"active batches")
	check(not land.streams.is_empty() and land.streams[0].get_ref().visible,"flowing tears")
	land.afterglow(4.,0.)
	land.tick(d.elapsed,entry)
	for mat in [kit.material,kit.wind,land.water._surface,land.stone,land.banks]:
		check(is_equal_approx(mat.get_shader_parameter("purity"),1.),"restored water, stone and foliage")
	check(not land.streams[0].get_ref().visible,"tears stop")
	hero.position=d.layout.boss
	app.world.tick(.5,hero)
	var bell:=find_part(kit,"toll")
	land.afterglow(4.,.21)
	land.tick(d.elapsed,hero.position)
	check(not bell.is_empty() and is_equal_approx(bell[0].get_ref().rotation.z,.21),"bell pivot")
	await close_game()
	print("Crimson scenery checks=",checks," failures=",failed)
	quit(int(failed>0))
