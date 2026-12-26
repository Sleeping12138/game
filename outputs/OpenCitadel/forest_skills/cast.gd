extends "res://forest_skills/ink.gd"
## Reusable, manually clocked visual instance. The caller owns all combat state.
## Place at the fixed cast origin facing local +Z. Configure once, then sample
## with caster root, recipient feet, optional external status event, and rig.
const Stream = preload("res://forest_skills/stream.gd")
const Stats=preload("res://data/enemies.gd")
const Groups=[preload("res://forest_skills/grove.gd"),preload("res://forest_skills/hunt.gd"),
	preload("res://forest_skills/elite.gd"),preload("res://forest_skills/morgas.gd"),preload("res://forest_skills/expansion.gd")]
const Times=preload("res://data/forest_actions.gd")
var beat:=Times.AXE_BEAT
var id:=0
var _cell_valid := false
var _cell := Vector2i.ZERO
var _delta_y := 0.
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
var telegraphs:=true
var hit:=false
var muzzle:=O
var rise:=0.
var aim:=O
var sac_side:=1.
var _frame:=Transform3D.IDENTITY
var _world
var _trails
var fault_limits:=PackedFloat32Array()
var clipped_fault:=false
var rig:Skeleton3D
var _effect:RefCounted
var _state=preload("res://forest_skills/status.gd").new()
var _bone_ids:Dictionary={}
var _inverse:Dictionary={}
var _poses:Dictionary={}
const Rake = preload("res://forest_skills/rake.gd")
var rake:Rake
var ghost:Node3D
var omen:=""
var rim:=Vector3.ZERO
var _ghost_anim:AnimationPlayer
var _ghost_mat:ShaderMaterial

func bind_rig(skeleton:Skeleton3D):
	rig=skeleton
	_bone_ids.clear()
	_inverse.clear()
	if rig:
		for i in rig.get_bone_count():
			var key:=String(rig.get_bone_name(i))
			_bone_ids[key]=i
			_inverse[key]=rig.get_bone_global_rest(i).affine_inverse()

# The gameplay snapshot contains the live, possibly shortened trajectory.
# Only projected ground effects sample terrain. Muzzle and aim are absolute
# projectile altitudes and must stay on the locked trajectory over a slope.
func place(spec:Dictionary,world,trails):
	var basis_frame:=Transform3D(Basis(UP,atan2(spec.face.x,spec.face.z)),spec.origin)
	if _frame!=basis_frame or world!=_world or trails!=_trails:_bands.clear()
	_fixed_grid=trails!=null and world!=null
	_frame=basis_frame
	if global_transform != _frame: global_transform = _frame
	_world=world
	_trails=trails
	_cell_valid = false
	lead=spec.lead
	beat=spec.get("beat",Times.AXE_BEAT)
	wind=spec.wind
	flight=spec.get("impact_at",spec.flight)
	duration=spec.duration
	omen=spec.get("omen","")
	if omen=="rim": rim=Vector3(spec.outer,spec.boundary,spec.inner)
	end=(X if id==18 else Z)*spec.dist
	if id in [3,7,11,12,19,25,26,27,29,30]:
		end=to_local(spec.point)
		end.y=0.
	muzzle=to_local(spec.start)
	aim=to_local(spec.get("impact",spec.stop))
	rise=spec.point.y-spec.origin.y
	source=to_local(spec.from)
	source.y=0.

# The forest trail map is constant per metre cell. Adjacent points along a
# ribbon often share a cell. Reuse only that sample; never round hill heights
# on continuous terrain. The cache starts empty on every placement.
func floor_at(point:Vector3) -> Vector3:
	if not _world: return super.floor_at(point)
	var p := _frame * Vector3(point.x, 0., point.z)
	if _trails:
		var cell := Vector2i(floori(p.x), floori(p.z))
		if not _cell_valid or cell != _cell:
			_cell = cell
			_cell_valid = true
			var h:float = _trails.floor_y(cell)
			_delta_y = h - _frame.origin.y if h > -5. else 0.
		point.y += _delta_y
	else:
		var h:float = _world.ground(p)
		if h > -5.: point.y += h - _frame.origin.y
	return point

# The giant's wave has 60 stone segments. Spread the path checks over
# wind-up. On load, immediately reconstruct every segment already due.
func trace_fault(rules,seconds:float):
	var due:=clampi(ceili(60.*seconds/wind),0,60)
	for i in range(fault_limits.size(),due):
		var ray:=_frame.basis*dir((i+.5)*TAU/60.)
		var limit:=6.
		if not rules.continuous(_frame.origin,_frame.origin+ray*limit):
			clipped_fault=true
			var lo:=0.
			for j in 5:
				var mid:=(lo+limit)*.5
				if rules.continuous(_frame.origin,_frame.origin+ray*mid): lo=mid
				else: limit=mid
			limit=lo
		fault_limits.append(limit)

func configure(spec:Dictionary,skeleton:Skeleton3D=null):
	cancel()
	id=spec.id
	bind_rig(skeleton)
	var group:=0 if id<=10 or id==39 else (1 if id<=20 else (2 if id<=32 else 3))
	_effect=Groups[4 if id>=40 else group].new()
	if id==14 and not rake:
		rake=Rake.new()
		add_child(rake)
	if id==38 and not ghost:
		ghost=Stream.resource("morgas",2).instantiate()
		ghost.scale=Vector3.ONE*Stats.visual_scale("morgas")
		add_child(ghost)
		ghost.visible=false
		_ghost_anim=ghost.find_children("*","AnimationPlayer",true,false)[0]
		_ghost_anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_ghost_anim.play("walk")
		_ghost_mat=ShaderMaterial.new()
		_ghost_mat.shader=preload("res://forest_skills/spirit.gdshader")
		_ghost_mat.set_shader_parameter("pigment",Stream.atlas("morgas","Albedo"))
		for part in ghost.find_children("*","MeshInstance3D",true,false):
			part.material_override=_ghost_mat
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func cancel():
	if rake: rake.reset()
	_fixed_grid=false
	_bands.clear()
	erase()
	if ghost: ghost.visible=false
	id=0
	bind_rig(null)
	_poses.clear()
	_effect=null
	_world=null
	_trails=null
	fault_limits.clear()
	clipped_fault=false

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
	if id==0 or seconds<0. or seconds>=duration:
		if rake: rake.reset()
		return
	_poses.clear()
	t=seconds
	u=t-wind
	w=clampf((t-lead)/maxf(.001,wind-lead),0.,1.)
	pos=caster
	target=recipient
	hit=did_hit
	if id==31:
		end=Vector3(target.x,0.,target.z)
	if state.has("interrupted"):
		if rake: rake.reset()
		_state.interrupt(self,state.interrupted)
		finish_frame()
		return
	# Bow strings, arrows, the detached egg and the lifted boulder are part
	# of the pose. They replace pieces of the rig even before the hit window.
	if not telegraphs and u<0. and id not in [11,12,26,29]:
		if rake: rake.reset()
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
	finish_frame()
