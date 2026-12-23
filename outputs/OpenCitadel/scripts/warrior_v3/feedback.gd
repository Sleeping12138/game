extends Node3D
## Only the combat step advances these effects. Hit stop and panels thus freeze
## the blade, sparks and debris together. None of the samples enter the save.
const Quality = preload("res://scripts/environment/quality.gd")
const CORE := Color("fff3ad")
const GOLD := Color("ff9018")
const FLAME := Color("ff600a")
const MAX_SPARKS := [42, 100, 158]
const MAX_STONES := 28
const UP := Vector3.UP

var combat
var tier := Quality.HIGH
var ribbon := ImmediateMesh.new()
var dirt := MultiMesh.new()
var rng := RandomNumberGenerator.new()
var clock := 0.
var serial := -1
var previous := Vector3.ZERO
var prev_center := Vector3.ZERO
var prev_angle := 0.
var history: Array[Vector3] = []
var times: Array[float] = []
var anchor := Vector3.ZERO
var wheel := false
var life := .22
var stroke := .2
var tone := GOLD
var budget := 0.
var ring_timer := 0.
var last_flash := -1.
var flare_age := 1.
var grounded_cut := false
var flare_at := Vector3.ZERO
var flare_id := 0
const FLARE_LIFE := .082
var particles := []
var rings := []
var rubble := []

func setup(owner_combat) -> void:
	combat = owner_combat
	top_level = true
	global_transform = Transform3D.IDENTITY
	rng.seed = 619
	tier = Quality.read(combat.run.settings)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 2
	var strokes := MeshInstance3D.new()
	strokes.mesh = ribbon
	strokes.material_override = mat
	strokes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strokes)
	var stones := MultiMeshInstance3D.new()
	var clod := BoxMesh.new()
	clod.size = Vector3(.065,.079,.073)
	var soil := StandardMaterial3D.new()
	soil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soil.albedo_color = Color("966449")
	clod.material = soil
	dirt.transform_format = MultiMesh.TRANSFORM_3D
	dirt.mesh = clod
	dirt.instance_count = MAX_STONES
	dirt.visible_instance_count = 0
	stones.multimesh = dirt
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stones)

func cut() -> void:
	serial = -1
	history.clear()
	times.clear()
	particles.clear()
	flare_age=1.
	rubble.clear()
	rings.clear()
	budget = 0.
	ring_timer = 0.
	last_flash = -1.
	dirt.visible_instance_count = 0
	if ribbon.get_surface_count(): ribbon.clear_surfaces()

func update(dt:float, state:Dictionary, spec, points:PackedVector3Array, impact:bool) -> void:
	clock += dt
	var id := int(state.get("action",0))
	var charging := id==0 and bool(state.get("charging",false))
	if id or charging:
		tier = Quality.read(combat.run.settings)
		var at:Vector3 = combat.player.global_position
		var face:Vector3 = combat.player.face
		var ratio := clampf(state.get("ratio",0.),0.,1.)
		if points.size()>=4:
			if charging: _gather(at,face,points[2],ratio,dt)
			if id and spec:
				_sample(dt,state,spec,points,at,face)
		if impact and id in [4,5]:
			# The area check is centered on the feet. The debris kicks up
			# farther forward, where the weapon strikes the ground.
			var size := 1.5 if combat.d.ult>0. else 1.
			if id==5: rings.append([at,(1.32+.84*ratio)*size,0.])
			_dust(at+face*(.91 if id==5 else .77)*size)
	if not charging:
		budget = 0.
		ring_timer = 0.
	_render(dt)

func _sample(dt:float, state:Dictionary, spec, points:PackedVector3Array, at:Vector3, face:Vector3) -> void:
	var tip := points[2].lerp(points[3],.70)
	var angle := float(state.get("angle",0.))
	var center := at+UP*(1.35 if combat.d.ult>0. else .9)
	if serial!=state.serial:
		serial = state.serial
		history.clear()
		times.clear()
		wheel = state.action==6
		grounded_cut = state.action in [1,2]
		life = maxf(.05,state.get("period",.175))*1.125 if wheel else spec.life
		stroke = spec.width
		tone = spec.tint
		previous = tip
		prev_angle = angle
		prev_center = center
	anchor = center if wheel else Vector3.ZERO
	# Follow the over-the-head finish with light only. The sweep still ends at .56.
	var visual_end:float=.657 if state.action==4 else spec.active.y
	if state.phase>=spec.active.x and state.phase<=visual_end:
		if history.is_empty():
			history.append(previous-prev_center if wheel else previous)
			times.append(clock-dt)
		# A straight chord would cut through the hero at high angular speed.
		# Reconstruct up to one turn in the moving pivot frame. Ground cuts
		# and detached particles are always in world coordinates.
		var delta := angle-prev_angle
		var steps := clampi(ceili(absf(delta)/deg_to_rad(12.-2.*tier)),1,16) if wheel else 1
		var axis := UP.cross(face).normalized()
		var first := history.back() as Vector3
		var last := tip-anchor
		if state.action in [1,2,4] and tier>0:
			steps=clampi(ceili(first.distance_to(last)/.32),1,5)
		for j in range(1,steps+1):
			var k := float(j)/steps
			var point := last
			if wheel and j<steps and not axis.is_zero_approx():
				point = first.rotated(axis,delta*k).lerp(last.rotated(axis,delta*(k-1.)),k)
			elif not wheel and j<steps:
				point=center+(first-center).slerp(last-center,k)
			history.append(point)
			times.append(clock-dt*(1.-k))
		var dir := (tip-previous).normalized()
		for k in (tier+1)*2:
			var velocity := dir*rng.randf_range(.18,1.65)+_random_dir()*.78
			var p := tip.lerp(previous,rng.randf())+_random_dir()*.056
			if state.action==3:
				velocity = face*rng.randf_range(3.,6.)
				p += _random_dir()*.16-face*.38
			_spark(p,velocity,rng.randf_range(.105,.34),.018,CORE if k%2 else GOLD)
	elif wheel and state.phase<spec.active.x and state.phase>spec.active.x*.58:
		_spark(points[2],_random_dir()*.65,.16,.018,GOLD,1.)
	previous = tip
	prev_center = center
	prev_angle = angle

