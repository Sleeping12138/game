extends "illuminate.gd"
## One physics clock drives the contact sweep, sword tip, slam and residual dust.
var light=OmniLight3D.new()
var strength=0.
var energy=0.
var clock=0.
var previous_slam=0
var serial=-1
var shake_waves=[]
var ghost_blades=[]
var trail=[]
var ghosts=[]
var ghost_idx=0
var changed=false
var idle_ghosts=[]
var overlay=ColorRect.new()
var grade=ShaderMaterial.new()
var reduced=false
const Colors=preload("route_colors.gd")
const Quality=preload("res://scripts/environment/quality.gd")
func _ready():
	super._ready()
	light.omni_range=5.
	light.omni_attenuation=1.38
	light.light_energy=0.
	add_child(light)
	# The pass lives in the 3D viewport, underneath all HUD elements. The
	# texture copy and mip generation run only while the sword is glowing.
	if DisplayServer.get_name()!="headless":
		var canvas=CanvasLayer.new()
		canvas.layer=-1
		add_child(canvas)
		canvas.add_child(overlay)
		overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grade.shader=preload("forge_grade.gdshader")
		overlay.material=grade
		overlay.hide()
	else:
		add_child(overlay)
		overlay.hide()
func reset():
	serial=-1
	previous_slam=0
	trail.clear()
	shake_waves.clear()
	ghost_blades.clear()
	for v in ghosts:recycle(v)
	ghosts.clear()
	ghost_idx=0
	energy=0.
	strength=0.
	clock=0.
	overlay.hide()
	changed=false
	light.light_energy=0.
	for layer in layers:layer.clear_surfaces()
func illuminate(o,k):
	if k>energy:
		light.position=o
		energy=k
func ray(a,b):
	if a.is_equal_approx(b):return {}
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func step(dt,s):
	var w=s.c.warrior.s
	var casting=w.action==0 and w.charging
	if s.id==9 and serial!=s.serial:
		serial=s.serial
		ghost_idx=0
		ghost_blades.append({"serial":serial,"branch":s.ctx.get("branch",-1),"t":0.,"valid":false,"stop":false})
	var active=casting or w.action==5 or s.id==9 or ghost_blades or trail or shake_waves or ghosts
	var camera=get_viewport().get_camera_3d() if active else null
	if not camera or not is_visible_in_tree() or s.c.run.disarmed():
		if changed or ghost_blades:reset()
		return
	clock+=dt
	strength=move_toward(strength,0.,dt*4.)
	energy=0.
	changed=true
	reduced=Quality.read(s.c.run.settings)==Quality.LOW or OS.has_feature("mobile")
	start(camera,s.d.blood>0.)
	if casting or w.action==5:charge(s,w,casting)
	previous_slam=w.slam_step if w.action==5 else 0
	draw_trail()
	for i in range(shake_waves.size()-1,-1,-1):
		var wave=shake_waves[i]
		earth(wave)
		wave.t+=dt
		if wave.t>.81:shake_waves.remove_at(i)
	for i in range(ghost_blades.size()-1,-1,-1):
		var b=ghost_blades[i]
		if b.branch>=0:
			amber=Colors.pigment(9,b.branch)
			hot=amber.lerp(WHITE,.67)
			ember=amber.lerp(Color("241736"),.42)
			dark=amber.lerp(Color("130f22"),.79)
		if s.id==9 and b.serial==s.serial:
			b.t=s.t
			if s.tip>.61:
				var g=s.p.blade_frame()
				if not b.stop:
					b.dir=s.axis
					b.end=s.p.position+s.axis*(s.tip-s.traveled)
					b.end.y=g.origin.y
					b.end+=(g.origin-s.p.position).slide(Y).slide(s.axis)
					b.h=b.end-s.axis*minf(3.17,s.tip+.12)
					b.stop=s.tip>=4.99 or s.blocked
					b.valid=true
			if s.t>=.10+ghost_idx*(.058 if reduced else .037) and ghost_idx<(2 if reduced else 3) and not s.blocked:
				afterimage(s.p.avatar.bones)
				ghost_idx+=1
		else:b.t+=dt
		if b.valid:needle(b)
		if b.t>.50:ghost_blades.remove_at(i)
	for i in range(ghosts.size()-1,-1,-1):
		var snap=ghosts[i]
		snap.t+=dt
		snap.mat.set_shader_parameter("fade",.5*pow(maxf(0.,1.-snap.t/.165),1.22))
		if snap.t>.165:
			recycle(snap)
			ghosts.remove_at(i)
	overlay.visible=strength>.018 and not reduced and grade.shader!=null
	if overlay.visible:grade.set_shader_parameter("power",strength)
	light.light_energy=energy*.176
	light.light_color=ember.lerp(hot,.15)
	finish()
