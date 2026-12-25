extends RefCounted
## Dress saved and new gardens alike. Only the presentation parcels are
## copied. The save's layout, object IDs, RNG and opened caches stay untouched.
const Plan=preload("res://scripts/world/crimson/plan.gd")
const ORDER=["shop","forge","master","cache_a","cache_b","cache_c","altar"]
const Motion=preload("res://data/movement.gd")
const YAW=PI*.75
const U=Vector3.UP
const RIGHT=Vector3(-.70710678,0,-.70710678)
const NEAR=Vector3(.70710678,0,-.70710678)
# x across the stage, z towards the viewer, footprint radius, obstacle height.
# The fronts stay open. No shapes on carpets, paving or the interaction point.
const BOUNDS={
	"shop":[[-1.91,-3.24,.23,3.4],[1.91,-3.24,.23,3.4],[-1.91,-1.68,.47,3.1],[1.91,-1.68,.48,3.1],[-1.,-2.39,.62,1.6],[.13,-2.38,.63,1.7],[1.2,-2.37,.63,1.6],[-2.63,-.44,.6,1.1],[2.43,-.28,.61,1.2]],
	"forge":[[-.92,-2.66,.23,2.9],[-2.13,-1.46,1.06,3.6],[-2.09,.18,.6,.84],[.01,-2.59,.62,2.4],[1.34,-2.54,.6,2.4],[2.59,-1.82,.57,3.1],[2.47,-.34,.72,2.1],[1.8,.56,.42,1.]],
	"master":[[-3.04,-.96,.36,2.],[3.03,-.96,.36,2.],[-2.2,-2.71,.25,3.5],[2.2,-2.71,.25,3.5]],
	"cache_a":[[-1.57,-.57,.46,1.45],[-.66,-1.97,.42,2.5],[.27,-2.04,.52,2.6],[1.61,-1.12,.39,1.53]],
	"cache_b":[[-1.95,-1.28,.55,3.45],[1.95,-1.28,.55,2.5],[.56,-2.02,.6,1.2],[-.56,-2.02,.6,1.2]],
	"cache_c":[[-1.56,-2.75,.51,1.31],[-.36,-2.75,.51,1.12],[.85,-2.75,.5,1.12],[1.74,-2.22,.31,2.8],[-2.01,-.67,.4,2.67],[-1.28,-1.83,.49,1.],[.04,-1.98,.6,.94],[1.24,-1.85,.56,.94],[2.05,-.78,.44,1.34]],
	"altar":[[-2.32,-1.63,.62,3.8],[2.32,-1.63,.62,3.8],[-2.88,.22,.35,1.5],[2.88,.22,.35,1.5]]
}
var tiles:Dictionary={}
var sites:Dictionary={}
var marks:Dictionary={}
var atlas:Image
var zones:Image
var sections:Dictionary={}
var tree_tokens:=0
var clusters:=0

static func obstacles(key:String,at:Vector3)->Array:
	var pieces:=[]
	for v in BOUNDS.get(key,[]):
		pieces.append([at+RIGHT*v[0]+NEAR*v[1],v[2],v[3]])
	return pieces

static func _flat(at:Vector3)->Vector2:
	return Vector2(at.x,at.z)

# A slow transition over the path between two landmarks, independent of tile
# load order. The opening view and its reflection use the original colours.
static func region(uv:Vector2)->Color:
	var u:=uv.dot(Plan.EAST)
	var v:=uv.dot(Plan.NORTH)
	var edge:=smoothstep(17.,28.,uv.length())
	var west:=(1.-smoothstep(-32.,-9.,u))
	var east:=smoothstep(9.,31.,u)
	var shore:=(1.-smoothstep(-49.,-27.,v))*edge
	var flower:=smoothstep(-9.,21.,v)*west
	var bronze:=east*(1.-smoothstep(22.,54.,v))
	var moon:=smoothstep(20.,56.,v)*(1.-west*.86)
	var mask:=edge*(1.-shore)
	return Color(maxf(flower,moon*.72)*mask,bronze*mask,shore,west*(1.-flower)*mask)

func _init(layout:Dictionary,objects:Dictionary):
	for id in ORDER:
		if objects.has(id):
			sites[id]=objects[id].pos
			marks[Plan.parcel(sites[id])]=id
	for t in layout.tiles:sections[t.cell]=t
	for t in layout.tiles:
		var drawn:Dictionary=t.duplicate()
		drawn.decor=[]
		drawn.ornaments=[]
		if marks.has(t.cell):
			drawn.site=marks[t.cell]
			drawn.anchor=sites[drawn.site]
			drawn.footings=_supports(drawn.site,drawn.anchor)
		tiles[t.id]=drawn
		_dress(t,drawn)

