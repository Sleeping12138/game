extends "res://scripts/world/terraced_plan.gd"
## Firebird court, furnace district and foundry. All coordinates in metres.
## A hazard occupies a whole sample, even where the hot surface is recessed.
const Arena=preload("res://scripts/world/boss_arena.gd")
const MAGMA:=Arena.MAGMA
const BED:=Arena.BED
const FACING:=Vector3(-.44,0,.89799777)
const GATE:=Vector2(0,9)
const BRAZIERS:=[Vector2(5.82,8.45),Vector2(10.4,8.45),Vector2(-4.6,8.45),Vector2(-8.2,8.45)]
const SITES:={"master":Vector2(0,-26),"forge":Vector2(-36,3),"shop":Vector2(30,-18),
	"cache_a":Vector2(-56,-35),"cache_b":Vector2(59,20),"cache_c":Vector2(14,63),
	"altar":Vector2(26,-55),"quay":Vector2(55,-30),"foundry":Vector2(-49,51),
	"shaft":Vector2(-21,-61),"viaduct":Vector2(-7,31),"depot":Vector2(36,35)}
const VERSION:=2
const Outer=preload("res://scripts/world/ember/outskirts.gd")
var inner_seen:=PackedByteArray()
var hubs:={}
var sources:=PackedVector3Array()
func block_box(center:Vector2,size:Vector3,axes:Basis):
	var limit:=ceili((size.x+size.z)*.5+.5)
	for x in range(floori(center.x)-limit,floori(center.x)+limit+1):
		for z in range(floori(center.y)-limit,floori(center.y)+limit+1):
			var q:=axes.transposed()*Vector3(x+.5-center.x,0,z+.5-center.y)
			if absf(q.x)<size.x*.5+.36 and absf(q.z)<size.z*.5+.36:
				blocked[cell(x,z)]=1

var fissure:=PackedByteArray()

func _init():
	biome="ember"

# Keep the centre line of every route dry. Where these lines cross the
# radial molten seams the same samples become navigable bridge decks.
func _avenue(a:Vector2,b:Vector2,scale:=1.):
	var count:=ceili(a.distance_to(b)/1.5)
	var bend:=a.direction_to(b).orthogonal()*rng.randf_range(-7.5,7.5)
	var width:=rng.randf_range(6.,9.)*scale
	for k in range(count+1):
		var f:=float(k)/count
		var c:=a.lerp(b,f)+bend*sin(f*PI)
		_carve(c,width+1.25*sin(f*TAU))
		for x in range(floori(c.x)-3,floori(c.x)+4):
			for z in range(floori(c.y)-3,floori(c.y)+4):
				if Vector2(x+.5,z+.5).distance_squared_to(c)<6.8:road[cell(x,z)]=166

func _paths():
	hubs.clear()
	fissure.resize(N*N)
	fissure.fill(0)
	_carve(Vector2.ZERO,23.)
	for key in SITES:
		var p:Vector2=SITES[key]+Vector2(rng.randf_range(-4.,4.),rng.randf_range(-4.,4.))
		if key=="master":p.x=0.
		p=p.floor()+Vector2(.5,.5)
		hubs[key]=p
		_carve(p,rng.randf_range(11.5,15.8))
		_pad(p,5.1)
	summit=hubs.foundry
	_carve(summit,16.)
	_pad(summit,Arena.EMBER+.9)
	_avenue(Vector2(0,-14),hubs.master)
	_avenue(Vector2(-12,0),hubs.forge)
	_avenue(Vector2(14,-7),hubs.shop)
	for path in [["foundry","forge","cache_a","shaft","altar","quay","shop","cache_b","depot","cache_c","foundry"],
			["forge","master","shop"],["forge","viaduct","depot"],["viaduct","cache_c"],
			["master","shaft"],["master","altar"]]:
		for k in path.size()-1:_avenue(hubs[path[k]],hubs[path[k+1]])
	for pair in [["cache_b","quay"],["foundry","viaduct"],["cache_a","master"],["depot","shop"]]:
		if rng.randf()<.65:_avenue(hubs[pair[0]],hubs[pair[1]])
	for k in 14:
		var p:Vector2=hubs.values()[rng.randi_range(0,hubs.size()-1)]
		var offset:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(7.,12.)
		if (p+offset).length()>24.:ponds.append([p+offset,rng.randf_range(3.6,7.1)])
	for pool in ponds:
		var p:Vector2=pool[0]
		for z in range(floori(p.y)-8,floori(p.y)+9):
			for x in range(floori(p.x)-8,floori(p.x)+9):
				if Vector2(x+.5,z+.5).distance_to(p)<pool[1]:fissure[cell(x,z)]=1

