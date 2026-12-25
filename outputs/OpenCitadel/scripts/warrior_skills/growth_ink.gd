extends "illuminate.gd"
## Render-only companion of growth_effects.gd. Sprites and ghost rigs are
## reconstructed from the saved timing and positions after a resume.
const Single = preload("single_hand.gd")
const Colors=preload("route_colors.gd")
const FIRE=Color(Colors.FIRE)
const VIOLET=Color(Colors.LILAC)
const BLUE=Color(Colors.SKY)
const Quality=preload("res://scripts/environment/quality.gd")
var reduced:=false
var echoes := []
var used := 0
var active := false

func reset():
	if not active: return
	for layer in layers: layer.clear_surfaces()
	for ghost in echoes: ghost.obj.hide()
	active = false

func draw_world(s, offsets):
	var dash: bool = s.id == 7 and s.ctx.has("shadows") and (not s.back or s.t - s.back < 0.28)
	var returning: bool = s.return_time > 0.0
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_visible_in_tree() or (s.fields.is_empty() and offsets.is_empty() and not dash and not returning):
		reset()
		return
	active = true
	reduced = OS.has_feature("mobile") or Quality.read(s.c.run.settings)==Quality.LOW
	used = 0
	start(camera, false)
	for off in offsets:
		_ghost(s, s.p.position + off, s.p.face, VIOLET, 0.58, -1.0)
	if dash:
		var t: float = s.t - s.back if s.back else -0.14
		for at in s.ctx.shadows:
			_ghost(s, at, s.axis, BLUE, 0.59 * (1.0 - smoothstep(0.04, 0.28, t)), clampf(0.48 + t * 2.2, 0.18, 0.84))
	if returning:
		var dir: Vector3 = s.flat(s.p.position - s.return_pos).normalized()
		if dir.is_zero_approx(): dir = s.p.face
		_ghost(s, s.return_pos, dir, VIOLET, minf(s.return_time * 2.4, 0.51), 0.16)
		batch(0)
		ring(s.return_pos, 0.64, 0.08, 0.026, VIOLET, 0.9, 0., TAU * s.return_time / 1.5)
	for f in s.fields:
		batch(0)
		match f.kind:
			"whirlwind", "vortex", "gravity": _spiral(f)
			"blade":
				var tip: Vector3 = f.at + Y * 4.4 * (1.0 - smoothstep(0.0, 0.26, f.age))
				blade(tip + Y * 3.9, tip, 0.32, 0.98)
			"rock": _rock(f.at, f.age, f.span, 1.44)
			"spires":
				for pt in f.points: _rock(pt, f.age, f.span, 1.92)
			"rift":
				var target = s.d.enemies.get(f.target)
				if target and not target.dead:
					var at: Vector3 = target.pos + Y * (target.lift + 0.9)
					var span: Vector3 = f.axis.cross(Y) - Y * 0.65
					stroke(at - span, at + span, 0.018, 0.018, Color(VIOLET, 0.87))
					haze(at - span, at + span, 0.12, 0.12, BLUE, 0.36)
			"bolt": _bolt(f)
			"magma": _magma(f)
			"meteor":
				star(f.at + Y * 0.41, 2.4, FIRE, 1.0 - f.age / f.span)
				ring(f.at, 4.15 * f.age / f.span, 0.14, 0.07, FIRE, 0.84)
			"formation":
				var side: Vector3 = f.axis.cross(Y)
				var phase := 0.48 - 0.3 * sin((f.next - f.age) * TAU / 0.4) if f.released else -1.0
				for dir in [side, -side]:
					_ghost(s, f.at + dir * 1.34, -dir, BLUE, minf((f.span - f.age) * 4.3, 0.65), phase)
	for i in range(used, echoes.size()): echoes[i].obj.hide()
	finish()

# Pooled copies use the actual warrior skeleton, sword mesh and swing clip.
# With phase < 0 the ghost mirrors the live pose, including airborne flurries.
func _ghost(s, at: Vector3, face: Vector3, color: Color, intensity: float, phase: float):
	if used == echoes.size():
		var copy = s.fx.forge.make_ghost()
		var socket := BoneAttachment3D.new()
		copy.rig.add_child(socket)
		socket.bone_name = "Weapon.R"
		var weapon := MeshInstance3D.new()
		weapon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		weapon.material_override = copy.mat
		socket.add_child(weapon)
		copy.weapon = weapon
		echoes.append(copy)
	var ghost = echoes[used]
	used += 1
	var rig: Skeleton3D = ghost.rig
	var avatar = s.p.avatar
	var source: Skeleton3D = avatar.bones
	ghost.weapon.mesh = avatar.blade_mesh.mesh
	ghost.weapon.transform = avatar.blade_mesh.transform
	ghost.mat.set_shader_parameter("fire", color)
	ghost.mat.set_shader_parameter("fade", intensity * 0.62)
	ghost.obj.show()
	var turn: float = s.p.face.signed_angle_to(face, Y)
	rig.global_transform = Transform3D(Basis(Y, turn) * source.global_basis, at + source.global_position - s.p.position)
	if phase < 0.0:
		for i in source.get_bone_count(): rig.set_bone_pose(i, source.get_bone_pose(i))
	else:
		var take: Animation = Single.LIB.get_animation(Single.CUT_A)
		rig.reset_bone_poses()
		rig.set_bone_pose_position(1, take.position_track_interpolate(0, phase))
		for i in range(1, rig.get_bone_count()):
			rig.set_bone_pose_rotation(i, take.rotation_track_interpolate(i, phase))
	batch(0)
	orb(at + Y * 0.8, 0.92, color, intensity * 0.14, 1.4)

