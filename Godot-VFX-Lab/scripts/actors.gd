extends Node3D
## Lab only. Absolute animation time keeps playback, seeks and slow motion in phase.
## tip, grip and focus are in this node's coordinate system.
const WARRIOR := preload("res://assets/actors/Warrior_Axe_Idle.glb")
const MOTION := preload("res://assets/actors/KayKit.res")
const GUARD := preload("res://assets/actors/guard.glb")
const SWORD := preload("res://assets/actors/blade.glb")
const SHIELD := preload("res://assets/actors/buckler.glb")
const SPORE := preload("res://assets/actors/mushroom.glb")
const EMBER := preload("res://shaders/actor_ember.gdshader")
const ERODE := preload("res://shaders/actor_guard.gdshader")
const CONTACT := preload("res://shaders/actor_contact.gdshader")
const START := Vector3(-.57,0.,-.27)
const AXE_HEAD := Vector3(0,.30,0)
const HEADING := 1.57
const AURA_CYCLE := 3.2
const LOOT_CYCLE := 4.
const UP := Vector3.UP

var tip := Vector3.ZERO
var grip := Vector3.ZERO
var focus := Vector3.ZERO
var _id := 0
var _variant := 1
var _actor: Node3D
var _rig: Skeleton3D
var _player: AnimationPlayer
var _paint: ShaderMaterial
var _ember: ShaderMaterial
var _disc: MeshInstance3D
var _swing: Animation
var _walk: Animation
var _bones := PackedInt32Array()
var _leg := PackedInt32Array()
var _idx := {}
var _soles := {}
var _weapon_inv := Transform3D.IDENTITY
var _axe: MeshInstance3D

func setup(id:int, quality:int, variant:int):
	_id=id
	_variant=variant
	match id:
		1,2,5,10: _warrior()
		3,4,6,7: _monster(quality)
	if _actor:
		_disc=MeshInstance3D.new()
		_disc.name="Contact"
		var ground:=PlaneMesh.new()
		ground.size=Vector2(1.12,.88)
		_disc.mesh=ground
		var shade:=ShaderMaterial.new()
		shade.shader=CONTACT
		_disc.material_override=shade
		_disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_disc)
	restart()

func restart():
	sample(0.,0.,0.)

func _warrior():
	_actor=WARRIOR.instantiate()
	add_child(_actor)
	_actor.rotation.y=HEADING+(.61 if _id==1 else 0.)
	_actor.position=START
	_rig=_actor.get_node("Vanguard/Skeleton3D")
	_player=_actor.get_node("AnimationPlayer")
	_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.play("Idle")
	for i in _rig.get_bone_count(): _idx[_rig.get_bone_name(i)]=i
	_weapon_inv=_rig.get_bone_global_rest(_idx["Weapon.R"]).affine_inverse()
	# Weapon.R has a rigid binding on every vertex. Use the identical mesh
	# and transform it directly so the attachment and the effect never lag.
	_axe=_rig.get_node("BattleAxe")
	_axe.reparent(self,false)
	_axe.skeleton=NodePath()
	_axe.skin=null
	if _id==10:
		_actor.free()
		_actor=Node3D.new()
		add_child(_actor)
		return
	if _id==5:
		_ember=ShaderMaterial.new()
		_ember.shader=EMBER
		_axe.material_overlay=_ember
	_swing=MOTION.get_animation(&"Melee_1H_Attack_Slice_Horizontal")
	_walk=MOTION.get_animation(&"Walking_B")
	for i in _swing.get_track_count():
		_bones.append(_idx[_swing.track_get_path(i).get_subname(0)])
	for label in ["Hips","Thigh.L","Thigh.R","Shin.L","Shin.R","Foot.L","Foot.R"]:
		_leg.append(_idx[label])
	var contacts:Dictionary=MOTION.get_meta("sole_contacts")
	for key in contacts:
		_soles[_idx[key]]=contacts[key]