func _lava(i:int):
	water[i]=1.
	waterline[i]=MAGMA
	height[i]=BED
	road[i]=0

func _court(i:int,p:Vector2):
	var x:=p.x
	var z:=p.y
	road[i]=0
	height[i]=0.
	# The sealed north wall ends before the upper promenade on the right.
	if z>=10. and x>=-10. and x<15.:
		solid[i]=1
		height[i]=6.35+float(absi(floori(x))%3)*.38+floorf((z-10.)*.6)*.56
		return
	if absf(x)<3. and z>3.:
		road[i]=255
		return
	if absf(x)<3. and z<=-4.:
		road[i]=170
		return
	if p.length()<5.1:return
	# Left hand lip of the disc and a stepped spillway under the drawbridge.
	if (x>0. and p.length()<7.35) or (x>=3. and x<5. and z>4.) \
			or (x>=5. and x<12. and z>=-4. and z< -1.) \
			or (x>=11. and x<14. and z>=-2. and z<3.) \
			or (x>=13. and z>=1. and z<4.):
		_lava(i)
		return
	if x<=-7.:
		var level:=minf(7.,floorf(-x)-6.)
		if absf(z)<2.:
			road[i]=170
		height[i]=level*STEP
	if z< -8. and x>4.:
		height[i]=STEP*minf(floorf(-z)-8.,5.)

const R:=Arena.FORGE_RIGHT
const T:=Arena.FORGE_NEAR
func _pad_area(i:int,h:float,trail:=0):
	solid[i]=0
	height[i]=h
	water[i]=0.
	waterline[i]=0.
	road[i]=trail

