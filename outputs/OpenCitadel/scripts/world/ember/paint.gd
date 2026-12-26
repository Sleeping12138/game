extends RefCounted
## A single material for all of the molten cuts, lava, paving and basalt.
## Depth is reserved for the chart and dry-route checks. No swim surface.
const Plan=preload("res://scripts/world/ember/plan.gd")
const Terraces=preload("res://scripts/world/terraces.gd")
const Castle=preload("res://scripts/world/castle.gd")
const Banks=preload("res://scripts/world/ember/banks.gd")
const Gate=preload("res://scripts/world/ember/gate.gd")
const Medallion=preload("res://scripts/world/ember/medallion.gd")
const Masonry=preload("res://scripts/world/masonry.gd")
const Relics=preload("res://scripts/world/ember/relics.gd")
var heat:Image
var flow_field:ImageTexture
var radiance_cache:={}
var bounce
var city
var studio
var water
var curb:=ShaderMaterial.new()
var stone:=ShaderMaterial.new()
var sparks:=ShaderMaterial.new()
var cinders:=MultiMeshInstance3D.new()
var relics:Relics
var tier:int
var summit:Vector3
var basin:=Vector2i.ZERO

func _init(quality:int,host:Node3D,layout:Dictionary):
	summit=layout.boss
	basin=Plan.parcel(summit)
	relics=Relics.new(quality)
	curb.shader=preload("res://scripts/world/ember/relics.gdshader")
	stone.shader=preload("res://scripts/world/ember/foundry.gdshader")
	sparks.shader=preload("res://scripts/world/ember/cinders.gdshader")
	for tag in ["foundry","shop","forge","cache_c","altar","master","cache_a","depot","quay"]:
		stone.set_shader_parameter("at_"+tag,layout.districts[tag])
	# Other floors preload this painter. Defer the mesh libraries until floor three.
	studio=load("res://scripts/world/ember/castings.gd").new(host)
	city=preload("res://scripts/world/ember/city.gd").new(host,layout,relics,studio)
	_bake(host,layout)
	bounce=preload("bounce.gd").new(studio.root,layout,city.fires,studio.mobile)
	studio.populate(layout,city,cinders)
	set_quality(quality)

func _bake(host:Node3D,layout:Dictionary):
	# Texture mip levels provide local light spill without any per-tile
	# dynamic lights. Rebuild once at mount, including from an existing save.
	heat=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGB8)
	var points:=PackedVector3Array()
	var channels:=PackedVector2Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=layout.terrain.world_seed
	for t in layout.tiles:
		for z in 8:
			for x in 8:
				var j:=(z+1)*10+x+1
				if t.depth[j]<=0.:continue
				var p:Vector3=t.pos+Vector3(x-4,Plan.MAGMA,z-4)
				channels.append(Vector2(p.x,p.z))
				heat.set_pixel(int(p.x)+Plan.HALF,int(p.z)+Plan.HALF,Color.RED)
				if rng.randf()<.36 or p.length()<12.:
					points.append(p+Vector3(rng.randf(),.05,rng.randf()))
		for a in t.decor:
			if a.kind in ["brazier","obelisk"]:
				heat.set_pixel(floori(a.pos.x)+Plan.HALF,floori(a.pos.z)+Plan.HALF,
					Color(0.,1. if a.kind=="brazier" else 0.,.79))
	for flare in city.fires:
		var spot:Vector3=flare[0]
		var sx:=floori(spot.x)+Plan.HALF
		var sz:=floori(spot.z)+Plan.HALF
		var c:=heat.get_pixel(sx,sz)
		c.g=maxf(c.g,minf(1.,flare[1]*1.26/maxf(1.,spot.y-1.)))
		heat.set_pixel(sx,sz,c)
	for p in layout.get("ember_grates",[]):
		heat.set_pixel(floori(p.x)+Plan.HALF,floori(p.z)+Plan.HALF,Color.GREEN)
	# Contact shadows from the same oriented footprints as the buildings.
	for shape in city.root.find_children("*","CollisionShape3D",true,false):
		if not shape.get_parent().collision_layer:continue
		var tr=shape.global_transform
		var size=shape.shape.size*.5
		var spread=int(ceil(size.x+size.z+1.))
		for x in range(floori(tr.origin.x)-spread,floori(tr.origin.x)+spread+1):
			for z in range(floori(tr.origin.z)-spread,floori(tr.origin.z)+spread+1):
				var off=tr.basis.transposed()*(Vector3(x+.5,tr.origin.y,z+.5)-tr.origin)
				var falloff=Vector2(maxf(0.,absf(off.x)-size.x),maxf(0.,absf(off.z)-size.z)).length()
				if falloff>1.65:continue
				var c=heat.get_pixel(x+Plan.HALF,z+Plan.HALF)
				c.b=maxf(c.b,.77*(1.-smoothstep(-.35,1.65,falloff)))
				heat.set_pixel(x+Plan.HALF,z+Plan.HALF,c)
	for i in range(-1,2):
		for k in range(3,6):
			heat.set_pixel(floori(summit.x)+Plan.HALF+i,floori(summit.z)+Plan.HALF+k,Color.GREEN)
	for sx in [-13,-8]:
		for sz in [-3,2]:heat.set_pixel(sx+Plan.HALF,sz+Plan.HALF,Color(0.,.43,.46))
	flow_field=preload("convection.gd").texture(channels,heat,layout.districts)
	stone.set_shader_parameter("current",flow_field)
	stone.set_shader_parameter("inlet",load("res://assets/environment/ember/v004/inlet.png"))
	var shale=load("res://assets/environment/ember/v004/slate.png")
	for mat in [stone,city.iron,curb,studio.mat]:
		mat.set_shader_parameter("mineral",shale)
	heat.generate_mipmaps()
	var radiance:=ImageTexture.create_from_image(heat)
	stone.set_shader_parameter("heatmap",radiance)
	curb.set_shader_parameter("heatmap",radiance)
	city.iron.set_shader_parameter("heatmap",radiance)
	studio.mat.set_shader_parameter("heatmap",radiance)
	var flow=load("res://assets/environment/ember/v004/flow.png")
	for m in [stone,city.iron,studio.mat]:m.set_shader_parameter("arena_radius",preload("res://scripts/world/boss_arena.gd").EMBER)
	for m in [studio.mat,city.iron,relics._flame,city.plumes]:m.set_shader_parameter("arena",layout.districts.foundry)
	city.plumes.set_shader_parameter("noise_tex",flow)
	relics._flame.set_shader_parameter("noise_tex",flow)
	for m in [stone,city.iron]:m.set_shader_parameter("seam_map",flow)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=QuadMesh.new()
	mm.mesh.material=sparks
	# One draw for ash, coals and paired bubbles. Signed positions in the
	# transform stay accurate on the Compatibility renderer, even far from zero.
	const ASH_COUNT=216
	var pairs:=floori(points.size()*.2)
	mm.instance_count=points.size()+pairs*2+ASH_COUNT
	for i in points.size():
		var p:=points[i]
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		mm.set_instance_custom_data(i,Color(0.,rng.randf(),rng.randf(),1.))
	for i in pairs:
		var seed_phase:=rng.randf()
		var weight:=rng.randf()
		for kind in 2:
			var slot:=points.size()+2*i+kind
			mm.set_instance_transform(slot,Transform3D(Basis.IDENTITY,points[5*i]))
			mm.set_instance_custom_data(slot,Color(.33+kind*.33,seed_phase,weight,1.))
	for i in ASH_COUNT:
		var slot:=points.size()+2*pairs+i
		mm.set_instance_transform(slot,Transform3D.IDENTITY)
		mm.set_instance_custom_data(slot,Color(1.,rng.randf(),rng.randf(),rng.randf()))
	cinders.multimesh=mm
	cinders.custom_aabb=AABB(Vector3(-101,-2,-101),Vector3(202,12,202))
	cinders.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(cinders)

