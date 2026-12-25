extends SceneTree
const Plan=preload("res://scripts/world/ember/plan.gd")
const Spawns=preload("res://scripts/world/ember/population.gd")
const Enemies=preload("res://data/enemies.gd")
func _initialize():
	var count:=0
	for k in 100:
		var seed_value:=354+65537*2+k*173
		var p=Plan.new()
		var map=p.generate(seed_value)
		if map.is_empty() or not Spawns.new().populate(p,map) or map.spawns.size()!=49 or not Spawns.Book.complete(map):
			printerr("Incomplete population ",seed_value)
			quit(1)
			return
		if map.validation.walkable!=2*map.validation.inner_walkable or map.ember_city!=Plan.VERSION:
			printerr("City size ",seed_value,map.validation)
			quit(1)
			return
		for key in Plan.Outer.SITES:
			var pos:Vector2=p.hubs[key]
			if not p.seen[Plan.index(pos)] or p.inner_seen[Plan.index(pos)]:
				printerr("Unreachable workyard ",key," ",seed_value)
				quit(1)
				return
		var seen:={}
		var ranks:=[0,0,0]
		for e in map.spawns:
			var pt:=Vector2(e.pos.x,e.pos.z)
			if not p.seen[Plan.index(pt)] or pt.length()<10. or not Enemies.allowed(map,e.kind) or seen.has(e.id):
				printerr("Unreachable ",seed_value, e)
				quit(1)
				return
			var row=Spawns.Book.stats(e.kind)
			ranks[row.rank]+=1
			if e.id.begins_with("rim_")==bool(p.inner_seen[Plan.index(pt)]):
				printerr("Wrong circuit ",seed_value,e)
				quit(1)
				return
			if e.id.begins_with("rim_") and row.id in [2,16,18]:
				var i:=Plan.index(pt)
				var shore:=false
				for offset in Plan.DIR:
					if p.water[i+2*offset]>0. or p.water[i+3*offset]>0.:shore=true
				if not shore:
					printerr("Dry river post ",seed_value,e)
					quit(1)
					return
			for side in 12:
				var edge=pt+Vector2.from_angle(side*TAU/12.)*row.r*.89
				if not p.seen[Plan.index(edge)]:
					printerr("Blocked footprint ",seed_value,e)
					quit(1)
					return
			if row.id in [15,22]:
				var closest:=INF
				for fire in map.ember_fires:
					closest=minf(closest,pt.distance_to(Vector2(fire.x,fire.z)))
				if closest>(4. if row.id==15 else 7.):
					printerr("Disconnected flame ",seed_value,e)
					quit(1)
					return
			if row.id==23:
				var brother:Vector3=map.spawns[map.spawns.find(e)+1].pos
				if brother.distance_to(e.pos)>=7. or map.spawns[map.spawns.find(e)+1].id!=Spawns.Book.twin_id(e.id,23):
					printerr("Separated twins ",seed_value,e)
					quit(1)
					return
			seen[e.id]=true
			for key in ["master","shop","forge"]:
				if pt.distance_to(p.hubs[key])<6.:
					printerr("Unsafe ",seed_value,e)
					quit(1)
					return
			count+=1
		if ranks!=[32,16,1]:
			printerr("Wrong rank distribution ",ranks)
			quit(1)
			return
		var sites:=[map.ember_exit,map.ember_angel]
		for i in 72:
			var point:Vector3=map.boss+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/72.)*(map.arena_radius-.32)
			if not p.seen[Plan.index(Vector2(point.x,point.z))] or not is_equal_approx(p.height[Plan.index(Vector2(point.x,point.z))],map.boss.y):
				printerr("Obstructed arena ",seed_value," at ",point)
				quit(1)
				return
		for delta in Spawns.Book.FEATHER_SITES:
			var here:Vector3=map.boss+delta
			sites.append(here)
			for side in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:sites.append(here+side*.68)
		for pt in sites:
			if not p.seen[Plan.index(Vector2(pt.x,pt.z))]:
				printerr("Unreachable encounter object or approach ",seed_value,pt," offset=",pt-map.boss)
				quit(1)
				return
		if k==0:print(map.spawns)
		if k%20==19:print("checked seeds ",k+1)
	print("PASS 100 seeds, ",count," combat bodies")
	quit()