# A saved court can meet a shallow stair or a bank at its edge.
# Extend foundations down to the lowest adjacent stone without raising
# the walking surface or changing the original water/height samples.
func _supports(key:String,at:Vector3)->Array:
	var out:=[]
	for step in obstacles(key,at):
		var lowest:=at.y
		var p:Vector3=step[0]
		var radius:float=step[1]+.31
		for z in range(floori(p.z-radius),ceili(p.z+radius)):
			for x in range(floori(p.x-radius),ceili(p.x+radius)):
				var t:Dictionary=sections[Plan.parcel(Vector3(x+.5,0,z+.5))]
				var i:=int(z-t.pos.z+5)*10+int(x-t.pos.x+5)
				lowest=minf(lowest,t.ground[i])
		out.append([p,radius,0. if at.y-lowest<.01 else at.y-lowest+.11])
	return out

# A character saved at a place where a solid post now stands must be
# able to walk away immediately. Only an actual intersection is corrected.
func clear_return(p:Vector3)->Vector3:
	for key in sites:
		var at:Vector3=sites[key]
		if at.distance_squared_to(p)>42.:continue
		for prop in obstacles(key,at):
			if p.y>at.y+prop[2]-.025:continue
			if _flat(prop[0]).distance_squared_to(_flat(p))<pow(prop[1]+Motion.BODY_RADIUS-.012,2.):
				return at+NEAR*sqrt(2.)
	return p

func _dress(t:Dictionary,drawn:Dictionary):
	# Thin the low reach of a tree or root only if it actually encroaches
	# on a site. Removing the same tree in both passes avoids invisible trunks.
	var close:=[]
	for id in sites:
		if t.pos.distance_squared_to(sites[id])<225.:close.append(id)
	for a in t.decor:
		var at:Vector3=a.pos
		var clipped:=false
		var tree:bool=a.kind=="maple"
		for id in close:
			var d:Vector3=at-sites[id]
			var x:=absf(d.dot(RIGHT))
			var z:=d.dot(NEAR)
			if tree:
				clipped=(x<4.6 and z> -5. and z<6.4) or (x<2.95 and z>0. and z<9.)
				if id in ["forge","master","shop","cache_a"]:
					clipped=clipped or (x<6.35 and z> -5.3 and z<8.8)
			elif a.kind=="veins":
				clipped=x<4.6 and z> -4. and z<5.
			else:
				clipped=x<3.9 and z> -3.9 and z<2.2
			if clipped:break
		if clipped:continue
		if at.length_squared()<324.:
			drawn.decor.append(a)
			continue
		var seed_val:int=a.seed
		var reg:=region(_flat(at))
		var prop:Dictionary=a
		if tree:
			var token:=""
			if reg.a>.4:
				if seed_val%8 in [0,3]:token="mask"
				elif seed_val%3==2:token="paper"
			elif reg.g>.46 and seed_val%3==1:token="founder" if seed_val%2 else "chain"
			elif reg.b>.56 and seed_val%5==0:token="jetty"
			elif reg.r>.43 and seed_val%4==1:
				token="paper" if at.dot(RIGHT)< -16. else "pilgrim"
			elif at.dot(RIGHT)>28. and reg.r>.24 and seed_val%4==3:token="ruin"
			if token!="":
				drawn.ornaments.append([token,at,clampf(a.scale,.75,1.18),YAW+float(seed_val%9-4)*.15])
				tree_tokens+=1
		elif a.kind in ["stone","fern","leaves","lily"]:
			if reg.r>.24 and (at.dot(RIGHT)< -12. or reg.r>.61) and seed_val%5!=0:
				prop=a.duplicate()
				prop.kind="lily"
				prop.scale=.61+float(seed_val%13)*.039
			elif reg.g>.38 and seed_val%4!=0:
				prop=a.duplicate()
				prop.kind="slag" if seed_val%4!=2 else "stone"
			elif reg.b>.52 and seed_val%3!=0:
				prop=a.duplicate()
				prop.kind="reed"
			elif reg.a>.55 and seed_val%4==0:
				prop=a.duplicate()
				prop.kind="lily"
			if a.kind=="stone" and seed_val%3==0 and (reg.r>.33 or reg.g>.54 or reg.b>.6):
				# Low fragments, below step height. Larger set pieces use actual
				# trunks or the cylinder set at their dedicated landing.
				drawn.ornaments.append(["shards" if reg.g>.53 else "tiles",at,.83+.07*(seed_val%5),YAW+seed_val%7])
		drawn.decor.append(prop)
	if t.pos.length_squared()<280.:return
	# Fill the soil between individual flowers with broad drifts, but leave
	# every path, bank, and the spaces in front of chests visible.
	for z in 8:
		for x in 8:
			var j:=11+10*z+x
			if t.rock[j] or t.depth[j]>0.:continue
			var pos:Vector3=t.pos+Vector3(x-3.5,t.ground[j],z-3.5)
			var q:=_flat(pos)
			var roll:=absi(hash(Vector3i(int(q.x*2.),int(q.y*2.),t.seed)))
			var reg:=region(q)
			# Blend the last few metres into each setting. Clumps can creep
			# over the old paving on the sides but never across the approach.
			var inner:=false
			for id in close:
				var delta:Vector3=pos-sites[id]
				var lateral:=absf(delta.dot(RIGHT))
				var rear:=-delta.dot(NEAR)
				var reach:=delta.length_squared()
				if reach>47.:continue
				var chest:bool=id.begins_with("cache")
				var width:=2.33 if chest else 3.16
				var gap:=1.78 if chest else 2.
				if rear< -1.54 and lateral<gap:inner=true;break
				if rear<2.45 and rear> -1.54 and lateral<width:
					inner=true
					break
				if (id in ["shop","forge"] and rear>0. and rear<3.72 and lateral<width):inner=true;break
				if reach>32. or (t.trail[j] and reach>24.):continue
				var small:=""
				match id:
					"cache_c":
						small=["reed","reed","reed","stone","stone","fern"][roll%6]
					"cache_b":
						if roll%7<4:small=["stone","stone","fern","lily"][roll%4]
					"cache_a","altar":
						if roll%7!=1:small=["blossom","blossom","stone","lily"][roll%4]
					"shop":
						if roll%7<3:small=["fern","leaves","lily"][roll%3]
					"forge":
						if roll%7<3:small=["stone","slag","leaves"][roll%3]
					"master":
						if roll%7<2:small="leaves"
				if not small.is_empty():
					drawn.decor.append({"pos":pos,"kind":small,"seed":roll,"scale":.58+.057*(roll%11)})
					inner=true
					break
			if inner or t.trail[j]:continue
			var rim:bool=t.depth[j-1]>0. or t.depth[j+1]>0. or t.depth[j-10]>0. or t.depth[j+10]>0.
			var kind:=""
			if reg.r>.34 and q.dot(Plan.EAST)< -12. and sin(q.x*.48)+cos(q.y*.58)>-.48 and roll%5!=0:
				kind="blossom"
			elif reg.b>.29 and rim and roll%4!=1:kind="reed"
			elif reg.a>.38 and rim and roll%3!=1:kind="lily"
			if kind.is_empty():continue
			drawn.decor.append({"pos":pos,"kind":kind,"seed":roll,"scale":.70+.045*(roll%12)})
			clusters+=1