func warmth(p:Vector3)->float:
	# Same fire and lava samples as the terrain, independent of renderer tier.
	var x:=clampi(floori(p.x)+Plan.HALF,4,Plan.N-5)
	var z:=clampi(floori(p.z)+Plan.HALF,4,Plan.N-5)
	var key:=x+z*Plan.N
	if radiance_cache.has(key):return radiance_cache[key]
	var hot:=0.
	for step:Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,-1)]:
		var a:=heat.get_pixel(x+step.x,z+step.y)
		var b:=heat.get_pixel(x+step.x*3,z+step.y*3)
		hot+=.21*a.r+.18*b.r+.51*a.g+.32*b.g
	radiance_cache[key]=minf(1.,hot)
	return radiance_cache[key]

func set_quality(value:int):
	tier=value
	relics.set_quality(value)
	curb.set_shader_parameter("detailed",value>0)
	stone.set_shader_parameter("quality",mini(1,tier) if studio.mobile else tier)
	city.iron.set_shader_parameter("fine",tier>0)
	for mat in [gate_mat,seal_mat]:
		if mat:mat.set_shader_parameter("fine",tier>0)
	cinders.visible=tier>0
	city.gas_node.visible=tier>0
	studio.quality(value)
	if value==0:bounce.disable()

func tick(seconds:float,player:Vector3):
	relics.tick(seconds)
	city.tick(seconds,player)
	studio.tick(seconds,player,city)
	bounce.update(seconds,player,tier,city.focus)
	for mat in [gate_mat,seal_mat]:
		if mat:
			mat.set_shader_parameter("clock",seconds)
			mat.set_shader_parameter("hero",player)
	for mat in [sparks,city.plumes,relics._flame]:
		mat.set_shader_parameter("focus",city.focus)
		if mat!=sparks:mat.set_shader_parameter("hero",player)
	stone.set_shader_parameter("sealed",city.focus)
	stone.set_shader_parameter("strike",city.strike)
	stone.set_shader_parameter("furnace",city.furnace)
	for mat in [stone,sparks]:
		mat.set_shader_parameter("elapsed",seconds)
		mat.set_shader_parameter("player",player)

func atlas():
	city.atlas()
	studio.root.visible=false
	cinders.visible=false
	stone.set_shader_parameter("plan_view",true)

var gate_mat:ShaderMaterial
var seal_mat:ShaderMaterial
func build(node:Node3D,t:Dictionary,mode:int):
	if mode!=Castle.Build.VISUAL and not t.has("background_only"):Terraces.collision(node,t)
	relics.dress(node,t,mode)
	if mode==Castle.Build.COLLISION:return
	Terraces.new().paint(node,t,stone,true)
	Banks.new().build(node,t,curb)
	if t.cell==Vector2i.ZERO:
		seal_mat=Medallion.new().build(node,tier)
		gate_mat=Gate.new().build(node,tier)
		for mat in [gate_mat,seal_mat]:
			mat.set_shader_parameter("mineral",stone.get_shader_parameter("mineral"))
			mat.set_shader_parameter("clock",stone.get_shader_parameter("elapsed"))
			mat.set_shader_parameter("hero",stone.get_shader_parameter("player"))
