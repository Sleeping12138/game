extends SceneTree
## Survey persisted parcels independently of the generation flood fill.
const Plan=preload("res://scripts/world/ember/plan.gd")
const W:=210
var errors:=0
var checks:=0
var seed_id:=0

func check(ok:bool,note:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<12:printerr("Seed ",seed_id," ",note)

func key(v:Vector3)->int:
	return floori(v.x)+105+(floori(v.z)+105)*W

func survey(map:Dictionary,sites:Dictionary)->int:
	var levels:=PackedFloat32Array()
	levels.resize(W*W)
	levels.fill(-99.)
	var lava:=0
	var bridges:=0
	var dry:=0
	var seated:=true
	for t in map.tiles:
		for prop in t.decor:
			if prop.pos.y<0. or prop.pos.y>=6.:seated=false
		for z in 8:
			for x in 8:
				var j:=(z+1)*10+x+1
				if t.rock[j]==255:continue
				if t.depth[j]>0.:
					lava+=1
					if t.surface[j]>-.7 or t.ground[j]>=t.surface[j]:check(false,"lava height")
					continue
				if t.trail[j]==255:bridges+=1
				dry+=1
				levels[key(t.pos)+x-4+(z-4)*W]=t.ground[j]
	check(seated,"relic on lava or cliff")
	var queue:=PackedInt32Array([key(map.spawn)])
	var seen:=PackedByteArray()
	seen.resize(W*W)
	seen[queue[0]]=1
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for off in [-1,1,-W,W]:
			var j:int=i+off
			if seen[j] or absf(levels[j]-levels[i])>.32:continue
			queue.append(j)
			seen[j]=1
	for obj in sites.values():check(bool(seen[key(obj.pos)]),"inaccessible "+obj.kind)
	check(bool(seen[key(map.boss)]),"unreachable furnace")
	check(lava>800 and bridges>90,"insufficient channels or crossings")
	check(head>=15200 and map.validation.walkable==map.validation.inner_walkable*2 and float(head)/dry>.95,"disconnected area %d/%d"%[head,dry])
	check(map.spawns.is_empty() and map.guardians.is_empty() and not sites.has("portal"),"unexpected encounter")
	return head

func _initialize():
	var count:=100
	if not OS.get_cmdline_user_args().is_empty():count=int(OS.get_cmdline_user_args()[0])
	var plan:=Plan.new()
	var sizes:={}
	var retries:=0
	var min_cells:=W*W
	for k in count:
		seed_id=(354 if k==0 else k*631)+2*65537
		var map:=plan.generate(seed_id)
		check(not map.is_empty() and not map.fallback and map.biome=="ember","generation")
		if map.is_empty():continue
		retries+=map.retries.size()
		var area:=survey(map,plan.objects)
		min_cells=mini(min_cells,area)
		sizes[area]=true
		if k==0:
			var again:=plan.generate(seed_id)
			check(var_to_bytes(map)==var_to_bytes(again),"non-deterministic terrain")
	# Cutting a road can connect an entire isolated shelf on the last step.
	# Keep the same original city and include this land in the area budget.
	for pair in [[281883,8945],[312802,9219]]:
		seed_id=pair[0]
		var district:=plan.generate(seed_id)
		check(not district.is_empty() and district.retries.is_empty(),"lost the old city during expansion")
		if not district.is_empty():
			check(district.validation.inner_walkable==pair[1] and district.validation.walkable==pair[1]*2,"overflow at district seam")
	check(sizes.size()>=mini(count,10),"insufficient variation")
	print("Ember generation: ",count," seeds, min walkable=",min_cells,", retries=",retries,", area variants=",sizes.size(),", checks=",checks,", failures=",errors)
	quit(int(errors>0))
