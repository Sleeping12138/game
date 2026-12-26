extends RefCounted
## A separate random stream for the five shrines. Reuse the forest's metre grid
## and flood fill, after combat and loot have already picked their positions.
const Forest = preload("res://scripts/world/forest_spawns.gd")
const Grid = Forest.Grid
const N = Grid.N
const IDS = ["keeper", "toad", "owl", "stag", "fox"]
const RADIUS = {"keeper":1.02, "toad":1.26, "owl":.68, "stag":1.23, "fox":.91}
const HEIGHT = {"keeper":2.4, "toad":1.95, "owl":2.84, "stag":3.55, "fox":2.48}
const FLAT = Vector3(1,0,1)

# Place the broadest monuments first, while comparing whole sets of clearings.
const ORDER := ["stag", "toad", "keeper", "owl", "fox"]
const SITE_VERSION := 2
const FACING := [-63., -49., -78.]

static func _needs_site(o:Dictionary) -> bool:
	return o.is_empty() or (o.has("footing") and o.get("site_version",0)<SITE_VERSION)

static func restore(d:Dictionary):
	if d.get("floor",1)!=1:return
	if not IDS.any(func(key):return _needs_site(d.objects.get("statue_"+key,{}))):return
	# Old maps keep their immutable terrain, trees, props and encounter roster.
	var f:=Forest.new()
	f._survey(d.layout,d.objects,false)
	f._flood(Grid.at(d.layout.spawn))
	for p in [d.pos,d.safe_pos]:
		f._disk(f.avoid,Grid.at(p),4)
	for e in d.enemies.values():
		if e.has("pos"): f._disk(f.avoid,Grid.at(e.pos),3)
	scatter(f,d.layout,d.objects)

# The default view looks down the forest from +X, -Z. Check the main
# trees, then reserve the same narrow sightline from optional overgrowth.
func _sight(f:Forest,i:int,reserve:=false) -> bool:
	for r in range(3,19,2):
		var j:=i+roundi(.9*r)-roundi(.44*r)*N
		if j<3*N or j>=N*N-3*N or i%N+roundi(.9*r)>=N-3:break
		if reserve:
			f._disk(f.reserved,j,3)
		else:
			if _blocked[j]:return false
			if f.height[j]>f.height[i]+r*.39:return false
	return true

# A sight sample tests the same square of 25 solid cells at each of eight
# distances. Expand obstacles once, with the exact original square footprint.
var _blocked:=PackedByteArray()
func _cache_sight(solid:PackedByteArray):
	_blocked.resize(N*N)
	_blocked.fill(0)
	var i:=solid.find(1)
	while i>=0:
		var row:=floori(float(i)/N)
		var col:=i%N
		for z in range(maxi(-2,-row),mini(3,N-row)):
			var first:=i+z*N
			for x in range(maxi(-2,-col),mini(3,N-col)):
				_blocked[first+x]=1
		i=solid.find(1,i+1)

# Keep the masks independent of optional tree density. Read trails across
# parcel boundaries, including the summit path (which roadside excludes).
var _ground:=PackedByteArray()
var _crowded:=PackedByteArray()
var _nearby:=PackedByteArray()
var _close:=PackedByteArray()
var _fresh:=false
var _rng:=RandomNumberGenerator.new()
const MEADOW:=1
const TRAIL:=2

func _survey(f:Forest,layout:Dictionary,objects:Dictionary):
	_rng.seed=int(layout.tiles[0].seed)^0x53544f4e
	for mask in [_ground,_crowded,_nearby,_close]:mask.resize(N*N)
	for t in layout.tiles:
		if t.kind!="field" or not t.has("heights"):continue
		var mid:=Grid.at(t.pos)
		var trail:PackedByteArray=t.get("trail",PackedByteArray())
		for z in range(-4,4):
			for x in range(-4,4):
				var j:=(z+5)*10+x+5
				_ground[mid+z*N+x]=TRAIL if not trail.is_empty() and trail[j] else MEADOW
	f._disk(f.avoid,Grid.at(layout.spawn),10)
	# Leave the ends of the ford clear even if its last metre is dry.
	for z in range(1,17):
		for x in range(-3,6):f.avoid[Grid.idx(x,z)]=1
	for o in objects.values():
		if o.kind=="statue":continue
		var i:=Grid.at(o.pos)
		f._disk(f.avoid,i,5 if o.kind in ["pot","barrel","crate","spike"] else 6)
		f._disk(_crowded,i,7)
		f._disk(_nearby,i,10)
	for s in layout.spawns:
		var i:=Grid.at(s.pos)
		f._disk(f.avoid,i,3)
		f._disk(_close,i,4)
		f._disk(_crowded,i,6)
		f._disk(_nearby,i,8)
	for m in layout.get("mists",[]): f._disk(f.avoid,Grid.at(m),8)

