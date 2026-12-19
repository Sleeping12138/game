extends "res://tests/open_walk.gd"
## Select a real seed per compass direction, approach through the physical field, then
## use the normal sword, interaction and save paths for the cache on the outer rim.
func test():
	temp=ProjectSettings.globalize_path("res://.godot/"+temp.get_file())
	var checked={}
	for value in range(1,100):
		var plan=Plan.new()
		plan.generate(value)
		if not plan.objects.has("wall"):continue
		var orientation=plan.objects.wall.normal
		if checked.has(orientation):continue
		await start(value)
		var wall=d.objects.wall
		var target=wall.pos-orientation*4.
		var data=scan(d.layout,d.objects,false)
		for p in path_to(data.prev,approach(data.prev,target)):
			if not await march(p): break
		if faults or not await march(target):break
		for i in 60:await step(orientation)
		check(not wall.used and not world.visible_at(d.objects.letter.pos) and (wall.pos-player.position).dot(orientation)>.6,"wall intact")
		for i in 45:await step(V,true)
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
