extends "res://tests/open_walk.gd"
## Select a real seed per compass direction, approach through the physical field, then
## use the normal sword, interaction and save paths for the cache on the outer rim.
func test():
	temp=ProjectSettings.globalize_path("res://.godot/"+temp.get_file())
	var checked={}
	# Seed 55 used to route the approach through the cracked wall itself.
	for value in [55]+range(1,100):
		var plan=Plan.new()
		plan.generate(value)
		if not plan.objects.has("wall"):continue
		var orientation=plan.objects.wall.normal
		if checked.has(orientation):continue
		await start(value)
		var wall=d.objects.wall
		var target=Hike.Nav.center(Hike.Nav.cell(d.objects.letter.pos-orientation*5.5))
		target.y=world.ground(target)
		print("checking ",value," wall=",wall.pos," approach=",target)
		var path=path_to(target)
		check(not path.is_empty() and path[-1].is_equal_approx(target),"exact walkable approach to hidden wall")
		if faults:break
		for p in path:
			if not await march(p): break
		if faults or not await march(target):break
		for i in 60:await step(orientation)
		check(not wall.used and not world.visible_at(d.objects.letter.pos) and (wall.pos-player.position).dot(orientation)>.6,"wall intact")
		# A tap releases the blade. Holding through all 45 ticks only charges it.
		for i in 45:await step(V,i==0)
		check(wall.used and world.visible_at(d.objects.letter.pos),"break with initial sword")
		if faults: break
		if not await march(d.objects.letter.pos):break
		check(near("letter") and run.read_letter("letter"),"letter")
		if not await march(d.objects.vault.pos):break
		check(near("vault") and run.open_chest("vault"),"treasure")
		snapshot()
		await start(value,true)
		check(d.objects.wall.used and d.objects.letter.used and d.objects.vault.used,"cache persists")
		if not await march(target):break
		checked[orientation]=value
		print("cache round trip ",orientation," seed ",value)
		if checked.size()==4:break
	if room:room.free()
	print("Open cache directions=",checked.size()," failures=",faults)
	quit(int(checked.size()!=4 or faults>0))
