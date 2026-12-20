extends RefCounted
## Sample the actual combat clock, including on the first frame of an old save.
## Only the visible skeleton moves. The collision capsule stays upright.
const Rules = preload("res://data/hit_reaction.gd")
const Hero = preload("res://scripts/gold_warrior.gd")
const Swim = preload("res://scripts/swim_motion.gd")
const Splash = preload("res://scripts/environment/hit_splash.gd")
const CLIPS := preload("res://assets/warrior/Hurt.res")
const DEFEAT_END := 1.07
var light: Animation = CLIPS.get_animation(&"HitLight")
var heavy: Animation = CLIPS.get_animation(&"HitHeavy")
var stumble: Animation = CLIPS.get_animation(&"Stagger")
var fall: Animation = CLIPS.get_animation(&"Knockdown")
var rise: Animation = CLIPS.get_animation(&"StandUp")
var death: Animation = CLIPS.get_animation(&"Death")
var splash := Splash.new()
var lids := MeshInstance3D.new()
var grounded := 0.
var death_time := -1.
var state: Dictionary
var _hero: Hero
var _bones := PackedInt32Array()
var _applied := false
var _last: Dictionary
var _previous_age := -1.

func _init(hero: Hero, combat: Dictionary):
	state = combat
	_hero = hero
	hero.sockets.Head.get_parent().add_child(lids)
	lids.name = "ClosedEyes"
	lids.mesh = CLIPS.get_meta(&"lids")
	lids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lids.transform = hero.bones.get_bone_global_rest(hero.index.Head).affine_inverse()
	lids.visible = false
	for i in range(1,light.get_track_count()):
		_bones.append(hero.index[light.track_get_path(i).get_subname(0)])

func clear_pose():
	if not _applied: return
	for bone in _bones: _hero.bones.reset_bone_pose(bone)
	_hero.socket.visible = true
	lids.visible = false
	grounded = 0.
	_applied = false

func update(dt: float, player: CharacterBody3D, swim: Swim, moving: bool, swinging: bool, rolling: bool):
	splash.advance(dt)
	var fatal := death_time >= 0.
	var kind := "death" if fatal else Rules.kind(state)
	if kind.is_empty() or rolling: return
	var age := death_time if fatal else Rules.age(state)
	var down := kind=="down" or fatal
	if down: _hero.socket.visible = false
	lids.visible = (kind=="heavy" and age>.04 and age<.2) or (down and age>.09 and (fatal or age<Rules.RISE_START+.04))
	var fresh := death_time<=dt if fatal else not is_same(_last,state.reaction)
	if not fatal: _last = state.reaction
	if swim and swim.in_water:
		var at := player.global_position
		at.y = maxf(at.y,swim.water.calc_water_height(at))
		if fresh and age < .06:
			splash.burst(at,1.3 if down else (.95 if kind=="heavy" else .6))
		elif down and not fresh and _previous_age < .44 and age >= .44:
			splash.burst(at,1.)
		elif down and not fatal and not fresh and _previous_age < 1.08 and age >= 1.08:
			splash.burst(at,.85)
		_water(kind,age)
	elif fatal:
		grounded = smoothstep(.25,.65,age)
		_sample(death,minf(age,death.length),smoothstep(0.,.06,age))
	elif down:
		grounded = smoothstep(Rules.STUMBLE_END,Rules.FALL_END,age)*(1.-smoothstep(Rules.RISE_START,Rules.DOWN-.14,age))
		if age < Rules.STUMBLE_END:
			_sample(stumble,age/Rules.STUMBLE_END*stumble.length,smoothstep(0.,.045,age))
		elif age < Rules.RISE_START:
			_sample(fall,minf(age-Rules.STUMBLE_END,fall.length),1.)
		else:
			_sample(rise,age-Rules.RISE_START,1.-smoothstep(Rules.DOWN-.10,Rules.DOWN,age))
	else:
		var clip := light if kind=="light" else heavy
		var weight := smoothstep(0.,.036,age)*(1.-smoothstep(clip.length*.48,clip.length,age))
		_sample(clip,age,weight,moving or swinging,swinging)
	_previous_age = age
	_applied = true

func _sample(clip: Animation, t: float, weight: float, keep_stride:=false, keep_swing:=false):
	var rig := _hero.bones
	var hip: int = _hero.index.Hips
	if not keep_stride:
		var p := clip.position_track_interpolate(0,t)
		rig.set_bone_pose_position(hip,rig.get_bone_pose_position(hip).lerp(p,weight))
	for i in _bones.size():
		var id := _bones[i]
		if keep_stride and id in _hero.lower_body: continue
		# The sword and its parent chain still track the original damage arc.
		if keep_swing and id not in [_hero.index.Head, _hero.index.Neck, _hero.index["UpperArm.L"], _hero.index["Forearm.L"]]: continue
		var q := clip.rotation_track_interpolate(i+1,t)
		rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id).slerp(q,weight).normalized())

func _water(kind: String, age: float):
	# Overlay a sideways recoil on the existing swimming or treading pose.
	var fatal := kind=="death"
	var down := fatal or kind=="down"
	var strong := kind=="heavy"
	var peak := .16 if down else .08
	var end := .65 if down else (Rules.HEAVY if strong else Rules.LIGHT)
	var impulse := smoothstep(0.,peak,age)*(1.-smoothstep(peak,end,age))
	var roll := impulse*(.91 if down else (-.62 if strong else .39))
	var dip := impulse*(.15 if strong else .07)
	if down:
		var sink := smoothstep(.18,.57,age)
		var surface := 0. if fatal else smoothstep(.83,1.39,age)
		dip += 1.055*(sink-surface)
		if not fatal: dip -= .095*sin(PI*clampf((age-1.23)/.49,0.,1.))
	_hero._turn("Hips",Vector3(.18*impulse,0.,roll))
	_hero._turn("Chest",Vector3(-.35*impulse,roll*.21,0.))
	_hero._turn("Head",Vector3(.27*impulse,0.,-.38*roll))
	var hip: int = _hero.index.Hips
	var p := _hero.bones.get_bone_pose_position(hip)
	_hero.bones.set_bone_pose_position(hip,p-Vector3.UP*dip)
