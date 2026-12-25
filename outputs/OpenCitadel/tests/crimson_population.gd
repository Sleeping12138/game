extends SceneTree
const Plan=preload("res://scripts/world/crimson/plan.gd")
const Encounters=preload("res://scripts/world/crimson/encounters.gd")
const Run=preload("res://scripts/run/run.gd")
const Enemies=preload("res://data/enemies.gd")

func _initialize():
	for n in 100:
		var seed_value:=354+65537*3+n*173
		var p=Plan.new()
		var map:Dictionary=p.generate(seed_value)
		if map.is_empty() or not Encounters.new().populate(p,map) or map.spawns.size()!=42 or not Run.valid_crimson_layout(map):
			printerr("Missing encounters ",seed_value)
			quit(1)
			return
		var exit_point:=Vector2(map.crimson_exit.x,map.crimson_exit.z)
		for z in range(-1,2):
			for x in range(-1,2):
				var spot:=Plan.index(exit_point+Vector2(x,z))
				if not p.seen[spot] or p.blocked[spot] or p.solid[spot] or p.water[spot]>0. or absf(p.height[spot]-map.crimson_exit.y)>.2:
					printerr("Obstructed belfry portal ",seed_value)
					quit(1)
					return
		if map.validation.walkable!=2*map.validation.inner_walkable or map.fallback:
			printerr("Wrong reachable area ",seed_value," ",map.validation)
			quit(1)
			return
		var seen:={}
		var types:={}
		var ranks:=[0,0,0]
		var positions:=PackedVector2Array()
		for e in map.spawns:
			var pt:=Vector2(e.pos.x,e.pos.z)
			var i:=Plan.index(pt)
			var wet:bool=e.kind in ["crimson_05","crimson_12"]
			if not Enemies.allowed(map,e.kind) or e.kind=="crimson_06" or seen.has(e.id) or pt.length()<6.6 or (not wet and not p.seen[i]) or wet!=(p.water[i]>0.):
				printerr("Unreachable or invalid spawn ",seed_value," ",e)
				quit(1)
				return
			seen[e.id]=true
			types[e.kind]=true
			ranks[Enemies.stats(e.kind).rank]+=1
			var extra:bool=e.id.begins_with("court_road_")
			if extra!=bool(p.outer.mask[i]) or (extra and (p.blocked[i] or pt.length()<60.)):
				printerr("Misplaced patrol ",seed_value," ",e)
				quit(1)
				return
			for q in positions:
				if pt.distance_to(q)<(10. if extra else 4.6):
					printerr("Overlapping spawns ",seed_value," ",e)
					quit(1)
					return
			positions.append(pt)
			for obj in p.objects.values():
				if pt.distance_to(Vector2(obj.pos.x,obj.pos.z))<6.:
					printerr("Service obstruction ",seed_value," ",e)
					quit(1)
					return
		if ranks!=[35,6,1] or types.size()!=21 or not seen.has("crimson_boss"):
			printerr("Bad distribution ",seed_value," ",ranks)
			quit(1)
			return
		if n%20==19:print("checked seeds ",n+1)
	print("PASS 100 seeds, 4200 placements, 2x dry area")
	quit()
