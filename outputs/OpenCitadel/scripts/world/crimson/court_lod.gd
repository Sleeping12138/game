extends RefCounted
## Visual assets for the blood court. Only the local floor instance loads
## the GLBs and shared textures. No nodes here participate in collision.
const ASSETS="res://assets/environment/crimson/v002/"
const TRIM=preload("res://scripts/world/crimson/court.gdshader")
var pigment:Texture2D=load(ASSETS+"pigment.png")
var relief:Texture2D=load(ASSETS+"normal.png")
var material:=ShaderMaterial.new()
var meshes:={}
# [weak instance, asset key, LOD, world anchor, instance count].
var batches:=[]
var tier:=2
var viewer:=Vector3.ZERO
var origin:=Vector3.INF
var transitions:=0
var swing:=0.
var mobile:=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

func _init():
	material.shader=TRIM
	material.set_shader_parameter("pigment",pigment)
	material.set_shader_parameter("grain_normal",relief)
	material.set_shader_parameter("radiance",load(ASSETS+"radiance.png"))
	material.set_shader_parameter("orm",load(ASSETS+"metal.png"))
	for i in 3:
		var group:PackedScene=load(ASSETS+("LOD%d.glb"%i))
		var scene:Node3D=group.instantiate()
		for part in scene.find_children("*","MeshInstance3D",true,false):
			var key:=String(part.name).get_slice("_LOD",0)
			if not meshes.has(key):meshes[key]=[]
			var mesh:Mesh=part.mesh
			assert(meshes[key].size()==i)
			meshes[key].append(mesh)
		scene.free()

func set_quality(q:int):
	tier=q
	origin=Vector3.INF
	material.set_shader_parameter("small",tier==0 or mobile)
	if autumn:autumn.multimesh.visible_instance_count=[10,24,42][tier]

func desired(radius:float,old:int,kind:String)->int:
	var hero:=kind in ["god_tree","bell_gate","belfry","toll","bell","bridge","dais"]
	var low:=tier==0 or mobile
	var near:=(12.5 if hero else 7.5)*(1. if not low else .75)
	var far:=(21. if hero else 15.5)*(1. if not low else .78)
	if kind=="maple" and not low:far=19.93
	var which:=2
	if radius<near*(1.08 if old==0 else .92):which=0
	elif radius<far*(1.08 if old<2 and old>=0 else .92):which=1
	if low and not hero:which=maxi(which,1)
	if kind in ["lily","moss","crag"] and radius>5.:which=maxi(which,1)
	if kind in ["moss","fern","leaves","reed"] and (low or radius>10.):return 2
	if tier==0:which=maxi(which,1)
	return which

func plant(parent:Node3D,key:String,poses:Array,at:Vector3):
	if poses.is_empty():return
	var level:=desired(at.distance_to(viewer),-1,key)
	var instance:GeometryInstance3D
	if poses.size()>1:
		var group:=MultiMesh.new()
		group.transform_format=MultiMesh.TRANSFORM_3D
		group.mesh=meshes[key][level]
		group.instance_count=poses.size()
		for i in poses.size():group.set_instance_transform(i,poses[i])
		instance=MultiMeshInstance3D.new()
		instance.multimesh=group
	else:
		instance=MeshInstance3D.new()
		instance.mesh=meshes[key][level]
		instance.transform=poses[0]
	instance.name="Court_"+key
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.material_override=material
	instance.extra_cull_margin=.38
	parent.add_child(instance)
	if key=="toll":instance.rotation.z=swing
	batches.append([weakref(instance),key,level,at,poses.size()])

func update(t:float,player:Vector3,purity:float,urgency:float,bell:float):
	viewer=player
	if autumn:
		autumn.position=player
		wind.set_shader_parameter("elapsed",t)
		wind.set_shader_parameter("purity",maxf(0.,purity))
		wind.set_shader_parameter("player",player)
	material.set_shader_parameter("elapsed",t)
	material.set_shader_parameter("purity",maxf(0.,purity))
	material.set_shader_parameter("player",player)
	material.set_shader_parameter("urgency",urgency)
	if out_host.is_inside_tree():lens=out_host.get_viewport().get_camera_3d()
	var moving:=swing!=bell
	swing=bell
	var change:=origin.distance_squared_to(viewer)>.208
	if lens and (lens.global_basis.z.distance_squared_to(view_axis)>.0016 or view_eye.distance_squared_to(lens.global_position)>.64 or absf(view_fov-lens.fov)>.25):
		change=true
		view_eye=lens.global_position
		view_axis=lens.global_basis.z
		view_fov=lens.fov
	if not moving and not change:return
	if change:
		origin=viewer
		refresh()
	var prune:=false
	for item in batches:
		var ins=item[0].get_ref()
		if not ins:
			prune=true
			continue
		if moving and item[1]=="toll":
			ins.rotation.z=bell
		if not change or not ins.is_visible_in_tree():continue
		var wanted:=desired(viewer.distance_to(item[3]),item[2],item[1])
		if wanted==item[2]:continue
		item[2]=wanted
		transitions+=1
		if item[4]>1:ins.multimesh.mesh=meshes[item[1]][wanted]
		else:ins.mesh=meshes[item[1]][wanted]
	if prune:batches=batches.filter(func(group):return group[0].get_ref()!=null)

