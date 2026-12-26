extends RefCounted
## V009 was baked on the field Skeleton3D. Track 0 stores hips translation,
## track i stores the local rotation of bone i. The rig root stays unkeyed.
const LIB=preload("res://assets/warrior/Combat.res")
const GROUND:AnimationLibrary=preload("res://assets/warrior/GroundCombo.res")
const WALK:AnimationLibrary=preload("res://assets/warrior/KayKit.res")
const PIVOT=Vector3(0,.9,0)
const WINDUP={"DiagonalR":.25,"Thrust":.28,"Launcher":.19}
var rig:Skeleton3D
var walk:Animation=WALK.get_animation(&"Walking_B")
var leg_tracks:Dictionary[int,int]={}
var cycle:=0.
var step_weight:=0.
var clip:="Guard"
var phase:=0.
var src:Array[Quaternion]=[]
var hip:Vector3
var blend:=0.
var transition:=.077
var windup:=0.
var arm_chain:PackedInt32Array
var from_sprint:=false
var weapon_index:int
var palm:int
var palm_start:Quaternion
var shoulder_start:Quaternion
var glow:=StandardMaterial3D.new()
var blade_points:=PackedVector3Array()

func _init(skeleton:Skeleton3D):
	rig=skeleton
	weapon_index=rig.find_bone("Weapon.R")
	palm=rig.find_bone("Hand.R")
	var link=rig.get_bone_parent(palm)
	while link>0:
		arm_chain.append(link)
		link=rig.get_bone_parent(link)
	for i in range(1,walk.get_track_count()):
		var bone=String(walk.track_get_path(i).get_subname(0))
		if bone.begins_with("Thigh") or bone.begins_with("Shin") or bone.begins_with("Foot"):
			leg_tracks[rig.find_bone(bone)]=i
	src.resize(rig.get_bone_count())
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode=BaseMaterial3D.BLEND_MODE_ADD

# The clips were authored for the starter blade. Cache actual leading
# corners once, including for the low path from a sprint into a strike.
func set_weapon(weapon:MeshInstance3D):
	blade_points.clear()
	if (weapon.transform*weapon.get_aabb()).end.y<=.6:return
	for surface in weapon.mesh.get_surface_count():
		for vertex in weapon.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point:Vector3=weapon.transform*vertex
			if point.y>.6 and not blade_points.has(point):blade_points.append(point)

func _clear_ground():
	var grip:=rig.get_bone_global_pose(weapon_index)
	var flat:=grip.basis.y.slide(Vector3.UP).normalized()
	if flat.is_zero_approx():return
	var pivot:=rig.get_bone_global_pose(palm).origin
	var angle:=0.
	for point in blade_points:
		var corner:=grip*point
		if corner.y>=.02:continue
		var delta:=corner-pivot
		var along:=delta.dot(flat)
		if along<=0.:continue
		var radius:=Vector2(delta.y,along).length()
		var target:=asin(clampf((.02-pivot.y)/radius,-1.,1.))
		angle=maxf(angle,target-atan2(delta.y,along))
	if angle<=0.:return
	var parent:=rig.get_bone_global_pose(arm_chain[0]).basis.get_rotation_quaternion()
	var turn:=Quaternion(flat.cross(Vector3.UP),angle)
	rig.set_bone_pose_rotation(palm,(parent.inverse()*turn*parent*rig.get_bone_pose_rotation(palm)).normalized())

func release(weapon:MeshInstance3D):
	if clip=="Guard":return
	# Idle only animates the upper body. Never carry a planted leg, twisted
	# wrist or charge material into locomotion, a roll or a hit reaction.
	rig.reset_bone_poses()
	if weapon and weapon.material_overlay==glow:weapon.material_overlay=null
	clip="Guard"
	phase=0.
	blend=0.
	cycle=0.

# The imported hero faces local +Z under a 180-degree yaw. Rotate the visual
# parent around -X so it rolls forward while the physical capsule stays upright.
static func wheel_transform(angle:float)->Transform3D:
	var turn=Basis(Vector3.LEFT,angle)
	return Transform3D(turn,PIVOT-turn*PIVOT)

func _begin(label:String):
	windup=0.
	transition=.039 if label=="Wheel" else .077
	# Engage the guard hand immediately, before the committed weapon path.
	# The sprint-specific shoulder route below still owns its full transition.
	if clip=="Guard" and label=="DiagonalL":transition=.052
	if GROUND.has_animation(label):transition=.043
	var late_return=clip=="DiagonalL" and label=="DiagonalR" and phase>.80
	if clip=="DiagonalL" and label=="DiagonalR" and not late_return:
		transition=.032
	from_sprint=clip=="Guard" and label in ["DiagonalL","DiagonalR","Thrust","Launcher","Charge"] and rig.get_bone_global_pose(weapon_index).basis.y.z<-.35
	if from_sprint or late_return or (clip in ["Guard","Charge"] and WINDUP.has(label)):
		windup=WINDUP.get(label,.24)
		transition=.128
		palm_start=rig.get_bone_global_pose(palm).basis.get_rotation_quaternion()
		shoulder_start=rig.get_bone_global_pose(arm_chain[1]).basis.get_rotation_quaternion()
	clip=label
	blend=transition
	for i in src.size():src[i]=rig.get_bone_pose_rotation(i)
	hip=rig.get_bone_pose_position(1)

