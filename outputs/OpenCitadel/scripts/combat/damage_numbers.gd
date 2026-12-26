extends Node2D
## Keep movement on the combat clock. Project into the full-resolution canvas
## above the adaptive 3D buffer, below the HUD and touch controls.
const FACE = preload("res://assets/font/DuskStrike.ttf")
const PAPER = Color("fff7df")
const GOLD = Color("ffda61")
const HURT = Color("ff7967")
const INK = Color("100e1a")
const COPPER = Color("b75020")
const OUTLINE = 6
const FAINT_TIME = .075
const MAX_LIFT = 78.
enum Kind { NORMAL, CRITICAL, BONUS, RECEIVED }
const SIZES = [26, 35, 22, 28]
const PREFIX = ["", "", "+", "−"]

class Hit:
	var origin: Vector3
	var position: Vector3
	var text: String
	var tint: Color
	var group_id: String
	var total: float
	var time: float
	var duration: float
	var precise: bool
	var kind: Kind
	var size: int
	var width: float

	func set_amount(value: float) -> void:
		total = value
		text = PREFIX[kind] + str(maxi(1, roundi(total))) + ("!" if kind == Kind.CRITICAL else "")
		width = FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

	# Choose a slot once. A fading neighbour should never make a new hit jump.
	func place(at: Vector3, cam: Camera3D, active: Array[Hit]) -> void:
		origin = at
		position = at
		if not cam: return
		var view := cam.global_basis
		# view.gd keeps the effective vertical world span in size for both lenses.
		var unit := cam.size / 720.
		var side := 1. if view.x.dot(at - cam.global_position) >= 0. else -1.
		if precise and kind != Kind.BONUS:
			# Melee already comes from the outer edge of the enemy's bar.
			position += view.x * side * unit * (width * .56 + 10.) + view.y * .17
		else:
			position += view.y * ((.15 if kind == Kind.RECEIVED else .62) + unit * size * .68)
		if active.is_empty(): return
		# Two short columns keep a burst near its target, away from the boss HUD.
		var widest := width
		for other in active:
			if other.width > widest and other.time >= FAINT_TIME and position.distance_squared_to(other.position) < 16.:
				widest = other.width
		var column := maxf(50., widest * 1.12 + 11.)
		var lift := Vector2(0., 12.)
		# A close second hit uses the adjacent lane. If both are occupied,
		# clear the earlier glyphs by their actual heights, not a full extra row.
		for attempt in 3:
			var before := lift
			for other in active:
				if other.time < FAINT_TIME: continue
				var delta := (other.position - position) / unit
				var x := side * view.x.dot(delta)
				var half_width := (width + other.width) * .56 + 8.
				if x < -half_width or x > column + half_width: continue
				var y := view.y.dot(delta)
				var gap := (size + other.size) * .45 + 7.
				if absf(x) < half_width and absf(y - lift.x) < gap:
					lift.x = y + gap
				if absf(x - column) < half_width and absf(y - lift.y) < gap:
					lift.y = y + gap
			if before.is_equal_approx(lift) or lift.x == 0.: break
		if lift.y < lift.x:
			position += view.x * (side * column * unit)
		position += view.y * (minf(MAX_LIFT, minf(lift.x, lift.y)) * unit)

var game

func _init(app):
	game = app
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if DisplayServer.get_name() == "headless": return
	# Populate both glyph caches before the first contact.
	for point_size in SIZES:
		for symbol in "0123456789+−!":
			var glyph := FACE.get_glyph_index(point_size, symbol.unicode_at(0), 0)
			FACE.render_glyph(0, Vector2i(point_size, 0), glyph)
			FACE.render_glyph(0, Vector2i(point_size, OUTLINE), glyph)

func _process(_dt: float) -> void:
	visible = (game.live and game.pages.is_empty() or game.showing_defeat()) \
			and is_instance_valid(game.combat) and not game.combat.fx._labels.is_empty()
	if visible: queue_redraw()

func _draw() -> void:
	if not visible or not is_instance_valid(game.combat): return
	var camera: Camera3D = game.camera
	var canvas: Vector2 = game.texture.size
	var ratio := canvas / Vector2(game.viewport.size)
	var screen := Rect2(Vector2.ZERO, canvas)
	var top := 100. if game.run.d.get("locked", false) else 0.
	for hit: Hit in game.combat.fx._labels:
		if camera.is_position_behind(hit.position): continue
		var center := camera.unproject_position(hit.position) * ratio
		if not screen.has_point(center) and not screen.has_point(camera.unproject_position(hit.origin) * ratio):
			continue
		var age := hit.duration - hit.time
		var fade := smoothstep(0., .17, hit.time)
		var critical := hit.kind == Kind.CRITICAL
		var kick := .22 if critical else .11
		var zoom := 1. + kick * (1. - smoothstep(.018, .125, age))
		var half := Vector2(hit.width * .5, hit.size * .47) * zoom + Vector2(10, 7)
		center = center.clamp(half + Vector2.DOWN * top, canvas - half)
		var base := Vector2(-hit.width * .5, hit.size * .4).round()
		draw_set_transform(center.round(), 0., Vector2.ONE * zoom)
		draw_string_outline(FACE, base + Vector2.DOWN, hit.text, 0, -1, hit.size, OUTLINE, Color(INK, fade))
		if critical:
			draw_string(FACE, base + Vector2.DOWN * 2., hit.text, 0, -1, hit.size, Color(COPPER, fade))
		draw_string(FACE, base, hit.text, 0, -1, hit.size, Color(hit.tint, fade))