func _random_dir() -> Vector3:
	return Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()

func _spark(p:Vector3,v:Vector3,duration:float,width:float,color:Color,gravity:=6.) -> void:
	if particles.size()<MAX_SPARKS[tier]:
		particles.append([p,v,duration,duration,width,color,gravity])

func contact(world_point:Vector3,spec,id:=0,leading:=true) -> void:
	if id in [1,2,3,4]:
		var camera:=get_viewport().get_camera_3d()
		var eye:=camera.global_basis.z if camera else Vector3.BACK
		var face:Vector3=combat.player.face
		var lateral:=UP.cross(face)
		var stroke_dir:Vector3=[UP, lateral-UP*.72, -lateral-UP*.72, face, UP+face*.21][id]
		var surface:=world_point+eye*.54-face*(.24 if id==4 else .12)
		if leading:
			flare_age=0.
			flare_at=surface
			flare_id=id
		# Fan away from the contact in the direction in which the edge travels.
		for i in (8+4*tier if leading else 4):
			var d:Vector3=(stroke_dir.normalized()*(1. if i%4 else -.48)+_random_dir()*.92).normalized()
			var v:=d*rng.randf_range(2.8,6.4)*(1.28 if id==4 else 1.07)
			_spark(surface+d*.116,v,rng.randf_range(.105,.245),.018 if i%3 else .026,CORE if i%3 else GOLD,9.)
		return
	var power := 1.25 if spec and spec.effect=="slam" else 1.
	for i in 7+tier*4:
		_spark(world_point,_random_dir()*rng.randf_range(1.,4.)*power,rng.randf_range(.12,.28),.024,CORE)
	if tier==Quality.HIGH and clock-last_flash>.2:
		# Fast outer streaks, batched with the inner burst even on a crowd hit.
		last_flash = clock
		for i in 12:
			var dir := _random_dir()
			_spark(world_point+dir*.04,dir*rng.randf_range(4.5,7.5),rng.randf_range(.15,.30),.017,GOLD)

func _gather(at:Vector3,face:Vector3,dst:Vector3,r:float,dt:float) -> void:
	budget += dt*(22.+r*85.)*(.6+.2*tier)
	while budget>=1.:
		budget -= 1.
		var dir := _random_dir()
		_spark(dst+dir*(.5+r*.45),-dir*(1.65+r*1.5),.31,.022,GOLD,0.)
	ring_timer -= dt
	if ring_timer<=0.:
		ring_timer = .25-.08*r
		rings.append([at,.55+r*.33,0.])
	if tier>0:
		var right := UP.cross(face)
		for side in [-1,1]:
			var theta:float = clock*8.+side*PI*.5
			var radial := right*cos(theta)+UP*sin(theta)+face*.1*cos(theta*2.)
			var tangent := UP*cos(theta)-right*sin(theta)
			_spark(dst+radial*(.36+.17*r),tangent*2.6-radial*1.7,.21,.027,GOLD,0.)

func _dust(at:Vector3) -> void:
	for i in 5+3*tier:
		var v := _random_dir()
		v.y = absf(v.y)*2.+1.
		_spark(at+UP*.06,v,.18,.036,GOLD,10.)
		if rubble.size()<MAX_STONES:
			rubble.append([at+UP*.05,v*1.2,0.,at.y])

func _strip(a:Vector3,b:Vector3,x:Vector3,y:Vector3,col:Color) -> void:
	ribbon.surface_set_color(col)
	ribbon.surface_add_vertex(a-x)
	ribbon.surface_add_vertex(a+x)
	ribbon.surface_add_vertex(b-y)
	ribbon.surface_add_vertex(a+x)
	ribbon.surface_add_vertex(b+y)
	ribbon.surface_add_vertex(b-y)

