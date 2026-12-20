extends "res://forest_skills/ink.gd"
## Reusable, manually clocked visual instance. The caller owns all combat state.
## Place at the fixed cast origin facing local +Z. Configure once, then sample
## with caster root, recipient feet, optional external status event, and rig.
const Book=preload("res://forest_skills/book.gd")
const Groups=["grove","hunt","elite","morgas"]
var id:=0
var t:=0.
var wind:=0.
var lead:=0.
var flight:=0.
var duration:=0.
var u:=0.
var w:=0.
var source:=O
var end:=O
var pos:=O
var target:=O
var hit:=false
var rig:Skeleton3D
var _effect:RefCounted
var _state=preload("res://forest_skills/status.gd").new()
var _bone_ids:Dictionary={}
var _inverse:Dictionary={}
var _poses:Dictionary={}
var ghost:Node3D
var _ghost_anim:AnimationPlayer
var _ghost_mat:ShaderMaterial

func configure(spec:Dictionary,skeleton:Skeleton3D=null):
	cancel()
	id=spec.id
	lead=spec.lead
	wind=spec.wind
	flight=spec.flight
	end=spec.end
	duration=spec.duration
	source=Z*1.6 if id==12 and lead>0. else O
	rig=skeleton
	_bone_ids.clear()
	_inverse.clear()
	if rig:
		for i in rig.get_bone_count():
			var key:=String(rig.get_bone_name(i))
			_bone_ids[key]=i
			_inverse[key]=rig.get_bone_global_rest(i).affine_inverse()
	var group:String=Groups[0 if id<=10 else (1 if id<=20 else (2 if id<=32 else 3))]
	_effect=load("res://forest_skills/%s.gd"%group).new()
	if id==38 and end.z>=4. and not ghost:
		ghost=load("res://forest_skills/actors/morgas.glb").instantiate()
		add_child(ghost)
		ghost.visible=false
		_ghost_anim=ghost.find_children("*","AnimationPlayer",true,false)[0]
		_ghost_anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_ghost_anim.play("walk")
		_ghost_mat=ShaderMaterial.new()
		_ghost_mat.shader=preload("res://forest_skills/spirit.gdshader")
		for part in ghost.find_children("*","MeshInstance3D",true,false):
			part.material_override=_ghost_mat
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func cancel():
	erase()
	if ghost: ghost.visible=false
	id=0
	rig=null
	_effect=null

func _pose(key:String)->Transform3D:
	if not _poses.has(key):
		_poses[key]=global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(_bone_ids[key])
	return _poses[key]

func anchor(key:String,fallback:Vector3)->Vector3:
	if is_instance_valid(rig) and _bone_ids.has(key): return _pose(key).origin
	return fallback

func rest(key:String,point:Vector3)->Vector3:
	if is_instance_valid(rig) and _bone_ids.has(key): return _pose(key)*(_inverse[key]*point)
	return pos+point

func sample(seconds:float,caster:Vector3,recipient:Vector3,did_hit:bool=false,state:Dictionary={}):
	begin_frame()
	if ghost: ghost.visible=false
	if id==0 or seconds<0. or seconds>=duration: return
	_poses.clear()
	t=seconds
	u=t-wind
	w=clampf((t-lead)/(wind-lead),0.,1.)
	pos=caster
	target=recipient
	hit=did_hit
	if state.has("interrupted"):
		_state.interrupt(self,state.interrupted)
		finish_frame()
		return
	_effect.draw(self)
	if id==38 and end.z>=4.:
		var back:=u-flight-1.2
		var dist:=back*8.
		if back>=0. and dist<=end.z:
			ghost.visible=true
			ghost.rotation.y=PI
			ghost.position=floor_at(end-Z*dist)
			_ghost_anim.seek(fmod(back*2.,.8),true)
			_ghost_mat.set_shader_parameter("strength",smoothstep(0.,.55,dist)*smoothstep(0.,.55,end.z-dist))
	if state.has("poison"): _state.poison(self,target,state.poison,state.next_tick,state.age)
	if state.has("web"): _state.snare(self,target,state.age,state.web)
	if state.has("mark"): _state.mark(self,target,state.mark)
	finish_frame()