func recycle(snap):
	snap.obj.hide()
	idle_ghosts.append(snap)

func afterimage(src):
	if DisplayServer.get_name()=="headless":return
	var snap=idle_ghosts.pop_back() if idle_ghosts else make_ghost()
	snap.mat.set_shader_parameter("fire",amber)
	snap.rig.global_transform=src.global_transform
	for idx in src.get_bone_count():snap.rig.set_bone_pose(idx,src.get_bone_pose(idx))
	snap.t=0.
	snap.obj.show()
	ghosts.append(snap)

func make_ghost():
	var ghost=preload("res://assets/warrior/Warrior_Axe_Idle.glb").instantiate()
	var rig=ghost.get_node("Vanguard/Skeleton3D")
	ghost.get_node("AnimationPlayer").free()
	rig.get_node("BattleAxe").free()
	var mat=ShaderMaterial.new()
	mat.shader=preload("phantom.gdshader")
	mat.set_shader_parameter("fire",amber)
	for m in rig.find_children("*","MeshInstance3D"):
		m.material_override=mat
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	return {"obj":ghost,"mat":mat,"rig":rig,"t":0.}

func charge(a,w,casting):
	var p=a.p
	var g=p.blade_frame()
	var h=g.origin
	var direction=g.basis.y.normalized()
	var phase=0. if casting else w.phase
	var r=w.ratio
	var t=a.c.warrior.hold-a.c.warrior.ATTACKS[5].threshold if casting else 1.2
	var pulse=0.
	for delay in [.09,.53,.99]:
		pulse=maxf(pulse,1.-smoothstep(0.,.137,absf(t-delay)))
	var len=1.73+2.78*r
	if casting:len=lerpf(1.21,len,.28+.72*smoothstep(.0,.24,t))+.105*pulse
	var k=1.-smoothstep(.43,.65,phase)
	var power=(.17+.21*r)*k
	var col=p.face
	var ground=p.swim.water.calc_water_height(p.position) if p.in_water() else a.c.world.ground(h)
	# Only the energy overlay is clipped. Follow the wrist and slow the descent
	# as the tip clears the terrain. The physical sword remains the equipped mesh.
	var tip=h+direction*len
	var height=maxf(ground,minf(ground+.48,a.c.world.ground(tip)))
	var floor_y=height+.055+k*(.10+.11*r)
	if tip.y<floor_y:
		var dy=clampf((floor_y-h.y)/len,-.99,.99)
		var dir=direction.slide(Y).normalized()*sqrt(1.-dy*dy)+Y*dy
		tip=h+dir*len
	var wall=ray(h,tip)
	if not wall.is_empty():tip=wall.position
	if casting:
		k=smoothstep(-.02,.12,t)
		gather(p.position+Y*maxf(0.,ground-p.position.y),h,tip,power,r,t,pulse)
		illuminate(h.lerp(tip,.26)+Y*.36,.39+1.34*r+.7*pulse)
		strength=.24+r*.34+.4*pulse
	elif phase<.59:
		strength=1.
		illuminate(h.lerp(tip,.37)+Y*.28,2.1)
	if k>.02 and h.distance_to(tip)>.55:
		blade(h,tip,maxf(.1,power),k)
	if phase>=.127 and phase<.39 and (not trail or tip.distance_to(trail.back()[0])>.095):
		trail.append([tip,h,clock])
	if w.slam_step>previous_slam:
		var reach=a.c.warrior.spec.reach
		var len0=lerpf(minf(a.c._sheet.reach,reach),reach,r)
		var o=p.position+Y*(maxf(0.,ground-p.position.y)+.065)
		var barrier=ray(o+Y*.28,o+Y*.28+col*len0)
		if not barrier.is_empty():len0=minf(len0,p.position.distance_to(barrier.position))
		shake_waves.append({"t":.017,"p":o,"d":col,"span":len0,"i":w.slam_step,"r":r})
func gather(pos,h,tip,w,r,t,pulse):
	var origin=pos+Y*.03
	var axis=(tip-h).normalized()
	var normal=perp(axis)
	var bitangent=axis.cross(normal)
	batch(0)
	orb(h,w*3.,ember,.18+(.17*r))
	ring(origin,.71+r*.57,.0,.036,amber,.23+r*.25)
	for j in 3:
		var ang=j*TAU/3.+clock*3.8
		ring(origin,.85+r*.54,.009,.019,hot,.70,ang,1.55)
		ring(origin,.94+r*.56,.01,.009,amber,.56,ang+.13,1.05)
	batch(2)
	for i in (24 if reduced else 43):
		var f=fposmod(t*(.91+hash01(i+19)*.95)+hash01(i),1.)
		var angle=i*2.4+f*3.
		var u=normal*cos(angle)+bitangent*sin(angle)
		var o=h.lerp(tip,.24+.71*hash01(i*4))+(1.-f)*u*(.69+w)
		fleck(o,(axis*.07-u*.12)*(.4+hash01(6*i)),.009+.019*hash01(i),hot,sin(f*PI))
	for j in 2:
		var prior
		for i in 39:
			var u=i/38.
			var phi=clock*6.+u*6.3+PI*j
			var helix_point=h.lerp(tip,u)+(normal*cos(phi)+bitangent*sin(phi))*(w+.31)*sin(u*PI)
			if i:stroke(prior,helix_point,.012*sin(PI*u),.014*sin(PI*u),Color(hot,.72))
			prior=helix_point
	star(h.lerp(tip,.17),.43+pulse*.81,hot,.32+pulse*.61)
	if r>.995:star(tip,.52+sin(clock*7.)*.10,amber,.76)