# Small repeated objects are packed by asset and detail across live parcels.
# The original tile owns visibility. No additional radius reveals a room.
const FORMS={"maple":"maple","veins":"veins","fern":"fern","reed":"reed","lily":"lily","blossom":"lily","stone":"stone","slag":"stone","leaves":"leaves"}
const U=Vector3.UP
# An owning terrain tile and its world-space decoration poses. These stay
# downstream of the generator. Do not change the tile or its RNG state.
var parcels:={}
var pool:={}
var out_host:Node3D
var metrics:={}
var view_axis:=Vector3.ZERO
var view_eye:=Vector3.INF
var view_fov:=0.
var lens:Camera3D

func setup(root:Node3D):
	out_host=root
	for key in ["maple","veins","fern","stone","lily","leaves","reed","moss","crag"]:
		for level in 3:
			var group:=MultiMesh.new()
			group.transform_format=MultiMesh.TRANSFORM_3D
			group.mesh=meshes[key][level]
			var piece:=MultiMeshInstance3D.new()
			piece.multimesh=group
			piece.material_override=material
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.name="Stand_"+key+"_"+str(level)
			piece.extra_cull_margin=.42
			root.add_child(piece)
			pool[key+str(level)]=[group,[],piece]

func register_tile(node:Node3D,t:Dictionary):
	var stock:=[]
	for a in t.decor:
		if not FORMS.has(a.kind):continue
		var key:String=FORMS[a.kind]
		var major:bool=key in ["maple","veins"]
		var angle:float=a.get("yaw",0.) if major else (a.seed%4093)*TAU/4093.
		var basis:=Basis(U,angle).scaled_local(Vector3.ONE*a.scale)
		if a.kind=="reed":basis=basis.scaled_local(Vector3(.69,1.48,.69))
		var keep:bool=major or a.kind=="lily" or a.seed%4!=0
		stock.append([key,Transform3D(basis,a.pos),-1,keep,major])
	if t.cell==Vector2i.ZERO:
		for j in 12:
			var pt:Vector3=Vector3.RIGHT.rotated(U,j*2.399)*(.86+fmod(j*2.83,3.04))+U*.144
			stock.append(["leaves",Transform3D(Basis(U,float(j)).scaled_local(Vector3.ONE*(.68+.1*(j%3))),pt),-1,true,false])
	_understory(t,stock)
	parcels[t.id]=[weakref(node),stock]
	# Streaming can change a tile's visibility while the player stands still.
	# Batches belong to the floor, so invalidate them on that change as well.
	node.visibility_changed.connect(_invalidate)
	_invalidate()

# Cosmetic placement uses integer cell hashes only, never the gameplay RNG.
# Tiles share a one-cell border. The cliff foot always lies in a solid cell.
func _understory(t:Dictionary,stock:Array):
	for z in 8:
		for x in 8:
			var j:=11+10*z+x
			var h:=hash(Vector3i(t.cell.x,t.cell.y,j)) & 0x7fffffff
			var at:Vector3=t.pos+Vector3(x-3.5,t.ground[j],z-3.5)
			if t.rock[j]==255:
				if h%6==0:continue
				for step:int in [1,-1,10,-10]:
					var k:=j+step
					if t.rock[k] or t.ground[k]>4.:continue
					var dir:Vector3=(Vector3.RIGHT if absi(step)==1 else Vector3.BACK)*signi(step)
					at.y=t.ground[k]-.06 if t.depth[k]<=0. else t.levels[k]-.418
					var extent:=Vector3(.977+(h%8)*.064,.48+(h%13)*.061,1.23)
					var basis:=Basis(U,atan2(dir.x,dir.z)).scaled_local(extent)
					stock.append(["crag",Transform3D(basis,at+dir*.222),-1,h%3!=0,true])
					if h%7==2 and at.length_squared()>850. and at.distance_squared_to(arena_center)>125.:
						var bonsai:=Basis(U,(h%37)*.19).scaled_local(Vector3.ONE*(.41+.036*(h%6)))
						stock.append(["maple",Transform3D(bonsai,at+dir*.128-U*.152),-1,h%2==0,true])
					break
				continue
			if t.rock[j] or t.depth[j]>0. or t.trail[j] or at.y>4. or at.length_squared()<20.:continue
			if at.distance_squared_to(arena_center)<44.:continue
			var edge:bool=t.rock[j+1] or t.rock[j-1] or t.rock[j+10] or t.rock[j-10]
			var shore:bool=maxf(maxf(t.depth[j+1],t.depth[j-1]),maxf(t.depth[j+10],t.depth[j-10]))>0.
			var patch:=sin(at.x*1.23+sin(at.z*.96))+.79*cos(.91*at.z+.55*at.x)
			if not edge and not shore and (patch<.28 or h%3==0):continue
			at+=Vector3(h%29-14,0,(h>>10)%31-15)*.012
			var rotation:=(h%725)*.00867
			var scale:=.62+(h%19)*.032
			var form:=Basis(U,rotation).scaled_local(Vector3.ONE*scale)
			stock.append(["moss",Transform3D(form,at),-1,h%4==0,false])
			if h%3!=0 and patch<.84:continue
			var key:="fern"
			if shore and h%2==0:key="reed"
			elif patch>.69 and not t.has("site") and h%5<3:key="lily"
			stock.append([key,Transform3D(form.scaled_local(Vector3.ONE*.815),at+form.x*.164),-1,h%3==0,false])

