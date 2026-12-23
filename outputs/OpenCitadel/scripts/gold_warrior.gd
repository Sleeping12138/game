extends Node3D
## Visuals only. The controller retains the capsule, combat clock and movement.
const AVATAR=preload("res://assets/warrior/Warrior_Axe_Idle.glb")
const HIT=preload("res://data/enemies.gd")
# The broad cutting edge runs along Weapon.R local X, and the tip along +Y.
const BLADE_BASIS=Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const AttackPose=preload("res://scripts/warrior_v3/pose.gd")
var melee:AttackPose
var blade_mesh:MeshInstance3D
# Set false to restore the original procedural walk, sprint and swing.
const USE_KAYKIT := true
const CLIP_FPS := 30.
const BRACE_TIME := 4. / CLIP_FPS
const MOTION = preload("res://assets/warrior/KayKit.res")
const SPRINT = preload("res://assets/warrior/Sprint.res")
var walk:Animation=MOTION.get_animation(&"Walking_B")
var run_clip:Animation=SPRINT.get_animation(&"SwordSprint")
var slash:Animation=MOTION.get_animation(&"Melee_1H_Attack_Slice_Horizontal")
var motion_bones:=PackedInt32Array()
var sprint_extra:=PackedInt32Array()
var lower_body:=PackedInt32Array()
var sole_contacts:Dictionary[int,PackedVector3Array]={}
var bones:Skeleton3D
var idle:AnimationPlayer
var socket:BoneAttachment3D
var index:Dictionary={}
var rest:Array[Quaternion]=[]
var axes:Array[Quaternion]=[]
var sockets:Dictionary={}
var axe:Mesh
var grip_inverse:Transform3D
var stride:=0.
var gait:=0.
var sprint:=0.
var lift:=0.
var impact:=0.
var hip_height:Vector3
var last_blade:=""
var blade_reach:=1.2

func _ready():
	name="GoldWarrior"
	# The Blender forward axis becomes +Z in glTF. The game moves down local -Z.
	rotation.y=PI
	var figure=AVATAR.instantiate()
	add_child(figure)
	bones=figure.get_node("Vanguard/Skeleton3D")
	melee=AttackPose.new(bones)
	idle=figure.get_node("AnimationPlayer")
	idle.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for i in bones.get_bone_count():
		index[String(bones.get_bone_name(i))]=i
		axes.append(bones.get_bone_global_rest(i).basis.get_rotation_quaternion())
		rest.append(bones.get_bone_rest(i).basis.get_rotation_quaternion())
	for i in walk.get_track_count():
		motion_bones.append(index[walk.track_get_path(i).get_subname(0)])
	for i in range(walk.get_track_count(),run_clip.get_track_count()):
		sprint_extra.append(index[run_clip.track_get_path(i).get_subname(0)])
	for label in ["Hips","Thigh.L","Thigh.R","Shin.L","Shin.R","Foot.L","Foot.R"]:
		lower_body.append(index[label])
	var contacts:Dictionary=SPRINT.get_meta("sole_contacts")
	for label in contacts:
		sole_contacts[index[label]]=contacts[label]
	hip_height=bones.get_bone_rest(index.Hips).origin
	var original:MeshInstance3D=bones.get_node("BattleAxe")
	# This mesh was weighted 100% to Weapon.R. Reuse that same mesh as a rigid
	# attachment with the inverse bind transform. No second axe or hidden skin.
	axe=original.mesh
	grip_inverse=bones.get_bone_global_rest(index["Weapon.R"]).affine_inverse()
	original.free()
	bones.get_node("Warrior").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	socket=_attach("Weapon.R","SwordSocket")
	for label in ["Head","Chest","Thigh.L","Thigh.R","Foot.L","Foot.R"]:
		var attach=_attach(label,"Anchor_"+label.replace(".","_"))
		var aligned=Node3D.new()
		aligned.name="Armor"
		attach.add_child(aligned)
		aligned.basis=Basis(axes[index[label]].inverse())
		sockets[label]=aligned
	idle.play(&"Idle")
	idle.advance(0.)

