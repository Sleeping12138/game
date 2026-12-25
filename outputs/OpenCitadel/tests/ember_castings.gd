extends "res://tests/ember_transition.gd"
## The real campaign path uses a temporary profile. Pass -- --touch for the
## mobile budget. EMBER_CAST_SHOTS optionally names a folder for HUD captures.
const MESH_BANK="res://assets/environment/ember/v003/lod%d_mesh.glb"
var last_batch:WeakRef

func ready_to_play():
	for i in 4:
		check(not ResourceLoader.has_cached(MESH_BANK%i),"no foundry assets on floor two")
	await super.ready_to_play()

func check_art():
	var land=app.world._landscape
	var batch=land.studio
	last_batch=weakref(batch)
	check(batch.layers.size()==4 and batch.buckets.size()==92,"four mesh libraries")
	check(batch.skyline.size()==28 and batch.counts.has("Warden"),"entrance and 28 districts")
	check(batch.mobile==(OS.has_feature("mobile") or "--touch" in args),"platform profile")
	for lod in 4:
		check(batch.layers[lod].size()==23,"library "+str(lod))
		for key in batch.layers[0]:
			var mesh=batch.layers[lod][key]
			var node=batch.buckets[key+str(lod)]
			check(node.multimesh.mesh==mesh and node.material_override==batch.mat,"shared atlas "+key)
			var format=mesh.surface_get_format(0)
			check((format&Mesh.ARRAY_FORMAT_TANGENT)!=0 and (format&Mesh.ARRAY_FORMAT_TEX_UV)!=0,"UV/tangent "+key)
	var original=land.tier
	var profile=hash(d.layout)
	for tier in [2,0,1,2]:
		land.set_quality(tier)
		land.tick(d.elapsed,hero.position)
		check(batch.visible_count>0 and batch.visible_count<batch.count,"local castings")
		check(land.cinders.visible==(tier>0) and batch.surface.clouds.visible==(tier>0),"smoke budget")
		var total:=0
		var highest:=0
		for key in batch.buckets:
			var bucket=batch.buckets[key]
			if bucket.visible:
				total+=bucket.multimesh.visible_instance_count
				if key.ends_with("0"):highest+=bucket.multimesh.visible_instance_count
		check(total==batch.visible_count,"instance count")
		if batch.mobile or tier==0:check(highest==0,"restrict close LOD")
		elif tier==2 and hero.position.distance_to(d.layout.spawn)<1.:
			check(batch.buckets.Circlet0.visible,"detailed seal at the entrance")
	land.set_quality(original)
	land.tick(d.elapsed,hero.position)
	check(hash(d.layout)==profile,"switching quality never changes the layout")
	print("Campaign casts=",batch.count," visible=",batch.visible_count," mobile=",batch.mobile)

func test_third():
	check(app._preview_floor==0 and d.floor==3,"campaign entry")
	check_art()
	var dest=OS.get_environment("EMBER_CAST_SHOTS")
	if not dest.is_empty() and DisplayServer.get_name()!="headless":
		DisplayServer.window_set_input_event_callback(Callable())
		# Let the inherited disk rollback probe and its 2.5 s toast finish.
		for i in 165:await process_frame
		app.follow(0.,true)
		app.ui.refresh_play()
		app.ui.queue_redraw()
		app.draw_once()
		for i in 6:await process_frame
		await RenderingServer.frame_post_draw
		var name="campaign-touch.png" if app.pad.mobile else "campaign.png"
		check(root.get_texture().get_image().save_png(dest.path_join(name))==OK,"campaign capture")
	await super.test_third()

func reload_floor(expected:=3):
	await super.reload_floor(expected)
	if expected==3:
		check(last_batch.get_ref()==null,"previous renderer released on reload")
		check_art()

func check_fourth():
	await process_frame
	check(last_batch.get_ref()==null,"foundry batches released on floor four")
	await super.check_fourth()
