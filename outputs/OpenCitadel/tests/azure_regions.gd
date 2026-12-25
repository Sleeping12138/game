extends SceneTree
## godot --headless -s tests/azure_regions.gd [-- 100]
## Optional count of deterministic run seeds. Exercise the saved tile data,
## independently of the generator's own reachability mask and retry criteria.
const Cave=preload("res://scripts/world/azure/plan.gd")
const Motion=preload("res://data/movement.gd")
const FEATURES={"entry":"crystal","grove":"canopy","mine":"mine",
	"lode":"amethyst","sink":"spire","heart":"heart"}
const START_SEEDS=[354,0,1,2,3,8,34,112403]
var checks:=0
var failures:=0
var current:=0
var dry:=PackedByteArray()
var wet:=PackedByteArray()
var height:=PackedFloat32Array()
var depth:=PackedFloat32Array()
var falls:Array[Vector2]=[]
var features:={}
var worst_view:=0.

func check(ok:bool,note:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		if failures<=20:printerr("FAIL seed ",current," ",note)
	return ok

func xy(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func unpack(layout:Dictionary):
	features.clear()
	falls.clear()
	for a in [dry,wet,height,depth]:
		a.resize(Cave.N*Cave.N)
		a.fill(0)
	for t in layout.tiles:
		for z in 8:
			for x in 8:
				var j:=(z+1)*10+x+1
				if t.rock[j]:continue
				var i:=Cave.index(xy(t.pos)+Vector2(x-4,z-4))
				height[i]=t.ground[j]
				depth[i]=t.depth[j]
				if depth[i]>0.: wet[i]=1
				else: dry[i]=1
		for f in t.falls:
			if xy(f.at).length()<20.:falls.append(xy(f.at))
	# A footprint may extend into a later parcel. Resolve scenery only
	# after all dry/wet classifications have been filled.
	for t in layout.tiles:
		for a in t.decor:
			if not features.has(a.kind):features[a.kind]=[]
			features[a.kind].append(xy(a.pos))
			for shape in Cave.shapes(a):
				var at:=xy(shape[0])
				var r:float=shape[1]+Motion.BODY_RADIUS+.02
				var n:=ceili(r+.5)
				for dz in range(-n,n+1):
					for dx in range(-n,n+1):
						var i:=Cave.index(at)+dz*Cave.N+dx
						if Cave.point(i).distance_squared_to(at)<=r*r:dry[i]=0

# Cell value 1 = eligible, 2 = reached. Only shared edges count.
func flood(mask:PackedByteArray,start:Vector2,max_step:float)->int:
	var first:=Cave.index(start)
	if mask[first]!=1:return 0
	var queue:=PackedInt32Array([first])
	mask[first]=2
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for side in Cave.DIR:
			var n:int=i+side
			if mask[n]!=1 or absf(height[i]-height[n])>max_step+.001:continue
			mask[n]=2
			queue.append(n)
	return head

func nearest(mask:PackedByteArray,p:Vector2,r:int)->float:
	var best:=INF
	for z in range(-r,r+1):
		for x in range(-r,r+1):
			var i:=Cave.index(p)+z*Cave.N+x
			if mask[i]==2:best=minf(best,Cave.point(i).distance_to(p))
	return best

func run_seed():
	var layout:=Cave.new().generate(current+65537)
	if not check(not layout.is_empty() and not layout.fallback,"generation"):return
	if not check(layout.has_all(["regions","sink"]) and layout.regions.has_all(FEATURES.keys()) and layout.regions.size()==6,"region roster"):return
	unpack(layout)
	check(flood(dry,xy(layout.spawn),layout.terrain.auto_step_height)>0,"dry spawn")
	# All rivers share one water level. Ignore changes in the riverbed here.
	var count:=flood(wet,Cave.HUB_POOL,INF)
	check(count>0 and depth[Cave.index(Cave.HUB_POOL)]>1.4,"swimmable entry lagoon")
	check(falls.size()==2,"twin waterfalls")
	for p in falls:check(wet[Cave.index(p)]==2,"disconnected waterfall at "+str(p))
	check(wet[Cave.index(layout.sink)]==2 and depth[Cave.index(layout.sink)]>1.4,"deep sink connection")
	for id in FEATURES:
		var region:Dictionary=layout.regions[id]
		var center:Vector2=region.center
		var view:Vector2=region.view
		# Views are composition anchors. A nearby standable square is enough.
		var gap:=nearest(dry,view,4)
		worst_view=maxf(worst_view,gap)
		check(gap<=3.,id+" view "+str(view)+" nearest dry cell "+str(gap))
		if id=="sink":
			check(center==layout.sink and nearest(wet,view,5)<=4.5,"sink view near connected shore")
		else:
			check(nearest(dry,center,4)<=3.,id+" center approach")
		var suitable:=false
		for marker in features.get(FEATURES[id],[]):
			if center.distance_to(marker)>16.:continue
			if nearest(dry,marker,5)<=4.5:
				suitable=true
				break
		check(suitable,id+" landmark missing or inaccessible")
	if current==354:print("Seed 354: ",count," connected water cells, ",falls.size()," entry falls, worst view gap ",worst_view)

func _initialize():
	var args:=OS.get_cmdline_user_args()
	var samples:int=START_SEEDS.size() if args.is_empty() else maxi(1,int(args[0]))
	for i in samples:
		current=START_SEEDS[i] if i<START_SEEDS.size() else i*7919
		run_seed()
	print("Azure regions: seeds=",samples," checks=",checks," failures=",failures," worstViewMetres=",worst_view)
	quit(int(failures>0))