func _monster(quality:int):
	_actor=(SPORE if _id==7 else GUARD).instantiate()
	add_child(_actor)
	_actor.rotation.y=2.61
	_rig=_actor.find_children("*","Skeleton3D",true,false)[0]
	_player=_actor.get_node("AnimationPlayer")
	_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.play("idle")
	if _id!=7:
		for item in ["weapon_socket","shield_socket"]:
			var joint:=BoneAttachment3D.new()
			_rig.add_child(joint)
			joint.bone_name=item
			joint.add_child((SWORD if item=="weapon_socket" else SHIELD).instantiate())
	_paint=ShaderMaterial.new()
	_paint.shader=ERODE
	_paint.set_shader_parameter("style",_variant)
	_paint.set_shader_parameter("quality",quality)
	for node in _actor.find_children("*","MeshInstance3D",true,false):
		node.material_override=_paint

func sample(t:float,_dt:float,envelope:float):
	if not _actor: return
	var shadow:=1.
	if _id==10:
		var angle:=TAU*t/LOOT_CYCLE
		focus=Vector3(0,.77+.072*sin(angle*2.),0)
		var basis3:=Basis(UP,2.35+angle)*Basis(Vector3.BACK,.39)
		grip=focus-basis3.y*.145
		tip=grip+basis3*AXE_HEAD
		_axe.transform=Transform3D(basis3,grip)*_weapon_inv
		shadow=.51
	elif _id in [1,2,5]:
		_rig.reset_bone_poses()
		_player.seek(_idle_time(t),true)
		if _id==1: _slash(t)
		if _id==2: _slam(t)
		if _id==5: _stride(t,envelope)
		_ground_feet()
		var hand:=_actor.transform*_rig.get_bone_global_pose(_idx["Weapon.R"])
		grip=hand.origin
		tip=hand*AXE_HEAD
		_axe.transform=hand*_weapon_inv
		if _id==1: focus=tip
	else:
		_player.seek(_idle_time(t),true)
		var hit:=smoothstep(.18,.225,t)*(1.-smoothstep(.25,.59,t))
		focus=Vector3(0,1,0)
		if _id in [3,4]:
			var push:=hit*(.25 if _id==4 else .115)
			_actor.position=Vector3(-push,hit*.022,-push)
			_actor.rotation.x=-push*.74
			_paint.set_shader_parameter("flash",hit*(1.-smoothstep(.22,.305,t))*.54)
		elif _id==6:
			var f:=clampf((t-.16)/.98,0.,1.)
			var melt:float
			match _variant:
				0: melt=smoothstep(.02,.83,f)
				1: melt=smoothstep(.04,.93,f)
				_: melt=.43*smoothstep(.03,.36,f)+.57*smoothstep(.43,1.,f)
			_actor.rotation.x=-hit*.12
			_actor.scale=Vector3.ONE*(1.-smoothstep(.2,1.,melt)*(.09 if _variant==2 else 0.))
			_paint.set_shader_parameter("erosion",melt)
			_actor.visible=melt<1.
			shadow=1.-smoothstep(.28,.88,melt)
		_paint.set_shader_parameter("world_to_actor",_actor.global_transform.affine_inverse())
	_disc.position=_actor.position+UP*.013
	_disc.material_override.set_shader_parameter("fade",shadow)
	_disc.visible=shadow>.001

# Ease breathing back to its initial phase during recovery. Continuous clips
# repeat on the same clock as the aura and floating weapon.
func _idle_time(t:float) -> float:
	var length:=_player.current_animation_length
	match _id:
		1: return t*(1.-smoothstep(.50,.78,t))
		2: return t*(1.-smoothstep(.84,1.42,t))
		3,4: return t*(1.-smoothstep(.32,.65,t))
		5: return fposmod(t,AURA_CYCLE)*length/AURA_CYCLE
	return fposmod(t,length)

# Retain the exact KayKit frames and foot plant of gold_warrior.gd. Only
# the display clock is retimed to show the 0.27 s contact segment in the lab.
func _slash(t:float):
	var f:=(t-.20)/.27
	var frame:float
	if f<0.: frame=lerpf(16.,9.03,t/.20)
	elif f<.37: frame=lerpf(9.03,8.,f/.37)
	elif f<=1.: frame=lerpf(8.,7.18,(f-.37)/.63)
	else: frame=lerpf(7.18,0.,clampf((t-.47)/.31,0.,1.))
	var w:=smoothstep(0.,.20,t)*(1.-smoothstep(.50,.78,t))
	_pose_clip(_swing,frame/30.,w,true)

