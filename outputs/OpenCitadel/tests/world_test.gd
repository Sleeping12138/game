extends SceneTree
const Plan = preload("res://scripts/world/layout.gd")

class ForcedFailures extends "res://scripts/world/layout.gd":
	func _random_floor(flat=false):
		return super._random_floor(flat) if flat else false

func _initialize():
	if "--preview" in OS.get_cmdline_user_args():
		call_deferred("preview")
		return
	var retries = []
	var fallbacks = []
	var start = Time.get_ticks_msec()
	var areas = {}
	var plan = Plan.new()
	var rooms_visited = 0
	for i in range(1,502):
		var layout = plan.generate(i)
		if layout.is_empty() or not Plan.valid(layout):
			printerr("FAIL path seed ",i)
			quit(1)
			return
		retries.append_array(layout.retries)
		if layout.fallback: fallbacks.append(i)
		if layout.spawns.size()!=Plan.Forest.FIELD_COUNT+1 or layout.spawns.back().id!="morgas" or not plan.objects.has("portal"):
			printerr("FAIL spawns or portal seed ",i)
			quit(1)
			return
		for t in layout.tiles:
			areas[t.kind] = areas.get(t.kind,0)+1
		rooms_visited += layout.tiles.size()
	print("Seeds 1..501: PASS, retries=",retries," fallbacks=",fallbacks," generation+validation ms=",Time.get_ticks_msec()-start," avg modules=",rooms_visited/501.0," areas=",areas)
	var fallback = ForcedFailures.new().generate(14)
	if not fallback.get("fallback",false) or fallback.retries.size()!=4 or not Plan.valid(fallback):
		printerr("FAIL forced generation fallback")
		quit(1)
		return
	print("Injected invalid layouts ",fallback.retries," fallback valid, modules=",fallback.tiles.size())
	for sample in [1,14,354,101]:
		var repeat = Plan.new()
		var first = plan.generate(sample)
		var second = repeat.generate(sample)
		if first!=second or plan.objects!=repeat.objects:
			printerr("FAIL reproducibility seed ",sample)
			quit(1)
			return
	print("Repeated layout and object identity PASS")
	call_deferred("exercise")

func exercise():
	var run = preload("res://scripts/run/run.gd").new("user://test_world")
	var W = preload("res://scripts/world/world.gd")
	var H = preload("res://scripts/knight.gd")
	for seed_value in [101,354,14,1]:
		run.new_game(seed_value)
		var w = W.new()
		var hero = H.new()
		root.add_child(w)
		root.add_child(hero)
		var start = Time.get_ticks_usec()
		w.setup(run)
		print("World ",seed_value," setup ms ",(Time.get_ticks_usec()-start)/1000.0)
		var d = run.d
		assert(w.visible_at(d.pos) and not w.visible_at(d.layout.boss))
		assert(w.is_safe(d.objects.shop.pos) and w.is_safe(d.objects.forge.pos))
		for t in d.layout.tiles:
			assert(absf(w.ground(t.pos)-t.pos.y)<.02)
			if t.kind=="boss": continue
			if t.kind=="hidden": d.objects.wall.used = true
			hero.position=t.pos
			w.tick(.1,hero)
		hero.position = d.layout.boss
		w.tick(.1,hero)
		# A world-only preview has no combat controller to initiate a fight.
		assert(not d.locked and not d.boss_dead and d.enemies.is_empty())
		assert(not w.active(d.objects.portal) and not run.can_exit_floor())
		hero.position += Vector3(10,4,10)
		w.tick(.1,hero)
		assert(not w.in_arena(hero.position) and not d.locked)
		hero.position.y = -6
		w.tick(.1,hero)
		assert(hero.position.is_equal_approx(d.safe_pos+Vector3.UP*.08) and not d.locked and d.hp==d.base.hp-12)
		d.boss_dead = true
		d.angel = true
		w.tick(.4,hero)
		assert(w.active(d.objects.portal) and run.can_exit_floor() and w.is_safe(d.objects.angel.pos))
		print("World ",seed_value," all modules ms ",(Time.get_ticks_usec()-start)/1000.0)
		if "--walk" in OS.get_cmdline_user_args():
			await physical(w,hero,d)
		w.free()
		hero.free()
		await process_frame
	quit(int(_failures>0))

var _failures = 0

func walk_segment(w,h,from,to,jump: bool):
	h.position = from+Vector3.UP*.02
	h.velocity = Vector3.ZERO
	var direction = (to-from)*Vector3(1,0,1)
	var length = direction.length()
	direction = direction.normalized()
	await physics_frame
	w.tick(.0167,h)
	await physics_frame
	h.move_step(1.0/60,Vector3.ZERO,false,5,false)
	await physics_frame
	h.move_step(1.0/60,Vector3.ZERO,false,5,false)
	for i in (95 if jump else 315):
		await physics_frame
		var command = direction if (to-h.position).dot(direction)>.07 else Vector3.ZERO
		h.move_step(1.0/60,command,jump and i==0,5,false)
		w.tick(1.0/60,h)
		if h.position.distance_to(to)<.20 and h.is_on_floor():
			return
		if h.position.y < -1.5: break
	printerr("FAIL ",from," -> ",to," actual=",h.position," jump=",jump, " length=",length)
	_failures+=1

func physical(w,h,d):
	var pads = []
	var count = 0
	for t in d.layout.tiles:
		if t.kind=="platform":
			pads.append(t.pos)
		if not t.has("axis"): continue
		var a = d.layout.tiles[t.src].pos
		var b = d.layout.tiles[t.dst].pos
		await walk_segment(w,h,a,b,false)
		count+=1
		await walk_segment(w,h,b,a,false)
		count+=1
	var diff = ((pads[1]-pads[0])*Vector3(1,0,1)).normalized()
	for i in 3:
		var link = d.layout.links.filter(func(e): return d.layout.tiles[e[1]].pos==pads[i])[0]
		var src = d.layout.tiles[link[0]]
		var src_edge = src.pos+diff*(src.size.x*.5-.57)
		var dst_edge = pads[i]-diff*1.03
		await walk_segment(w,h,src_edge,pads[i],true)
		await walk_segment(w,h,dst_edge,src_edge-diff*.46,true)
	print("CharacterBody3D terrain routes ",d.seed," walked=",count," jumped=6 cumulative failures=",_failures)

func preview():
	var view = preload("res://scripts/view.gd").new()
	var run = preload("res://scripts/run/run.gd").new("user://world_preview")
	root.add_child(view)
	run.new_game(354)
	view.world.setup(run)
	var d = run.d
	var pos = [d.pos,d.objects.altar.pos,d.objects.oath_1.pos,d.objects.wall.pos,
		d.objects.letter.pos,d.layout.boss,d.objects.shop.pos,d.objects.forge.pos]
	for i in pos.size():
		if i==3: d.objects.wall.used=true
		view.player.position=pos[i]
		view.world.tick(.6,view.player)
		view.player.pose(.0167,false,-1,false)
		view.follow(.0167,true)
		for frame in 4: await RenderingServer.frame_post_draw
		view.viewport.get_texture().get_image().save_png("user://world_"+str(i)+".png")
	print(ProjectSettings.globalize_path("user://"))
	quit()