func draw_trail():
	while trail and clock-trail[0][2]>.231:trail.pop_front()
	if trail.size()<2:return
	batch(0)
	var prev
	var num=trail.size()-1
	for j in range(0,num*7+1):
		var idx=mini(num-1,floori(j/7.))
		var l=trail[maxi(0,idx-1)]
		var a=trail[idx]
		var b=trail[idx+1]
		var m=trail[mini(num,idx+2)]
		var u=j/7.-idx
		var pt=a[0].cubic_interpolate(b[0],l[0],m[0],u)
		var h=a[1].lerp(b[1],u)
		var axis=(pt-h).normalized()
		var f=j/(num*7.)
		var life=pow(clampf(1.-(clock-lerpf(a[2],b[2],u))/.235,0.,1.),1.18)*smoothstep(0.,.19,f)
		var head=pt-axis*.10
		var k=life*(.97+.03*sin(j*.72))
		if j:
			var old=prev[0]
			var d=prev[1]
			var op=prev[2]
			q(old,head,head-axis*1.08,old-d*1.08,Color(ember,op*.82),Color(ember,k*.82),Color(ember,.0),Color(ember,0.))
			q(old,head,head+axis*.46,old+d*.46,Color(amber,op*.72),Color(amber,k*.72),Color(ember,.0),Color(ember,0.))
			q(old+op*.11*d,head+axis*k*.11,head-axis*k*.15,old-d*.15*op,Color(WHITE,op),Color(WHITE,k),Color(hot,k),Color(hot,op))
			for i in range(1,5):
				var shift=-.165*i if i!=1 else .155
				var offset=shift+sin(j*.17+i*9.)*.085
				var thick=maxf(0.,sin(f*PI*4.8+i*2.))*.04*k
				if thick>0.:stroke(old+d*(shift+sin((j-1)*.17+i*9.)*.085),head+axis*offset,thick,thick,Color(hot,k))
			if j%2==0:
				var v=head+axis*(hash01(j)*.94-.49)
				fleck(v,(pt-old).normalized()*(.12+.13*hash01(j+2)),.027,hot,k)
		prev=[head,axis,k]
