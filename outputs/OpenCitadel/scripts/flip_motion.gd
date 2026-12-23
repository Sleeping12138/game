extends RefCounted
## Blender animation only. The character controller owns the second impulse,
## its lifetime, gravity and horizontal steering. Root and sockets stay unkeyed.
const Hero = preload("res://scripts/gold_warrior.gd")
const Clips = preload("res://assets/warrior/Flip.res")
const Hit = preload("res://data/enemies.gd")
var clip: Animation = Clips.get_animation(&"AirFrontFlip")
var _hero: Hero
var _bones := PackedInt32Array()
var _applied := false

func _init(hero: Hero):
	_hero = hero
	for i in range(1, clip.get_track_count()):
		_bones.append(hero.index[clip.track_get_path(i).get_subname(0)])

func clear_pose():
	if not _applied: return
	for bone in _bones: _hero.bones.reset_bone_pose(bone)
	_applied = false

func sample(age: float, swing: float):
	if age <= 0. or age >= clip.length: return
	var rig := _hero.bones
	var hip: int = _hero.index.Hips
	# The middle of the action must run at full weight. Interpolating a
	# half-turn towards idle would reverse the rotation at 180 degrees.
	var blend := smoothstep(0.,.044,age) * (1. - smoothstep(clip.length-.058,clip.length,age))
	var slash := smoothstep(0.,Hit.SWING_BEGIN,swing)*(1.-smoothstep(Hit.SWING_END,.5,swing))
	var grip: int = _hero.index["Weapon.R"]
	var tip := Vector3.ZERO
	if slash>0.:
		var reach := rig.get_bone_global_pose(grip)
		tip = reach.origin + reach.basis.y*1.11
	rig.set_bone_pose_position(hip,rig.get_bone_pose_position(hip).lerp(clip.position_track_interpolate(0,age),blend))
	for i in _bones.size():
		var bone := _bones[i]
		var q := clip.rotation_track_interpolate(i+1,age)
		if blend < 1.: q=rig.get_bone_pose_rotation(bone).slerp(q,blend)
		rig.set_bone_pose_rotation(bone,q.normalized())
	if slash>0.:
		# Swing the whole arm towards the normal slash, keeping its elbow
		# bend and the attached blade rigid while the torso turns underneath.
		var arm: int = _hero.index["UpperArm.R"]
		var shoulder := rig.get_bone_global_pose(arm).origin
		var hand := rig.get_bone_global_pose(grip)
		var ray := (hand.origin+hand.basis.y*1.11-shoulder).normalized()
		var turn := Quaternion.IDENTITY.slerp(Quaternion(ray,(tip-shoulder).normalized()),slash)
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(arm)).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(arm,(parent.inverse()*turn*parent*rig.get_bone_pose_rotation(arm)).normalized())
	_applied = true
