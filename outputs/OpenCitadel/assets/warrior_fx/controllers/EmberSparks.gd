extends MultiMeshInstance3D
## All positions are 3D. Sprite axes follow the projected velocity in either viewport.
const CAP=228
const Y=Vector3.UP
const X=Vector3.RIGHT
const BRASS=Color("ff7b0a")
const RED=Color("ff3007")
const HONEY=Color("ffbc27")
var used=0
var camera_basis=Basis.IDENTITY
var free_sparks=[]
var last_eject=0.
var rng=RandomNumberGenerator.new()
func _init():
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.use_custom_data=true
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE
	var mat=ShaderMaterial.new()
	mat.shader=preload("../shaders/ember_flare.gdshader")
	mat.render_priority=9
	quad.material=mat
	multimesh.mesh=quad
	multimesh.instance_count=CAP
	reset()
func reset():
	multimesh.visible_instance_count=0
	used=0
	last_eject=0.
	free_sparks.clear()
	rng.seed=0xFEA021
func draw_sprite(kind:int,at:Vector3,angle:float,w:float,h:float,col:Color,power:float):
	if used>=CAP or w<.003 or h<.003 or power<=.01:return
	var b=camera_basis*Basis(Vector3.BACK,angle)
	b.x*=w
	b.y*=h
	multimesh.set_instance_transform(used,Transform3D(b,at))
	multimesh.set_instance_color(used,Color(col,minf(1.,power)))
	multimesh.set_instance_custom_data(used,Color(kind,0,0,0))
	used+=1
func head(v):return atan2(v.dot(camera_basis.y),v.dot(camera_basis.x))
func star(at,r,k,angle):
	draw_sprite(2,at,0.,r*1.28,r*.89,RED,k*.73)
	draw_sprite(1,at,angle,r,r*.61,HONEY,k)
	draw_sprite(1,at,angle+1.04,r*.45,r*.24,BRASS,k*.84)
func throw_spark(at,v,length0,width0,layer,col,life,kind=0):
	if free_sparks.size()<142:
		free_sparks.append([at,v,length0,width0,layer,col,life,life,kind])
func contact(point,dir,qty,big):
	throw_spark(point,dir*.21,2.24 if big else 1.39,.64,11,BRASS,.119,1)
	for i in qty:
		var vel=dir.rotated(Y,rng.randf_range(-1.14,1.14))*rng.randf_range(6.,13.)+Y*rng.randf_range(-2.,6.)
		throw_spark(point,vel,rng.randf_range(.53,1.2),.093,11,HONEY,.145+rng.randf()*.072)
func shower(point,fin,amount,r,layer):
	for i in amount:
		var v=X.rotated(Y,2.4*i+.21*rng.randf())
		var h=4. if fin else 1.8
		var force=10. if fin else 5.
		var vel=v*rng.randf_range(3.7,force)+Y*rng.randf_range(.2,7.2)
		var pos=point+Y*.28+v*rng.randf_range(.64,h)*r
		throw_spark(pos,vel,rng.randf_range(.58,1.65),rng.randf_range(.042,.15),layer,BRASS if i%2 else HONEY,rng.randf_range(.24,.46))
func eject(fx,node,time,spin,scale0):
	var xf=node.transform
	var u=node.material_override.get_shader_parameter("progress")
	var leading=minf(.936,1.-pow(1.-clampf(u*3.4,0.,1.),3.))
	var e=maxf(0.,(1.-smoothstep(.35,.78,u))*smoothstep(.08,.22,u))
	if e<=.01:return
	# The same 177-degree sweep, length and twist as the hand-modelled PrimarySlash.
	var a=3.08923*(leading-1.)
	var d=Vector3(cos(a),0,-sin(a))
	var edge=xf*(d*(6.56-.9*pow(1.-leading,2.)-.26*sin(TAU*leading))+Y*(.3*sin(7.54*leading)-.051))
	var tangent=Y.cross(edge-xf.origin).normalized()*spin
	var rad=(edge-xf.origin).normalized()
	var angle=head(tangent)
	draw_sprite(2,edge,angle,2.7*scale0,1.54*scale0,BRASS,e*.89)
	draw_sprite(0,edge,angle,1.95*scale0,.125,HONEY,e*.92)
	if fx.q and fx.on(10) and time>=last_eject and fx.par[9]>.01:
		last_eject=time+.027/fx.par[9]
		for i in fx.q+1:
			var v=tangent*rng.randf_range(4.,14.)+Y*rng.randf_range(-2.,4.)+rad*rng.randf_range(-2.8,1.6)
			throw_spark(edge-tangent*rng.randf_range(.1,1.83)+rad*rng.randf_range(-.44,.23),v,rng.randf_range(.37,1.03),rng.randf_range(.035,.103),10,BRASS if i%2 else HONEY,.178+rng.randf()*.127)
