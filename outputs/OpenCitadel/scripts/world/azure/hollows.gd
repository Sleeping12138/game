extends RefCounted
## Excavate two blind galleries in solid stone. Keep the entrance at the
## existing elevation, so the one-metre grid remains the only walkable floor.
static func half_width(depth:int)->int:
	return 1 if depth<4 else (2 if depth in [4,10] else 3)

static func carve(p)->Array:
	var result:=[]
	var solid:PackedByteArray=p.solid
	var water:PackedFloat32Array=p.water
	var reserved:PackedByteArray=p.reserved
	var clear:PackedByteArray=p.clear
	var span:int=p.N
	# Prefer a shelf overlooking the underground river and the old works.
	for tag in ["veil","shaft"]:
		var target:Vector2=p.sink if tag=="veil" else p.mine
		var best:=INF
		var mouth:=-1
		var axis:=0
		for z in range(16-p.HALF,p.HALF-15):
			for x in range(16-p.HALF,p.HALF-15):
				var i:int=(z+p.HALF)*span+x+p.HALF
				if solid[i] or water[i] or clear[i] or reserved[i]:continue
				if not (solid[i-1] or solid[i+1] or solid[i-span] or solid[i+span]):continue
				var at:=Vector2(x+.5,z+.5)
				var d:=at.distance_squared_to(target)
				if d>=best or at.length_squared()<27.*27. or at.distance_to(p.summit)<27.:continue
				if at.distance_to(p.mine)<15. or at.distance_to(p.mine+Vector2(0,14))<15.:continue
				if at.distance_to(p.sink+Vector2(12,0))<10.:continue
				for dir in p.DIR:
					if not p.solid[i+dir] or p.solid[i-dir] or p.water[i-dir]:continue
					var side:int=p.N if absi(dir)==1 else 1
					if not _fits(p,i,dir,side):continue
					# Prefer walls the arrival camera can see from below.
					var score:=d+maxf(0.,-p.FRONT.dot(p.point(i+dir)-at))*200.
					if score<best:
						best=score
						mouth=i
						axis=dir
		if mouth==-1:continue
		var across:int=p.N if absi(axis)==1 else 1
		var floor_y:float=p.height[mouth]
		for depth in range(0,11):
			var width:=half_width(depth)
			for w in range(-width,width+1):
				var j:=mouth+axis*depth+across*w
				if depth>0:
					p.solid[j]=0
					p.height[j]=floor_y
					p.distance[j]=1.+minf(3.,width-absi(w))
				p.reserved[j]=1
				p.clear[j]=1
		var door:Vector3=p._xyz(p.point(mouth+axis))
		var inward:Vector3=p._xyz(p.point(mouth+axis))-p._xyz(p.point(mouth))
		var chamber:=door+inward*6.
		result.append({"kind":tag,"mouth":door,"axis":inward,"prize":chamber+inward})
		if tag=="shaft":
			p.objects.ore_shutter={"kind":"shutter","pos":door,"axis":inward,"used":false}
	return result

static func _fits(p,i:int,d:int,side:int)->bool:
	for w in range(-1,2):
		var k:=i+side*w
		if p.solid[k] or p.water[k] or p.reserved[k] or absf(p.height[k]-p.height[i])>.27:return false
	for depth in range(1,12):
		var width:=2 if depth<=2 else 4
		for w in range(-width,width+1):
			if not p.solid[i+d*depth+w*side]:return false
	return true

# Small, breakable objects are placed after large scenery. No doorway,
# service or direct approach to the boss can be plugged by a random prop.
static func place(p):
	for spec in [["dew_cap","grove",Vector2(3,2)],["dew_cap","grove",Vector2(-4,-2)],
			["supply","mine",Vector2(3,4)],["supply","mine",Vector2(-4,4)],
			["ore_bloom","lode",Vector2(5,4)],["ore_bloom","lode",Vector2(-5,-4)]]:
		var center:Vector2=p.regions[spec[1]].center
		var point:Vector2=center+spec[2]
		for attempt in 81:
			var i:int=p.index(point)+((attempt+40)%9-4)+p.N*(floori(((attempt+40)%81)/9.)-4)
			var at:Vector2=p.point(i)
			if at.distance_to(center)<3.5 or at.distance_to(center)>9.:continue
			if spec[1]=="lode" and at.distance_to(center)<6.5:continue
			if p.solid[i] or p.water[i] or p.reserved[i] or p.blocked[i]:continue
			var ok:=true
			for step in p.DIR:
				var j:int=i+step
				if p.solid[j] or p.water[j] or p.blocked[j] or p.reserved[j] or absf(p.height[i]-p.height[j])>.27:ok=false
			if not ok:continue
			for other in p.objects.values():
				if p._xyz(at).distance_to(other.pos)<3.5:ok=false
			if not ok:continue
			var key:String=spec[0]+("_a" if spec[2].x>0 else "_b")
			p.objects[key]={"kind":spec[0],"pos":p._xyz(at),"used":false}
			p.reserved[i]=1
			for step in p.DIR:p.reserved[i+step]=1
			break
