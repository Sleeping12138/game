extends Node
## Visual, fixed-step virtual pipes over one moving 16 m square. Adapted from
## sim.gd, Copyright (c) 2026 MadManBroz, MIT (third_party/LICENSE).
## No feedback into the game world. Only tests read the GPU results back.
const FLUX := preload("res://systems/water/shaders/sim_flux.gdshader")
const DEPTH := preload("res://systems/water/shaders/sim_depth.gdshader")
const SPAN := 16.0
const SHIFT := 4.0
const SAMPLES := 32
const MAX_HITS := 4
const SUB := 2

var origin := Vector2.ZERO
var ticks := 0
var _period: float
var _acc := 0.0
var _passes: Array[SubViewport] = []
var _materials: Array[ShaderMaterial] = []
var _bed := Image.create(SAMPLES, SAMPLES, false, Image.FORMAT_RGF)
var _stream := Image.create(SAMPLES, SAMPLES, false, Image.FORMAT_RGBAF)
var _bed_tex: ImageTexture
var _stream_tex: ImageTexture
var _hits := PackedVector4Array()
var _count := 0

## Allocate only on creation or quality changes. Each pass consumes the
## preceding pass in scene tree order, as in sim.gd's setup/_wire.
func setup(resolution: int, hz: float) -> void:
	for viewport in _passes:
		viewport.free()
	_passes.clear()
	_materials.clear()
	_bed_tex = ImageTexture.create_from_image(_bed)
	_stream_tex = ImageTexture.create_from_image(_stream)
	_hits.resize(MAX_HITS)
	_period = 1.0 / clampf(hz, 10., 60.)
	# Shifts must move by whole texels, even at custom resolutions.
	var n := clampi(snappedi(resolution, 4), 32, 128)
	for i in SUB:
		_add_pass(FLUX, n)
		_add_pass(DEPTH, n)
	for i in _materials.size():
		var source := i - i % 2 - 2
		var m := _materials[i]
		m.set_shader_parameter("D", _passes[source + 1].get_texture())
		m.set_shader_parameter("F", _passes[i - 1 if i % 2 else source].get_texture())
	reset()

func _add_pass(shader: Shader, n: int) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(n, n)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var rect := ColorRect.new()
	rect.size = Vector2(n, n)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("bed", _bed_tex)
	if shader == DEPTH:
		m.set_shader_parameter("stream", _stream_tex)
	m.set_shader_parameter("L", SPAN / n)
	m.set_shader_parameter("dt", _period / SUB)
	rect.material = m
	vp.add_child(rect)
	add_child(vp)
	_passes.append(vp)
	_materials.append(m)

func reset() -> void:
	ticks = 0
	_count = 0
	_acc = 0.

## R,G = high and low parts of signed disturbance, B = foam.
## The texture and origin are valid from the first update's frame_post_draw.
func depth_texture() -> Texture2D:
	return _passes[-1].get_texture()

func impulse(world_xz: Vector2, radius: float, strength: float) -> void:
	if _count >= MAX_HITS or strength <= 0. or radius <= 0.:
		return
	_hits[_count] = Vector4(world_xz.x, world_xz.y, radius, minf(1., strength))
	_count += 1

## sample(xz) returns Vector4(depth in metres, current x, current z,
## impact source 0..1). level(xz) optionally separates adjacent pools.
## Fields are sampled only when this window crosses a 4 m threshold.
func _upload(sample: Callable, level: Callable) -> void:
	for z in SAMPLES:
		for x in SAMPLES:
			var point := origin + (Vector2(x, z) + Vector2.ONE * .5) * (SPAN / SAMPLES)
			var v: Vector4 = sample.call(point)
			var y := 0.
			if v.x > 0. and level.is_valid():
				y = level.call(point)
			_bed.set_pixel(x, z, Color(maxf(v.x, 0.), y, 0.))
			_stream.set_pixel(x, z, Color(v.y, v.z, v.w))
	_bed_tex.update(_bed)
	_stream_tex.update(_stream)
	for i in SUB:
		_materials[2 * i + 1].set_shader_parameter("origin", origin)

func update(delta: float, focus: Vector2, sample: Callable, level: Callable = Callable()) -> void:
	_acc += delta
	if ticks and _acc < _period:
		return
	# Bound cost under load. Never increase the numerical time step.
	_acc = fmod(_acc, _period) if ticks else 0.
	var offset := Vector2.ZERO
	var centre := origin + Vector2.ONE * (SPAN * .5)
	var distance := (focus - centre).abs()
	if ticks == 0 or maxf(distance.x, distance.y) > 3.:
		var previous := origin
		origin = focus.snapped(Vector2.ONE * SHIFT) - Vector2.ONE * (SPAN * .5)
		_upload(sample, level)
		# Sample the previous tick at the same world coordinates. Pixels in
		# the new strip, or the whole field on reset, start at rest.
		offset = (origin - previous) / SPAN if ticks else Vector2.ONE * 2.
	_materials[0].set_shader_parameter("offset_uv", offset)
	_materials[1].set_shader_parameter("offset_uv", offset)
	_materials[1].set_shader_parameter("hit_count", _count)
	if _count:
		_materials[1].set_shader_parameter("hits", _hits)
	_count = 0
	for i in SUB:
		_materials[2 * i + 1].set_shader_parameter("clock", (ticks + float(i) / SUB) * _period)
	for vp in _passes:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	ticks += 1