# No double steps under the plinth. Even a reserve site needs a full,
# connected walking ring. Trails may meet the apron but not the plinth.
func _profile(f:Forest,i:int) -> Dictionary:
	# Read the packed grids through local references for this 5x5 stencil.
	var heights:=f.height
	var limit:=f.limit
	var wet:=f.wet
	var solid:=f.solid
	var previous:=f.previous
	var shelter:=f.shelter
	var h:=heights[i]
	var low:=h
	var high:=h
	var core:=1
	for delta:int in Grid.AROUND:
		var y:=heights[i+delta]
		low=minf(low,y)
		high=maxf(high,y)
		if absf(y-h)>limit:return {}
		if absf(h-y)<.001:core+=1
	var level:=0
	var outer:=0
	var min_edge:=low
	var max_edge:=high
	for z in range(-2,3):
		for x in range(-2,3):
			var j:=i+x+z*N
			if wet[j] or solid[j] or previous[j]<0:return {}
			if _ground[j]!=MEADOW:
				if absi(x)<2 and absi(z)<2:return {}
				outer+=1
			if absi(x)+absi(z)<=3:
				min_edge=minf(min_edge,heights[j])
				max_edge=maxf(max_edge,heights[j])
			if absf(h-heights[j])<.001:level+=1
			if x>-2 and absf(heights[j]-heights[j-1])>limit:return {}
			if z>-2 and absf(heights[j]-heights[j-N])>limit:return {}
	# New terrain only. The 3x3 seat and every edge touching it must be
	# within one walkable step of the same height. Never grade the apron.
	var grade:=_fresh and core!=9 and max_edge-min_edge<=2.*limit
	var target:=h
	if grade and maxf(max_edge-h,h-min_edge)>limit:target=(min_edge+max_edge)*.5
	if not grade and high-low>limit:return {}
	# Missing parcels are eight metres across. A 3x3 stencil catches
	# the outside edge and both sides of a bridge fissure.
	var bank:=false
	var enclosed:=0
	var margin:=true
	var open:=true
	for d:int in Grid.AROUND:
		if heights[i+d*5]<-5.:return {}
		if heights[i+d*8]<-5.:margin=false
		if not _ground[i+d*3] or not _ground[i+d*4]:open=false
		if h-heights[i+d*3]>1.25 or h-heights[i+d*4]>1.55:return {}
		if wet[i+d*4] or wet[i+d*5] or wet[i+d*6]:bank=true
		if d in [-1,N-1,N,-N-1]:
			var j:=i+d*5
			if shelter[j] or heights[j]>h+.6:enclosed+=1
	var facing:=0.
	var approach:=-INF
	# The carving and its garden share this direction. Let the player
	# step off the path onto a broad, preferably level apron in front.
	for angle in FACING:
		var yaw:=deg_to_rad(angle)
		var v:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
		var score:=_rng.randf()*.18+(.20 if angle==FACING[0] else .0)
		var valid:=true
		for reach in [2.,3.,4.]:
			var j:=i+roundi(v.x*reach)+N*roundi(v.z*reach)
			if previous[j]<0 or solid[j] or wet[j] or not _ground[j] or absf(h-heights[j])>limit*2.:
				valid=reach>3.
				break
			if absf(heights[j]-target)<.001:score+=1.
			if _ground[j]==TRAIL:score+=.4
		if valid and score>approach:
			approach=score
			facing=yaw
	if facing==0.:return {}
	var scenic:=level*.28+core*.62+approach*.69+minf(enclosed,3)*.64
	if outer:scenic-=7.+outer*1.2
	if core==9 or grade:scenic+=95.
	if _close[i]:scenic-=29.
	if _sight(f,i):scenic+=7.
	if margin:scenic+=5.
	if open:scenic+=6.
	if not _crowded[i]:scenic+=5.
	if not _nearby[i]:scenic+=1.5
	var base:=f._pos(i)
	base.y=target
	return {"cell":i,"pos":base,"core":core,"level":level,"value":scenic,
		"room":margin and open and not outer,"grade":grade,"bank":bank,"trail":f.roadside[i]!=0,"low":low,"high":high,"yaw":facing}

func _sites(f:Forest,layout:Dictionary) -> Array:
	_cache_sight(f.solid)
	var sites:=[]
	for t in layout.tiles:
		if t.kind!="field" or not t.has("heights"):continue
		var mid:=Grid.at(t.pos)
		for z in range(-4,4):
			for x in range(-4,4):
				var i:=mid+z*N+x
				if f.avoid[i] or f.previous[i]<0 or f.wet[i] or _ground[i]!=MEADOW:continue
				var site:=_profile(f,i)
				if site.is_empty():continue
				site.biome=t.get("biome","")
				site.distance=((site.pos-layout.spawn)*FLAT).length()
				sites.append(site)
	return sites

