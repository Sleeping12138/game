extends Node3D
## Development only. Uses the game's seeds, generator, meshes, static bodies,
## trail graph and shaders. Never writes game progress or changes a live map.
const Plan := preload("res://scripts/world/layout.gd")
const Settings := preload("res://scripts/world/terrain_settings.gd")
const LabField := preload("res://scripts/terrain_lab/field.gd")
const Overlay := preload("res://scripts/terrain_lab/overlays.gd")
const Instruments := preload("res://scripts/terrain_lab/instruments.gd")
@export_enum("平缓草原:1","森林丘陵:2","高山峡谷:3","综合自然地形:4") var preset_id:=4
@export_range(0,2147483646) var map_seed:=354
var hud:=Instruments.new()
var camera:=Camera3D.new()
var field: LabField
var overlay: Overlay
var focus:=Vector3.ZERO
var heading:=-45.
var tilt:=38.
var zoom:=32.
var seconds:=0.
var _stats_at:=0.
var generation_ms:=0.
var build_ms:=0.

func _ready():
	get_tree().auto_accept_quit=true
	get_viewport().msaa_3d=Viewport.MSAA_4X
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.far=800.
	camera.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("102032")
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_horizon_color=Color("b6d9df")
	sky.sky_top_color=Color("4678aa")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.ground_bottom_color=Color("6588a0")
	sky.sky_curve=.62
	sky.ground_curve=.65
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_light_color=Color("90adca")
	env.fog_depth_begin=25.
	env.fog_depth_end=148.
	env.fog_density=.47
	env.fog_depth_curve=1.20
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9cb5e8")
	env.ambient_light_energy=.64
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-46,143,0)
	sun.light_color=Color("fff0e4")
	sun.light_energy=1.13
	var fill:=DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees=Vector3(-22,-25,0)
	fill.light_color=Color("b9d4ef")
	fill.light_energy=.38
	add_child(hud)
	hud.attach(self)
	generate(preset_id,map_seed)

func generate(id:int, value:int):
	var settings=Settings.preset(id)
	settings.world_seed=value
	var plan:=Plan.new()
	var start:=Time.get_ticks_usec()
	var layout:=plan.generate(value,settings)
	generation_ms=(Time.get_ticks_usec()-start)/1000.
	if layout.is_empty():
		hud.message.text="生成失败"
		return
	if field:
		overlay.free()
		field.free()
	start=Time.get_ticks_usec()
	preset_id=id
	map_seed=value
	hud.preset.selected=id-1
	hud.number.text=str(value)
	field=LabField.new()
	add_child(field)
	field.assemble(layout,plan.objects)
	build_ms=(Time.get_ticks_usec()-start)/1000.
	overlay=Overlay.new()
	overlay.field=field
	add_child(overlay)
	for i in 3: overlay.show_layer(i,hud.layers[i].button_pressed)
	seconds=0.
	_stats_at=0.
	hud.refresh()
	overview()

func overview():
	var yaw:=52.
	var pitch:=43.
	# Project actual elevation samples to fit, including the outer jumping route.
	orbit(field.bounds.get_center(),yaw,pitch,220.)
	var left:=Vector2(INF,INF)
	var right:=-left
	for t in field.d.layout.tiles:
		var top:float=t.pos.y
		var base:=top
		if t.has("surface"):
			# Ignore halo samples. The generator uses a deep sentinel over voids.
			for z in 8:
				for x in 8:
					var sample:float=t.surface[(z+1)*10+x+1]
					top=maxf(top,sample)
					base=minf(base,sample)
		for dx in [-.5,.5]:
			for dz in [-.5,.5]:
				for y in [minf(-10.,base),top+4.]:
					var p:=Vector3(t.pos.x+t.size.x*dx,y,t.pos.z+t.size.y*dz)
					var v:=Vector2(p.dot(camera.basis.x),p.dot(camera.basis.y))
					left=left.min(v)
					right=right.max(v)
	var mid:=(left+right)*.5
	var center:=focus+camera.basis.x*(mid.x-focus.dot(camera.basis.x))+camera.basis.y*(mid.y-focus.dot(camera.basis.y))
	var span:=right-left
	var ratio:=get_viewport().get_visible_rect().size.aspect()
	orbit(center,yaw,pitch,maxf(span.x/ratio,span.y)*1.06*(1.4 if hud.visible else 1.))