func _attach(bone:String,tag:String) -> BoneAttachment3D:
	var joint=BoneAttachment3D.new()
	joint.name=tag
	bones.add_child(joint)
	joint.bone_name=bone
	return joint

func outfit(hero,gear:Dictionary,id:String):
	if id!=last_blade:
		for child in socket.get_children():child.free()
		if id=="axe":
			var part=MeshInstance3D.new()
			part.name="Paint"
			part.mesh=axe
			part.skeleton=NodePath()
			part.transform=grip_inverse
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			socket.add_child(part)
		else:
			var key="blade"+id
			if not hero.reuse(key,socket):
				hero.blade(id)
				hero.bake(key,socket)
			var blade:MeshInstance3D=socket.get_node("Paint")
			blade.basis=BLADE_BASIS.scaled_local(Vector3(.84,.84,.86))
		blade_mesh=socket.get_node("Paint")
		melee.set_weapon(blade_mesh)
		blade_reach=(blade_mesh.transform*blade_mesh.get_aabb()).end.y
		last_blade=id
	for key in sockets:
		var slot="head" if key=="Head" else "chest" if key=="Chest" else "feet" if key.begins_with("Foot") else "legs"
		var mount:Node3D=sockets[key]
		mount.visible=gear.has(slot)
		if mount.visible and mount.get_child_count()==0:_armor(hero,key,mount)

func _armor(hero,key:String,mount:Node3D):
	var cache="gold_"+key
	if hero.reuse(cache,mount):return
	var trim="f8c367"
	var steel="64798e"
	var dark="273449"
	if key=="Head":
		# Crest and side guards sit outside the headband without replacing the hair.
		for s in [-1,1]:
			var p=Vector3(.319*s,.256,.015)
			hero.piece(mount,p,Vector3(.13,.135,.12),trim,8)
			for j in 3:
				hero.piece(mount,p+Vector3(.045*s,.13+.035*j,-.06*j),Vector3(.062,.27,.092),"dc4a34" if j!=1 else trim,6,.15).rotation=Vector3(-.23-.28*j,0,-.25*s)
	elif key=="Chest":
		for s in [-1,1]:
			hero.piece(mount,Vector3(.227*s,.114,0),Vector3(.28,.174,.38),steel,8,.75)
			hero.piece(mount,Vector3(.227*s,.058,0),Vector3(.298,.043,.394),trim,8,.96)
			hero.piece(mount,Vector3(.093*s,-.012,.14),Vector3(.153,.163,.066),dark).rotation.z=-s*.15
		hero.piece(mount,Vector3(0,0,.184),Vector3(.081,.081,.045),trim).rotation.z=PI*.25
	else:
		var side=1 if key.ends_with(".L") else -1
		if key.begins_with("Foot"):
			hero.piece(mount,Vector3(0,.043,0),Vector3(.243,.079,.25),trim,10,.97)
			hero.piece(mount,Vector3(0,-.037,.122),Vector3(.254,.11,.211),steel,10,.78)
		else:
			for facing in [-1,1]:
				var guard=Vector3(.074*side,-.138,.148*facing)
				hero.piece(mount,guard,Vector3(.196,.086,.17),dark,6,.84).rotation.x=PI*.5*facing
				hero.piece(mount,guard+Vector3(0,0,.04*facing),Vector3(.159,.031,.137),steel,6,.9).rotation.x=PI*.5*facing
				hero.piece(mount,guard+Vector3(0,.006,.057*facing),Vector3(.058,.058,.016),trim).rotation.z=PI*.25
	hero.bake(cache,mount)

# Apply offsets around the imported model axes, independent of bone roll.
func _turn(label:String,angles:Vector3,animated:=true):
	var i:int=index[label]
	var q:Quaternion=bones.get_bone_pose_rotation(i) if animated else rest[i]
	bones.set_bone_pose_rotation(i,(q * axes[i].inverse() * Quaternion.from_euler(angles) * axes[i]).normalized())