func _spiral(f):
	var funnel: bool = f.kind == "whirlwind"
	var gravity: bool = f.kind == "gravity"
	var color: Color = Colors.pigment(f.id,f.branch)
	var scale := 5.0 if gravity else 4.0
	var fade := minf(1.0, (f.span - f.age) * 4.0)
	var spin: float = f.age * (3.2 if gravity else 7.6)
	if funnel:
		for layer in (3 if reduced else 5):
			var u := fposmod(layer * (0.333 if reduced else 0.20) + f.age * 0.69, 1.0)
			var shade := fade * sin(PI * u)
			var height := 3.3 * u
			var radius := 0.66 + u * 1.92
			var angle := spin + layer * 2.4
			var offset := Vector3.RIGHT.rotated(Y, angle) * 0.15
			ring(f.at + offset, radius, height, 0.17, color, shade * 0.31, angle, 4.73)
			ring(f.at + offset, radius + 0.08, height, 0.027, WHITE, shade * 0.69, angle, 3.42)
			orb(f.at + Y * height, radius * 1.3, color, shade * 0.07, 0.66)
	ring(f.at, scale, 0.09, 0.025, color, fade * 0.65)
	for j in 3:
		var angle: float = spin + j * TAU / 3.0
		var last: Vector3
		var steps := 19 if reduced else 33
		for i in steps+1:
			var t := float(i)/steps
			var width := sin(t * PI)
			var radius := 0.32 + t * (2.33 if funnel else scale - 0.42)
			var ray := X.rotated(Y, angle + t * (6.4 if funnel else 3.5))
			var p: Vector3 = f.at + Y * (0.14 + (3.35 if funnel else 0.22) * t) + ray * radius
			if i:
				if not reduced: haze(last, p, 0.24 * width, 0.27 * width, color, fade * 0.15)
				stroke(last, p, 0.04 * width, 0.04 * width, Color(color, fade * 0.86))
			last = p
		for j2 in 4:
			var t := fposmod(f.age * 0.7 + j2 * 0.25, 1.0)
			var ray := X.rotated(Y, angle * 0.8 + t * 6.4 + j2 * 1.83)
			var p: Vector3 = f.at + Y * (0.15 + t * (3.0 if funnel else 0.75)) + ray * (1.0 + 2.8 * (t if funnel else 1.0 - t))
			fleck(p, ray.cross(Y) * 0.17, 0.037, color, fade * sin(t * PI))

func _rock(at: Vector3, age: float, duration: float, height: float):
	var k := smoothstep(0.0, 0.09, age) * (1.0 - smoothstep(duration * 0.72, duration, age))
	var spin: float = hash01(roundi((at.x + at.z * 11.0) * 100.0))
	var tip := at + Y * height * k * (0.86 + 0.31 * spin) + X.rotated(Y, TAU * spin) * k * 0.33
	batch(1)
	var base := at + X * 0.46
	for j in range(1, 7):
		var next := at + X.rotated(Y, j * TAU / 6) * 0.46
		var mode := Color("52475b") if j % 2 else Color("302b37")
		tri(base, tip, next, mode, Color("e7a868"), mode)
		stroke(base, tip, 0.012, 0.035, Color(amber, k * 0.47), Color(WHITE, k))
		base = next
	batch(0)
	orb(at + Y * 0.17, 0.84, amber, k * 0.56)

func _magma(f):
	var fade := minf(1.0, (f.span - f.age) * 4.0)
	var o: Vector3 = f.at + Y * 0.074
	var side: Vector3 = f.axis.cross(Y)
	var left: Vector3 = o - f.axis * 0.87
	var right: Vector3 = o + f.axis * 0.87
	haze(left, right, 0.62, 0.66, FIRE, fade * 0.43)
	for j in 5:
		var seed: int = int(absf(o.x + o.z * 17.0) * 20) + j
		var p: Vector3 = o + side * (hash01(seed) - 0.5) * 1.55 + f.axis * (hash01(seed + 21) - 0.5) * 1.7
		var t := fposmod(f.age * 1.95 + hash01(seed + 83), 1.0)
		var v := Y * (1.0 - t)
		tri(p - side * 0.17, p + v * 0.82, p + side * 0.17, Color(amber, fade), Color(FIRE, 0.0), Color(FIRE, fade))
		fleck(p + Y * t, Y * 0.084, 0.019, amber, fade * (1.0 - t))

func _bolt(f):
	var k: float = 1.0 - f.age / f.span
	var prior: Vector3 = f.from
	for i in range(1, 10):
		var next: Vector3 = f.from.lerp(f.at, float(i) / 9.0)
		if i != 9: next += cam_x * (hash01(2 * i) - 0.5) * 0.51 + cam_y * (hash01(i) - 0.5) * 0.29
		haze(prior, next, 0.35, 0.26, VIOLET, 0.53 * k)
		stroke(prior, next, 0.054 * k, 0.086 * k, Color(VIOLET, k))
		stroke(prior, next, 0.032 * k, 0.036 * k, Color(WHITE, k))
		prior = next
	star(f.at, 0.89, VIOLET, k)
