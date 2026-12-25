extends RefCounted
## One-time relocation of the original v7 foundry. The run store caches a
## compressed layout by identity, so publish a fresh layout only after the
## new floor has passed generation and population checks.
const Plan=preload("plan.gd")
const Population=preload("population.gd")
const Book=preload("res://scripts/combat/ember/roster.gd")
var plan:=Plan.new()

func _clear(p:Vector2)->bool:
	if not p.is_finite() or maxf(absf(p.x),absf(p.y))>95.:return false
	for x in [-.42,0.,.42]:
		for z in [-.42,0.,.42]:
			if not plan.seen[Plan.index(p+Vector2(x,z))]:return false
	return true

func _landing(at:Vector3,rescue:=false)->Vector3:
	var p:=Vector2(at.x,at.z)
	if _clear(p) and (not rescue or _stable(p)):return plan._xyz(p)
	if not p.is_finite():return Vector3.ZERO
	var best:=INF
	var here:=Vector2.ZERO
	for r in [3,8,18,36]:
		for x in range(floori(p.x)-r,floori(p.x)+r+1):
			for z in range(floori(p.y)-r,floori(p.y)+r+1):
				var q:=Vector2(x+.5,z+.5)
				var d:=q.distance_squared_to(p)
				if d<best and _clear(q) and _stable(q):
					best=d
					here=q
		if best<INF:break
	return plan._xyz(here)

func _stable(p:Vector2)->bool:
	var i:=Plan.index(p)
	for off in Plan.DIR:
		if not plan.seen[i+off] or absf(plan.height[i+off]-plan.height[i])>.32:return false
	return true

func _arena(record:Dictionary,delta:Vector3):
	# Move only world points. Directions, timings, remaining hits and damage
	# belong to the existing encounter and survive the change in floor height.
	for k in ["at","from","a","b","origin","target","last","to"]:
		if record.get(k) is Vector3:record[k]+=delta
	for k in ["safe","traces"]:
		if record.has(k):
			for i in record[k].size():record[k][i]+=delta

func _combat(state:Dictionary,layout:Dictionary,delta:Vector3):
	var points:={}
	for s in layout.spawns:points[s.id]=s.pos
	for j in Book.FEATHER_SITES.size():
		points["tail_"+str(j)]=layout.boss+Book.FEATHER_SITES[j]
	for e in state.enemies.values():
		if not points.has(e.id):continue
		e.home=points[e.id]
		if e.rank==2 or e.get("owner","")=="ember_boss":
			e.pos=e.pos+delta if state.locked else e.home
			_arena(e.get("move_data",{}),delta)
		else:
			# Old field wind-ups may be aimed through a wall or over a new gap.
			# Reset their spatial effects only. Never create another enemy or kill.
			e.pos=e.home
			e.aggro=false
			e.erase("move_data")
			e.erase("v3_air")
			e.recoil=Vector3.ZERO
			e.lift=0.
			if not e.dead:e.mode="idle"
		e.last=e.pos
		e.aim=e.pos
	var field:Dictionary=state.combat.get("foundry",{})
	if field.is_empty():return
	if state.locked:
		_arena(field,delta)
		for k in ["zones","waves","links","shots"]:
			for record in field.get(k,[]):_arena(record,delta)
		for pair in field.get("embers",[]):
			pair[0]+=delta
			pair[1]+=delta
	else:
		for k in ["shots","zones","waves","links","embers","hits"]:
			if field.has(k):field[k].clear()
		field.traces=[state.pos,state.pos,state.pos]

func apply(state:Dictionary)->bool:
	var previous:Dictionary=state.layout
	if previous.get("biome")!="ember" or previous.get("ember_city",0)>=Plan.VERSION:return true
	var fights:bool=previous.get("ember_encounters",false)
	var layout:=plan.generate(previous.terrain.get("world_seed",state.seed+2*65537))
	if layout.is_empty() or (fights and not Population.new().populate(plan,layout)):return false
	# City v1 already has fixed 8 m parcel IDs, the same arena and bridge.
	# Every previous dry cell is retained. The combat controller only creates
	# IDs absent from both the actor snapshot and the defeated ledger.
	if previous.get("ember_city",0)==1:
		if previous.boss!=layout.boss or previous.tiles.size()!=layout.tiles.size():return false
		for key in previous.districts:
			if layout.districts.get(key)!=previous.districts[key]:return false
		state.layout=layout
		return true
	var delta:Vector3=layout.boss-previous.boss
	var surveyed:={}
	for tile in previous.tiles:
		if state.seen.has(tile.id) and plan.parcels.has(tile.cell):
			var replacement:Dictionary=plan.parcels[tile.cell]
			if not replacement.get("background_only",false):surveyed[replacement.id]=true
	for key in state.objects:
		var record:Dictionary=state.objects[key]
		if plan.objects.has(key):record.pos=plan.objects[key].pos
		elif key=="portal" and fights:record.pos=layout.ember_exit
		elif key=="angel" and fights:record.pos=layout.ember_angel
		elif record.has("pos"):record.pos=_landing(record.pos)
	if fights and state.locked:
		state.pos+=delta
		state.safe_pos=_landing(state.get("safe_pos",previous.boss)+delta,true)
		if state.safe_pos.distance_to(layout.boss)>layout.arena_radius:state.safe_pos=layout.boss
	else:
		state.pos=_landing(state.pos)
		state.safe_pos=_landing(state.get("safe_pos",state.pos),true)
		state.motion=Vector3.ZERO
		state.jumps=0
	if state.combat.has("dropped_weapon"):
		var at:Vector3=state.combat.dropped_weapon
		state.combat.dropped_weapon=_landing(at+delta if state.locked else at)
	if fights:_combat(state,layout,delta)
	state.layout=layout
	state.seen=surveyed
	state.ember_drawbridge=false
	return true