func _aim_weapon(yaw:float,pitch:float,weight:float):
	var h:int=index["Hand.R"]
	var p:int=bones.get_bone_parent(h)
	var parent_q=bones.get_bone_global_pose(p).basis.get_rotation_quaternion()
	var current=bones.get_bone_global_pose(index["Weapon.R"]).basis.y.normalized()
	var desired=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var arc=Quaternion.IDENTITY.slerp(Quaternion(current,desired),weight)
	bones.set_bone_pose_rotation(h,(parent_q.inverse()*arc*parent_q*bones.get_bone_pose_rotation(h)).normalized())

# Roll the visual around the tucked body. The controller keeps its upright
# collision capsule and supplies travel, facing and the normalized time.
static func _curl(phase:float) -> float:
	return smoothstep(0.,.16,phase)*(1.-smoothstep(.73,1.,phase))

# Height of the pivot every tenth of a roll. These support heights account
# for the short legs, helmet and hair as weight moves from feet to shoulder.
const ROLL_HEIGHT=[.84,.820,.57,.60,.834,.72,.622,.746,.766,.854,.84]

static func roll_transform(phase:float) -> Transform3D:
	if phase<=0. or phase>=1.:return Transform3D.IDENTITY
	var curl=_curl(phase)
	var angle=TAU*smoothstep(.035,.86,phase)
	var rotation_basis=Basis(Vector3.LEFT,angle)
	var pivot=Vector3(0,.84,-.27*curl)
	var frame=phase*10.
	var i=mini(floori(frame),9)
	var height=cubic_interpolate(ROLL_HEIGHT[i],ROLL_HEIGHT[i+1],ROLL_HEIGHT[maxi(0,i-1)],
			ROLL_HEIGHT[mini(i+2,10)],frame-i)
	return Transform3D(rotation_basis,Vector3.UP*height-rotation_basis*pivot)

func animate(dt:float,moving:bool,air:bool,vertical:float,swing:float,flash:float,
		sprinting:bool=false,roll_phase:float=-1.0):
	# Idle has keys only for the upper body. Legs and hips always start from rest.
	idle.advance(dt)
	gait=move_toward(gait,1. if moving else 0.,dt*8.)
	lift=move_toward(lift,1. if air else 0.,dt*9.)
	sprint=move_toward(sprint,1. if sprinting else 0.,dt*9.)
	stride=fmod(stride+dt*(14.+4.5*sprint)*gait,TAU)
	var curl=_curl(roll_phase)
	var airborne=lift*(1.-curl)
	var run=gait*(1.-lift)*(1.-curl)
	var strike=0.
	if swing>=0.:
		strike=smoothstep(0.,HIT.SWING_BEGIN,swing)*(1.-smoothstep(HIT.SWING_END+.06,.74,swing))
	impact=move_toward(impact,clampf(flash/.18,0.,1.),dt*18.)
	var recoil=impact*(1.-curl)
	if USE_KAYKIT:
		if airborne>0.:
			_offsets(0.,airborne,vertical,0.,0.,0.)
		else:
			for i in lower_body:bones.reset_bone_pose(i)
		var trailing:float=run*sprint*(1.-strike)
		_locomotion(run,trailing)
		_slash(swing,strike)
		if trailing>0. and curl==0.:_clear_blade()
		if recoil>0.:
			_turn("Spine",Vector3(-.22*recoil,0,.10*recoil))
			_turn("Head",Vector3(.10*recoil,0,0))
			bones.set_bone_pose_position(index.Hips,bones.get_bone_pose_position(index.Hips)-Vector3.UP*.021*recoil)
		if lift==0. and curl==0. and (run>0. or strike>0. or recoil>0.):_ground_feet()
	else:
		var sweep:=smoothstep(HIT.SWING_BEGIN-.04,HIT.SWING_END+.04,swing)
		_offsets(run,airborne,vertical,recoil,strike,sweep)
		if curl<=0. and strike>0.:_aim_weapon(lerpf(-1.21,1.23,sweep),lerpf(.51,-.22,sweep),strike)
	if curl>0.:_roll_pose(curl)

