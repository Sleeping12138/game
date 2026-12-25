extends "res://tests/forest_spawn.gd"
## godot --headless --fixed-fps 60 -s tests/compact_mountains.gd
## Each of these used to run out of sites on a 240 m mountain map.
func verify():
	var tmp:=DirAccess.create_temp("compact_highlands")
	run=Run.new(tmp.get_current_dir())
	var cfg=Plan.Settings.preset(3)
	cfg.map_width=240
	cfg.map_depth=240
	for seed_number in [32,12,20,354,1012]:
		sample="compact mountains seed %d"%seed_number
		var p:=Plan.new()
		var field:=p.generate(seed_number,cfg)
		check(not field.is_empty(),"valid map")
		if field.is_empty():continue
		check(not field.fallback and field.validation.ok and field.terrain.world_seed==seed_number,"preserve preset and seed")
		check(field.validation.high-field.validation.low>50. and field.has("lookout"),"mountains")
		check(field.spawns.size()==181 and field.spawns.back().kind=="morgas","population")
		check(field.camps.size()==10 and field.guardians.size()==4 and field.mists.size()==6,"encounters")
		check(p.objects.keys().filter(func(k): return k.begins_with("camp_")).size()==10,"no stray chests")
		if seed_number==32:
			var repeat:=Plan.new()
			check(field.retries.is_empty(),"fit on the first landscape")
			check(field==repeat.generate(seed_number,cfg) and p.objects==repeat.objects,"deterministic retry")
		run.new_game(seed_number)
		var d:Dictionary=run.d
		d.layout=field
		d.objects=p.objects
		d.pos=field.spawn
		d.safe_pos=d.pos
		var world:=World.new()
		root.add_child(world)
		world.setup(run)
		var nav:=Nav.new(world,d)
		var hops:=routes(world,nav)
		check_field_chests(world,nav,hops)
		var roster:={}
		for unit in field.spawns:
			check(not roster.has(unit.id),"no duplicate "+unit.id)
			roster[unit.id]=unit
			if unit.kind!="morgas":check(hops.has(Nav.cell(unit.pos)) and nav.passable(Nav.cell(unit.pos),true),"reachable "+unit.id)
		for camp in field.camps:
			check(d.objects[camp.chest].guards==camp.ids and hops.has(Nav.cell(d.objects[camp.chest].pos)),"guarded chest")
			for id in camp.ids:check(roster.has(id),"camp roster")
		for p_mist in field.mists:check(hops.has(Nav.cell(p_mist)),"mist on accessible ground")
		for key in Plan.Statues.IDS:
			var id="statue_"+key
			check(d.objects.has(id),"placed "+id)
			if not d.objects.has(id):continue
			var cell:=Nav.cell(d.objects[id].pos)
			check(Nav.DIRECTIONS.any(func(dir):return hops.has(cell+dir*2)),"can read "+id)
		world.free()
	print("Compact checks=",checks," failures=",failures)
	quit(int(failures>0))
