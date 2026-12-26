extends Node
const Hero = preload("res://scripts/knight.gd")
const Controls = preload("res://scripts/controls.gd")
const World = preload("res://scripts/world/world.gd")
const ALPINE_DISTANCE := 60.
const FOREST_YAW := deg_to_rad(-19.)
const FOREST_PITCH := 26.
const FOREST_SPAN := 15.9
const BASIN_DISTANCE := 28.72
const FOLLOW_DISTANCE := sqrt(512.)/cos(deg_to_rad(38.))
var _fury_dim:=0.
var _sun := DirectionalLight3D.new()
var pad=Controls.new()
var budget=preload("res://scripts/frame_budget.gd").new()
var viewport=SubViewport.new()
var camera=Camera3D.new()
var player
var world
var aim=Vector3.ZERO
var shake=0.0
var arena=Node3D.new()
var texture=TextureRect.new()
var offset:=Vector3.ZERO
var terrain_zoom:=true
var _forest_view:=false
var _forest_tier:=World.Quality.HIGH
var _yaw:=0.
var _tilt:=0.
var _zoom:=1.
var _pitch:=38.
var _clearance:=32.
var _footing:=0.
var ui_font=preload("res://assets/font/Vigil.ttf")

func _ready():
	pad.bind({})
	get_viewport().disable_3d=true
	add_child(viewport)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(texture)
	texture.texture=viewport.get_texture()
	texture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	texture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(resize)
	resize()
	viewport.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=14
	camera.far=340
	camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment=env
	viewport.add_child(_sun)
	_sun.rotation_degrees=Vector3(-55,138,0)
	viewport.add_child(arena)
	reset_stage()

# Keep the title and non-forest rooms independent of the last adventure.
func _reset_light():
	_fury_dim=0.
	var env: Environment = camera.environment
	env.background_color = Color("0e1324")
	env.ambient_light_color = Color("9cb5e8")
	env.ambient_light_energy = .57
	env.fog_enabled = false
	_sun.light_color = Color("fff0e4")
	_sun.light_energy = 1.06
	_sun.shadow_enabled = false

func _floor_shadows(tier:int)->bool:
	_sun.shadow_opacity=.62
	return tier==World.Quality.HIGH and not pad.mobile

func _forest_quality(tier: int):
	var alpine: bool = not world.relief.is_empty()
	_forest_tier=tier
	if alpine and not _forest_view:
		_forest_view=true
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		reset_camera()
	_forest_light(ALPINE_DISTANCE if alpine else FOLLOW_DISTANCE, tier == World.Quality.HIGH)
	if world.is_ember():
		var env: Environment = camera.environment
		env.background_color=Color("181323")
		env.ambient_light_color=Color("b9b4e2")
		env.ambient_light_energy=.43
		env.fog_light_color=Color("281d35")
		env.fog_depth_begin=ALPINE_DISTANCE+6.
		env.fog_depth_end=ALPINE_DISTANCE+28.
		env.fog_density=.88
		_sun.light_color=Color("ffcc8a")
		_sun.light_energy=.62
		_sun.shadow_enabled=_floor_shadows(tier)
		player.lamp.light_color=Color("ffbe72")
		player.lamp.omni_range=3.7
		player.lamp.light_energy=1.6
	elif world.is_crimson():
		var env: Environment = camera.environment
		env.background_color=Color("0e0816")
		env.ambient_light_color=Color("c0aada")
		env.ambient_light_energy=.45
		env.fog_light_color=Color("531938")
		env.fog_depth_begin=ALPINE_DISTANCE+3.5
		env.fog_depth_end=ALPINE_DISTANCE+23.
		env.fog_density=.90
		_sun.light_color=Color("ffaca1")
		_sun.light_energy=.65
		_sun.shadow_enabled=_floor_shadows(tier)
		player.lamp.light_color=Color("ffba8c")
		player.lamp.omni_range=4.1
		player.lamp.light_energy=1.94
	elif world.is_azure():
		var env: Environment = camera.environment
		env.background_color=Color("020916")
		env.ambient_light_color=Color("92c8ff")
		env.ambient_light_energy=.32
		env.fog_light_color=Color("071e39")
		env.fog_depth_begin=ALPINE_DISTANCE+4.
		env.fog_depth_end=ALPINE_DISTANCE+30.
		env.fog_density=.97
		_sun.light_color=Color("9fdaff")
		_sun.light_energy=.38
		_sun.shadow_enabled=_floor_shadows(tier)
		player.lamp.light_color=Color("ffe6a9")
		player.lamp.omni_range=3.8
		player.lamp.light_energy=1.85
	elif alpine:
		var forest:Environment=camera.environment
		forest.ambient_light_color=Color("769dc9")
		forest.ambient_light_energy=.19
		forest.fog_light_color=Color("134461")
		forest.fog_depth_begin=ALPINE_DISTANCE+.59
		forest.fog_depth_end=ALPINE_DISTANCE+22.91
		forest.fog_density=.904
		_sun.light_color=Color("a4e3ff")
		_sun.light_energy=.426
		_sun.shadow_opacity=.82
	resize()