func _pose_clip(clip:Animation,clock:float,w:float,plant:bool):
	if w<=0.: return
	var plant_t:=4./30. if plant else clock
	var hip:int=_idx.Hips
	var pos:=clip.position_track_interpolate(0,plant_t)
	_rig.set_bone_pose_position(hip,_rig.get_bone_pose_position(hip).lerp(pos,w))
	for i in range(1,_bones.size()):
		var bone:=_bones[i]
		var q:=clip.rotation_track_interpolate(i,plant_t if bone in _leg else clock)
		if plant and bone==_idx.Spine:
			q=_rig.get_bone_pose_rotation(hip).inverse()*clip.rotation_track_interpolate(1,clock)*q
		_rig.set_bone_pose_rotation(bone,_rig.get_bone_pose_rotation(bone).slerp(q,w).normalized())

func _stride(t:float,envelope:float):
	var f:=TAU*t/AURA_CYCLE
	_actor.position=Vector3(-.34+.40*sin(f),0.,-.14+.08*sin(f))
	_actor.rotation.y=HEADING+.22*cos(f)
	_pose_clip(_walk,fposmod(3.*t/AURA_CYCLE,1.)*_walk.length,.32*absf(cos(f)),false)
	_ember.set_shader_parameter("power",envelope*(.87+.13*cos(5.*f)))
	focus=_actor.position

func _ground_feet():
	var low:=INF
	for foot in _soles:
		var pose:=_rig.get_bone_global_pose(foot)
		for pt in _soles[foot]:
			low=minf(low,(pose*pt).y)
	var hip:int=_idx.Hips
	_rig.set_bone_pose_position(hip,_rig.get_bone_pose_position(hip)-UP*low)

# Author the overhead attack in model-space on the existing skeleton.
# All arm lengths and the original Weapon.R inverse bind remain intact.
func _orient(label:String,angles:Vector3,weight:float):
	var i:int=_idx[label]
	var parent:=_rig.get_bone_global_pose(_rig.get_bone_parent(i)).basis
	var world:=Basis.from_euler(angles)*_rig.get_bone_global_rest(i).basis
	var q:=(parent.inverse()*world).orthonormalized().get_rotation_quaternion()
	_rig.set_bone_pose_rotation(i,_rig.get_bone_pose_rotation(i).slerp(q,weight).normalized())

func _slam(t:float):
	var lift:=smoothstep(.0,.335,t)
	var chop:=pow(smoothstep(.305,.54,t),1.85)
	var hit:=smoothstep(.51,.54,t)
	var reset:=smoothstep(.76,1.39,t)
	var w:=lift*(1.-reset)
	var a:=1.-chop
	var crouch:=.25*a+1.27*chop+.057*hit*(1.-smoothstep(.54,.67,t))
	_orient("Spine",Vector3(-.20*a+.66*chop,-.14*a,.06*a),w)
	_orient("Chest",Vector3(-.235*a+.91*chop,-.34*a+.22*chop,.11*a),w)
	_orient("Head",Vector3(-.17*a+.39*chop,-.14*a+.07*chop,.06*a),w)
	for side in [".L",".R"]:
		_orient("Thigh"+side,Vector3(-.64*crouch,0.,0.),w)
		_orient("Shin"+side,Vector3(.53*crouch,0.,0.),w)
		_orient("Foot"+side,Vector3.ZERO,w)
	_orient("UpperArm.L",Vector3(-.58*a+.69*chop,.12,.16),w)
	_orient("Forearm.L",Vector3(-1.31*a+.43*chop,.16,.17),w)
	_orient("UpperArm.R",Vector3(-2.4*a-.54*chop,.21*a,.08),w)
	_orient("Forearm.R",Vector3(-3.18*a-1.18*chop,.05*a,.12),w)
	_orient("Hand.R",Vector3(-1.94*a+.57*chop,0.,0.),w)
	focus=Vector3(-.039,.003,.143)
