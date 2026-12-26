extends RefCounted
## The scene kit is downstream of layout and population. Records contain only
## visual transforms. No RNG state, interaction nodes or physics shapes are shared.
const Plan=preload("plan.gd")
const Relics=preload("relics.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const ROOM=Relics.ROOM
const MODELS=["crystal", "amethyst", "mushroom", "canopy", "fern", "ore", "spire", "basalt", "walk", "bridge", "hoist", "cache", "rail", "orrery", "zodiac", "altar", "shop", "forge", "master", "coral", "tube", "scree", "caplets", "shards", "wagon", "windlass", "crown", "gravel", "ledge"]
const BATCHED=["crystal","amethyst","mushroom","canopy","fern","spire","stone","coral","tube"]
const SHADER=preload("mineral.gdshader")
const DIR="res://assets/amethyst/v002/"
var banks:=preload("banks.gd").new()
var encounter:=false
var shader:=ShaderMaterial.new()
var bins:={}
var undergrowth:={}
var batches:={}
var last:=Vector3.INF

var previous:={}
# Use the same touch override as Controls, including desktop device checks.
var compact:=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var tier:=2
var root:Node3D
var sites:={}
var visible_sites:={}

func mount(host:Node3D,layout:Dictionary,stone:ShaderMaterial,level:int):
	tier=level
	root=Node3D.new()
	root.name="AmethystScenery"
	host.add_child(root)
	shader.shader=SHADER
	shader.set_shader_parameter("pigment",load("res://assets/amethyst/v002/albedo.png"))
	shader.set_shader_parameter("relief",load("res://assets/amethyst/v002/normal.png"))
	shader.set_shader_parameter("orm",load("res://assets/amethyst/v002/orm.png"))
	shader.set_shader_parameter("luminescence",load(DIR+"emission.png"))
	if layout.has("boss"):shader.set_shader_parameter("sanctuary",layout.boss)
	banks.register(layout)
	shader.set_shader_parameter("lightmap",stone.get_shader_parameter("radiance_field"))
	shader.set_shader_parameter("inv_size",1./Plan.N)
	set_quality(level)
	for kind in MODELS:
		for i in 3:_source(kind,i)
	for t in layout.tiles:
		for item in t.decor:
			var kind:String=item.kind
			var size:float=item.scale
			var angle:=float(item.seed%127)/127.*TAU
			if kind in BATCHED:
				var rot:=Basis(U,deg_to_rad(116.)+sin(angle)*.32)
				if kind in ["fern","stone","tube"]:rot=Basis(U,angle)
				if kind in ["canopy","mushroom","amethyst"] and item.pos.length()>17.:
					rot=Basis(U,angle)
					rot=rot.scaled_local(Vector3(.84+.23*cos(angle*4.)**2,.82+.25*sin(angle*8.)**2,.94))
				if kind=="coral":rot=ROOM*Basis(U,.42*sin(angle))
				var factor:=size
				if kind=="stone":factor*=.51
				elif kind=="fern":factor*=.82;size*=1.27
				elif kind=="mushroom":factor*=.59
				elif kind in ["coral","tube"]:factor*=.69
				if kind=="stone":kind="ore"
				add(kind,item.pos,rot.scaled_local(Vector3.ONE*size),factor)
			if kind=="mine":
				var center:Vector3=item.pos
				var arch:=center+ROOM*Relics._rail(5.045)
				var gate:=Basis(ROOM*Relics.LATERAL,U,ROOM*-Relics.AXIS)
				add("hoist",arch,gate,1.42)
				add("wagon",center+ROOM*Relics._rail(Relics.CART),ROOM*Relics.TRACK,1.34)
				add("windlass",center+ROOM*Relics.WINCH,ROOM,1.23)
				var line:=Basis(ROOM*-Relics.LATERAL,U,ROOM*Relics.AXIS)
				for offset in [-4.8,.2,5.2]:
					add("walk",center+ROOM*Relics._rail(offset,2.98),line,1.24)
				add("cache",center+ROOM*(Relics.WINCH+Vector3(.7,0,-1.071)),ROOM,1.)
				add("cache",center+ROOM*(Relics.BRAKE+Vector3(.7,0,-.31)),ROOM.scaled_local(Vector3.ONE*.74),.74)
		for site in t.get("works",[]):
			if site.kind=="rail":
				var track:=Basis(U,atan2(site.axis.x,site.axis.z))
				for k in [-9,-3,3,9]:
					add("rail",site.pos+site.axis*k*.71,track,.86)
			if site.kind in ["foundry","mine"]:
				var arr:=Basis(U,atan2(site.axis.x,site.axis.z))
				add("cache",site.pos+arr*Vector3(1.45,0,-1.05),arr,.84)
		_walls(t)
	if layout.has("boss"):
		var seat:Vector3=layout.boss
		add("orrery",seat-ROOM.z*5.58,ROOM,1.7)
		var scale:=preload("res://scripts/world/boss_arena.gd").SCALE
		add("zodiac",seat,ROOM.scaled_local(Vector3(scale,1.,scale)),1.7)
		add("bridge",seat+ROOM.z*(preload("res://scripts/world/boss_arena.gd").AZURE-1.15),ROOM.scaled_local(Vector3(1.18,1.,.49)),1.34)
	if "d" in host and host.d is Dictionary:
		for id in host.d.get("objects",{}):
			var obj:Dictionary=host.d.objects[id]
			if obj.kind in ["shop","forge","altar","master"]:
				sites[id]=obj.pos
				add(obj.kind,obj.pos,ROOM,1.22,0.,id)
	banks.landmarks(self)
	if layout.has("boss"):_spans(layout)

	tick(0.,host.d.get("pos",layout.spawn) if "d" in host else layout.spawn)

func _source(kind:String,i:int):
	var key:=kind+str(i)
	var packed:PackedScene=load(DIR+kind+"_L"+str(i)+".glb")
	var src=packed.instantiate()
	var piece:MeshInstance3D=src.find_children("*","MeshInstance3D",true,false)[0]
	var mesh:=piece.mesh
	src.free()
	var node:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.use_colors=true
	mm.mesh=mesh
	node.multimesh=mm
	node.name=key
	node.material_override=shader
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i<2 and kind in ["crystal","amethyst","wagon","hoist","cache","bridge","shop","forge","altar","master","windlass","orrery","spire"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible=false
	root.add_child(node)
	batches[key]=node

func add(kind:String,pos:Vector3,basis:Basis,scale_factor:float,roof:=0.,site:="",monument:=false):
	var cell:=Vector2i(floori(pos.x/8.),floori(pos.z/8.))
	var index:=undergrowth if kind in banks.SMALL else bins
	if not index.has(cell):index[cell]=[]
	var weight:=clampf(scale_factor,.24,1.7)
	index[cell].append([kind,Transform3D(basis,pos),weight,-1,Color(float(roof>0.),roof,float(monument),0),site,minf(1.,.51+weight)])

func set_quality(level:int):
	tier=level
	last=Vector3.INF
	shader.set_shader_parameter("quality",tier)

static func select_lod(d:float,old:int)->int:
	if old==0 and d<9.72:return 0
	if old==2 and d>15.64:return 2
	if d<8.28 or (old<0 and d<9.):return 0
	if d>18.36 or (old<0 and d>17.):return 2
	return 1

# Keep the extra shop fittings and altar ring in sync with the original
# interaction state, including consumption while the player stands still.
func _sync_sites(at:Vector3):
	var world=root.get_parent()
	for id in sites:
		var obj:Dictionary=world.d.objects.get(id,{})
		var shown:bool=at.distance_squared_to(sites[id])<=900. and not obj.is_empty() \
			and world.active(obj) and world.visible_at(sites[id])
		if shown==visible_sites.has(id):continue
		if shown:visible_sites[id]=true
		else:visible_sites.erase(id)
		last=Vector3.INF

func tick(seconds:float,at:Vector3):
	if not root:return
	shader.set_shader_parameter("elapsed",seconds)
	shader.set_shader_parameter("hero",at)
	var host=root.get_parent()
	var fighting:bool="d" in host and host.d.get("locked",false)
	if fighting!=encounter:
		encounter=fighting
		shader.set_shader_parameter("battle",1. if encounter else 0.)
	_sync_sites(at)
	if last.distance_squared_to(at)<.18:return
	last=at
	banks.stream(self,at)
	var center:=Vector2i(floori(at.x/8.),floori(at.z/8.))
	var visible:={}
	var limit:float=[19.,22.,25.][tier] if compact else [21.,24.,29.][tier]
	var multiplier:float=[1.91,1.58,1.32][tier] if compact else [1.68,1.31,1.04][tier]
	var tiny:float=[6.,9.,12.][tier] if compact else [8.,11.5,17.5][tier]
	_collect(bins,at,center,limit,multiplier,visible,false)
	_collect(undergrowth,at,center,tiny,multiplier,visible,true)
	for key in previous:
		if not visible.has(key):batches[key].visible=false
	for key in visible:
		var node:MultiMeshInstance3D=batches[key]
		var mm:=node.multimesh
		var list:Array=visible[key]
		if list==previous.get(key,[]):continue
		# Initialising colours once per allocation saves two server calls per
		# ordinary moving slot. Only cut-away rock and the crown have flags.
		if mm.instance_count<list.size():
			mm.instance_count=nearest_po2(list.size())
			for i in mm.instance_count:
				mm.set_instance_color(i,Color.WHITE)
				mm.set_instance_custom_data(i,Color(0.,0.,0.,0.))
		mm.visible_instance_count=list.size()
		var custom:bool=list[0][0] in ["basalt","crown"]
		for i in list.size():
			mm.set_instance_transform(i,list[i][1])
			if custom:mm.set_instance_custom_data(i,list[i][4])
		node.visible=true
	previous=visible

# Most of the map's records are small tufts and stones. Discard whole
# cells outside the corresponding radius before visiting their records.
func _collect(index:Dictionary,at:Vector3,center:Vector2i,limit:float,multiplier:float,visible:Dictionary,tiny:bool):
	var radius:=ceili(limit/8.)
	var cutoff:=limit*limit
	for j in range(-radius,radius+1):
		for i in range(-radius,radius+1):
			var cell:=center+Vector2i(i,j)
			if not index.has(cell):continue
			var dx:=maxf(0.,absf(cell.x*8.+4.-at.x)-4.)
			var dz:=maxf(0.,absf(cell.y*8.+4.-at.z)-4.)
			if dx*dx+dz*dz>cutoff:continue
			for record in index[cell]:
				if record[5]!="" and not visible_sites.has(record[5]):continue
				var tx:Transform3D=record[1]
				var squared:=at.distance_squared_to(tx.origin)
				if squared>cutoff:continue
				if tiny:
					if tier==0 and squared>25. and record[0] in ["scree","gravel"]:continue
				else:
					if squared>cutoff*record[6]*record[6]:continue
					if record[0]=="ledge" and squared>484.:continue
				var level:=select_lod(sqrt(squared)*multiplier/record[2],record[3])
				record[3]=level
				var key:String=record[0]+str(level)
				if not visible.has(key):visible[key]=[]
				visible[key].append(record)

# Exposed rock faces only. Keep a void around the outlets; the pendant
# geometry scales down with the same sightline used by slate.gdshader.
func _walls(t:Dictionary):
	var dirs:=[-Z,X,Z,-X]
	for z in 8:
		for x in 8:
			var j:=(z+1)*10+x+1
			if t.rock[j]:continue
			for i in 4:
				var nbr:int=j+[-10,1,10,-1][i]
				if not t.rock[nbr] or t.ground[nbr]-t.ground[j]<5.1:continue
				var k:=absi(hash(Vector3i(t.cell.x*8+x,t.cell.y*8+z,i)))
				if k%5>1:continue
				var vec:Vector3=dirs[i]
				var at:Vector3=t.pos+Vector3(x-3.5,maxf(0.,t.ground[j]),z-3.5)+vec*.603
				if banks.at_fall(at):continue
				var frame:=Basis(U,atan2(-vec.x,-vec.z)).scaled_local(Vector3(.91+.064*(k%7),.83+.049*(k%11),.82))
				add("basalt",at,frame,.71,5.53)

# A bridge is fitted to a natural narrow dry causeway, without generating
# a second walkable surface. Reject every patch that would cover swim cells.
func _spans(layout:Dictionary):
	var grid:={}
	for t in layout.tiles:grid[t.cell]=t
	var claims:Array[Vector3]=[]
	for t in layout.tiles:
		if t.pos.length()<20.:continue
		for axis in [X,Z]:
			var side:Vector3=axis.cross(U)
			var base:Vector3=t.pos+Vector3(.5,t.ground[55],.5)
			if t.rock[55] or t.depth[55]>0.:continue
			if not _bank(grid,base,side):continue
			var valid:=true
			for dx in range(-1,2):
				for dz in range(-2,3):
					var q:Vector3=base+side*dx+axis*dz
					var b=grid.get(Plan.parcel(q))
					if b==null:valid=false;break
					var j:=floori(q.x-b.pos.x)+5+(floori(q.z-b.pos.z)+5)*10
					if b.rock[j] or b.depth[j]>0. or absf(b.ground[j]-base.y)>.01:valid=false;break
				if not valid:break
			if not valid:continue
			for spot in claims:
				if spot.distance_squared_to(base)<576.:valid=false
			if not valid:continue
			var frame:=Basis(-side,U,axis)
			add("bridge" if claims.size()%2==0 else "walk",base,frame,1.08)
			claims.append(base)
			if claims.size()>=14:return

func _bank(grid:Dictionary,base:Vector3,side:Vector3)->bool:
	for dir in [-1,1]:
		var q:Vector3=base+side*dir*2.
		var b=grid.get(Plan.parcel(q))
		if b==null:continue
		var j:=floori(q.x-b.pos.x)+5+(floori(q.z-b.pos.z)+5)*10
		if b.depth[j]>.0:return true
	return false