# The visible pose and the sub-tick blade sweep must read the same tracks.
func _motion()->Animation:
	return GROUND.get_animation(clip) if GROUND.has_animation(clip) else LIB.get_animation(clip)

# Sample just the weapon chain between physics ticks without moving the
# live skeleton or advancing its blend, effects or animation clock.
func weapon_frame_at(t:float)->Transform3D:
	var anim:Animation=_motion()
	var frame:=Transform3D.IDENTITY
	var bone:=weapon_index
	while bone>0:
		var offset:=anim.position_track_interpolate(0,t) if bone==1 else rig.get_bone_pose_position(bone)
		frame=Transform3D(Basis(anim.rotation_track_interpolate(bone,t)),offset)*frame
		bone=rig.get_bone_parent(bone)
	return rig.global_transform*rig.get_bone_global_pose(0)*frame

func sample(dt:float,state:Dictionary,speed:float,weapon:MeshInstance3D):
	var label:String=state.clip
	if label!=clip:_begin(label)
	phase=clampf(state.phase,0.,1.)
	var a:Animation=_motion()
	# Keep the sword and upper body on their original tracks. The character
	# controller restores horizontal velocity only after the live blade.
	var recovery:bool=state.get("action",0) in [1,2,3,4,5] and phase>.63
	step_weight=clampf(speed*.20,0.,1.) if recovery else 0.
	var weight=clampf(speed*.4,0.,1.) if clip in ["Charge","ChargeLoop"] else step_weight
	cycle=fposmod(cycle+dt*(14. if recovery else 7.8)*weight/TAU,1.)
	var w=cycle*walk.length
	# A restored game can already be in the active window.
	var rate:float=state.get("speed",1.) if state.get("action",0) in [1,2,3,4,5] else 1.
	blend=maxf(0.,blend-dt*rate) if dt>0. else 0.
	var mix=smoothstep(0.,transition,blend)
	if windup>0.:mix=lerpf(mix,blend/transition,.5)
	var sample_t=maxf(phase,windup) if blend>0. else phase
	var h=a.position_track_interpolate(0,sample_t)
	if weight>0.:h.y=lerpf(h.y,walk.position_track_interpolate(0,w).y,weight)
	rig.set_bone_pose_position(1,h.lerp(hip,mix))
	for i in range(1,src.size()):
		var q=a.rotation_track_interpolate(i,sample_t)
		if weight>0. and leg_tracks.has(i):
			q=q.slerp(walk.rotation_track_interpolate(leg_tracks[i],w),weight)
		rig.set_bone_pose_rotation(i,q.slerp(src[i],mix) if mix>0. else q)
	if windup>0. and mix>0.:
		# Interpolate the palm and shoulder in model space. Independent
		# chest/elbow/wrist blends can otherwise twist a delayed backhand.
		var to_arm=Quaternion.IDENTITY
		for i in range(arm_chain.size()-1,0,-1):
			to_arm=to_arm*a.rotation_track_interpolate(arm_chain[i],sample_t)
		var to_hand=to_arm*a.rotation_track_interpolate(arm_chain[0],sample_t)*a.rotation_track_interpolate(palm,sample_t)
		var hand=to_hand.slerp(palm_start,mix)
		# The sprint trails the tip straight behind the hero. Guide it
		# around the sword-side shoulder, rather than through the floor.
		if from_sprint:
			var axis=rig.get_bone_pose_rotation(weapon_index)*Vector3.UP
			var middle=to_hand.slerp(palm_start,.5)
			var aim=Vector3(-.75,.30,.5).normalized() if clip=="DiagonalR" else Vector3(-1.,.55,.12).normalized()
			middle=Quaternion((middle*axis).normalized(),aim)*middle
			hand=middle.slerp(palm_start,2.*mix-1.) if mix>.5 else middle.slerp(to_hand,1.-2.*mix)
		var forearm=hand*rig.get_bone_pose_rotation(palm).inverse()
		var clav=rig.get_bone_global_pose(arm_chain[2]).basis.get_rotation_quaternion()
		var upper=to_arm.slerp(shoulder_start,mix)
		rig.set_bone_pose_rotation(arm_chain[1],(clav.inverse()*upper).normalized())
		rig.set_bone_pose_rotation(arm_chain[0],(upper.inverse()*forearm).normalized())
	if not blade_points.is_empty() and clip!="Wheel":_clear_ground()
	if weapon:
		var amount:float=clampf(state.get("glow",0.),0.,1.)
		if amount>0.:
			glow.albedo_color=Color(1.,.43,.08,amount)
			weapon.material_overlay=glow
		elif weapon.material_overlay==glow:weapon.material_overlay=null