func earth(w):
	var u=w.d
	var right=u.cross(Y)
	var o=w.p
	var t=w.t
	var len=w.span
	var origin=o+u*len*.61
	var factor=1. if w.i==1 else .53
	var d=pow(maxf(0.,1.-t/.43),1.5)*factor
	var f=1.-pow(maxf(0.,1.-t/.36),3.)
	if t<.2:
		strength=maxf(strength,d)
		illuminate(origin+Y*.66,4.*d)
	batch(0)
	if d>.0:
		var r=(.16+f)*len*.53
		orb(origin+Y*.34,3.1,ember,d*.82,.33)
		haze(o,origin+u*len*.33,.18,.34,amber,d*.92)
		ring(origin,r,.01,.041,hot,d,0.,TAU,.85,u)
		ring(origin,r*.97,.0,.11,ember,d*.47,0.,TAU,.85,u)
		for i in 3:
			ring(origin,r*1.09,.07,.018,amber,d,i*TAU/3.+t*2.,1.6,.85,u)
		if t<.115:
			star(origin+Y*.42,1.2,hot,1.-t/.115)
			for i in 7:
				var a=o+u*len*(.19+i*.12)
				var n=Y+right*(hash01(i)-.5)
				haze(a,a+n*hash01(i+3)*1.4,.18,.01,hot,d)
	if w.i==1:
		for j in 14:
			var along=hash01(j)*.69+.17
			var a=o+u*len*along
			var dir=(right*(1. if j%2 else -1.)+u*(hash01(6+j)*1.4-.7))
			var length=.18+.93*hash01(j+41)
			for step_id in 4:
				var b=a+dir*.31*length+u*(hash01(step_id+j*5)-.5)*.35
				var wid=(1.-step_id*.239)*(.032+.012*hash01(j))
				var fade=1.-smoothstep(.22,.80,t)
				batch(1)
				stroke(a,b,wid*1.75,wid,Color("1a1216",fade))
				batch(2)
				stroke(a,b,wid,wid*.36,Color(hot,fade),Color(ember,fade))
				haze(a,b,.119,.08,ember,.45*fade)
				a=b
		batch(1)
		for i in (13 if reduced else 24):
			var life=.29+.40*hash01(i+9)
			var k=clampf(t/life,0.,1.)
			if k>=1.:continue
			var start_pt=o+u*len*(.18+.82*hash01(i+5))
			var vel=right*(hash01(i+11)*2.-1.)*2.63+u*(hash01(i+75)-.41)*1.82
			var radius=(.021+.108*hash01(i+53))*(1.-k*k)
			var pt=start_pt+vel*t+Y*9.8*life*life*k*(1.-k)
			var side=cam_x.rotated(cam_z,i+t*9.)*radius
			var top=side.cross(cam_z)*1.2
			tri(pt-side,pt+side,pt+top,Color("654635"),Color("382e2c"),hot)
			tri(pt-side,pt+side,pt-top*.7,Color("5e443a"),Color("291e22"),Color("402e21"))
		for i in 14:
			var f0=t/.71
			var pt=o+u*len*(.08+.9*hash01(i+25))+right*hash01(i+51)*t*1.7*(1. if i%2 else -1.)
			orb(pt+Y*.41*f0,.22+f0*.72,Color("af8460"),.4*(1.-f0)*smoothstep(.03,.14,t),.66,9)
	batch(2)
	for i in ((28 if reduced else 54) if w.i==1 else (8 if reduced else 16)):
		var j=i+w.i*158
		var life=.14+.49*hash01(j)
		if t>life:continue
		var pos=o+u*len*(.11+.88*hash01(j+3))
		var speed=Y*(2.+hash01(j+15)*4.9)+right*(hash01(j+8)-.5)*8.+u*(hash01(j+5)-.4)*4.
		var pt=pos+speed*t-Y*9.*t*t
		var k=1.-t/life
		var tail=(speed-Y*17.*t)*.058*k
		stroke(pt-tail,pt,.022*k,.004,Color(ember,.1),Color(WHITE,k))
		fleck(pt,tail*.29,.018*k,amber,k)
func needle(b):
	var t=b.t
	var dir=b.dir
	var h=b.h
	var p=b.end
	var size=h.distance_to(p)
	var life=1.-smoothstep(.20,.414,t)
	var fade=smoothstep(.043,.089,t)
	var peak=sin(PI*smoothstep(.075,.242,t))
	var normal=perp(dir)
	var side=dir.cross(normal)
	var o=h.lerp(p,.52)
	strength=maxf(strength,life*.69)
	illuminate(o+Y*.43,1.6*life)
	if life>.01:
		blade(h,p,.18*fade*life+.054,life*fade,true)
		batch(2)
		star(p,.22+peak*.48,hot,life*.96)
		if peak>.03:
			var n=size*peak
			for signum in [1.,-1.]:
				var line1=p-dir*(n+.9)+normal*signum*(.62*peak+.08)
				stroke(line1-dir*1.74,p,.0,.039,Color(amber,0.),Color(WHITE,peak*.79))
				stroke(line1,p,.008,.066,Color(amber,.12),Color(WHITE,peak*.79))
				haze(line1,p,.0,.12,amber,peak*.35)
			haze(h-dir*1.7,p,.004,.26,amber,peak*.36)
			stroke(h-dir*2.,p,0.,.068,Color(ember,0.),Color(WHITE,peak*.79))
		for i in (13 if reduced else 22):
			var j=hash01(i+1)
			var k=fposmod(t*3.7+hash01(i+7),1.)
			var a=h.lerp(p,.95-k*1.54)+(normal*cos(i*1.37)+side*sin(i*1.37))*(.17+.28*j)
			var opacity=sin(k*PI)*life*fade
			stroke(a-dir*(.21+.82*j),a,.002,.014,Color(ember,0.),Color(hot,opacity))
			orb(a,.038+.071*j,amber,opacity*.64,1.,6)
	if t>.182:
		for i in (58 if reduced else 118):
			var along=hash01(i+24)
			var u=t-.183-.11*(1.-along)
			if u<0. or u>.208:continue
			var k=1.-u/.208
			var v=Y*(hash01(i+4)-.27)*2.9+dir*hash01(i)*2.4+side*(hash01(i+18)-.6)*2.1
			var pt=h.lerp(p,along)+v*u+normal*(hash01(i+35)-.5)*.21
			var rad=.028+.05*hash01(i+18)
			fleck(pt,v.normalized()*rad*k,.039*k,hot,k)
			if i%5==0:orb(pt,rad*2.35,amber,.41*k,1.,8)