# Ambient occlusion and coloured bounce from the lamps, stored in a single
# world map. Light never follows the camera or a generated tile boundary.
func _stamp(p:Vector3,r:float,c:Color):
	var a:=_flat(p)+Vector2.ONE*Plan.HALF
	for z in range(floori(a.y-r),ceili(a.y+r)):
		for x in range(floori(a.x-r),ceili(a.x+r)):
			var d:=a.distance_to(Vector2(x+.5,z+.5))
			if d>=r:continue
			var gain:=1.-smoothstep(.05,r,d)
			var drawn:=atlas.get_pixel(x,z)
			atlas.set_pixel(x,z,(drawn+c*gain).clamp())

func bake(rock:ShaderMaterial,leaves:ShaderMaterial):
	atlas=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGBA8)
	zones=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGBA8)
	for t in tiles.values():
		if t.edge_only:continue
		for z in 8:
			for x in 8:
				var p:=Vector2(t.pos.x+x-3.5,t.pos.z+z-3.5)
				zones.set_pixel(floori(p.x)+Plan.HALF,floori(p.y)+Plan.HALF,region(p))
	for key in sites:
		var p:Vector3=sites[key]
		for block in obstacles(key,p):
			_stamp(block[0],block[1]+1.07,Color(0,0,0,.8))
		_stamp(p,1.5,Color(0,0,0,.75))
		if key.begins_with("cache"):
			for n in 5:
				_stamp(p-NEAR*(1.5+n*.58),3.5,Color(.02,.13,.19,.13) if key=="cache_c" else Color(0,0,0,.19))
		match key:
			"forge":
				_stamp(p-RIGHT*2.1-NEAR*.65,4.4,Color(.99,.33,.04,0))
				_stamp(p+RIGHT*2.3,2.5,Color(.46,.19,.06,0))
			"shop":_stamp(p-NEAR,4.6,Color(.74,.44,.16,0))
			"cache_c":_stamp(p-RIGHT*2.,3.6,Color(.05,.49,.61,0))
			"cache_b","cache_a","altar":
				_stamp(p,3.9,Color(.73,.34,.08,0) if key=="cache_b" else Color(.62,.075,.14,0))
			"master":_stamp(p,4.,Color(.17,.37,.43,0))
	var tex:=ImageTexture.create_from_image(zones)
	rock.set_shader_parameter("districts",tex)
	leaves.set_shader_parameter("districts",tex)
	rock.set_shader_parameter("lamplight",ImageTexture.create_from_image(atlas))
