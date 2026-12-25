extends SceneTree
## Reassemble playable cells from the persisted 8 m parcels, independent of
## the generator's working arrays, reachability routine and validation metrics.
const Cavern = preload("res://scripts/world/azure/plan.gd")
const Terraces = preload("res://scripts/world/terraces.gd")
const Motion = preload("res://data/movement.gd")
const Store = preload("res://scripts/run/store.gd")
const W := 320
const MID := W/2
const DIR := [1,-1,W,-W]
const RUNS := 100
var checks := 0
var errors := 0
var current := 0
var signatures := {}
var min_route := W*W
var minimum_gap := INF
var rim_samples := 0
var rendered_faces := 0
var pool_count := 0
var outlets := 0
var h := PackedFloat32Array()
var depth := PackedFloat32Array()
var level := PackedFloat32Array()
var rock := PackedByteArray()
var coverage := PackedByteArray()
var walk := PackedByteArray()

func check(ok:bool, note:String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		if errors<24: printerr("FAIL azure seed=",current," ",note)
	return ok

func cell(p:Vector3) -> int:
	return (floori(p.z)+MID)*W+floori(p.x)+MID

# Check real mesh winding and face direction, including vertical parcel cuts.
func faces(t:Dictionary) -> bool:
	var mesh := Terraces.new()
	mesh._columns(t,true)
	for i in range(0,mesh.vertices.size(),4):
		var a := mesh.vertices[i]
		var normal := (mesh.vertices[i+2]-a).cross(mesh.vertices[i+1]-a).normalized()
		if normal==Vector3.ZERO: return false
		for k in 4:
			if not mesh.normals[i+k].is_equal_approx(normal): return false
		if normal.y==0.:
			var first := a.lerp(mesh.vertices[i+1],.015)
			var inside := first-normal*.1
			var higher := floori(inside.x)+5+10*(floori(inside.z)+5)
			var lower := higher+roundi(normal.x)+10*roundi(normal.z)
			if not is_equal_approx(t.ground[higher],a.y): return false
			if not is_equal_approx(t.ground[lower],mesh.vertices[i+2].y): return false
		rendered_faces+=1
	return true

func unpack(layout:Dictionary):
	for data in [h,depth,level,rock,coverage,walk]:
		data.resize(W*W)
		data.fill(0)
	var count := 0
	var cuts := 0
	var aligned := true
	var valid_bed := true
	var tiles := {}
	for t in layout.tiles:
		var top:PackedFloat32Array=t.ground
		var d:PackedFloat32Array=t.depth
		var mask:PackedByteArray=t.rock
		var line:PackedFloat32Array=t.levels
		var valid:bool=top.size()==100 and d.size()==100 and mask.size()==100 and line.size()==100 and t.surface==top
		if not valid or t.size!=Vector2(8,8) or t.pos!=Vector3(t.cell.x*8,0,t.cell.y*8) or tiles.has(t.cell):
			check(false,"invalid parcel "+str(t.cell))
			return
		tiles[t.cell]=true
		var origin:=cell(t.pos)-5*W-5
		for z in 10:
			for x in 10:
				var key:=origin+x+z*W
				var j:=z*10+x
				var inner:=x>0 and z>0 and x<9 and z<9
				if coverage[key]:
					cuts+=1
					if h[key]!=top[j] or rock[key]!=mask[j] or depth[key]!=d[j] or level[key]!=line[j]:
						aligned=false
					if inner and coverage[key]==2: aligned=false
				h[key]=top[j]
				depth[key]=d[j]
				rock[key]=mask[j]
				level[key]=line[j]
				if inner:
					coverage[key]=2
					count+=1
					if not is_finite(top[j]) or d[j]<0. or not is_finite(d[j]): valid_bed=false
					if d[j]>0. and (mask[j] or not is_equal_approx(top[j]+d[j],line[j])): valid_bed=false
				elif not coverage[key]:
					coverage[key]=1
		check(faces(t),"rendered normals "+str(t.cell))
	check(valid_bed,"collision, render and water bed agree")
	check(cuts>0 and aligned and count==tiles.size()*64,"shared height, surface level, rock, depth")
	rim_samples+=cuts
	signatures[hash([h,depth])]=true

func obstacles(layout:Dictionary):
	var falls:=0
	var slots:=0
	var supported:=true
	var styles:={}
	for t in layout.tiles:
		for f in t.falls:
			falls+=1
			var i:=cell(f.at)
			if rock[i] or not is_equal_approx(f.at.y,h[i]) or f.rise<=0. or not rock[cell(f.at-f.facing*.65)]:
				supported=false
		for a in t.decor:
			styles[a.kind]=true
			var i:=cell(a.pos)
			if rock[i] or depth[i]>0. or not is_equal_approx(a.pos.y,h[i]): slots+=1
			# Build a swept-body clearance mask from all real collider dimensions.
			for form in Cavern.shapes(a):
				var at:Vector3=form[0]
				var radius:float=form[1]+Motion.BODY_RADIUS+.02
				var reach:=ceili(radius+.5)
				for z in range(-reach,reach+1):
					for x in range(-reach,reach+1):
						var p:=Vector3(floorf(at.x)+x+.5,at.y,floorf(at.z)+z+.5)
						if at.distance_squared_to(p)<=radius*radius:walk[cell(p)]=2
	check(styles.has_all(["canopy","amethyst","spire","mine","heart"]),"district landmarks")
	check(slots==0 and styles.size()>=7,"all seven growths are grounded and dry")
	check(supported and falls>=2,"waterfall backed by rock and seated on final terrain")
	outlets+=falls

func route(layout:Dictionary, objects:Dictionary):
	var start:=cell(layout.spawn)
	var free:=is_equal_approx(h[start],layout.spawn.y)
	for z in range(-2,2):
		for x in range(-2,2):
			var i:=start+x+z*W
			if coverage[i]!=2 or depth[i]>0. or rock[i] or walk[i] or absf(h[i]-h[start])>.01: free=false
	check(free,"clear, level arrival pad")
	var queue:=PackedInt32Array([start])
	var head:=0
	var limit:float=layout.terrain.auto_step_height
	walk[start]=1
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for off in DIR:
			var j:int=i+off
			if walk[j] or coverage[j]!=2 or depth[j]>0. or rock[j]:continue
			if absf(h[i]-h[j])>limit:continue
			walk[j]=1
			queue.append(j)
	min_route=mini(head,min_route)
	check(head>24000,"dry reachable area")
	check(walk[cell(layout.boss)]==1 and is_equal_approx(h[cell(layout.boss)],layout.boss.y),"dry route to crystal heart")
	check(objects.has_all(["shop","forge","master"]) and not objects.has("portal"),"required facilities without premature portal")
	var chests:Array[Vector3]=[]
	for id in objects:
		var o:Dictionary=objects[id]
		var i:=cell(o.pos)
		check(walk[i]==1 and is_equal_approx(h[i],o.pos.y),"reachable and grounded "+id)
		if o.kind!="chest":continue
		for p in chests:
			var gap:=Vector2(p.x-o.pos.x,p.z-o.pos.z).length()
			minimum_gap=minf(minimum_gap,gap)
			check(gap>=40.,"chest horizontal separation")
		chests.append(o.pos)
	check(chests.size()==3,"three chests")

func lagoons():
	var deep:=0
	for i in range(0,coverage.size()):
		if coverage[i]!=2 or depth[i]<=0. or walk[i]==3:continue
		var queue:=PackedInt32Array([i])
		var head:=0
		var exit_ok:=false
		var swimmable:=false
		walk[i]=3
		while head<queue.size():
			var wet:=queue[head]
			head+=1
			if depth[wet]>1.4: swimmable=true
			for off in DIR:
				var k:int=wet+off
				if coverage[k]!=2 or rock[k] or walk[k]==3:continue
				if depth[k]<=0.:
					if walk[k]==1 and h[k]-level[wet]<=Motion.BANK_ABOVE_WATER and h[k]-h[wet]<=Motion.MAX_BANK_STEP:
						exit_ok=true
					continue
				walk[k]=3
				queue.append(k)
		if swimmable:
			check(exit_ok,"deep pool has an accessible bank")
			deep+=1
	check(deep>=5,"several swimmable pools")
	pool_count+=deep

func _initialize():
	var tmp:=DirAccess.create_temp("azure_generation")
	var store:=Store.new(tmp.get_current_dir())
	var plan:=Cavern.new()
	var times:=[]
	var retry:=0
	var seeds:=PackedInt32Array([354+65537,65537,65538,65539,65540,65545,65571,177940])
	while seeds.size()<RUNS:seeds.append(65537+seeds.size()*7919)
	for i in seeds.size():
		current=seeds[i]
		var start:=Time.get_ticks_usec()
		var layout:=plan.generate(current)
		times.append((Time.get_ticks_usec()-start)/1000.)
		if layout.is_empty():
			check(false,"empty layout")
			continue
		retry+=layout.retries.size()
		check(layout.terrain.world_seed==current and not layout.fallback,"no fallback to a fixed world")
		check(layout.biome=="azure" and layout.spawns.is_empty() and layout.guardians.is_empty() and layout.mists.is_empty(),"unpopulated cave")
		var record:={"revision":i+1,"layout":layout,"objects":plan.objects}
		check(store.write("run",record),"write compressed layout")
		var loaded:=store.latest("run")
		if not check(loaded==record,"exact restored data"): continue
		var replay:=Cavern.new()
		check(replay.generate(current)==loaded.layout and replay.objects==loaded.objects,"same seed reproduces full layout")
		unpack(loaded.layout)
		obstacles(loaded.layout)
		route(loaded.layout,loaded.objects)
		lagoons()
		if i%10==0: print("Azure sample #",i," seed=",current," tiles=",layout.tiles.size()," checks=",checks," failures=",errors)
	check(signatures.size()==seeds.size(),"unique terrain profiles")
	store.clear("run")
	times.sort()
	print("Azure generation seeds=",seeds.size()," unique=",signatures.size()," retries=",retry," minWalkable=",min_route," minChestGap=",minimum_gap," deepPools=",pool_count," falls=",outlets," shared=",rim_samples," faces=",rendered_faces," medianMs=",times[RUNS/2]," checks=",checks," failures=",errors)
	quit(int(errors>0))