# The bake gives all three clips shared local tracks, with hip position first.
# Sample by the controller's stride and combat clocks, including during hit stop.
func _locomotion(weight:float,trailing:float):
	if weight<=0.:return
	var phase:=stride/TAU
	var t:=phase*walk.length
	var r:=phase*run_clip.length
	var pos:=walk.position_track_interpolate(0,t).lerp(run_clip.position_track_interpolate(0,r),sprint)
	bones.set_bone_pose_position(index.Hips,hip_height.lerp(pos,weight))
	for i in range(1,motion_bones.size()):
		var bone:=motion_bones[i]
		var q:=walk.rotation_track_interpolate(i,t).slerp(run_clip.rotation_track_interpolate(i,r),sprint)
		bones.set_bone_pose_rotation(bone,bones.get_bone_pose_rotation(bone).slerp(q,weight).normalized())

	# Only this sprint keys the clavicles and neck. Release them for the sword swing.
	if trailing>0.:
		for i in sprint_extra.size():
			var bone:=sprint_extra[i]
			var q:=run_clip.rotation_track_interpolate(motion_bones.size()+i,r)
			bones.set_bone_pose_rotation(bone,bones.get_bone_pose_rotation(bone).slerp(q,trailing).normalized())

# During local joint blending the sword can dip below both endpoint poses.
# Lift only the wrist through the low part of the arc, outside active strikes.
func _clear_blade():
	var grip:=bones.get_bone_global_pose(index["Weapon.R"])
	var dir:=grip.basis.y.normalized()
	var height:=grip.origin.y+dir.y*blade_reach
	if height>=.22:return
	var margin:=.10+.12*pow(clampf((height+.02)/.24,0.,1.),2.)
	var pitch:=asin(clampf((margin-grip.origin.y)/blade_reach,-1.,1.))
	var outward:=maxf(0.,margin-height)*.5
	_aim_weapon(atan2(dir.x-outward,dir.z),pitch,1.)

# KayKit's backhand crosses the front on source frames 9..7 in reverse.
# Fit those frames to the existing hit window and fade the recovery back to idle.
func _slash(swing:float,weight:float):
	if weight<=0.:return
	var f:=inverse_lerp(HIT.SWING_BEGIN,HIT.SWING_END,swing)
	var frame:float
	if f<0.:
		frame=lerpf(16.,9.03,swing/HIT.SWING_BEGIN)
	elif f<.37:
		frame=lerpf(9.03,8.0,f/.37)
	elif f<=1.:
		frame=lerpf(8.0,7.18,(f-.37)/.63)
	else:
		frame=lerpf(7.18,0.,inverse_lerp(HIT.SWING_END,.74,swing))
	var t:=frame/CLIP_FPS
	var plant:=weight*(1.-gait)*(1.-lift)
	# Brace the feet for a stationary swing. A moving or jumping player
	# keeps the current leg pose, including sprint transitions.
	var pos:=slash.position_track_interpolate(0,BRACE_TIME)
	bones.set_bone_pose_position(index.Hips,bones.get_bone_pose_position(index.Hips).lerp(pos,plant))
	for i in range(1,motion_bones.size()):
		var bone:=motion_bones[i]
		var leg:=bone in lower_body
		var blend:=plant if leg else weight
		if blend<=0.:continue
		var q:=slash.rotation_track_interpolate(i,BRACE_TIME if leg else t)
		if bone==index.Spine:
			# Keep the cut facing forward even when the pelvis follows a running stride.
			q=bones.get_bone_pose_rotation(index.Hips).inverse()*slash.rotation_track_interpolate(1,t)*q
		bones.set_bone_pose_rotation(bone,bones.get_bone_pose_rotation(bone).slerp(q,blend).normalized())

