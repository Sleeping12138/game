extends "res://tests/forest_spawn.gd"
## godot --headless --fixed-fps 60 -s tests/nightmare_world_test.gd
## Use the runtime collision grid and the same pre-shrine flood as the normal roster.

func inspect_nightmare(key:int):
	sample="nightmare seed=%d"%key
	run.new_game(key)
	var world:=World.new()
	root.add_child(world)
	world.setup(run)
	var d:Dictionary=run.d
	var layout:Dictionary=d.layout
	var nav:=Nav.new(world,d)
	var hops:=routes(world,nav)
	check_field_chests(world,nav,hops)
	var guards:={}
	var counts:={}
	var by_id:={}
	var ambushes:={}
	var chests:={}
	check(layout.spawns.size()==361 and layout.spawns.back().kind=="morgas","population and boss")
	check(layout.camps.size()==20 and layout.guardians.size()==4,"camps and guardians")
	check(layout.mists.size()==12,"mist count")
	for s in layout.spawns:
		check(not by_id.has(s.id),"unique "+s.id)
		by_id[s.id]=s
		if s.kind=="morgas": continue
		var cell:=Nav.cell(s.pos)
		check(nav.passable(cell,true) and hops.has(cell) and absf(nav.floor_y(cell)-s.pos.y)<.001,"reachable "+s.id)
		if Data.TYPES[s.kind].rank==1:
			counts[s.kind]=counts.get(s.kind,0)+1
			if counts[s.kind]==1 and s.kind in Plan.Forest.GUARDIANS: guards[s.kind]=s.id
		if s.get("ambush",false):
			var site:Vector3=layout.mists[s.mist]
			check(nav.direct(site,s.pos) and (site-s.pos).length()<3.2,"ambush approach")
			ambushes[s.mist]=ambushes.get(s.mist,0)+1
	check(guards==layout.guardians and counts.size()==6,"only the four original blessing holders")
	for kind in Plan.Forest.ELITES: check(counts.get(kind,0)==(4 if kind in Plan.Forest.GUARDIANS else 2),"camps for "+kind)
	for camp in layout.camps:
		var chest:Dictionary=d.objects[camp.chest]
		var leader:Dictionary=by_id[camp.ids[0]]
		check(leader.pos==camp.pos and leader.kind in Plan.Forest.ELITES,"elite leads camp")
		check(not chests.has(chest.group) and chest.kind=="chest" and not chest.used,"unique unopened chest")
		chests[chest.group]=true
		check(chest.guards==camp.ids and camp.ids.size() in [3,4],"complete guard list")
		check(hops.has(Nav.cell(chest.pos)) and nav.direct(camp.pos,chest.pos),"reachable chest")
		for id in camp.ids.slice(1):
			var escort:Dictionary=by_id[id]
			check(escort.group==leader.group and Data.TYPES[escort.kind].rank==0 and nav.direct(camp.pos,escort.pos),"connected escort")
	for n in layout.mists.size():
		check(ambushes.get(n,0)==2 and hops.has(Nav.cell(layout.mists[n])),"two ambushers per mist")
	for site in layout.mists+layout.camps.map(func(c):return c.pos):
		check((site*FLAT).length()>35. and not world.visible_at(site),"outside entrance")
		check(((site-layout.boss)*FLAT).length()>20.,"outside shrine")
		for target in layout.objectives:
			check(((site-target)*FLAT).length()>12.,"clear of objectives")
	# World.setup adds the master after terrain generation.
	var master:=Vector3(-2.7,0.,-1.35)+Vector3(layout.spawn)
	master.y=world.ground(master)
	world.free()
	if key==354:
		check(run.save() and run.restore(),"nightmare save")
		check(run.d.nightmare and run.d.layout==layout and run.d.objects==d.objects,"preserve camps on restore")
		var normal:=Plan.new().generate(key,null,false)
		check(not normal.has("camps") and not normal.has("guardians") and not normal.has("mists"),"normal layout")
		check(normal.spawns.slice(0,2)==layout.spawns.slice(0,2),"same tutorial encounters")
		var repeat:=Plan.new()
		var rebuilt:=repeat.generate(key)
		repeat.objects.master={"kind":"master","pos":master,"used":false}
		check(rebuilt==layout and repeat.objects==d.objects,"deterministic default generation")

func verify():
	folder=ProjectSettings.globalize_path("user://nightmare_world_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	run=Run.new(folder)
	for key in [1,14,354,888]: inspect_nightmare(key)
	for slot in ["run","profile"]: run._store.clear(slot)
	DirAccess.remove_absolute(folder)
	print("Nightmare world checks=",checks," failures=",failures)
	quit(int(failures>0))
