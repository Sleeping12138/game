extends RefCounted
## Place on the same flood-filled cells as the terrain validation. A separate
## pass runs after decorating, so enabling combat doesn't consume the map RNG.
const Plan=preload("res://scripts/world/crimson/plan.gd")
const Outer=preload("res://scripts/world/crimson/perimeter.gd")
const Roster=preload("res://scripts/combat/crimson/roster.gd")
var plan:Plan
var spawns:=[]
var services:=PackedVector2Array()

func populate(p:Plan,layout:Dictionary)->bool:
	plan=p
	for o in p.objects.values():
		services.append(Vector2(o.pos.x,o.pos.z))
	var h:Dictionary=p.hubs
	var sites:={
		5:Vector2(5.5,-5.5),12:Vector2(-2,-16),19:Vector2(-9,-16),
		2:Vector2(12.5,.5),16:Vector2(18.5,-1.5),13:Vector2(16,-9),
		1:Plan.local(0,10),9:Plan.local(2,16),
		4:Vector2(-3,15),15:Vector2(7,19),20:Vector2(1,26),
		3:h.grove,7:h.grove.lerp(h.shop,.49),8:h.grove.lerp(h.cache_a,.44),
		17:h.cache_a+Plan.NORTH*6.,10:h.master.lerp(h.belfry,.4),
		14:h.master.lerp(h.altar,.51),18:h.cache_b-Plan.NORTH*7.,
		11:h.belfry.lerp(h.cache_b,.37),21:h.belfry-Plan.NORTH*18.+Plan.EAST*5.
	}
	for id in sites:
		var pt:=_find(id,sites[id])
		if not pt.is_finite():
			push_error("Missing legal river spawn %d"%id)
			return false
		_add(id,pt)
	for slot in Outer.PATROL.size():
		var id:int=Outer.PATROL[slot]
		var pt:=_find(id,plan.outer.bends[slot],true)
		if not pt.is_finite():
			push_error("Missing outer court placement %d"%slot)
			return false
		spawns.append({"kind":Outer.kind(slot),"id":Outer.actor_id(slot),"pos":pt})
	_add(22,layout.boss)
	if spawns.size()!=Roster.ROWS.size()+Outer.PATROL.size():return false
	layout.spawns=spawns
	layout.procession=1
	layout.arena_radius=preload("res://scripts/world/boss_arena.gd").CRIMSON
	layout.crimson_exit=_portal_site()
	return layout.crimson_exit.is_finite()

func _portal_site()->Vector3:
	# Keep the arch off the reward line, clear of the belfry and reachable
	# even where a tributary or a change in elevation cuts across the rim.
	for offset in [Vector2(3.85,-3.55),Vector2(-3.85,-3.55),Vector2(5.25,-1.75),Vector2(-5.25,-1.75),Vector2(0,-5.)]:
		var at:=plan.summit+Plan.local(offset.x,offset.y)
		var point:=plan._xyz(at)
		var clear:=true
		for z in range(-1,2):
			for x in range(-1,2):
				var i:=Plan.index(at+Vector2(x,z))
				if not plan.seen[i] or plan.blocked[i] or plan.solid[i] or plan.water[i]>0. or absf(plan.height[i]-point.y)>.2:
					clear=false
		if clear:return point
	return Vector3.INF

func _add(id:int,at:Vector3):
	var key:="crimson_%02d"%id
	assert(Roster.ROWS.has(key))
	spawns.append({"kind":key,"id":"crimson_boss" if id==22 else key,"pos":at})

func _find(id:int,focus:Vector2,outside:=false)->Vector3:
	var wet:=id in [5,12]
	var best:=Vector3.INF
	var score:=INF
	var large:=id>=16
	for radius in [6,14,27]:
		var center:=Vector2i(focus.floor())
		for z in range(center.y-radius,center.y+radius+1):
			for x in range(center.x-radius,center.x+radius+1):
				if absi(x)>95 or absi(z)>95:continue
				var i:=Plan.cell(x,z)
				if outside!=bool(plan.outer.mask[i]):continue
				if plan.blocked[i] or plan.solid[i] or plan.road[i]==255:continue
				var q:=Plan.point(i)
				if q.length()<(6.6 if wet else 9.) or q.distance_to(plan.summit)<preload("res://scripts/world/boss_arena.gd").CRIMSON+2.:continue
				var y:float=plan.height[i]
				if wet:
					if plan.water[i]<=0. or plan.water[i]>1.3:continue
					if not outside and (id==12)!=(plan.waterline[i]<-1.):continue
					y=plan.waterline[i]-.075
				elif not plan.seen[i] or plan.water[i]>0. or (not outside and not plan.outer.original[i]):continue
				var cost:=q.distance_squared_to(focus)
				if cost>=score:continue
				var ok:=true
				for site in services:
					if site.distance_to(q)<6.:ok=false
				for a in spawns:
					if q.distance_to(Vector2(a.pos.x,a.pos.z))<(10. if outside else (6.2 if large else 4.6)):ok=false
				if not ok:continue
				var clear:=0
				var shore:=false
				var open_core:=true
				for dz in range(-2,3):
					for dx in range(-2,3):
						var k:=i+dx+dz*Plan.N
						if not outside and plan.outer.mask[k]:continue
						if (plan.blocked[k] or plan.solid[k] or plan.water[k]>0.) and dx*dx+dz*dz<=2:open_core=false
						if plan.seen[k] and plan.water[k]<=0. and not plan.blocked[k]:
							if dx*dx+dz*dz<=5 and absf(y-plan.height[k])<.42:shore=true
							if absf(y-plan.height[k])<.35:clear+=1
				if wet and not shore:continue
				if not wet:
					if clear<(15 if large or outside else 6) or (large and not open_core and radius<27):continue
					if large and plan.reserved[i]:cost+=12.
					if id==16 and plan.road[i]==0:cost+=8.
					if large:
						# Test the oblique camera ray too. A perfectly clear
						# footprint can still be hidden behind a foreground tree.
						for step in range(2,7):
							if plan.blocked[Plan.index(q-Plan.NORTH*step)]:cost+=9.
					cost+=float(25-clear)*(.67 if large else .18)
				if cost<score:
					score=cost
					best=Vector3(q.x,y,q.y)
		if best.is_finite():break
	return best