# 月色林地 · Fog and shadow limits are camera-relative. Match the basin's distances
# from the subject even when looking across the mountain terrain.
func _forest_light(distance: float, shadows: bool):
	var shift := distance - BASIN_DISTANCE
	_sun.light_color = Color("a8d4fa")
	_sun.light_energy = .387
	_sun.directional_shadow_max_distance = 48. + shift
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.shadow_opacity = .72
	_sun.shadow_enabled = shadows
	var env: Environment = camera.environment
	env.background_color = Color("3c576d")
	env.ambient_light_color = Color("819adb")
	env.ambient_light_energy = .218
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("365670")
	env.fog_depth_end = 51. + shift
	env.fog_depth_begin = 29. + shift
	env.fog_density = .42
	if _forest_view:
		env.fog_light_color=Color("4a748a")
		env.fog_depth_begin=distance+2.6
		env.fog_depth_end=distance+32.
		env.fog_density=.78

func resize():
	var size=get_viewport().get_visible_rect().size
	var h=budget.height() if pad.mobile else 360
	# Only the desktop forest uses a larger 3D buffer. Mobile keeps its adaptive
	# frame budget, and UI input remains in the original canvas coordinates.
	var desktop_forest:bool=_forest_view and not pad.mobile
	if desktop_forest:
		h=clampi(get_window().size.y,1,[360,540,1080][_forest_tier])
	viewport.msaa_3d=Viewport.MSAA_2X if desktop_forest and _forest_tier==World.Quality.HIGH else Viewport.MSAA_DISABLED
	if size.y>0: viewport.size=Vector2i(roundi(h*size.x/size.y),h)
	if viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED: draw_once()

func draw_once():
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if viewport.render_target_update_mode==SubViewport.UPDATE_ONCE:
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func adjust_resolution(ms:float,active:bool):
	if budget.observe(ms if active else 0.): resize()

func reset_stage():
	for n in arena.get_children(): n.free()
	_reset_light()
	if _forest_view:
		_forest_view=false
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		resize()
	world=World.new()
	world.forest_quality_changed.connect(_forest_quality)
	arena.add_child(world)
	player=Hero.new()
	arena.add_child(player)
	aim=Vector3.ZERO
	reset_camera()
	follow(1,true)

func reset_camera():
	_yaw=FOREST_YAW if _forest_view and not world.is_crimson() and not world.is_ember() else 0.
	_tilt=0.
	pad.view_axes=Basis(Vector3.UP,_yaw)*Controls.DEFAULT_VIEW
	set_zoom(1.)

func orbit_camera(delta:Vector2):
	_yaw=wrapf(_yaw+deg_to_rad(delta.x*.25),-PI,PI)
	_tilt=clampf(_tilt-delta.y*.18,-6.,72.-_pitch)
	pad.view_axes=Basis(Vector3.UP,_yaw)*Controls.DEFAULT_VIEW

func set_zoom(factor:float):
	# Keep the original, terrain-dependent field of view as the widest view.
	var next:=clampf(factor,.55,1.)
	camera.size*=next/_zoom
	_zoom=next
	_sync_lens()

func _sync_lens():
	# The projected height at the player stays in world metres. UI, shake
	# and zoom all continue to use camera.size as the effective span.
	if _forest_view:
		camera.fov=rad_to_deg(2.*atan(camera.size*.5/ALPINE_DISTANCE))