func _invalidate():
	origin=Vector3.INF

func refresh():
	for entry in pool.values():entry[1].clear()
	var prune:=[]
	var low:=mobile or tier==0
	var unproject:=Transform3D.IDENTITY
	var v:=1.
	var aspect:=1.778
	if lens:
		unproject=lens.global_transform.affine_inverse()
		v=tan(deg_to_rad(lens.fov)*.5)
		aspect=out_host.get_viewport().get_visible_rect().size.aspect()
	for id in parcels:
		var parcel:Array=parcels[id]
		var base=parcel[0].get_ref()
		if base==null:
			prune.append(id)
			continue
		if not base.is_visible_in_tree():continue
		for item in parcel[1]:
			if low and not item[3]:continue
			var at:Vector3=item[1].origin
			# Conservative sphere with headroom for camera tracking and crown sway.
			if lens:
				var diameter:=8.4 if item[0]=="maple" else (4.3 if item[4] else 2.15)
				var cam:=unproject*(at+U*(4.65 if item[0]=="maple" else .58))
				if absf(cam.x)>-cam.z*v*aspect+diameter or absf(cam.y)>-cam.z*v+diameter:continue
			var span:float=at.distance_to(viewer)
			if not item[4] and span>(16.7 if low else 20.5):continue
			var desired_level:=desired(span,item[2],item[0])
			if item[2]>=0 and item[2]!=desired_level:transitions+=1
			item[2]=desired_level
			pool[item[0]+str(desired_level)][1].append(item[1])
	for id in prune:parcels.erase(id)
	for key in pool:
		var info:Array=pool[key]
		var mm:MultiMesh=info[0]
		var poses:Array=info[1]
		var count:=poses.size()
		metrics[key]=count
		info[2].visible=count>0
		if count==0:continue
		if mm.instance_count<count:mm.instance_count=ceili(count/16.)*16
		mm.visible_instance_count=count
		for k in count:mm.set_instance_transform(k,poses[k])

func fixture(node:Node3D,key:String,p:Vector3,angle:float,s:=1.):
	var basis:=Basis(U,angle).scaled_local(Vector3.ONE*s)
	plant(node,key,[Transform3D(basis,p)],p+node.position)

# Place votives at the boundary of existing collision footprints. All new
# wall pieces are recessed into three consecutive solid cells at the rim.

