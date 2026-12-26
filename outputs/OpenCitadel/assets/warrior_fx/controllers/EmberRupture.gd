extends MeshInstance3D
## Sample terrain once per heavy hit and propagate the heat along the resulting seams.
const Y=Vector3.UP
const X=Vector3.RIGHT
var geo=ImmediateMesh.new()
var paths=[]
var emitting=false
var rng=RandomNumberGenerator.new()
func _init():
	mesh=geo
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m=ShaderMaterial.new()
	m.shader=preload("../shaders/ember_crack.gdshader")
	m.render_priority=-1
	material_override=m
	hide()
func clear():
	geo.clear_surfaces()
	paths.clear()
	hide()
func point(p,u,v):
	if not emitting:
		geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		emitting=true
	geo.surface_set_uv(Vector2(u,v))
	geo.surface_add_vertex(p)
func split_edge(a,b,w,edge,u,v):
	var left=a-w
	var right=a+w
	var end=b+edge
	var heel=b-edge
	point(left,u,0)
	point(right,u,1)
	point(heel,v,0)
	point(heel,v,0)
	point(right,u,1)
	point(end,v,1)
func explode(fx,origin):
	clear()
	rng.seed=24063
	var map=fx.stage.arena
	var size=fx.par[0]
	var n=[8,14,18][fx.q]
	var span=6.95*size
	emitting=false
	for i in n:
		var angle=2.4*i+rng.randf_range(-.105,.105)
		var d=X.rotated(Y,angle)
		var side=Y.cross(d)
		var length=span*rng.randf_range(.65,1.)
		var h=.135*rng.randf_range(.64,1.5)*size
		var p=origin+d*size*rng.randf_range(.62,1.61)
		p.y=map.ground(p)+.054
		var w=side*h
		var dist=p.distance_to(origin)
		var plume=Vector3.ZERO
		for j in range(1,10):
			var f=j/9.
			var r=lerpf(dist,length,f)
			var next=origin+d*r+side*(.58*f+(.24+.23*f)*rng.randf_range(-1.,1.))*size
			next.y=map.ground(next)+.054
			if absf(next.y-p.y)>.61:break
			var edge=side*h*(1.-f)*rng.randf_range(.48,1.54)
			split_edge(p,next,w,edge,p.distance_to(origin)/span,r/span)
			if j==3 or j==6:
				var fork=next+(d*.58+side*(.72 if j==3 else -.86))*size
				fork.y=map.ground(fork)+.054
				if absf(fork.y-next.y)<.5:
					split_edge(next,fork,edge*.9,side*.006,r/span,(r+.87)/span)
			if j==4 or j==6 and i%2:plume=next
			p=next
			w=edge
		if plume!=Vector3.ZERO:
			var amp=rng.randf_range(.66,1.45)
			paths.append([plume,d,amp,rng.randf_range(.0,.092)])
	if emitting:
		geo.surface_end()
		show()
func animate(fx,t):
	if not visible:return
	if t>=.83:
		clear()
		return
	material_override.set_shader_parameter("elapsed",t)
	material_override.set_shader_parameter("amplitude",fx.par[12])
	var batch=fx.spark
	for a in paths:
		var age=(t-a[3])/.38
		if age<=0. or age>=1.:continue
		var amp=a[2]*fx.par[0]
		var axis=(a[1]*(1.86+age*1.6)+Y*(amp*2.54-1.17*age))*fx.par[0]
		var strength=sin(PI*pow(age,.62))
		var start=a[0]+a[1]*(age*1.95*fx.par[0])
		var tip=start+axis*strength
		var delta=tip-start
		var cam=batch.camera_basis
		var length=Vector2(cam.x.dot(delta),cam.y.dot(delta)).length()
		var angle=batch.head(delta)
		var col=fx.par[12]*strength*.91
		batch.draw_sprite(2,start+Y*.13,0.,amp*2.12,amp*1.61,Color("ff4007"),col)
		batch.draw_sprite(3,start.lerp(tip,.5),angle,length,amp*.77*strength,Color("ff5f08"),col)
		batch.draw_sprite(3,start.lerp(tip,.33),angle+.14,length*.75,amp*.3*strength,Color("ffce32"),col)
		if fx.q>0:
			batch.draw_sprite(0,tip,angle,.81*amp,.095,Color("ffb22b"),col)
	batch.multimesh.visible_instance_count=batch.used