func _cut_channels():
	# Each apron is tied to its generated hub. Work in screen-oriented
	# coordinates for the rear facade, grid coordinates for bridge hinges.
	for site:String in hubs:
		var radius:int={"foundry":20,"cache_a":14,"cache_b":14,"cache_c":16,"altar":15,"forge":12,"master":10,"shop":12,"shaft":9,"depot":8,"quay":9,"viaduct":7}.get(site,8)
		var o:Vector2=hubs[site]
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var q:=Vector2(x,z)
				var len:=q.length()
				if len>radius or (q+o).length()<17.51:continue
				var i:=index(o+q)
				var u:=q.dot(R)
				var v:=q.dot(T)
				var track:=road[i]
				var keep:=track>0
				match site:
					"foundry":
						if len<=Arena.EMBER_LIP:_pad_area(i,Arena.EMBER_HEIGHT,0)
						elif len<=Arena.EMBER_MOAT:
							# Two intact spokes. The north side feeds the casting head.
							if Arena.ember_bridge(q):
								_pad_area(i,Arena.EMBER_HEIGHT-STEP,255)
							else:
								solid[i]=0
								_lava(i)
						elif len<Arena.EMBER_MOAT+1.12 and v>0.:
							_pad_area(i,1.3,166 if keep else 0)
						elif v<=0. and len<Arena.EMBER_MOAT+1.:
							solid[i]=1
							height[i]=7.8+floorf(noise.get_noise_2d(x,z)*4.)*.3
							water[i]=0.
							road[i]=0
					"cache_b":
						# West broken lip is jumpable. The southern causeway is permanent.
						# North gap has an actual hinged span, initially up.
						var cheb:=maxi(absi(x),absi(z))
						if cheb<=4:_pad_area(i,1.04,0)
						elif z<=-5 and absi(x)<=1:
							if cheb<=10:_pad_area(i,1.04,255 if z<0 and x<5 and cheb<=9 else 0)
						elif cheb<=9 and not (x<=-7 and absi(z)<=1):
							solid[i]=0
							_lava(i)
						elif cheb<=11:_pad_area(i,1.04,0)
					"cache_c":
						# A high shelf with an S ramp, a stone rib and a rear ledge.
						if len<5.:_pad_area(i,2.34,0)
						elif len<10.8:
							if absf(u-.34*v)<2.3 or (u>0. and absf(v+.29*u+3.6)<1.91):
								_pad_area(i,2.34-STEP*minf(5.,floorf(len-5.)*.5),166)
							else:
								solid[i]=0
								_lava(i)
						elif len<13.8:_pad_area(i,1.56,166 if keep else 0)
					"cache_a":
						# The vault is reached at either end of a split casting trench.
						if len<10.8:
							_pad_area(i,1.04,166 if keep else 0)
							if (absf(v-4.2)<1.6 and absf(u)<5.6) or (v< -3.6 and absf(u)>3. and absf(u)<6.):
								_lava(i)
						elif len<13. and not solid[i]:_pad_area(i,1.04,track)
					"altar":
						if len<=10.3:
							_pad_area(i,1.82-.26*clampf(floorf(len-5.),0,4),0)
							if len>6.2 and (v< -3. or (absf(u)>3.2 and absf(v)<2. and len<8.6)):_lava(i)
					"forge":
						if len<8.7:
							_pad_area(i,1.04,166 if keep else 0)
							if v< -4.6 and absf(u)>2.1:_lava(i)
					"master":
						if len<7.4:_pad_area(i,1.04,166 if keep else 0)
					"shop":
						if len<=8.9:_pad_area(i,1.04,166 if keep else 0)
					_:
						if len<=5.:_pad_area(i,1.04,166 if keep else 0)
	# The iron switchback up from the southwest bank keeps the island optional.
	var shore:Vector2=hubs.cache_b
	for z in range(-12,13):
		for x in range(-12,-9):
			_pad_area(index(shore+Vector2(x,z)),1.04,166)
	for z in [-12,-11,-10,10,11,12]:
		for x in range(-12,4):_pad_area(index(shore+Vector2(x,z)),1.04,166)
	# Preserve the existing rail gauge and its continuous ramp out of the court.
	for z in range(-22,-12):
		for x in range(-3,3):
			_pad_area(cell(x,z),STEP*clampf(-z-13.,0.,4.),170)

func _relief():
	for z in range(-100,100):
		for x in range(-100,100):
			var i:=cell(x,z)
			var p:=Vector2(x+.5,z+.5)
			var n:=noise.get_noise_2d(x,z)
			var grain:=noise.get_noise_2d(2*x,2*z)
			var bank:=distance[i]+n*2.45+grain
			if bank<0.:
				height[i]=maxf(6.5,8.9+floorf(n*6.+grain*3.)*.47)
				continue
			solid[i]=0
			var r:=p.length()
			if r<17.5:
				_court(i,p)
				continue
			var seam:=r+n*9.2+grain*1.45
			var molten:=absf(seam-33.)<2.45 or absf(seam-58.)<2.9 or fissure[i]
			if molten and not clear[i]:
				if road[i]:road[i]=255
				else:
					_lava(i)
					continue
			var lift:=1.85+n*2.65+grain*.87+maxf(0.,5.-bank)*.48
			if clear[i]:lift=1.04
			if p.distance_to(summit)<Arena.EMBER+1.9:lift=2.34
			if road[i]==255:lift=.78
			height[i]=STEP*clampf(roundf(lift/STEP),0.,17.)
	_cut_channels()
	# Limit slopes only over dry neighbours, preserving vertical molten banks.
	for pass_id in 2:
		for way in [1,-1]:
			for i in range(N+1,N*N-N-1) if way==1 else range(N*N-N-2,N,-1):
				if solid[i] or water[i]>0.:continue
				# A diagonal across two risers used to exceed auto-step height.
				for j in [i-way,i-way*N,i-way*N+1,i-way*N-1]:
					if water[j]==0.:height[i]=minf(height[i],height[j]+STEP)

	# Mirror the apron correction used when opening a previous city.
	var reach:=ceili(Arena.EMBER_APRON)
	for z in range(-reach,reach+1):
		for x in range(-reach,reach+1):
			var q:=Vector2(x,z)
			var i:=index(summit+q)
			if not solid[i] and water[i]<=0.:
				height[i]=maxf(height[i],Arena.ember_min_height(q.length()))