# Use the same horizontal axes for movement, foreground probes and the camera.
func follow(dt:float,snap=false):
	if world and world.is_ember() and player.lamp.light_energy<3.:
		# Preserve the hero's normal hurt/ultimate flashes.
		var glow:float=world.ember_warmth(player.position)
		player.lamp.light_color=Color("f6dfd0").lerp(Color("ff9a43"),glow)
		player.lamp.light_energy=1.63+glow*(.84+.09*sin(world.d.elapsed*4.))
	if world and world.d.get("nightmare",false):
		var final_phase:bool=world.d.locked and world.d.enemies.get("morgas",{}).get("phase",0)==4
		if final_phase or _fury_dim>0.:
			var goal:=1. if final_phase else 0.
			_fury_dim=goal if snap else move_toward(_fury_dim,goal,dt*.65)
			_sun.light_energy=lerpf(.387,.225,_fury_dim)
			camera.environment.ambient_light_energy=lerpf(.218,.14,_fury_dim)
	var p:Vector3=player.position
	# Follow the same step height as the mesh, without inheriting gait or roll.
	p.y+=player.body.position.y
	var target:=p+Vector3.UP*.66
	var alpine:bool=world and not world.relief.is_empty()
	var cavern:bool=alpine and world.is_terraced()
	if cavern and player.in_water(): p.y=maxf(p.y,-.60)
	if snap: _footing=p.y
	var back:Vector3=pad.view_axes.z
	var pitch:=38.
	var clearance:=32.
	var blend:=1. if snap else 1.-exp(-dt*3.6)
	if alpine:
		if player.is_on_floor() or player.step_motion.supported: _footing=p.y
		target.y=clampf(lerpf(_footing,p.y,.32),p.y-.86,p.y+.48)+.77
		var lift:=smoothstep(1.,34.,target.y)
		var base_pitch:=34. if world.is_ember() else (32. if world.is_crimson() else FOREST_PITCH)
		pitch=lerpf(base_pitch,42.,lift)
		clearance=22.
		target.y+=.62
		for metres in [2.,3.5,6.,9.,13.,18.,21.,24.,27.,30.,34.,38.]:
			var probe:Vector3=p+back*metres
			var y:float=world.ground(probe)
			# A ridge beside the centre ray can sweep across the hero mid-turn.
			if metres>=9.:
				var side:Vector3=pad.view_axes.x*3.
				y=maxf(y,maxf(world.ground(probe-side),world.ground(probe+side)))
			# The cutaway rock above the cave walkways must not push the
			# camera into a top-down view when the player faces a wall.
			if cavern and y>=6.:
				y=minf(y,1.65+target.y)
			if y>target.y:
				var margin:=clampf(metres*.14,.36,2.1)
				clearance=maxf(clearance,minf(69.,rad_to_deg(atan2(y-target.y+margin,metres))))
		if not cavern:
			# The forest lens sits 60 m from its target. On a low pitch a
			# distant ridge can intersect the last 18 m of the view ray.
			# Stop lifting once the camera is in front of that ridge.
			for metres in range(40,57,2):
				var edge:=rad_to_deg(acos((metres-1.5)/ALPINE_DISTANCE))
				if clearance>=edge:break
				var summit:float=world.ground(p+back*metres)
				if summit>target.y:
					clearance=maxf(clearance,minf(edge,rad_to_deg(atan2(summit-target.y+2.1,metres))))
		var span:float=((17.2 if world.is_crimson() or world.is_ember() else FOREST_SPAN)+lift*2.5)*_zoom
		if world.is_ember():
			var heart:Vector3=world.d.layout.boss
			var gap:float=Vector2(p.x-heart.x,p.z-heart.z).length()
			var weight:=1.-smoothstep(9.,24.,gap)
			if world.d.locked:
				# Centre the seal between the health bar and the player's skill bar.
				target=target.lerp(heart+Vector3.UP*1.31,.86)
				pitch=maxf(39.,pitch)
				span=maxf(span,22.15*_zoom)
			elif weight>0.:
				target=target.lerp(heart+Controls.FORWARD*3.4+Vector3.UP*4.91,.78*weight)
				span+=9.25*weight*_zoom
			else:
				var overlook:=0.
				var at:=Vector2(p.x,p.z)
				for place in ["forge","master","cache_a","shop","altar","cache_c","quay","depot","shaft"]:
					var site=world.d.layout.districts[place]
					overlook=maxf(overlook,1.-smoothstep(5.,13.,at.distance_to(site)))
				target+=Vector3.UP*overlook*1.69
				span+=3.28*overlook*_zoom
		if world.d.get("locked",false) and world.d.layout.get("abyss",false):
			# Keep both the heart and the player's escape route below the boss bar.
			# Respect camera orbit. Only the field of view and focal point ease out.
			var heart:Vector3=world.d.layout.boss
			var gap:=Vector2(target.x-heart.x,target.z-heart.z).length()
			target=target.lerp(heart+Vector3.UP*2.62,.46)
			span=maxf(span,13.75+gap*.47)
		if world.is_crimson() and world.d.choices.has("court_room"):
			span=8.6*_zoom
			pitch=37.
			clearance=26.
			target=target.lerp(world.CrimsonPaint.Secrets.ROOMS[world.d.choices.court_room][1]+Vector3.UP*1.03,.52)
		if terrain_zoom:camera.size=lerpf(camera.size,span,blend)
		_sync_lens()
	# Apply the drag immediately, but ease automatic changes in terrain height.
	_pitch=lerpf(_pitch,pitch,blend)
	_clearance=lerpf(_clearance,clearance,1. if snap else 1.-exp(-dt*10.))
	var angle:=deg_to_rad(clampf(_pitch+_tilt,_clearance,72.))
	var distance:=ALPINE_DISTANCE if alpine else FOLLOW_DISTANCE
	offset=(back*cos(angle)+Vector3.UP*sin(angle))*distance
	if alpine: world.update_horizon(p,offset)
	if snap:aim=target
	else:
		var height:float=aim.y
		aim=aim.lerp(target,1-exp(-12*dt))
		if alpine:
			var speed:=5.5+minf(9.,absf(target.y-height)*3.)
			aim.y=lerpf(height,target.y,1.-exp(-speed*dt))
	shake=maxf(0,shake-1.6*dt)
	camera.position=aim+offset+Vector3(randf_range(-shake,shake),randf_range(-shake,shake),0)
	camera.look_at(camera.position-offset)