func details(node:Node3D,t:Dictionary):
	if not t.has("vault"):paving(node,t)
	var yaw:=PI*.75
	var back:=Vector3(-.70710678,0,.70710678)
	var right:=Vector3(-.70710678,0,-.70710678)
	if t.has("vault"):
		for side in [-1.,1.]:
			for j in 4:
				var edge:Vector3=right*side*(2.74-j*.139)-back*(.3+j*.571)+U*.124
				fixture(node,"moss",edge,yaw+j,.691)
				fixture(node,"lily" if t.vault in ["veil","chime"] else "fern",edge,yaw-j,.611+.041*j)
			var wing:Vector3=back*1.324+right*side*2.991+U*.115
			fixture(node,"gallery",wing,yaw-side*1.095,.755)
			var herb:String={"roots":"veins","chime":"stone","veil":"lily","spring":"reed"}[t.vault]
			fixture(node,herb,right*side*2.71+back*.61+U*.137,yaw,.572 if herb=="veins" else .812)
			fixture(node,"guardian",back*2.84+right*side*2.245+U*.124,yaw,.68)
			fixture(node,"incense",back*2.57+right*side*1.931+U*.132,yaw,.62)
		return
	if t.has("site"):
		var anchor:Vector3=t.anchor-t.pos
		var enhancements={"shop":"market","forge":"smith","master":"monastery","cache_b":"remains","cache_c":"wharf","altar":"temple"}
		if enhancements.has(t.site):fixture(node,enhancements[t.site],anchor,yaw)
		if t.site=="cache_a":
			fixture(node,"guardian",anchor+right*.36+back*2.12,yaw,.89)
			fixture(node,"incense",anchor-right*1.51+back*.48,yaw,.72)
	var wall:=false
	for z in range(1,7):
		if wall:break
		for x in range(1,7):
			var j:=11+10*z+x
			if t.rock[j]!=255:continue
			var step:=1 if (x+z)%2 else 10
			var edge:=10 if step==1 else 1
			if t.rock[j+step]!=255 or t.rock[j-step]!=255:continue
			if (t.seed+j)%7!=0:continue
			if t.rock[j+edge]==255:edge=-edge
			var near:int=j+edge
			if t.rock[near] or t.depth[near]>0. or t.ground[near]>4.:continue
			var dir:Vector3=(Vector3.BACK if step==1 else Vector3.RIGHT)*signf(edge)
			var at:=Vector3(x-3.5,t.ground[near]-.07,z-3.5)+dir*.46
			fixture(node,"ruined",at,atan2(dir.x,dir.z),.81)
			wall=true
			break
	for dec in t.decor:
		if dec.kind=="maple" and dec.pos.length()>22. and dec.seed%7==0:
			var local:Vector3=dec.pos-t.pos-back*.47*dec.scale
			fixture(node,"votive",local+U*2.201*dec.scale,yaw,.92)
		if dec.kind=="veins" and dec.pos.length()>21. and dec.seed%3==0:
			fixture(node,"stele",dec.pos-t.pos+right*.421,yaw,.844)


const Outer=preload("res://scripts/world/crimson/perimeter.gd")
const Plan=preload("res://scripts/world/crimson/plan.gd")
var arena_center:=Vector3.ZERO
var flowers:={}
var signs:={}
var autumn:MultiMeshInstance3D
var wind:=ShaderMaterial.new()

func ornaments(land,layout:Dictionary):
	arena_center=layout.boss
	var bends:PackedVector2Array=layout.outer_road
	for turn in Outer.LINKS:
		var curve:Vector2=bends[turn]
		var pos:=Vector3(curve.x,0.,curve.y)
		var site:Vector3=land.Secrets.spot(land.districts,pos)
		if site.is_finite():signs[Plan.parcel(site)]=site
	for turn in Outer.POOLS:
		var pool:Vector2=bends[turn]+bends[turn].normalized()*5.2
		var pos:Vector3=land.Secrets.spot(land.districts,Vector3(pool.x,0.,pool.y),true)
		if pos.is_finite():flowers[Plan.parcel(pos)]=pos
	autumn=MultiMeshInstance3D.new()
	autumn.name="LeavesOnWind"
	autumn.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=meshes.leaves[2]
	mm.instance_count=42
	for j in mm.instance_count:mm.set_instance_transform(j,Transform3D.IDENTITY)
	autumn.custom_aabb=AABB(Vector3(-15,-1,-14),Vector3(30.,10.,28.))
	autumn.multimesh=mm
	wind.shader=preload("res://scripts/world/crimson/fall.gdshader")
	autumn.material_override=wind
	out_host.add_child(autumn)

func paving(node:Node3D,t:Dictionary):
	if flowers.has(t.cell):
		var pos:Vector3=flowers[t.cell]
		fixture(node,"pool_bloom",pos-t.pos+U*.048,PI*.75,.96)
	if signs.has(t.cell):
		var at:Vector3=signs[t.cell]
		var angle:=atan2(at.x,at.z)
		fixture(node,"marker",at-t.pos,angle,.78)
		fixture(node,"leaves",at-t.pos+Vector3.RIGHT.rotated(U,angle)*.924,angle,.764)
	if t.pos.length()>23.:return
	var stairs:=[]
	for z in 8:
		for x in 8:
			var j:=11+10*z+x
			if t.rock[j] or t.depth[j]>.0 or t.trail[j]!=160:continue
			var pt:=Vector3(x-3.5,t.ground[j],z-3.5)
			if pt.y<.3:continue
			for step in [1,-10]:
				if not is_equal_approx(t.ground[j]-t.ground[j+step],.26) or t.trail[j+step]==0:continue
				var dir:=Vector3.RIGHT if step==1 else Vector3.FORWARD
				stairs.append(Transform3D(Basis(U,PI*.5 if step==1 else PI),pt+dir*.507))
	plant(node,"riser",stairs,t.pos)

