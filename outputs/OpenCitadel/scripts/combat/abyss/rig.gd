extends Node3D
const Tint=preload("pigment.gdshader")
const DB=preload("roster.gd")
const BASE="res://scripts/combat/abyss/"
var serial:int
var info:Dictionary
var model:Node3D
var anim:AnimationPlayer
var bones:Skeleton3D
var index={}
var pieces={}
var mat=ShaderMaterial.new()
var current=""
var stamp=0.
var trails={}
var route:PackedVector3Array
var adjusted={}


static func asset(slug:String)->Node3D:
	var packed:PackedScene=load(BASE+"models/"+slug+".glb")
	return packed.instantiate()

func create(id:int,data:Dictionary):
	serial=id
	info=data
	model=asset(info.slug)
	add_child(model)
	bones=model.find_children("*","Skeleton3D",true,false)[0]
	anim=model.find_child("AnimationPlayer",true,false)
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for k in bones.get_bone_count():index[String(bones.get_bone_name(k))]=k
	mat.shader=Tint
	for m in model.find_children("*","MeshInstance3D",true,false):
		pieces[String(m.name)]=m
		m.material_override=mat
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb=AABB(Vector3(-12,-3,-12),Vector3(24,14,24))
	play("idle",0.)

func play(clip:String,t:float):
	# Imported constant channels can be intentionally omitted by Godot.
	# Restore the exact sampled local pose before the next procedural pass.
	for i in adjusted:
		var saved=adjusted[i]
		bones.set_bone_pose_position(i,saved[0])
		bones.set_bone_pose_rotation(i,saved[1])
		bones.set_bone_pose_scale(i,saved[2])
	adjusted.clear()
	if current!=clip:
		current=clip
		anim.play(clip)
	stamp=clampf(t,0.,.99994)
	anim.seek(stamp*anim.current_animation_length,true)
	anim.advance(0.)

func length_of(clip:String)->float:
	return anim.get_animation(clip).length

func place(p:Vector3,face:Vector3):
	position=p
	rotation.y=atan2(face.x,face.z)

func bone(key:String)->Transform3D:
	return bones.global_transform*bones.get_bone_global_pose(index[key])

func pin(key:String)->Vector3:
	return bone(key).origin

func anchor(key:String,world:Transform3D):
	var i=index[key]
	if not adjusted.has(i):
		adjusted[i]=[bones.get_bone_pose_position(i),bones.get_bone_pose_rotation(i),bones.get_bone_pose_scale(i)]
	var t=bones.global_transform.affine_inverse()*world
	var parent=bones.get_bone_parent(i)
	if parent>=0:t=bones.get_bone_global_pose(parent).affine_inverse()*t
	bones.set_bone_pose_position(i,t.origin)
	bones.set_bone_pose_rotation(i,t.basis.orthonormalized().get_rotation_quaternion().normalized())
	if key=="mane" or key.begins_with("heat"):
		bones.set_bone_pose_scale(i,t.basis.get_scale())

func ink(hurt:float,flare:float,tone:Color,night:float,opacity:float,cut:float,hot:=0.):
	mat.set_shader_parameter("hurt",hurt)
	mat.set_shader_parameter("aura",flare)
	mat.set_shader_parameter("mood",hot)
	mat.set_shader_parameter("night",night)
	mat.set_shader_parameter("tell",tone)
	mat.set_shader_parameter("opacity",opacity)
	mat.set_shader_parameter("cutoff",cut)

func follow_path(p:Vector3,face:Vector3,world,weight:float):
	if route.size()<2 or route[0].distance_squared_to(p)>1.:
		route.clear()
		for k in 40:route.append(p-face*(k*.1))
	if p.distance_squared_to(route[0])>.0045:
		route.insert(0,p)
		if route.size()>65:route.resize(65)
	if weight<.001:return
	var last=pin("head")
	var cursor=0
	var accum=0.
	var root=route[0]
	var references=[]
	for i in 9:references.append(bone("plate"+str(i)))
	for i in 9:
		var t:Transform3D=references[i]
		var s=.084+.221*i
		while cursor<route.size()-1 and accum+root.distance_to(route[cursor+1])<s:
			accum+=root.distance_to(route[cursor+1])
			cursor+=1
			root=route[cursor]
		var q:Vector3=root.move_toward(route[mini(cursor+1,route.size()-1)],s-accum)
		q.y=world.ground(q)+t.origin.y-position.y
		if absf(q.y-position.y)>1.:q.y=t.origin.y
		var dir=world.flat(last-q).normalized()
		var target=t
		target.origin=t.origin.lerp(q,weight)
		if dir.length_squared()>.1:
			target.basis=Basis(Vector3.UP,face.signed_angle_to(dir,Vector3.UP)*weight)*t.basis.orthonormalized()
		anchor("plate"+str(i),target)
		last=q

## Warps the tip and the seven *independently articulated* tail links
## toward the committed strike. Parent pose is read before any overrides.
func target_tail(point:Vector3,mix_amount:float):
	if mix_amount<=.0001:return
	var old=pin("needle_tip")
	var delta=(point-old)*mix_amount
	var transforms=[]
	for i in 7:transforms.append(bone("caudal"+str(i)))
	var needle=bone("sting")
	for i in 7:
		var t:Transform3D=transforms[i]
		t.origin+=delta*smoothstep(0.,7.,float(i))
		anchor("caudal"+str(i),t)
	needle.origin+=delta
	anchor("sting",needle)

func trail(tag:String,p:Vector3,width:float,age:float,life:float,tone:Color):
	if not trails.has(tag):trails[tag]=[]
	var line=trails[tag]
	if line.size()>0 and line.back().p.distance_squared_to(p)>5.:line.clear()
	if line.is_empty() or line.back().p.distance_squared_to(p)>.0009:
		line.append({"p":p,"w":width,"t":age,"c":tone,"life":life})

func trim(now:float):
	for k in trails.keys():
		var line=trails[k]
		while not line.is_empty() and now-line[0].t>=line[0].life:line.pop_front()
		if line.is_empty():trails.erase(k)