func _sites():
	for key:String in ["master","shop","forge","altar","cache_a","cache_b","cache_c"]:
		var chest:=key.begins_with("cache")
		objects[key]={"kind":"chest" if chest else key,"pos":_xyz(hubs[key]),"used":false}
		if chest:objects[key].group=key

func _block(p:Vector2,r:float):
	var radius:=ceili(r+1.)
	for z in range(floori(p.y)-radius,floori(p.y)+radius+1):
		for x in range(floori(p.x)-radius,floori(p.x)+radius+1):
			if Vector2(x+.5,z+.5).distance_to(p)<r+.77:blocked[cell(x,z)]=1

func _place(kind:String,p:Vector2,s:=1.,yaw:=0.):
	var detail_seed=rng.randi()
	# Leave the outer shelf unobstructed without reshuffling the other banks.
	if kind=="basalt" and (p.distance_to(hubs.cache_c)<14.24 or p.distance_to(hubs.altar)<16.2):return
	additions.append({"kind":kind,"pos":_xyz(p),"scale":s,"yaw":yaw,"seed":detail_seed})
	reserved[index(p)]=1
	if kind=="basalt":_block(p,.49*s)
	if kind=="brazier":_block(p,.57*s)

func _dress():
	for p in BRAZIERS:_place("brazier",p)
	for x in range(-3,4):_block(GATE+Vector2(x,0),.65)
	for s in [-1.,1.]:_block(Vector2(s*2.2,2.8),.54)
	# Reserve building pads and approaches before dressing banks.
	for site in hubs:
		var pad:Vector2=hubs[site]
		var radius:float={"foundry":16.,"cache_b":12.,"cache_c":10.5,"cache_a":10.,"altar":10.}.get(site,8.5)
		for z in range(-16,17):
			for x in range(-16,17):
				if Vector2(x,z).length()<radius:reserved[index(pad+Vector2(x,z))]=1
	for z in range(-94,95):
		for x in range(-94,95):
			var i:=cell(x,z)
			if solid[i] or water[i]>0. or reserved[i] or clear[i] or road[i]:continue
			var p:=point(i)
			var r:=p.length()
			if r<10.:continue
			var edge:=false
			var rim:=false
			for j in DIR:
				if solid[i+j]:edge=true
				if water[i+j]>0.:rim=true
			if r>18. and p.distance_to(summit)<20.:continue
			if (edge or rim) and not blocked[i] and r>14. and rng.randf()<.21:
				_place("basalt",p,rng.randf_range(.42,1.7 if edge else .72),rng.randf()*TAU)
			elif rng.randf()<(.21 if edge or rim else .041):
				_place("rubble",p,rng.randf_range(.51,1.17),rng.randf()*TAU)

func _check()->bool:
	sources.clear()
	preload("res://scripts/world/ember/city.gd").survey(self)
	for a in additions:
		if a.kind=="brazier":sources.append(a.pos)
	if not super():return false
	var inner:int=metrics.walkable
	inner_seen=seen.duplicate()
	if not Outer.new().build(self,inner*2):
		metrics.ok=false
		return false
	seen.fill(0)
	if not super():return false
	metrics.inner_walkable=inner
	metrics.ok=metrics.walkable==inner*2
	for key in Outer.SITES:
		if not seen[index(hubs[key])]:metrics.ok=false
	return metrics.ok

func generate(seed_value:int)->Dictionary:
	var result=super(seed_value)
	if not result.is_empty():
		result.districts=hubs.duplicate()
		result.ember_city=VERSION
	return result

func _parcel(q:Vector2i,tiles:Array):
	super(q,tiles)
	if not parcels.has(q):return
	var t:Dictionary=parcels[q]
	# Keep the actual recessed bed for physics. The visible surface sits
	# above it. The disc covers its own undercut on the channel side.
	var skin:PackedFloat32Array=t.ground.duplicate()
	for j in 100:
		var p:=Vector2(q*8)+Vector2(j%10-4.5,floori(j*.1)-4.5)
		if t.depth[j]>0. or (p.x>0. and p.length()<5.1):skin[j]=MAGMA
	t.surface=skin
