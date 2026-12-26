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
var court_tip := ""
var tone := GOLD
var last_flash := -1.
var flare_age := 1.
var grounded_cut := false
const Contact=preload("contact_stroke.gd")
const FLARE_LIFE := .098
var flares:=[]
var particles := []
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
	flares.clear()
	rubble.clear()
	last_flash = -1.
	dirt.visible_instance_count = 0
	if ribbon.get_surface_count(): ribbon.clear_surfaces()

func update(dt:float, state:Dictionary, spec, points:PackedVector3Array, impact:bool) -> void:
	clock += dt
	var id := int(state.get("action",0))
	# The long blade, tremors and charge particles share the skill FX clock.
	if id and id!=5 and spec:
		tier=Quality.read(combat.run.settings)
		var at:Vector3=combat.player.global_position
		var face:Vector3=combat.player.face
		if points.size()>=4:_sample(dt,state,spec,points,at,face)
		if impact and id==4:_dust(at+face*1.46*(1.5 if combat.d.ult>0. else 1.))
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
		court_tip = combat.d.gear.get("weapon",{}).get("id","")
		tone = spec.tint
		previous = tip
		prev_angle = angle
		prev_center = center
	anchor = center if wheel else Vector3.ZERO
	# Keep the final descending stroke visible through its follow-through.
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

func deflect(at:Vector3) -> void:
	var camera:=get_viewport().get_camera_3d()
	var surface:=at+(camera.global_basis.z if camera else Vector3.BACK)*.52
	for i in 5:
		var direction:Vector3=(_random_dir()+UP*.6-combat.player.face*.9).normalized()
		_spark(surface+direction*.14,direction*4.4,.112,.026,Color("9dd9ff"),10.)

# Two crossing highlights at one world-space anchor. The cool half remains
# recognizable at low quality without additional lights or emitters.
func clash(at:Vector3) -> void:
	tier=Quality.read(combat.run.settings)
	var face:Vector3=combat.player.face
	flares.append([at,face,1,.92,0.,false,Color("8bdeff")])
	flares.append([at,face,2,.74,0.,false,Color("ffc36b")])
	var camera:=get_viewport().get_camera_3d()
	var view:=camera.global_basis if camera else Basis.IDENTITY
	var center:=at+view.z*.56
	var count:=10+4*tier
	for i in count:
		var angle:=TAU*(i+rng.randf_range(-.28,.28))/count
		var dir:Vector3=(view.x*cos(angle)+view.y*sin(angle)+UP*.22).normalized()
		var tint:=Color("a4e5ff") if i%3==0 else (GOLD if i%2==0 else CORE)
		_spark(center+dir*.18,dir*rng.randf_range(4.6,8.1),rng.randf_range(.12,.25),.031,tint,13.)

func contact(world_point:Vector3,spec,id:=0,leading:=true) -> void:
	if id>0:
		# Small parallel cuts on secondary bodies, with a single full accent.
		# Store the world point, not the screen position, through an orbit.
		var face:Vector3=combat.player.face
		if leading:
			flare_age=0.
			tier=Quality.read(combat.run.settings)
		var reach:float=[0.,.78,.84,.83,1.02,.96,.73][id]
		if flares.size()<[3,5,8][tier]:
			flares.append([world_point,face,id,reach*(1. if leading else .68),0.,leading,spec.tint])
		var camera:=get_viewport().get_camera_3d()
		var view:=camera.global_basis if camera else Basis.IDENTITY
		var xy:=Contact.Response.axis(view,face,id)
		var direction:=view.x*xy.x+view.y*xy.y
		var surface:=world_point+view.z*.53
		for i in (6+3*tier if leading else 3):
			var d:Vector3=(direction*(1. if i%4 else -.72)+_random_dir()*.84).normalized()
			var v:=d*rng.randf_range(4.1,8.6)*reach
			_spark(surface+d*.19,v,rng.randf_range(.085,.19),.023 if i%3 else .035,CORE if i%3 else GOLD,9.)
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
		var exponent := .43 if wheel else .79
		var fade := pow(clampf(1.-(clock-times[i])/life,0.,1.),exponent)
		var prev_fade := pow(clampf(1.-(clock-times[i-1])/life,0.,1.),exponent)
		if grounded_cut:
			# Time, rather than number of samples, controls the leading taper.
			fade*=.31+.69*smoothstep(0.,.038,times[i]-times[0])
			prev_fade*=.31+.69*smoothstep(0.,.038,times[i-1]-times[0])
		var x := left*stroke*(.52+.48*prev_fade)
		var y := right*stroke*(.52+.48*fade)
		# Reuse the authored sweep and fade for all three relics. Capture the
		# current tip at swing start so a weapon swap never recolours an old arc.
		match court_tip:
			"river_trident":
				_strip(a,b,x*.65,y*.65,Color("008b9f",fade*.23))
				for offset in [-.52,0.,.52]:
					_strip(a+x*offset,b+y*offset,x*.061,y*.061,Color("92fff5",fade*.84))
				continue
			"fate_brush":
				var nib:=.34+.18*sin(times[i]*127.)
				_strip(a,b,x*nib,y*nib,Color("fa1634",fade*.63))
				_strip(a-x*.16,b-y*.16,x*.065,y*.065,Color("ffb06f",fade*.95))
				if i%3==0:_strip(a+x*.56,b+y*.56,x*.13,Vector3.ZERO,Color("ff4244",fade))
				continue
			"moon_blade":
				_strip(a,b,x*.9,y*.9,Color("d31749",fade*.27))
				_strip(a,b,x*.32,y*.32,Color("ff2643",fade*.64))
				_strip(a+x*.25,b+y*.25,x*.065,y*.065,Color("fff2ca",fade))
				_strip(a-x*.52,b-y*.52,x*.035,y*.035,Color("ff7792",fade*.78))
				continue
		# A thin hot edge with a warm inward falloff. Taper the chord at
		# both ends, so the returning blade leaves no closed glowing loop.
		var tail_a:=smoothstep(0.,.046,times[i-1]-times[0])
		var tail_b:=smoothstep(0.,.046,times[i]-times[0])
		var head_a:=smoothstep(0.,.032,times[-1]-times[i-1])
		var head_b:=smoothstep(0.,.032,times[-1]-times[i])
		x*=.22+tail_a*(.38+head_a*.78)
		y*=.22+tail_b*(.38+head_b*.78)
		_strip(a,b,x*1.12,y*1.12,Color(FLAME,fade*.18))
		_strip(a,b,x*.66,y*.66,Color(GOLD,fade*.54))
		_strip(a+x*.16,b+y*.16,x*.228,y*.228,Color("fffbd5",fade))
		if tier>0:
			_strip(a-x*.83,b-y*.83,x*.069,y*.069,Color(tone,fade*.95))
			_strip(a+x*.71,b+y*.71,x*.056,y*.056,Color(CORE,fade*.69))

func _contacts(view:Basis,dt:float) -> void:
	for i in range(flares.size()-1,-1,-1):
		var f:Array=flares[i]
		var at:Vector3=f[0]+view.z*.58
		Contact.draw(ribbon,view,at,f[1],f[2],f[6],f[3],f[4]/FLARE_LIFE,tier>0 and f[5])
		f[4]+=dt
		if f[4]>=FLARE_LIFE:flares.remove_at(i)
	flare_age+=dt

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
	if history.size()<2 and particles.is_empty() and flares.is_empty(): return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_basis.z if camera else Vector3.BACK
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_trail(eye)
	if not flares.is_empty():_contacts(camera.global_basis if camera else Basis.IDENTITY,dt)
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
	ribbon.surface_end()