# Interpolating rotations can arc a boot below both source keyframes.
# Only raise the visual hips, preserving the airborne part of each stride.
func _ground_feet():
	var low:=0.
	for foot in sole_contacts:
		var pose:=bones.get_bone_global_pose(foot)
		for point in sole_contacts[foot]:
			low=minf(low,(pose*point).y)
	if low<0.:
		bones.set_bone_pose_position(index.Hips,bones.get_bone_pose_position(index.Hips)-Vector3.UP*low)

func _offsets(run:float,airborne:float,vertical:float,recoil:float,strike:float,sweep:float):
	var phase=sin(stride)*run
	var step=phase*sprint
	var lean=run*sprint
	var tuck=clampf(.55+vertical*.05,.1,1.)*airborne
	var yaw=(sweep-.5)*strike
	var up=(absf(sin(stride))-.50)*.065*run+.029*lean-.034*strike-.021*recoil
	bones.set_bone_pose_position(index.Hips,hip_height+Vector3(0,up,0))
	_turn("Hips",Vector3(0,.12*phase+.36*yaw,0),false)
	_turn("Thigh.L",Vector3(-.64*phase-.25*run-.27*step-.12*lean-.82*tuck,0,0),false)
	_turn("Thigh.R",Vector3(.64*phase-.25*run+.27*step-.12*lean+.26*tuck,0,0),false)
	_turn("Shin.L",Vector3((.12+maxf(0.,cos(stride))*(.92+.55*sprint))*run+.83*airborne,0,0),false)
	_turn("Shin.R",Vector3((.12+maxf(0.,-cos(stride))*(.92+.55*sprint))*run+1.06*airborne,0,0),false)
	_turn("Foot.L",Vector3(.22*phase-.18*airborne,0,0),false)
	_turn("Foot.R",Vector3(-.22*phase-.21*airborne,0,0),false)
	_turn("Spine",Vector3(.14*run+.17*lean+.08*strike-.22*recoil,-.17*phase+.39*yaw,.10*recoil))
	_turn("Chest",Vector3(.06*run,-.16*phase+.55*yaw,.08*strike))
	_turn("Head",Vector3(-.12*run-.14*lean+.10*recoil,.13*phase-.76*yaw,0))
	_turn("UpperArm.L",Vector3(.55*phase+.29*step-.4*tuck+.32*strike,.15*strike,.23*airborne))
	_turn("Forearm.L",Vector3(-.48*run-.36*lean-.36*strike-.30*airborne,0,0))
	_turn("UpperArm.R",Vector3((-.36*phase-.18*step)*(1.-strike)-.94*strike-.23*airborne,(sweep-.42)*.94*strike,-.26*strike-.26*airborne))
	_turn("Forearm.R",Vector3(-.1*run-.16*strike,.34*strike,0))
	_turn("Hand.R",Vector3(-.12*run,0,0))

func _roll_pose(curl:float):
	_turn("Thigh.L",Vector3(-1.43,.12,.13)*curl)
	_turn("Thigh.R",Vector3(-1.23,-.12,-.13)*curl)
	_turn("Shin.L",Vector3(1.99,0,0)*curl)
	_turn("Shin.R",Vector3(1.93,0,0)*curl)
	_turn("Foot.L",Vector3(-.41,0,0)*curl)
	_turn("Foot.R",Vector3(-.36,0,0)*curl)
	_turn("Spine",Vector3(.39,-.16,.10)*curl)
	_turn("Chest",Vector3(.20,.08,.06)*curl)
	_turn("Head",Vector3(.27,.09,0)*curl)
	_turn("UpperArm.L",Vector3(-.94,.21,-.24)*curl)
	_turn("Forearm.L",Vector3(-.92,0,-.63)*curl)
	_turn("UpperArm.R",Vector3(-.46,0,.14)*curl)
	_turn("Forearm.R",Vector3(-.59,0,.20)*curl)
	_aim_weapon(-1.65,.11,curl)
