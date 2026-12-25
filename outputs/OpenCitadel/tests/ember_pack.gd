extends SceneTree
## Run this file externally against --main-pack from an empty working directory.
## It is intentionally not bundled in release exports.
func _initialize():
	check_pack.call_deferred()

func check_pack():
	var base:="res://scripts/combat/ember/"
	var book=JSON.parse_string(FileAccess.get_file_as_string(base+"monsters.json"))
	if not book is Dictionary or book.size()!=25:
		quit(1)
		return
	var models:=0
	var clips:=0
	for key in book:
		var scene=load(base+"models/"+book[key].slug+".glb")
		if scene==null:continue
		var unit=scene.instantiate()
		var anim=unit.find_child("AnimationPlayer",true,false)
		if anim and anim.has_animation("attack") and anim.has_animation("death"):
			clips+=anim.get_animation_list().size()
			models+=1
		unit.free()
	for prop in ["clay_heart","sun_egg","plume_circle","plume_fork","plume_gem","ember_twins_toolr","ember_twins_blades_toolr"]:
		if load(base+"models/"+prop+".glb"):models+=1
	var temp=DirAccess.create_temp("dk_ember_packed")
	if temp==null or not ResourceLoader.exists(base+"runtime.gd") or clips!=180 or models!=32:
		quit(1)
		return
	var main=load("res://scenes/main.tscn")
	var ok:=true
	var icons=load("res://scripts/ui/bag_icons.gd")
	var catalog=load("res://data/ember_loot.gd")
	var gear=load("res://scripts/gear_models.gd")
	var assets=catalog.TROPHIES.keys()+[catalog.SWORD]
	for pair in catalog.ELITES.values():assets.append(pair[1])
	for id in assets:
		ok=ok and icons.EMBER.has(id) and icons.icon(id).get_size()==Vector2(20,20)
	for id in ["whale_plate","maw_helm","chain_blade","return_sword","phoenix_sword"]:
		var mount:=Node3D.new()
		ok=ok and gear.attach(mount,id).mesh.get_surface_count()==1
		mount.free()
	ok=ok and gear.spine(true).shader!=null and assets.size()==22
	print("Ember packed icons=",assets.size()," models=5 shader=",ok)
	for attempt in 2:
		var app=main.instantiate()
		app.test_mode=true
		app.save_folder=temp.get_current_dir()
		app.ember_combat_preview=true
		root.add_child(app)
		await process_frame
		app.start_ember(354)
		for i in 6:await process_frame
		ok=ok and app.live and app.run.d.floor==3 and app.run.d.enemies.size()==49 and app.combat.ember!=null
		var batch=app.world._landscape.studio
		ok=ok and batch.layers.size()==4 and batch.visible_count>0
		for layer in batch.layers:ok=ok and layer.size()==23
		for tex in ["pigment","pore","orm","ember"]:
			ok=ok and batch.mat.get_shader_parameter(tex) is Texture2D
		ok=ok and batch.surface.mat.get_shader_parameter("convection") is Texture2D
		print("Packed foundry LODs=",batch.layers.size()," visible=",batch.visible_count," loaded=",ok)
		if not attempt:ok=ok and app.save()
		else:ok=ok and app.page()=="pause"
		app.sound.stop_all()
		app.free()
		await process_frame
	print("Pack count=",models," clips=",clips," roster=",book.size()," start+resume=",ok)
	quit(0 if ok else 1)