func _trail(eye:Vector3) -> void:
	for i in range(1,history.size()):
		var a := anchor+history[i-1]
		var b := anchor+history[i]
		var left := (history[i]-history[maxi(0,i-2)]).cross(eye).normalized()
		var right := (history[mini(history.size()-1,i+1)]-history[i-1]).cross(eye).normalized()
		var exponent := .43 if wheel else 1.
		var fade := pow(clampf(1.-(clock-times[i])/life,0.,1.),exponent)
		var prev_fade := pow(clampf(1.-(clock-times[i-1])/life,0.,1.),exponent)
		if grounded_cut:
			var ramp:=smoothstep(0.,4.+tier,i)
			fade*=.15+.85*ramp
			prev_fade*=.15+.85*ramp
		var x := left*stroke*(.52+.48*prev_fade)
		var y := right*stroke*(.52+.48*fade)
		_strip(a,b,x,y,Color(FLAME,fade*.13))
		_strip(a,b,x*.32,y*.32,Color(GOLD,fade*.49))
		_strip(a,b,x*.10,y*.10,Color(CORE,fade))
		if tier>0:
			var flame := .5+.35*sin(times[i]*108.)+.13*sin(times[i]*345.)
			_strip(a+x*.46,b+y*.46,x*flame,y*flame,Color(FLAME,fade*.12))
			_strip(a-x*.44,b-y*.44,left*.015,right*.015,Color(tone,fade*absf(sin(times[i]*23.))))
		if tier==Quality.HIGH:
			_strip(a+x*.55,b+y*.55,left*.011,right*.011,Color(tone,fade*.58))

func _shock(r:Array) -> void:
	var age:float = r[2]
	var radius:float = r[1]*(1.-pow(1.-age,3.))
	var count := 24+tier*12
	var prev := Vector3.ZERO
	var rim := Vector3.ZERO
	for i in count+1:
		var theta := TAU*i/count
		var n := Vector3(sin(theta),0,cos(theta))
		var p:Vector3 = r[0]+n*radius
		var height:float = combat.world.ground(p)
		# Keep the ring near its origin's elevation at steps and ravines.
		p.y += clampf(height-p.y,-.22,.22)+.07
		if i: _strip(prev,p,rim,n*.044,Color(GOLD,1.-age))
		rim = n*.044
		prev = p

func _flare(eye:Vector3) -> void:
	var right:=UP.cross(eye).normalized()
	var up:=eye.cross(right)
	var angle:float=[0.,-.82,.82,.12,1.43][flare_id]
	var axis:=right*cos(angle)+up*sin(angle)
	var cross_axis:=eye.cross(axis)
	var strength:=1.-flare_age/FLARE_LIFE
	var length:float=[0.,.44,.50,.56,.77][flare_id]*(.4+.60*strength)
	for i in 4:
		var hit_axis:Vector3=[axis,-axis,cross_axis,-cross_axis][i]
		var width:=eye.cross(hit_axis)*strength*(.065 if i<2 else .035)
		var ray:=hit_axis*length*(1. if i==0 else .68 if i==1 else .46)
		_strip(flare_at,flare_at+ray,width*2.3,Vector3.ZERO,Color(FLAME,.37*strength))
		_strip(flare_at,flare_at+ray*.92,width,Vector3.ZERO,Color(GOLD,.95*strength))
		_strip(flare_at,flare_at+ray*.79,width*.53,Vector3.ZERO,Color(CORE,strength))

func _render(dt:float) -> void:
	while not times.is_empty() and clock-times[0]>life:
		history.pop_front()
		times.pop_front()
	for i in range(rubble.size()-1,-1,-1):
		var r:Array = rubble[i]
		r[2] += dt
		r[1].y -= 16.*dt
		r[0] += r[1]*dt
		if r[2]>.4 or r[0].y<r[3]: rubble.remove_at(i)
	if dirt.visible_instance_count!=rubble.size(): dirt.visible_instance_count = rubble.size()
	for i in rubble.size():
		var r:Array = rubble[i]
		dirt.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT,r[2]*15.),r[0]))
	if ribbon.get_surface_count(): ribbon.clear_surfaces()
	if history.size()<2 and particles.is_empty() and rings.is_empty() and flare_age>=FLARE_LIFE: return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_basis.z if camera else Vector3.BACK
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_trail(eye)
	if flare_age<FLARE_LIFE:
		_flare(eye)
		flare_age+=dt
	for i in range(particles.size()-1,-1,-1):
		var s:Array = particles[i]
		s[2] -= dt
		s[1].y -= s[6]*dt
		s[0] += s[1]*dt
		var alpha := clampf(s[2]/s[3],0.,1.)
		var end:Vector3 = s[0]-s[1]*.062
		var width:Vector3 = s[1].cross(eye).normalized()*s[4]*alpha
		_strip(s[0],end,width,Vector3.ZERO,Color(s[5],alpha))
		if s[2]<=0.: particles.remove_at(i)
	for i in range(rings.size()-1,-1,-1):
		var r:Array = rings[i]
		r[2] = minf(1.,r[2]+dt*2.62)
		_shock(r)
		if r[2]>=1.: rings.remove_at(i)
	ribbon.surface_end()
