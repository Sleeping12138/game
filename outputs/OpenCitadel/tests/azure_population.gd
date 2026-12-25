extends SceneTree
## godot --headless --path outputs/OpenCitadel -s tests/azure_population.gd -- 100
## Independently reassemble the final stepped terrain from the save parcels.
const Works=preload("res://scripts/world/azure/workings.gd")
const Plan=preload("res://scripts/world/azure/plan.gd")
const Population=preload("res://scripts/world/azure/population.gd")
const Roster=preload("res://scripts/combat/abyss/roster.gd")
const Ground=preload("res://scripts/combat/abyss_ground.gd")
const W:=320
const DIR:=[1,-1,W,-W]
const MID:=W/2
var checks:=0
var errors:=0
var current:=0
var min_count:=999
var max_count:=0
var step_errors:=0
var points:=0
var map_count:=0
var heights:=PackedFloat32Array()
var depths:=PackedFloat32Array()
var flags:=PackedByteArray()
var blocked:=PackedByteArray()
var route:=PackedByteArray()
var crystals:=PackedVector3Array()
var cliffs:=PackedVector3Array()
var water:=PackedVector3Array()
var deep:=PackedVector3Array()
var cascades:=PackedVector3Array()
var sites:={}
var signatures:={}

func check(ok:bool,note:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<=35:printerr("FAIL seed ",current," ",note)

static func index(p:Vector3)->int:
	return (floori(p.z)+MID)*W+floori(p.x)+MID

static func near(a:Vector3,b:Vector3,dist:float)->bool:
	return (a.x-b.x)**2+(a.z-b.z)**2<=dist*dist

static func beside(p:Vector3,list:PackedVector3Array,dist:float)->bool:
	for q in list:
		if near(p,q,dist):return true
	return false

func survey(layout:Dictionary):
	for grid in [heights,depths,flags,blocked,route]:
		grid.resize(W*W)
		grid.fill(0)
	for set0 in [crystals,cliffs,water,deep,cascades]:
		set0.clear()
	sites={"mine":PackedVector3Array(),"foundry":PackedVector3Array(),"veins":PackedVector3Array(),"rail":PackedVector3Array()}
	flags.fill(255)
	var seen:=PackedByteArray()
	seen.resize(W*W)
	var seams:=true
	var valid:=true
	for t in layout.tiles:
		for z in 10:
			for x in 10:
				var slot:=z*10+x
				var p:Vector3=t.pos+Vector3(x-4.5,0,z-4.5)
				var i:=index(p)
				if seen[i] and (heights[i]!=t.ground[slot] or depths[i]!=t.depth[slot] or flags[i]!=t.rock[slot]):seams=false
				seen[i]=1
				heights[i]=t.ground[slot]
				depths[i]=t.depth[slot]
				flags[i]=t.rock[slot]
				if heights[i]!=t.surface[slot]:valid=false
				if x<1 or x>8 or z<1 or z>8:continue
				if depths[i]>0.:
					water.append(p)
					if depths[i]>1.4:deep.append(p)
					if not is_equal_approx(-depths[i],heights[i]):valid=false
				if flags[i]:cliffs.append(p)
		for a in t.decor:
			var k:=index(a.pos)
			if flags[k] or depths[k] or heights[k]!=a.pos.y:valid=false
			if a.kind!="crystal":continue
			crystals.append(a.pos)
			if a.scale<=.48:continue
			for z in range(-2,3):
				for x in range(-2,3):
					var p:=Vector3(floorf(a.pos.x)+x+.5,a.pos.y,floorf(a.pos.z)+z+.5)
					if near(a.pos,p,a.scale*.69+.34):blocked[index(p)]=1
		for f in t.falls:cascades.append(f.at)
		for f in t.get("works",[]):
			if f.pos.y!=heights[index(f.pos)]:valid=false
			sites[f.kind].append(f.pos)
	check(seams,"parcel edges")
	check(valid,"height / dry decoration / landmark mismatch")
	check(sites.veins.size()==1 and sites.foundry.size()==2 and sites.rail.size()==2 and sites.mine.size()>=8,"industrial landmarks")
	var queue:=PackedInt32Array([index(layout.spawn)])
	route[queue[0]]=1
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for d:int in DIR:
			var j:=i+d
			if route[j] or blocked[j] or flags[j] or depths[j]>0.:continue
			if absf(heights[j]-heights[i])>.36:
				step_errors+=1
				continue
			route[j]=1
			queue.append(j)
	check(queue.size()>=24000,"reachable area")
	for z in range(-11,12):
		for x in range(-11,12):
			if x*x+z*z>121:continue
			var i:=index(layout.boss)+x+z*W
			check(route[i] and is_equal_approx(heights[i],layout.boss.y),"heart platform")
	for p in [layout.abyss_exit,layout.abyss_angel]:
		check(route[index(p)] and heights[index(p)]==p.y,"post-fight reward point")

func check_spawn(s:Dictionary,d:Dictionary,world:Ground):
	var n:=int(s.kind.trim_prefix("abyss_"))
	var p:Vector3=s.pos
	var i:=index(p)
	check(Roster.IDS.has(n) and s.kind=="abyss_%02d"%n,"species "+s.kind)
	check(world.open(p,Roster.ROWS[n][3]) and heights[i]==p.y,"occupied spawn "+str(s))
	check(not near(p,d.layout.spawn,13.),"arrival protection")
	if n!=23:check(not near(p,d.layout.boss,21.),"arena separation")
	if n!=11:check(route[i] and depths[i]==0.,"dry path "+s.kind)
	for o in d.objects.values():
		if o.kind in ["forge","shop","master"]:check(not near(p,o.pos,13.),"safe service")
		if o.kind=="chest":check(not near(p,o.pos,4.),"cache")
	match n:
		1,4,7,8,15:
			check(beside(p,sites.mine,4.3) or beside(p,sites.rail,4.),"unused mine")
		2,6:check(beside(p,cliffs,5.01),"cavern wall")
		3,5,13:check(beside(p,crystals,5.01),"crystal field "+str(s))
		9:
			for dv:int in DIR:check(heights[i+dv]==p.y,"level chest")
		10:
			check(beside((s.rail_end+p)*.5,sites.rail,.01) and is_equal_approx(p.distance_to(s.rail_end),14.1),"cart track")
			var dir:=p.direction_to(s.rail_end)
			for j in 57:
				var mid:=p.lerp(s.rail_end,j/56.)
				for side in [-2.4,0.,2.4]:
					var q:=mid+Vector3.UP.cross(dir)*float(side)
					check(route[index(q)] and world.open(q,.88) and heights[index(q)]==p.y,"cart and landing")
		11:
			var valid:=false
			for dv:int in DIR:
				if route[i+dv] and absf(heights[i+dv]-p.y)<.36:valid=true
			check(valid and world.wet(p),"connected shallows")
		12:check(beside(p,cascades,7.61) or beside(p,water,4.01),"waterfall or bank")
		16,19:check(world.open(p,2.5),"wide patrol")
		17,21:check(beside(p,crystals,5.01) and world.open(p,2.5),"quartz shelf")
		20:check(beside(p,sites.foundry,.01) and world.open(p,2.5),"smelting station")
		22:
			check(beside(p,deep,6.01) and beside(p,water,3.),"crab at pool")
			check(s.shore in [Vector3.BACK,Vector3.RIGHT],"crab lateral axis")
			for k in range(-3,4):
				var q:Vector3=p+s.shore*k
				check(route[index(q)] and world.open(q,1.06) and is_equal_approx(heights[index(q)],p.y),"clear horizontal run")
		23:check(p==d.layout.boss and s.id=="abyss_boss" and sites.veins[0]==p,"crystal heart")

func verify(layout:Dictionary,objects:Dictionary):
	survey(layout)
	var d:={"layout":layout,"objects":objects}
	var world:=Ground.new({"world":null,"d":d})
	var groups:={}
	var ids:={}
	var tally:={}
	var elites:=0
	var outer:=0
	for s in layout.spawns:
		check_spawn(s,d,world)
		if maxf(absf(s.pos.x),absf(s.pos.z))>100.:outer+=1
		check(not ids.has(s.id),"stable distinct IDs")
		ids[s.id]=true
		groups[s.group]=groups.get(s.group,0)+1
		tally[s.kind]=tally.get(s.kind,0)+1
		if int(s.kind.trim_prefix("abyss_")) in Population.ELITES:elites+=1
		points+=1
	check(tally.size()==22 and tally.get("abyss_23")==1 and elites==12,"roster")
	for n in Population.ELITES:
		check(tally.get("abyss_%02d"%n)==2,"two separate elite sites "+str(n))
	check(tally.get("abyss_10")==2 and sites.rail[0].distance_to(sites.rail[1])>=42.,"separate rail beds")
	check(layout.spawns.size()>=141 and layout.spawns.size()<=201,"expanded encounter count")
	check(outer>0,"inhabited cells beyond the old boundary")
	check(groups.values().max()==3,"encounter size")
	for o in objects.values():
		if o.kind=="loot":continue
		check(route[index(o.pos)] and is_equal_approx(o.pos.y,heights[index(o.pos)]),"facility "+str(o))
	for a in layout.spawns:
		for b in layout.spawns:
			if a.id>=b.id:continue
			var gap:=2.9 if a.group==b.group else 5.9
			if near(a.pos,b.pos,gap):check(false,"overlap "+str([a,b]))
	min_count=mini(min_count,layout.spawns.size())
	max_count=maxi(max_count,layout.spawns.size())
	map_count+=1

func migration(pristine:Dictionary,objects:Dictionary):
	var original:Vector3=pristine.boss
	var old:=objects.duplicate(true)
	old.cache_a.used=true
	old.loose={"kind":"loot","used":false,"item":{"uid":"ore"},"pos":original}
	old.used={"kind":"loot","used":true,"item":{"uid":"used"},"pos":original}
	check(Population.populate(pristine,current,true,old,original,original),"upgrade old save at the heart")
	if not pristine.has("abyss_arrival") or not pristine.has("abyss_safe"):
		check(false,"move legacy occupant out of the sealed arena")
		return
	verify(pristine,old)
	check(old.cache_a.used and old.loose.item.uid=="ore" and old.used.used,"preserve claims and old loot")
	for p in [pristine.abyss_arrival,pristine.abyss_safe,old.loose.pos]:
		check(route[index(p)] and heights[index(p)]==p.y and not near(p,pristine.boss,11.5),"dry outside seal")
	var host:=Node3D.new()
	for tile in pristine.tiles:Works.build(host,tile)
	var batches:=0
	for child in host.get_children():
		for layer in child.get_children():
			if layer is MultiMeshInstance3D and layer.multimesh.instance_count>0:batches+=1
	check(batches>=sites.mine.size()+3,"physical landmark batches")
	host.free()

func _initialize():
	var plan:=Plan.new()
	var args:=OS.get_cmdline_user_args()
	var count:=int(args[0]) if args.size() else 16
	var start:=Time.get_ticks_msec()
	for j in count:
		current=65537+([354,145,0,1,2,16][j] if j<6 else j*7919+11)
		var layout:=plan.generate(current)
		check(layout.spawns.is_empty() and not layout.has("abyss"),"plain exploration preview")
		var fresh:=layout.duplicate(true) if j<4 else {}
		var previous:=layout.duplicate(true) if j<4 else {}
		if not Population.populate(layout,current,j%2==1,plan.objects):
			check(false,"generation failed")
			continue
		verify(layout,plan.objects)
		signatures[hash(layout.spawns)]=true
		if fresh:
			migration(previous,plan.objects)
			check(Population.populate(fresh,current,j%2==1,plan.objects) and fresh==layout,"deterministic")
			check(Population.populate(fresh,current+1,j%2==0,plan.objects) and fresh==layout,"one-time placement")
	check(signatures.size()==count,"unique distributions")
	print("Map count=",map_count," seats=",points," range=",min_count,"..",max_count," step edges=",step_errors," checks=",checks," failed=",errors," time_ms=",Time.get_ticks_msec()-start)
	quit(1 if errors else 0)