func _score(site:Dictionary,key:String) -> float:
	var score:float=site.value+_rng.randf()*.8
	if site.core==9:score+=4.
	match key:
		"stag":
			score+=site.level*.65+minf(site.distance*.04,2.6)
			if site.biome=="ruin":score+=4.
			if site.level>=23 and site.room:score+=10.
			if site.core==9:score+=12.
			score*=1.30
		"toad":
			if site.bank:score+=10.
			if site.biome=="ash":score-=4.
			if site.core==9:score+=4.
		"owl":
			if site.trail:score+=8.
		"keeper":score-=minf(site.distance*.14,10.)
		"fox":
			if site.biome=="moss":score+=3.
	return score

static func _apart(p:Vector3,others:Array,gap:float) -> bool:
	for q in others:
		if (p-q).length_squared()<=gap*gap:return false
	return true

# Keep several distinct alternatives, so one greedy pick cannot force the
# last shrine onto the slope next door. Only relax spacing for a full set.
func _choose(sites:Array,keys:Array,held:Array) -> Dictionary:
	# No need to compete with a camp or a breakable if enough separated
	# clearings have room to spare. Use actual capacity, not preset size.
	var roomy:=held.duplicate()
	var capacity:=held.size()+2*keys.size()
	for site in sites:
		if _crowded[site.cell] or (site.core!=9 and not site.grade):continue
		var pos:Vector3=site.pos*FLAT
		if _apart(pos,roomy,28.):roomy.append(pos)
		if roomy.size()>=capacity:break
	var ranked:={}
	for key in keys:
		var choices:=[]
		for site in sites:
			var score:=_score(site,key)
			if roomy.size()>=capacity and _crowded[site.cell]:score-=33.
			choices.append({"score":score,"p":site.pos*FLAT,"site":site})
		choices.sort_custom(func(a,b):return a.score>b.score)
		ranked[key]=choices
	var best:={}
	var best_score:=-INF
	for gap in [28.,22.,16.,11.]:
		var plans:=[{"points":held,"picks":{},"score":0.}]
		for key in keys:
			var next:=[]
			for plan in plans:
				var local:=[]
				for option in ranked[key]:
					if not _apart(option.p,plan.points,gap) or not _apart(option.p,local,7.):continue
					var picks:Dictionary=plan.picks.duplicate()
					picks[key]=option.site
					next.append({"points":plan.points+[option.p],"picks":picks,"score":plan.score+option.score})
					local.append(option.p)
					if local.size()>=6:break
			if next.is_empty():break
			next.sort_custom(func(a,b):return a.score>b.score)
			plans=next.slice(0,10)
		var result:Dictionary=plans.front()
		var quality:float=result.score-(28.-gap)*1.15
		if result.picks.size()>best.size() or (result.picks.size()==best.size() and quality>best_score):
			best=result.picks
			best_score=quality
		if best.size()==keys.size() and best.values().all(func(site):return site.core==9 or site.grade):break
	return best

static func scatter(f:Forest,layout:Dictionary,objects:Dictionary,terrain:Grid=null):
	var selector:=new()
	selector._fresh=terrain!=null
	selector._survey(f,layout,objects)
	var keys:=[]
	var held:=[]
	# Reconsider only the old exposed footings. Keep level landmarks fixed
	# and retain the exact old pose when no replacement is available.
	for key in ORDER:
		var o:Dictionary=objects.get("statue_"+key,{})
		if _needs_site(o):
			keys.append(key)
			if o:
				# If the old position has to stay, no other shrine may overlap it.
				f._disk(f.avoid,Grid.at(o.pos),5)
		else:
			held.append(o.pos*FLAT)
	if keys.is_empty():return
	var sites:=selector._sites(f,layout)
	var picks:=selector._choose(sites,keys,held)
	# A partial repair must not displace another old pose. Only move
	# existing monuments if the full assignment can be completed.
	if picks.size()!=keys.size() and keys.any(func(k):return objects.has("statue_"+k)):
		for k in keys:
			if objects.has("statue_"+k):
				held.append(objects["statue_"+k].pos*FLAT)
				objects["statue_"+k].site_version=SITE_VERSION
		keys=keys.filter(func(k):return not objects.has("statue_"+k))
		if not keys:return
		picks=selector._choose(sites,keys,held)
	var terraces:={}
	for key in IDS:
		var id:String="statue_"+key
		if not picks.has(key):
			if not objects.has(id):
				push_warning("No reachable dry clearing for "+id)
			continue
		var site:Dictionary=picks[key]
		var o:Dictionary=objects.get(id,{"kind":"statue","statue":key,"used":false})
		o.pos=site.pos
		o.yaw=site.yaw
		o.site_version=SITE_VERSION
		o.erase("footing")
		o.erase("lift")
		if site.grade:
			terraces[site.cell]=site.pos.y
		elif site.high-site.low>.001:
			o.footing=site.high-site.low
			o.lift=site.high-site.pos.y
		objects[id]=o
		selector._sight(f,site.cell,true)
		f._disk(f.reserved,site.cell,4)
		f._reserve_approach(site.cell)
	if terraces:terrain.level_clearings(terraces)