func origin():
	orbit(field.d.layout.spawn+Vector3.UP*.66,-45.,38.,20.)

func summit():
	orbit(field.high_point,-45.,29.,45.)

func lowest():
	orbit(field.low_point,-45.,41.,20.)

func orbit(at:Vector3,yaw:float,pitch:float,span:float):
	var theta:=deg_to_rad(yaw)
	var altitude:=deg_to_rad(clampf(pitch,5.,89.9))
	var back:=Vector3(cos(theta)*cos(altitude),sin(altitude),sin(theta)*cos(altitude))
	heading=yaw
	tilt=rad_to_deg(altitude)
	focus=at
	zoom=clampf(span,4.,640.)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=zoom
	camera.position=focus+back*370.
	camera.look_at(focus)
	camera.environment.fog_enabled=false
	camera.environment.background_mode=Environment.BG_COLOR

func fly(eye:Vector3, at:Vector3, fov:=55.):
	var forward:=at.direction_to(eye)
	heading=rad_to_deg(atan2(forward.z,forward.x))
	tilt=rad_to_deg(asin(forward.y))
	focus=at
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=clampf(fov,24.,85.)
	camera.position=eye
	camera.look_at(at)
	camera.environment.background_mode=Environment.BG_SKY
	camera.environment.fog_enabled=true

func switch_view():
	if camera.projection==Camera3D.PROJECTION_ORTHOGONAL:
		# Keep the scale at the crosshair unchanged when entering free flight.
		fly(focus+camera.basis.z*(zoom*.5/tan(deg_to_rad(27.5))),focus)
	else:
		var span:=2.*camera.position.distance_to(focus)*tan(deg_to_rad(camera.fov*.5))
		orbit(focus,heading,tilt,span)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if hud.number.has_focus():
			if event.keycode==KEY_ESCAPE: hud.number.release_focus()
			return
		if hud.preset.get_popup().visible: return
		match event.keycode:
			KEY_B: overview()
			KEY_F: origin()
			KEY_M: summit()
			KEY_L: lowest()
			KEY_R: hud._request()
			KEY_V: switch_view()
			KEY_H: hud.visible=not hud.visible
			KEY_C, KEY_P, KEY_N:
				var button:=hud.layers[[KEY_C,KEY_P,KEY_N].find(event.keycode)]
				button.button_pressed=not button.button_pressed
			KEY_ESCAPE: get_tree().quit()

func _unhandled_input(event):
	var flying:=camera.projection==Camera3D.PROJECTION_PERSPECTIVE
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		if flying:
			var a:=deg_to_rad(heading+event.relative.x*.21)
			var b:=deg_to_rad(clampf(tilt+event.relative.y*.21,-89.,89.))
			var back:=Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
			fly(camera.position,camera.position-back*camera.position.distance_to(focus),camera.fov)
		else:
			orbit(focus,heading-event.relative.x*.26,tilt-event.relative.y*.26,zoom)
	if event is InputEventMouseButton and event.pressed:
		if not event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
		var factor:=.87 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./.87
		if flying: camera.fov=clampf(camera.fov*factor,24.,85.)
		else: orbit(focus,heading,tilt,zoom*factor)

func _process(dt:float):
	if not field: return
	seconds+=dt
	if not hud.number.has_focus() and not hud.preset.get_popup().visible:
		var dx:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var dz:=float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
		var dy:=float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
		var delta:=camera.basis.x*dx+Vector3.UP.cross(camera.basis.x)*dz+Vector3.UP*dy
		if delta.length_squared()>0.:
			var speed:=12. if camera.projection==Camera3D.PROJECTION_PERSPECTIVE else clampf(zoom*.68,7.,120.)
			var jump:=delta.normalized()*speed*dt
			if Input.is_key_pressed(KEY_SHIFT): jump*=3.
			focus+=jump
			camera.position+=jump
	# Keep the inspection frustum clear of hero-only cutouts and footprints.
	field._landscape.tick(seconds, focus+Vector3.UP*5.)
	if seconds>=_stats_at:
		hud.refresh()
		_stats_at=seconds+.35
