extends RefCounted
## The path flood in TerracedPlan is authoritative. Search around landmarks,
## using the same cell centres, step limit and blocked mask, never bare RNG.
const Book=preload("res://scripts/combat/ember/roster.gd")
const Plan=preload("res://scripts/world/ember/plan.gd")
const POSTS={
 1:Vector2(-1,-12), 2:Vector2(40,4), 3:Vector2(5,-18),4:Vector2(-16,0),
 5:Vector2(15,-10),6:Vector2(-29,-7),7:Vector2(23,-6),8:Vector2(-11,-32),
 9:Vector2(-20,-32),10:Vector2(-29,19),11:Vector2(17,-47),12:Vector2(-51,-25),
 13:Vector2(-48,-8),14:Vector2(44,20),15:Vector2(5,39),16:Vector2(52,-27),
 17:Vector2(-54,-37),18:Vector2(41,42),19:Vector2(-19,-61),20:Vector2(59,19),
 21:Vector2(28,-57),22:Vector2(14,61),23:Vector2(-9,29)}
const LANDMARK={17:"cache_a",18:"depot",19:"shaft",20:"cache_b",21:"altar",22:"cache_c",23:"viaduct"}
# The second instance of a family has its own workyard. Patrols marked
# with two yards guard the road between them instead of piling onto an elite.
const OUTPOSTS={
	18:["wharf"],16:["landing"],2:["dike"],22:["maw"],19:["sentence"],17:["quench"],
	20:["stocks"],21:["pyre"],23:["twin_rail"],5:["race"],4:["bastion"],12:["watch"],
	3:["coal"],7:["bellows"],9:["stamps"],10:["winch"],1:["twin_rail","race"],
	6:["quench","bellows"],8:["stamps","quench"],11:["pyre","coal"],
	13:["stocks","landing"],14:["sentence","stamps"],15:["maw","watch"]}
var outer:=false
var placed:=[]
var points:=[]
var centers:=[]
var plan
func free_cell(p:Vector2,margin:float)->bool:
	if maxf(absf(p.x),absf(p.y))>=96.:return false
	var cell:=Plan.index(p)
	if not plan.seen[cell] or outer==bool(plan.inner_seen[cell]):return false
	if p.length()<10.5 or p.distance_to(plan.summit)<Plan.Arena.EMBER_MOAT+1.5:return false
	for q in centers:
		if p.distance_squared_to(q)<59.:return false
	for q in points:
		if q.distance_squared_to(p)<margin*margin:return false
	# Keep the plate, both bridge landings and the gap clear for the player.
	var local:Vector2=p-plan.hubs.cache_b
	if absf(local.x)<3.15 and absf(local.y)<11.4:return false
	if absf(local.y)<2.6 and local.x> -10.3 and local.x<0.:return false
	for id in ["cache_a","cache_b","cache_c","altar"]:
		if p.distance_squared_to(plan.hubs[id])<6.25:return false
	for dir in [-1,1,-Plan.N,Plan.N,Plan.N+1,Plan.N-1,-Plan.N+1,-Plan.N-1]:
		if not (plan.seen if outer else plan.inner_seen)[cell+dir]:return false
	return true

func post(i:int,target:Vector2,margin:float)->Vector2:
	var shore:=i in [2,16,18]
	var best:=Vector2.INF
	var score:=INF
	for radius in [7,15,28]:
		for x in range(floori(target.x)-radius,floori(target.x)+radius):
			for z in range(floori(target.y)-radius,floori(target.y)+radius):
				var p:=Vector2(x+.5,z+.5)
				var d:=p.distance_squared_to(target)
				if d>score or not free_cell(p,margin if radius<28 else minf(4.,margin)):continue
				var idx:=Plan.index(p)
				if shore:
					var edge:=false
					for off in Plan.DIR:
						if plan.water[idx+off*2]>0. or plan.water[idx+off*3]>0.:edge=true
					if not edge:d+=320.
				if (i==5 or (outer and OUTPOSTS.get(i,[]).size()==2)) and not plan.road[idx]:d+=15.
				if outer and i==12:d-=plan.height[idx]*1.3
				if i==22:
					var near_fire:=false
					for q in plan.sources:
						if Vector2(q.x,q.z).distance_squared_to(p)<49.:
							near_fire=true
							break
					if not near_fire:d+=145.
				if d<score:
					score=d
					best=p
		if score<130. or radius==28:break
	return best

