extends SubViewport
## Shared planar mirror adapted from main.gd, MIT, Copyright (c) 2026
## MadManBroz. The water, lakebed, grass and shadows never enter this pass.
const Geometry = preload("res://systems/water/water_geometry.gd")
const BANK_LAYER := 20
var _source: Camera3D
var _mirror := Camera3D.new()
var _surface: ShaderMaterial
var _elapsed := 1.
var _original_mask: bool
var _stone := StandardMaterial3D.new()

func setup(camera: Camera3D, surface: ShaderMaterial, tiles: Array, offset: float):
	_source = camera
	_surface = surface
	_original_mask = camera.get_cull_mask_value(BANK_LAYER)
	camera.set_cull_mask_value(BANK_LAYER,false)
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.projection = camera.projection
	_mirror.near = camera.near
	_mirror.far = camera.far
	_mirror.cull_mask = 1 | (1 << (BANK_LAYER-1))
	_mirror.environment = camera.environment.duplicate() if camera.environment else Environment.new()
	_mirror.environment.background_mode = Environment.BG_CLEAR_COLOR
	_mirror.environment.fog_enabled = false
	add_child(_mirror)
	_mirror.current = true
	_surface.set_shader_parameter("refl_tex",get_texture())
	_stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stone.albedo_color = Color("3a4944")
	if not tiles.is_empty(): add_banks(self,tiles,offset,Vector3.ZERO)

func _exit_tree():
	if is_instance_valid(_source): _source.set_cull_mask_value(BANK_LAYER,_original_mask)

# A lakebed seen from below would hide the real scene. Reflect just the
# exposed cuts of the actual banks, merged as one opaque silhouette.
func add_banks(parent: Node, tiles: Array, offset: float, origin: Vector3):
	var points := PackedVector3Array()
	for t in tiles:
		if not t.has("surface"): continue
		for z in 8:
			for x in 8:
				var i := (z+1)*10+x+1
				if t.depth[i] <= 0.: continue
				var y := Geometry.level_at(t,i,offset)
				for side in 4:
					var n: int = i+Geometry.STEPS[side]
					var top: float = t.surface[n]
					if top <= y: continue
					var base := Vector3(t.pos.x+x-4,y,t.pos.z+z-4)-origin
					var u: Vector2 = Geometry.START[side]
					var v: Vector2 = Geometry.START[(side+1)%4]
					var a := base+Vector3(u.x,0.,u.y)
					var b := base+Vector3(v.x,0.,v.y)
					var up := Vector3.UP*(top-y)
					points.append_array([a,b,b+up,a,b+up,a+up])
	if points.is_empty(): return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var bank := MeshInstance3D.new()
	bank.mesh = mesh
	bank.layers = 1 << (BANK_LAYER-1)
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.material_override = _stone
	bank.name = "MirrorBank"
	parent.add_child(bank)

func refresh(dt: float, width: int, hz: float, h: float):
	_elapsed += dt
	var period := 1./hz
	var extent := _source.get_viewport().get_visible_rect().size
	if extent.x < 1.: return
	var target := Vector2i(width,maxi(2,roundi(width*extent.y/extent.x)))
	if _elapsed < period and size == target: return
	_elapsed = fmod(_elapsed,period)
	if size != target: size = target
	var p := _source.global_position
	_mirror.global_position = Vector3(p.x,2.*h-p.y,p.z)
	_mirror.global_rotation = Vector3(-_source.global_rotation.x,_source.global_rotation.y,0.)
	_mirror.projection = _source.projection
	_mirror.fov = _source.fov
	_mirror.size = _source.size
	_mirror.keep_aspect = _source.keep_aspect
	var view := Projection(_mirror.global_transform.affine_inverse())
	_surface.set_shader_parameter("refl_mat",_mirror.get_camera_projection()*view)
	render_target_update_mode = SubViewport.UPDATE_ONCE
