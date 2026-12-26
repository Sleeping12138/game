extends MultiMeshInstance3D
## The extra flecks are analytic trajectories, one draw call at all quality levels.
## Spark direction is the projected tangent to the orbital or ballistic path.
const X=Vector3.RIGHT
const Y=Vector3.UP
const CAP=236
var eye=Basis.IDENTITY
var center=Vector3.ZERO
var used=0
var seeds=[]
var peak=0
func _init():
	var rng=RandomNumberGenerator.new()
	rng.seed=11583
	for i in CAP:seeds.append(Vector4(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var geom=QuadMesh.new()
	var mat=ShaderMaterial.new()
	mat.shader=preload("../shaders/slipstream.gdshader")
	mat.render_priority=8
	geom.material=mat
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=geom
	multimesh.instance_count=CAP
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reset()
func reset():
	used=0
	multimesh.visible_instance_count=0
func put(pt,axis,span,thick,kind,light,seed,bend=0.):
	if used>=CAP or thick<.007 or light<=.018:return
	var d=eye.transposed()*(pt-center)
	var near=smoothstep(.64,1.52,Vector2(d.x,d.y*.71).length())
	if near<.01:return
	var plane=Vector2(axis.dot(eye.x),axis.dot(eye.y))
	var rot=eye*Basis(Vector3.BACK,plane.angle())
	rot.x*=span
	rot.y*=thick
	multimesh.set_instance_transform(used,Transform3D(rot,pt))
	multimesh.set_instance_custom_data(used,Color(kind,minf(light*near,1.),seed,bend))
	used+=1
func advance(fx,at,tension,swirl,beat,peak0):
	used=0
	eye=fx.stage.cam.global_basis
	center=fx.stage.p.position+Y*.9
	var t=fx.stamp
	var size=fx.par[0]
	var count=[.295,.636,1.][fx.q]*fx.par[9]
	var end=fx.beats.back()
	if fx.on(10) and tension>.01:
		for j in mini(CAP,roundi(42.*count)):
			var a=seeds[j]
			var u=fposmod(a.z+t*1.85,1.)
			var dir=X.rotated(Y,2.4*j+t*1.45+u*1.84)
			var along=Y.cross(dir)
			var target=fx.trail.tip
			var outer=at+dir*(4.24+2.47*a.x)*size+Y*(.34+2.44*a.w)
			var k=1.-u*u
			var v=target.lerp(outer,k)
			var axis=(target-outer)*u+along*(4.38*k)
			put(v,axis,(1.33+2.04*a.y)*size*(.35+.78*u),.14+a.z*.19,2,tension*sin(PI*u),a.w,-1.)
	if fx.on(10) and swirl>.01:
		for j in mini(CAP,roundi((110.+32.*peak0)*count)):
			var p=seeds[j]
			var u=fposmod(t*(1.15+.61*p.y)+p.z,1.)
			var d=-1. if j%5==0 else 1.
			var yaw=2.4*j+d*(fx.phase*.42+u*(2.-u)*.91)
			var dir=X.rotated(Y,yaw)
			var r=(4.04+1.77*p.w+u*(1.65+.72*p.x))*size
			var h=.09+p.y*.47+u*(2.38+3.69*p.z+peak0*.69)-1.12*u*u
			var at0=at+dir*r+Y*h
			var vel=Y.cross(dir)*d+dir*.14+Y*(.13+p.z*.41-u*.24)
			var power=swirl*sin(PI*u)*(.69+.72*beat)
			if j%9==0:
				put(at0,vel,(1.28+1.36*p.x)*size,.183+.17*p.z,2,power,p.x,d)
			elif j%7==0:
				put(at0,vel,.4+.51*p.x,.18+.22*p.w,1,power,p.z)
			else:
				put(at0,vel,(.26+p.w*.69)*size,.084+.122*p.x,0,power*1.4,p.w)
	var compression=smoothstep(end-.432,end-.155,t)*(1.-smoothstep(end,end+.058,t))
	if compression>0. and fx.on(1):
		var base=at+fx.stage.p.face*.36
		for j in (8 if fx.q>0 else 3):
			var p=seeds[j]
			var off=X.rotated(Y,j*2.4+.71)
			var dir=Y+off*(.32+.26*p.x)
			var pos=base+off*(1.72+.65*p.w)+dir*(2.73+p.z+.76*(1.-compression))
			put(pos,-dir,(3.47+p.y*3.52)*compression,.23+.45*p.x,2,compression*(1.-p.w*.54),p.x,.125)
	if fx.on(12) and fx.heavy and t>=end:
		var dt=t-end
		var impulse=fx.par[12]
		for j in mini(CAP,roundi((121.*count)+12)):
			var p=seeds[j]
			var v=maxf(.0,dt-p.w*.071)
			var age=v/(.46+.33*p.z)
			if age<=0. or age>=1.:continue
			var d=X.rotated(Y,j*2.4+p.y*.38)
			var vel=d*(5.46+6.41*p.z)+Y*(4.27+10.6*p.w)
			var pt=fx.impact_at+d*(1.12+2.49*p.x)*size+Y*.24+vel*v-Y*12.*v*v
			var axis=vel-Y*24.*v
			var e=impulse*smoothstep(.0,.09,age)*(1.-smoothstep(.25,1.,age))
			if j<12:
				var pulse=sin(PI*minf(1.,v/.34))
				var rod=d*(3.54+p.y*1.84)+Y*(1.49+4.5*p.z)
				var start=fx.impact_at+d*(1.17+1.56*p.y)+Y*.24+vel*v*.53
				var light=Vector2(rod.dot(eye.x),rod.dot(eye.y)).length()
				put(start+rod*pulse*.5,rod,light*pulse,.26+.55*p.y,3,pulse*impulse,p.z,.67-p.x)
			elif j%4==2:
				put(pt,axis.rotated(eye.z,p.x*4.+v*9.),.28+.43*p.x,.15+p.w*.31,1,e,p.z)
			else:
				put(pt,axis,(.3+p.y*1.39)*(1.-age*.71),.1+p.x*.102,0,e*1.24,p.y)
	multimesh.visible_instance_count=used
	peak=maxi(peak,used)