func seat(i:int,where:Vector2):
	points.append(where)
	placed.append({"kind":Book.slug(i),"id":Book.actor_id(i,outer),"pos":plan._xyz(where)})

# A few old roadside fires were usable by these monsters. Keep the same
# ranges. If a district lacks a fixed flame, use a low coal grate on its edge.
func _supply(layout:Dictionary,at:Vector3,reach:float):
	var origin:=Vector2(at.x,at.z)
	for flame in layout.ember_fires:
		if origin.distance_to(Vector2(flame.x,flame.z))<=reach:return
	var best:=INF
	var chosen:=Vector2.INF
	for x in range(-3,4):
		for z in range(-3,4):
			var candidate:=origin+Vector2(x,z)
			var i:=Plan.index(candidate)
			var gap:=candidate.distance_to(origin)
			if gap<1.9 or gap>3.76 or not plan.seen[i]:continue
			var score:=absf(gap-2.8)+absf(plan.height[i]-at.y)
			for q in points:
				if candidate.distance_squared_to(q)<2.25:score+=50.
			if plan.road[i]:score+=5.
			for off in Plan.DIR:
				if plan.water[i+off]>0.:score-=.5
			if score<best:
				chosen=candidate
				best=score
	if chosen.is_finite():
		var pos:Vector3=plan._xyz(chosen)
		layout.ember_grates.append(pos)
		layout.ember_fires.append(pos)

func populate(p,layout:Dictionary)->bool:
	plan=p
	outer=false
	placed=[]
	points.clear()
	centers.clear()
	for key in ["master","forge","shop"]:centers.append(p.hubs[key])
	for i in [18,16,2,22,19,17,20,21,23,5,4,1,3,6,7,8,9,10,11,12,13,14,15]:
		var target:Vector2=POSTS[i]
		if LANDMARK.has(i):
			var id=LANDMARK[i]
			target+=p.hubs[id]-Plan.SITES[id]
		var where:=post(i,target,9. if i>=17 else 6.)
		if not where.is_finite():return false
		seat(i,where)
		if i==23:
			var other:=post(25,where+Vector2(2,1),1.85)
			if not other.is_finite():return false
			seat(25,other)
	outer=true
	for i in OUTPOSTS:
		var sites:Array=OUTPOSTS[i]
		var target:Vector2=p.hubs[sites[0]]
		if sites.size()==2:target=target.lerp(p.hubs[sites[1]],.44)
		elif i in [2,16,18]:target+=Plan.T*4.7
		var where:=post(i,target,12. if i>=17 else 9.)
		if not where.is_finite():return false
		seat(i,where)
		if i==23:
			var mate:=post(25,where+Plan.R*2.5,2.)
			if not mate.is_finite() or mate.distance_to(where)>=6.9:return false
			seat(25,mate)
	seat(24,p.summit)
	layout.ember_encounters=true
	layout.spawns=placed
	layout.arena_radius=preload("res://scripts/world/boss_arena.gd").EMBER
	layout.ember_exit=p._xyz(p.summit+Vector2(0,-3))
	layout.ember_angel=p._xyz(p.summit+Vector2(2,-2))
	layout.ember_fires=plan.sources.duplicate()
	layout.ember_grates=PackedVector3Array()
	for e in placed:
		var i:int=Book.stats(e.kind).id
		if i in [15,22]:_supply(layout,e.pos,4. if i==15 else 7.)
	return true