func windup(fx,at,tip,t,k,until):
	var f=clampf(t/until,0.,1.)
	var tension=smoothstep(0.,.71,f)*(1.-smoothstep(.72,1.,f))
	var blades=roundi([8,15,22][fx.q]*fx.par[9])
	if fx.on(7) and tension>0.:
		for i in blades:
			var u=fmod(f*1.43+i*.618,1.)
			var a=2.4*i+f*2.9+u*u
			var v=X.rotated(Y,a)
			var origin=at+v*(2.9+.7*sin(4.*i))+Y*(.94+.87*cos(21.*i))
			var pt=tip.lerp(origin,(1.-u)*(1.-u))
			var vec=tip-pt+Y.cross(v)*(1.-u)*1.58
			var power=sin(PI*u)*tension
			draw_sprite(0,pt,head(vec),(.29+1.29*(1.-u))*k,.075*k,HONEY,power*.93)
			if i%3==1:draw_sprite(2,pt,0.,1.21,1.,BRASS,.27*power)
	if fx.on(6):
		var intensity=tension*(1.+.21*sin(13.*f))
		star(tip,(1.41+2.03*tension)*k,intensity*.96,.12*f+.14)
		draw_sprite(0,tip,.12*f+.14,6.88*k*tension,.054,HONEY,intensity)
func animate(fx,dt,t,at,spin,beat):
	used=0
	camera_basis=fx.stage.cam.global_basis
	var sz=fx.par[0]
	var tip=fx.trail.tip
	if t<.71:windup(fx,at,tip,t,sz,.71)
	if t>4.57 and t<5.03:windup(fx,at,tip,t-4.57,sz*1.17,.46)
	if fx.layers.main0.visible:eject(fx,fx.layers.main0,t,spin,sz)
	if fx.on(6) and fx.cast and t>.6 and t<4.74:
		draw_sprite(2,tip,0.,1.44,.96,BRASS,.38+.6*beat)
		if beat>.71:draw_sprite(1,tip,head(fx.trail.velocity),1.61,.47,HONEY,beat*.77)
	if fx.heavy and fx.on(12):
		var life=maxf(t-fx.beats.back(),0.)
		var power=(1.-smoothstep(.018,.236,life))*fx.par[12]
		if power>.001:
			var hit=fx.impact_at+Y*.32+fx.stage.p.face*.81
			star(hit,sz*(8.56-12.*life),power*1.43,.03)
			draw_sprite(1,hit,.056,sz*12.9,sz*1.13,HONEY,power)
	advance_sparks(fx,dt)

func advance_sparks(fx,dt):
	for i in range(free_sparks.size()-1,-1,-1):
		var a=free_sparks[i]
		a[6]-=dt
		if a[6]<=0. or not fx.on(a[4]):
			free_sparks.remove_at(i)
			continue
		var v=a[1]
		v.y-=dt*13.7
		a[0]+=v*dt
		a[1]=v
		var u=a[6]/a[7]
		if a[8]==1:
			star(a[0],a[2]*(.6+u*.7),u*1.34,head(v))
		else:
			draw_sprite(a[8],a[0],head(v),a[2]*u,a[3]*sqrt(u),a[5],smoothstep(.02,.48,u))
	multimesh.visible_instance_count=used
