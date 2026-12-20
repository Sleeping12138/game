extends RefCounted
## Visual layer for the existing warrior. The upright character controller owns
## all translation, combat, jump and roll timing, even in the middle of a lake.
const Hero = preload("res://scripts/gold_warrior.gd")
const Surface = preload("res://scripts/world/water_mesh.gd")
const Wake = preload("res://scripts/environment/swim_wake.gd")
const CLIPS := preload("res://assets/warrior/Swim.res")
const MODEL_WATERLINE := .60
const MAX_STRIKE_DEPTH := .76
var tread: Animation = CLIPS.get_animation(&"Tread")
var stroke: Animation = CLIPS.get_animation(&"Swim")
var emerge: Animation = CLIPS.get_animation(&"Emerge")
var wake := Wake.new()
var water: Surface
var avatar: Hero
var in_water := false
var afloat := 0.
var travel := 0.
var phase := 0.
var breathing := 0.
var exit_time := INF
var _waterline := 0.
var _joints := PackedInt32Array()
var _applied := false

func _init(hero: Hero, surface: Surface):
	avatar = hero
	water = surface
	for i in range(1, stroke.get_track_count()):
		_joints.append(hero.index[stroke.track_get_path(i).get_subname(0)])

func clear_pose():
	# Idle has no keys for the left hand or lower body. Never feed a previous
	# swim pose back into the normal run/strike blend.
	if not _applied: return
	for bone in _joints: avatar.bones.reset_bone_pose(bone)
	_applied = false

func update(dt: float, player: CharacterBody3D, facing: Vector3, moving: bool,
		jumping: bool, rolling: bool, swing: float, scale_y: float):
	var at := player.global_position
	var snap := dt <= 0.
	var was := in_water
	var attacking := swing >= 0. and swing < .74
	var overrides := rolling or jumping or attacking
	# Any immersion counts. Dry cells return -INF, the deck is above the
	# river, and wave troughs must not interrupt a stroke on a shoal.
	in_water = water.covers_feet(at) and not jumping
	if snap or overrides or in_water:
		exit_time = INF
	elif was:
		exit_time = 0.
	if exit_time < emerge.length: exit_time += dt
	var moving_in_water := moving and (snap or player.get_real_velocity().slide(Vector3.UP).length_squared() > .04)
	var target := float(in_water and not overrides)
	var amount := float(moving_in_water and not overrides)
	var steps := 1. if snap else dt
	var blend := 1. if snap or jumping or rolling else dt*(18. if attacking else 7.)
	afloat = move_toward(afloat,target,blend)
	travel = move_toward(travel,amount,steps*6.)
	avatar.socket.visible = overrides or (not in_water and afloat < .42 and exit_time >= .22)
	if snap:
		phase = 0.
		breathing = 0.
		wake.update_wake(0.,-INF,facing,0.,0.)
	var surface_y := -INF
	if in_water:
		surface_y = maxf(at.y,water.calc_water_height(at))
		_waterline = (surface_y-at.y)/scale_y
	if not was and in_water: phase = 0.
	if afloat > 0.:
		breathing = fposmod(breathing+dt,tread.length)
		if travel > .01:
			phase = fposmod(phase+dt/stroke.length,1.)
		else:
			phase = 0.
	wake.update_wake(dt,surface_y,facing,afloat*travel if in_water and not overrides else 0.,phase)
	# In the deepest mountain pools, keep the face above water during a
	# strike. Lift only the visual pose and blend back into the stroke below.
	if in_water and not rolling and afloat < 1. and _waterline > MAX_STRIKE_DEPTH:
		var hip: int = avatar.index.Hips
		var offset := Vector3.UP * (_waterline - MAX_STRIKE_DEPTH)
		avatar.bones.set_bone_pose_position(hip,avatar.bones.get_bone_pose_position(hip)+offset)
		_applied = true
	if afloat > 0.:
		var bob := _waterline-MODEL_WATERLINE+.10*(1.-travel)
		_mix(tread,breathing,afloat,bob,travel)
	if exit_time < emerge.length:
		var weight := smoothstep(0.,.10,exit_time)*(1.-smoothstep(.12,emerge.length,exit_time))
		_mix(emerge,exit_time,weight)
		if afloat <= 0.: avatar._ground_feet()

func _mix(clip: Animation, t: float, weight: float, bob:=0., stroke_mix:=0.):
	var bones := avatar.bones
	var hip: int = avatar.index.Hips
	var p := clip.position_track_interpolate(0,t)
	var s := phase*stroke.length
	if stroke_mix > 0.: p = p.lerp(stroke.position_track_interpolate(0,s),stroke_mix)
	p.y += bob
	bones.set_bone_pose_position(hip,bones.get_bone_pose_position(hip).lerp(p,weight))
	for j in _joints.size():
		var id := _joints[j]
		var q := clip.rotation_track_interpolate(j+1,t)
		if stroke_mix > 0.: q = q.slerp(stroke.rotation_track_interpolate(j+1,s),stroke_mix)
		bones.set_bone_pose_rotation(id,bones.get_bone_pose_rotation(id).slerp(q,weight).normalized())
	_applied = true
