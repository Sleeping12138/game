extends RefCounted
## Adapted from Taillight Games' scripts/water-manager.gd.
## MIT, Copyright (c) 2024 BlueHouseSkip. See THIRD_PARTY_NOTICES.md.
## Each world has its own clock and material. The two noise maps are immutable.
const MATERIAL := preload("res://assets/environment/water/water_material.tres")
const SWELL := preload("res://assets/environment/water/water_swell.tres")
const RIPPLE := preload("res://assets/environment/water/water_ripple.tres")
const SIZE := 64
static var _pixels: Array[PackedByteArray] = []
static var _maps: Array[ImageTexture] = []
var surface: ShaderMaterial
var sync_time := 0.
# Optional CPU sample from the installed water renderer. Both the buoy
# probes and the swimmer use this field without GPU readback.
var height_sampler := Callable()
var _scroll := 0.
var _scale := 0.
var _tile := 1.
var _maps_bound := false

func _init(phase: float):
	surface = MATERIAL.duplicate()
	surface.set_shader_parameter("phase", phase)
	tick(0.)

# World attaches the manager after construction. Defer both noise maps
# until a classic mesh or a legacy probe actually needs them.
func bind_classic_maps():
	if _maps_bound: return
	if _maps.is_empty():
		for noise in [SWELL, RIPPLE]:
			# Generate once, synchronously. No GPU readback or asynchronous
			# NoiseTexture2D initialization race on load or resume.
			var image: Image = noise.get_seamless_image(SIZE, SIZE, false, false, .5)
			image.convert(Image.FORMAT_R8)
			_pixels.append(image.get_data())
			_maps.append(ImageTexture.create_from_image(image))
	surface.set_shader_parameter("vertex_noise_big", _maps[0])
	surface.set_shader_parameter("vertex_noise_big2", _maps[1])
	_maps_bound = true

func tick(seconds: float):
	sync_time = seconds
	surface.set_shader_parameter("sync_time", seconds)
	if height_sampler.is_valid(): return
	_scale = clampf(surface.get_shader_parameter("height_scale"), 0., .1)
	_tile = maxf(surface.get_shader_parameter("v_noise_tile"), 1.)
	# Compute the wrapped shift once, including on a resumed multi-hour save.
	# Passing it to both sides avoids float precision loss in a large clock.
	_scroll = fposmod(seconds * float(surface.get_shader_parameter("wave_speed")), 1.)
	surface.set_shader_parameter("scroll", _scroll)

# Match textureLod(..., 0.) with repeat_enable and filter_linear. Sample
# around texel centres, wrapping all four neighbours across negative seams.
static func _sample(uv: Vector2, pixels: PackedByteArray) -> float:
	var p := uv * SIZE - Vector2(.5, .5)
	var ix := floori(p.x)
	var iy := floori(p.y)
	var x := posmod(ix, SIZE)
	var z := posmod(iy, SIZE) * SIZE
	var x1 := posmod(x + 1, SIZE)
	var z1 := posmod(iy + 1, SIZE) * SIZE
	return lerpf(lerpf(pixels[z+x], pixels[z+x1], p.x-ix),
			lerpf(pixels[z1+x], pixels[z1+x1], p.x-ix), p.y-iy) / 255.

func wave(xz: Vector2) -> float:
	if not _maps_bound: bind_classic_maps()
	var uv1 := xz / _tile + Vector2(_scroll, 0.)
	var uv2 := (xz + Vector2(.3, .476)) / _tile - Vector2(0., _scroll)
	return (1.5 * _sample(uv1, _pixels[0]) + .5 * _sample(uv2, _pixels[1]) - 1.) * _scale

func calc_water_height(at: Vector3, level: float) -> float:
	if height_sampler.is_valid(): return height_sampler.call(at, level)
	# The GPU displaces grid vertices, then interpolates two triangles per
	# square metre across diagonal (0,0)–(1,1). Match it between vertices too.
	var p := Vector2(at.x, at.z)
	var base := p.floor()
	var f := p - base
	var h := (1. - maxf(f.x, f.y)) * wave(base) + minf(f.x, f.y) * wave(base + Vector2.ONE)
	var side := Vector2.RIGHT if f.x > f.y else Vector2.DOWN
	return level + h + absf(f.x - f.y) * wave(base + side)
