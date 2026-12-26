extends Node3D
## Skinned apparitions are sampled on the attack clock. Decorative strokes
## use the shared world batch, so pausing freezes both the mesh and the marks.
const Stats=preload("res://data/enemies.gd")
const Roster=preload("res://scripts/combat/crimson/roster.gd")
const Pat=preload("res://scripts/combat/crimson/patterns.gd")
const Y=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const MILK=Color("ffe7b3")
const PEARL=Color("d6f6ff")
const BLOOD=Color("ed2d45")
const GOLD=Color("ffc557")
const INK=Color("2a1127")
const FOAM=Color("ffad9c")
const GREEN=Color("a7eed8")
var fx
var live:={}
var used:={}
var player:Vector3
var time:float

func setup(r):
	fx=r.c.fx
	r.world._landscape.afterglow(r.s.clearing,0.)

# Prime only the actual fourth-floor attack passes under live fog/lighting.
# No combat/FX RNG, hit labels or AI ticks are consumed by the sample.
func prime(c):
	if DisplayServer.get_name()=="headless" or not c.is_inside_tree():return
	var sample:=Node3D.new()
	add_child(sample)
	sample.global_position=c.player.global_position+Y
	sample.scale=Vector3.ONE*.00001
	# The recovery marker is the first opaque unshaded draw on disarm.
	var marker:=StandardMaterial3D.new()
	marker.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var passes:=[marker]
	if c.warrior and c.arts:
		passes.append_array(c.arts.fx.forge.passes)
		passes.append(c.arts.fx.mat)
		if c.player.avatar:passes.append(c.player.avatar.melee.glow)
		for item in c.warrior.vfx.get_children():
			if item is MeshInstance3D and item.material_override:passes.append(item.material_override)
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*.00001
	var hp:=ShaderMaterial.new()
	hp.shader=preload("res://forest_skills/health.gdshader")
	passes.append(hp)
	for mat in passes:
		var node:=MeshInstance3D.new()
		node.mesh=quad
		node.material_override=mat
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sample.add_child(node)
	await RenderingServer.frame_post_draw
	if is_instance_valid(sample):sample.queue_free()

func retire(id:String):
	for key in live.keys():
		if key.begins_with(id+"/"):
			live[key].node.queue_free()
			live.erase(key)

func _figure(key:String,id:int,at:Vector3,dir:Vector3,clip:String,t:float,look:int,alpha:float,scale_by:=1.):
	if not live.has(key):
		var row:Dictionary=Roster.ROWS["crimson_%02d"%id]
		var model:Node3D=(load("res://assets/monsters/crimson/%s.glb"%row.model) as PackedScene).instantiate()
		add_child(model)
		var material:=ShaderMaterial.new()
		material.shader=preload("res://scripts/combat/crimson/pigment.gdshader")
		preload("res://scripts/combat/crimson/court_detail.gd").shade(material,row.model)
		material.set_shader_parameter("apparition",look)
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			var label:=String(mesh.name)
			mesh.material_override=material
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.extra_cull_margin=1.8
			if id==3:mesh.visible=label.contains("Canopy")
			if id==17:mesh.visible=not label.contains("Spools") and not label.contains("Wearer")
			if id==22:mesh.visible=label=="Body" or label.ends_with("_Body")
		var anim:AnimationPlayer=model.find_child("AnimationPlayer",true,false)
		anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var palette:=preload("res://scripts/combat/crimson/court_palette.gd").new()
		palette.bind(model.find_child("*Skeleton*",true,false),model.find_children("*","MeshInstance3D",true,false),material,id)
		live[key]={"node":model,"anim":anim,"material":material,"palette":palette}
	used[key]=true
	var view:Dictionary=live[key]
	view.node.position=at
	view.node.rotation.y=atan2(dir.x,dir.z)
	view.node.scale=Vector3.ONE*scale_by
	# The discarded gown is a double of the living seamstress.
	if id==17:view.node.scale*=Stats.visual_scale("crimson_17")
	view.material.set_shader_parameter("silk_clock",time)
	view.material.set_shader_parameter("opacity",alpha)
	view.material.set_shader_parameter("warrior_foot",player)
	if view.anim.current_animation!=clip:view.anim.play(clip,0.)
	view.anim.seek(clampf(t,0.,.998)*view.anim.current_animation_length,true)

func _petal(p:Vector3,out:Vector3,r:float,col:Color,lift:=.2):
	var v:=out.normalized()*r
	var cross:=Y.cross(v)*.26
	var mid:=p+v*.47+Y*r*(lift+.08)
	var end:=p+v+Y*r*lift
	fx.quad(p,mid-cross,end,mid,Color(col.darkened(.29),col.a))
	fx.quad(p,mid,end,mid+cross,col)

func _flower(p:Vector3,r:float,n:int,col:Color,a:=0.,rise:=.24):
	for k in n:_petal(p,Z.rotated(Y,a+TAU*k/n),r*(1.-.08*(k%2)),col,rise)

func _drop(p:Vector3,r:float,col:Color):
	var cap:=p+Y*r*1.53
	var low:=p-Y*r
	for i in 6:
		var a:=p+Z.rotated(Y,i*TAU/6.)*r
		var b:=p+Z.rotated(Y,(i+1)*TAU/6.)*r
		fx.quad(low,a,cap,b,col.lightened(.33) if i==1 else (col.darkened(.29) if i>3 else col))

func _thread(a:Vector3,b:Vector3,t:float,w:float,col:Color,arch:=.4):
	var u:=Y.cross(b-a).normalized()
	if u.is_zero_approx():u=X
	var prev:=a
	var edge:=u*w
	for k in range(1,11):
		var f:=k*.1
		var q:=a.lerp(b,f)+(Y*arch+u*.092*sin(t*8.+f*6.))*sin(PI*f)
		var new_edge:Vector3=(u+Y*.76*sin(f*8.+t*6.)).normalized()*w*(1.-.46*f)
		fx.quad(prev-edge,prev+edge,q+new_edge,q-new_edge,col)
		if w>.09:fx.beam(prev+edge,q+new_edge,.017,MILK)
		prev=q
		edge=new_edge

func _sweep(p:Vector3,u:Vector3,r:float,angle:float,frac:float,col:Color,height:float):
	var count:=maxi(2,ceili(18.*frac))
	for k in count:
		var a:float=2.*frac*k/count-1.
		var b:float=2.*frac*(k+1)/count-1.
		var start:=p+u.rotated(Y,angle*a)*r+Y*height*absf(a)
		var end:=p+u.rotated(Y,angle*b)*r+Y*height*absf(b)
		fx.quad(start,end,end+Y*.16,start+Y*.13,Color(col,.78))
		fx.beam(start+Y*.15,end+Y*.18,.026,MILK)

func _box(p:Vector3,dir:Vector3,w:float,l:float,h:float,c:Color):
	var x:=Y.cross(dir)*w
	var y:=Y*h
	var z:=dir*l
	var pts:=[p-x-z,p-x+z,p+x+z,p+x-z]
	for i in 4:
		var a:Vector3=pts[i]
		var b:Vector3=pts[(i+1)%4]
		fx.quad(a,b,b+y,a+y,c.darkened(.18+.09*(i%2)))
	fx.quad(pts[0]+y,pts[1]+y,pts[2]+y,pts[3]+y,c)

func _seal(at:Vector3,u:Vector3):
	var v:=Y.cross(u)
	_box(at,u,1.1,1.1,.43,Color("772138"))
	_box(at+Y*.43,u,1.055,1.055,.02,Color("b03236"))
	var p:=at+Y*.47
	for k in 4:
		var a:=u.rotated(Y,k*PI/2.)
		var b:=Y.cross(a)
		fx.beam(p+a*.94+b*.96,p+a*.94-b*.96,.044,MILK)
		fx.beam(p+a*.67+b*.72,p+a*.67-b*.43,.061,GOLD)
		fx.beam(p+a*.65-b*.39,p+a*.17-b*.39,.061,GOLD)
	fx.beam(p-v*.39,p+v*.39,.048,MILK)
	fx.beam(p-u*.39,p+u*.39,.048,MILK)

func _tablets(e:Dictionary):
	var u:Vector3=e.face
	var side:=Y.cross(u)
	for j in [-1,0,1]:
		var marked:bool=j==e.palm
		var t:=smoothstep(e.prepare+.61,e.prepare+.9,e.age) if marked else 0.
		var at:Vector3=e.black0+side*j*1.24+Y*.09
		var top:=at+(Y*cos(t*PI*.5)+u*sin(t*PI*.5))*3.*smoothstep(.14,1.,e.age)
		var normal:=u*cos(t*PI*.5)-Y*sin(t*PI*.5)
		fx.quad(at-side*.54,at+side*.54,top+side*.54,top-side*.54,INK)
		for edge in [-.51,.51]:
			_thread(at+side*edge,top+side*edge,0.,.027,GOLD if marked else MILK,0.)
		if marked and e.age>.76:
			var palm:=at.lerp(top,.61)+normal*.068
			_drop(palm,.209,GOLD)
			for digit in 5:
				var start:=palm+side*(digit-2)*.115
				_thread(start,start+(top-at)*(.16-.024*abs(digit-2)),0.,.054,MILK,0.)

func _march(r,e:Dictionary,v:Dictionary,k:int):
	var u:Vector3=v.axis
	var side:=Y.cross(u)
	var t:float=clampf((e.age-v.at)/v.flight,0.,1.)
	if e.rank==2:
		for j in ceili(v.reach/.88):
			var p:Vector3=r._surface(v.p+u*(j*.88)+side*(.18 if j%2 else -.18))
			if j*.88>=t*v.reach:_petal(p,u,.38,Color(MILK,.7),.014)
	var front:Vector3=v.p+u*v.reach*t
	if e.action_code==2203:
		_figure(e.id+"/litter",16,r.ground(front-u*.85),u,"walk",fposmod(e.age*1.96,1.),4,.79,.94*Stats.visual_scale(e.kind))
	elif e.action_code!=1600:
		for n in 3:
			var at:Vector3=r.ground(front-u*n*.78)
			var stride:=.13*sin(e.age*12.+n*PI)
			# Folded paper figures, swinging limbs and pointed straw shoes.
			_box(at+Y*(.95+absf(stride)),u,.22,.13,.42,MILK)
			_box(at+Y*(.41+absf(stride)),u,.26,.12,.55,Color("b23b42"))
			_box(at+Y*(1.27+absf(stride)),u,.268,.163,.12,INK)
			for s in [-1.,1.]:
				_box(at+side*.102*s+u*(.18+stride*s)+Y*.07,u,.074,.24,.12,INK)
				_thread(at+side*.112*s+Y*.51,at+side*.102*s+Y*.15+u*stride*s,time,.083,MILK,0.)
				_thread(at+side*.217*s+Y*.88,at+side*.4*s+Y*.5-u*stride*s,time,.085,MILK,0.)
				_box(at+side*.107*s+u*.132+Y*(1.173+absf(stride)),u,.047,.026,.046,INK)

func _pact(r,e:Dictionary):
	if e.age>=e.prepare:
		_thread(e.pos+Y*2.,player+Y*.13,time,.036,GOLD,-.49)
		var frac:float=clampf((e.age-e.prepare)/4.5,0.,1.)
		fx.arc(player+Y*.1,.72,.056,GOLD,e.face,PI*(1.-frac))
	for j in 2:
		var at:Vector3=r._surface(e.volumes[j].p)
		fx.arc(at,1.4,1.4,Color(BLOOD,.32))
		fx.arc(at,1.4,.053,GOLD)
		for k in 3:
			var angle:=TAU*k/3.+.33
			var u:=Z.rotated(Y,angle)
			var f:=clampf(e.seal_time/.15-k,0.,1.) if j==e.seal_index else 0.
			fx.arc(at+Y*.03,.58+.22*f,.087,PEARL if f>.4 else MILK,u,.69+.35*f)
			_petal(at+u*1.21,-u,.41+.7*f,PEARL if f>.4 else GOLD,.16+.24*f)

func _aisle(r,e:Dictionary):
	var u:Vector3=e.face
	var side:=Y.cross(u)
	for k in 7:
		for s in [-1.,1.]:
			var at:Vector3=r._surface(e.home+u*(k+1.12)+side*s*1.17)
			_petal(at,u+side*s*.53,.53,PEARL,.37)
	var moon:Vector3=e.pos+Y*3.97
	var cover:=smoothstep(0.,e.prepare,e.age)
	for k in 32:
		var a:float=.54+(TAU-1.08)*k/32.
		var b:float=.54+(TAU-1.08)*(k+1)/32.
		var da:=u.rotated(Y,a)
		var db:=u.rotated(Y,b)
		fx.quad(moon+da*.99,moon+da*1.09,moon+db*1.09,moon+db*.99,GOLD)
		fx.quad(moon+da*(1.-cover),moon+da*.97,moon+db*.97,moon+db*(1.-cover),Color(BLOOD,.78))
	_petal(moon+u*1.03,u,.66,PEARL,-.5)


func _motif(r,e:Dictionary,v:Dictionary,idx:int):
	var code:int=e.action_code
	# Each strike has its own release. The parasol and paper coins are
	# physical props in flight before contact, independent of the outline.
	if e.rank!=2 and e.age<v.at and code not in [300,301,1500]:return
	if e.age+ .0001<v.show_at or (v.done and e.age-v.at>.36):return
	var u:Vector3=v.axis
	var side:=Y.cross(u)
	var at:Vector3=r._surface(v.p)
	var f:=clampf((e.age-v.show_at)/maxf(.01,v.at-v.show_at),0.,1.)
	var beat:=clampf((e.age-v.at+.11)/.31,0.,1.)
	var line:Vector3=at+u*v.reach*f
	var torso:Vector3=(e.mirror if code==2205 else e.pos)+Y*(1.11 if e.rank<1 else 1.75)
	var end:Vector3=at+u*v.reach
	var ink:=Color(BLOOD,.75)
	if v.has("flight"):
		_march(r,e,v,idx)
		return
	match code:
		100,101:
			_box(at,u,.57,.43,.026,Color(MILK,.72))
			fx.arc(at+Y*.043,.37,.37,INK)
			for s in [-1.,1.]:
				_petal(at+side*s*.55,-side*s,.25,MILK,.7*f)
				if code==101:_thread(torso-Y*.47,at+Y*.117+side*s*(1.-f),time,.074,PEARL,.29)
		102,201,202,1102,1302,1501:
			var tint:Color={102:PEARL,201:MILK,202:GOLD,1102:FOAM,1302:MILK,1501:BLOOD}[code]
			_petal(line,u,.33,tint,.13)
			if beat>0.:_thread(at+Y*.69,end+Y*.38,time,.13,tint,.06)
		300:
			var p:Vector3=e.start.lerp(e.landing,f)+Y*(1.23*sin(f*PI))
			_figure(e.id+"/canopy",3,p,u.rotated(Y,f*TAU),"idle",f,0,1.)
		301:
			if not v.done:
				_figure(e.id+"/canopy",3,v.p,u,"idle",.33,0,1.)
		302:
			for j in 7:_petal(at+u.rotated(Y,(j-3)*.24)*1.91,-u,.77*f,GOLD,.33)
		400,401,402,2206:
			var size:float=v.reach if code!=402 else .65
			for j in 12:
				var axis:=u.rotated(Y,j*TAU/12.)
				var pin:Vector3=at+axis*(v.inner if code in [400,2206] else size)
				_petal(pin,axis if code in [400,2206] else -axis,(size-v.inner)*(.15+.82*f),ink,.12+.68*beat)
				_drop(pin+Y*(.13+.44*beat),.06,GOLD)
		500,501,502:
			if code==500:_thread(torso+Y*.52,line+Y*.16,time,.052,GOLD,.15)
			elif code==501:fx.arc(at,.18+.69*f,.064,PEARL)
			else:_sweep(at,u,1.55,1.52,f,FOAM,.48)
		700,701:
			if not v.done:_thread(e.pos+Y*.37+e.face*.89,player+Y*.09,time,.052,Color(PEARL,.83),.56)
		702,802,1400,2202:
			var radius:float=v.reach
			for k in 3:
				var q:=fposmod(f+k*.335,1.)
				fx.arc(at+Y*(.15+.45*(1.-q)),q*radius,.06,Color(PEARL,.91-.5*q),u,v.angle)
			if (code==802 and e.age>=.35) or (code==2202 and e.age>=.55):
				_drop(torso+Y*(.96 if code==2202 else -.21)+u*.42,.124,MILK)
		800,801:
			var kick:Vector3=at+side*(.21 if idx else -.21)+u*v.reach*beat
			_box(kick+Y*.16,u,.131,.237,.092,BLOOD)
			_petal(kick+Y*.24,u,.22,MILK)
		900,901,902:
			if code==902:_flower(at,1.45*f,7,PEARL,1.6,.22)
			elif code==900 and e.has("tear"):_thread(torso,e.tear+Y*.23,time,.043,PEARL)
			else:
				var ally:Dictionary=r._ally_for(e)
				_drop(e.pos+Y*.87+u*.28,.17,BLOOD)
				if not ally.is_empty():_thread(torso,ally.pos+Y*.79,time,.038,GREEN,.6)
		1000,1002,1701,1903,2204,2205:
			if v.has("span"):
				_thread(torso,line+Y*.22,time,.126,ink,.41)
			else:
				_sweep(at+Y*.19,u,v.reach*.95,v.angle,f,FOAM if code==1903 else BLOOD,1.1 if code==1903 else .39)
				if code==1701:
					for s in [-1.,1.]:_thread(at+Y*.61,at+u.rotated(Y,v.angle*s*(1.-beat))*v.reach+Y*.24,time,.085,PEARL,.18)
		1001,1201,1202,1700,1900,1902,2103,2200,2210:
			var tide:=code in [1201,1202,1900,1902,2210]
			var pen:=code==2103
			var dye:=FOAM if tide else (INK if pen else BLOOD)
			if tide:
				for j in 5:
					var pos:Vector3=line+side*v.span*(j*.43-.84)
					_petal(pos,-u,.55,dye,.76+.49*sin(j+time*5.))
				if code==2210:_thread(torso+side*(1.21 if idx else -1.21)+Y*.81,at,time,.065,BLOOD,.58)
			else:
				_thread(torso+side*(.61 if idx else -.61),line+Y*.13,time,.18 if code==2200 else .113,dye,.45+sin(f*PI)*.7)
				if pen:_drop(line,.17,INK)
				if code==1700:fx.arc(line+Y*.07,.29,.079,GOLD,u,2.57*f)
		1100,1101:
			if code==1100:
				for k in 3:
					_drop(torso+side*(k-1)*.32+u*.68,.077,GOLD if k<e.heat else INK)
				_thread(at+Y*2.87+X*.67,e.pos+Y*1.37,time,.067,FOAM,.06)
			else:
				for j in 9:
					var a:=u.rotated(Y,(j-4)*.143)
					_petal(at+a*3.8*f,a,.23+.28*f,MILK,.66)
		1200:
			for k in 3:fx.arc(at,1.86-.48*k,.073,PEARL,u.rotated(Y,time*4.+k),1.91)
		1300,1301:
			for k in 8:
				var a:=u.rotated(Y,TAU*k/8.+time*3.)
				_petal(at+a*(1.17 if code==1300 else 1.3*(1.-beat)),a,.29,MILK,.68)
		1401,1402,2100,2201:
			var tint:=INK if code==2100 else (MILK if code==2201 else BLOOD)
			_drop(at+Y*(.14+(1.-f*f)*3.1),.21,tint)
			if code==2201:_drop(e.pos+side*(idx-1)*.41+Y*3.18+u*.4,.122,GOLD)
			if beat>0.:_flower(at,v.reach*beat,7,tint)
		1500:
			var coin:=line+side*Pat.bend(v,v.reach*f)+Y*.38
			_box(coin,u.rotated(Y,TAU*f),.16,.16,.042,MILK)
			fx.arc(coin+Y*.046,.088,.048,GOLD)
		1502:
			_drop(at+Y*(1.-f)*1.8,.161,GOLD)
			fx.arc(at,.67*f,.045,MILK)
		1601:
			_thread(torso,line+Y*.5,time,.133,INK)
			for k in 5:_petal(line+Y*.43,u.rotated(Y,(k-2)*.24),.41,MILK,.21)
		1602:
			_box(at+Y*(1.-f)*.68,u,.24,.2,.084,GOLD)
			fx.arc(at,.29+f*(v.reach-.29),.067,MILK)
		1702:_thread(torso,e.retreat+Y*.31,time,.11,BLOOD,.27)
		1703:
			for j in 20:
				var a:=u.rotated(Y,j*TAU/20.)
				var q:Vector3=at+a*(v.inner+.375)
				if not Pat.passage(v,q):
					_petal(q,-a,.36,Color(BLOOD,.81),.34+f*1.91)
		1800,1801:
			var blade:=MILK if code==1800 or idx==1 else INK
			_thread(at+Y*.91,line+Y*.42,time,.085,blade,-.13)
			_petal(line,u,.38,GOLD)
		1802:_tablets(e)
		1803:
			var a:Vector3=e.black+u*.52+Y*1.47
			var b:Vector3=e.white+u*.52+Y*1.47
			_thread(a,b,time,.056,GOLD,1.36)
			for k in ["black","white"]:
				var q:Vector3=r._surface(e[k])
				var tint:Color=PEARL if k!=e.linked else GOLD
				fx.arc(q,.81,.082,tint,u,PI*.75)
				if k!=e.linked:_flower(q,.62,5,tint,time,.24)
			if e.age>=e.prepare:
				fx.arc(a,.49,.124,GOLD,side,PI*.5)
				fx.arc(b,.49,.124,MILK,-side,PI*.5)
		1901:
			for j in 3:fx.arc(at,.34+.54*j,.079,FOAM,u.rotated(Y,-time*3.+j),2.17)
		2000,2001,2003:
			if code==2000:
				for j in 6:
					var dir:=u.rotated(Y,(j-2.5)*.299)
					_thread(torso+dir,at+dir*4.78,time,.024,MILK,.16)
			elif code==2001:_flower(at,v.reach*(1.-f*.5),9,BLOOD,0.,.68)
			else:
				for j in [-1.,0.,1.]:_petal(at+u*1.4,u.rotated(Y,j*.28),f*3.82,Color(BLOOD,.48),.12)
		2101:
			var theta:=asin(1./2.53)
			fx.arc(at+Y*.06,2.56,.22,INK,u.rotated(Y,theta+f*(PI-theta)),f*(PI-theta))
		2102:
			_box(at+u*1.1+Y*(1.-f)*2.5,u,1.06,1.06,.16,Color("b22d39ac"))
		2209,2211:
			if code==2209:_aisle(r,e)
			if beat>0.:
				for j in 24:
					var a:=u.rotated(Y,j*TAU/24.)
					var p:=at+a*lerpf(v.reach,v.inner,beat)
					if not Pat.passage(v,p):_petal(p,-a,.45,FOAM,.94)


func _persist(r,e:Dictionary):
	var ground:Vector3=r._surface(e.pos) if e.court_id in [5,12,14,15,20] else Vector3.ZERO
	var u:Vector3=e.face
	var side:=Y.cross(u)
	var active:bool=e.mode in ["wind","recover"]
	if e.court_id in [5,12] and e.beached<=0.:
		fx.arc(ground,.56+fposmod(e.clock*.5,1.),.035,Color("ffaf9672"),-u,1.62)
	elif e.court_id==18:
		for body in [e.black,e.white]:fx.arc(body+Y*.056,.52,.52,Color("140d1e92"))
	else:
		var radius:float=Roster.ROWS[e.kind].r
		fx.arc(e.pos+Y*.055,radius*1.21,radius*1.21,Color("140d1e8a"))
		fx.arc(e.pos+Y*.052,radius*1.44,radius*.26,Color("190e253b"))
	match e.court_id:
		7:
			if e.glow>0.:
				for s in [-1.,1.]:_drop(e.pos+side*.541*s+Y*.73,.081,GOLD)
		9:
			if e.tear_time>0.:
				_drop(e.tear+Y*.34,.18,BLOOD)
				fx.arc(e.tear+Y*.106,.42,.043,MILK)
		11:
			if e.has("moonlit"):
				var q:Vector3=r._surface(e.moonlit)
				fx.arc(q,.89,.89,Color(BLOOD,.28))
				fx.arc(q,.89,.054,FOAM)
				if e.action_code==1100:fx.arc(q,.74,.09,MILK,u,PI*minf(1.,e.seal_time*2.))
		12:
			if e.eddy>0.:
				for j in 4:fx.arc(r._surface(e.pool),1.9-.38*j,.092,FOAM,u.rotated(Y,time*3.7+j),1.87)
		13:
			if e.get("scattered",false):
				for k in 12:
					var v:=u.rotated(Y,k*TAU/12.+time*4.)
					_petal(e.pos+v*.63+Y*(.43+.103*k),v,.28,MILK,.71)
		14:
			if e.dirge>0.:
				fx.arc(ground,4.,.061,PEARL)
				fx.arc(ground,fposmod(time*2.,4.),.042,Color(PEARL,.55))
		15:
			if e.turn>0.:fx.arc(ground,.89,.093,GOLD,u,PI*e.turn/.75)
		17:
			if e.crumple>0.:
				_figure(e.id+"/gown",17,e.decoy,u,"death",1.-e.crumple/.31,1,e.crumple/.31)
				live[e.id+"/gown"].node.scale.y*=maxf(.03,e.crumple/.31)
			if e.false_time>0.:
				var clip:="attack" if e.move_index==0 else "skill_%d"%(e.move_index+1)
				var f:float=.565*minf(1.,e.age/e.prepare)
				if e.age>e.prepare:f=.565+.435*clampf((e.age-e.prepare)/(e.finish-e.prepare),0.,1.)
				_figure(e.id+"/gown",17,e.decoy,u,clip if active else "idle",f if active else fposmod(e.clock*.5,1.),1,minf(1.,e.false_time*6.))
				for k in 3:
					var bobbin:Vector3=e.pos+Y*1.11+u*.44+side*(k-1)*.21
					_petal(bobbin,side.rotated(Y,time*(k+6)),.125,GOLD,.2)
		19:
			if e.flow>0.:
				var flow:Dictionary=e.current
				for k in 7:
					var from:Vector3=flow.p+Y.cross(flow.axis)*(k-3)*.4
					r._line(from,from+flow.axis*5.5,.175,Color(BLOOD,.25))
					_petal(r._surface(from+flow.axis*fposmod(time*2.+k*1.68,5.)),flow.axis,.52,FOAM,.34)
		20:
			for bud in e.buds:
				if not bud.alive:continue
				var p:Vector3=r._surface(bud.p)
				var grow:=smoothstep(0.,.34,e.age)
				_thread(ground,p,time,.085,BLOOD,.21)
				_flower(p,.51,6,Color("98233a"))
				_drop(p+Y*.39,.33*grow,BLOOD)
				_drop(p+Y*.82,.083,MILK)
				fx.arc(p,.54,.057,GOLD,u,PI*(1.-e.wind))
			if e.cut_window>0.:_drop(e.pos+u*.93+Y*1.23,.23,MILK)
		21:
			if e.ink_time>0.:
				var p:Vector3=r._surface(e.ink)
				fx.arc(p,1.06,.91,Color(INK,.64))
				_flower(p,.82,6,Color(BLOOD,.54),.31,.05)
			if e.stamp_time>0.:_seal(e.stamp,e.stamp_dir)
		22:
			for g in e.scars:
				r._line(g.p,g.p+g.axis*g.reach,g.span,Color(BLOOD,minf(.56,g.life)))
				for s in [-1.,1.]:
					var a:Vector3=g.p+Y.cross(g.axis)*s*g.span
					r._line(a,a+g.axis*g.reach,.023,FOAM)
			if active and e.action_code==2211 and e.mode=="wind":_aisle(r,e)
			if active and e.action_code==2205:
				var echo:Dictionary=e.volumes[0]
				var anim:="attack" if echo.has("span") else "skill_5"
				var t:=clampf(e.age/e.prepare*.565,0.,.69)
				_figure(e.id+"/echo",22,e.mirror+Y*.13,echo.axis,anim,t,2,.9*smoothstep(0.,.39,e.age)*smoothstep(0.,.51,e.finish-e.age))
			if active and e.action_code==2207:_pact(r,e)
			if e.porcelain>0.:
				_figure(e.id+"/porcelain",22,e.mirror,u,"skill_5",.34,3,1.)
				fx.arc(r._surface(e.mirror),.96,.064,PEARL,u,PI*e.porcelain/2.2)
				_thread(e.pos+Y,e.mirror+Y,time,.033,PEARL,.51)
	if active:
		for idx in e.volumes.size():_motif(r,e,e.volumes[idx],idx)

func sync(r):
	time=r.d.elapsed
	player=r.hero.global_position
	used.clear()
	var s:Dictionary=r.s
	var swing:=0.
	if s.has("last_page"):
		var p:Vector3=r._surface(s.last_page.at)
		var forward:Vector3=s.last_page.u
		var across:=Y.cross(forward)
		_box(p,forward,.86,.51,.065,BLOOD)
		_box(p+Y*.068,forward,.82,.48,.018,MILK)
		var centre:=p+Y*.091+across*.41
		_box(centre,forward,.384,.426,.019,BLOOD)
		centre+=Y*.024
		fx.arc(centre-forward*.207,.094,.094,MILK)
		fx.quad(centre-across*.065-forward*.13,centre+across*.065-forward*.13,centre+across*.24+forward*.318,centre-across*.24+forward*.318,MILK)
	if s.opening>0. and r.d.locked:
		var a:float=2.15-s.opening
		var u:Vector3=r.GATE
		var side:=Y.cross(u)
		var ring:Vector3=r.d.layout.boss+u*2.57
		swing=sin(maxf(0.,a-.57)*8.)*.29*smoothstep(0.,.56,s.opening)
		var shift:=sin(a*8.)*.52
		var bell:Vector3=r._surface(ring+side*shift)
		fx.arc(bell,1.27,.95,Color(INK,.68))
		fx.arc(bell,.84,.08,GOLD)
		fx.arc(bell,.56,.053,MILK)
		_drop(bell+Y*.117,.118,GOLD)
		var sedan:Vector3=r.d.layout.boss+u*1.61+side*4.9*(1.-smoothstep(0.,1.21,a))
		_figure("crimson_boss/arrival",16,r.ground(sedan),-u,"walk",fposmod(minf(a,1.21)*1.6,1.),4,smoothstep(0.,.73,s.opening))
	if r.d.boss_dead and s.clearing<1.15 and s.has("return_from"):
		var t:=smoothstep(0.,1.15,s.clearing)
		_figure("closing/reflection",22,s.return_from.lerp(s.return_to,t),s.bride_face,"walk",fposmod(time,1.),2,.75*(1.-t),1.-t*.81)
	r.world._landscape.afterglow(s.clearing,swing)
	for e in r.c.near:
		if e.dead or (r.d.locked and e.rank!=2) or not r.world.visible_at(e.pos):continue
		_persist(r,e)
	if s.lock_time>0.:
		var color:=GOLD if s.court_lock=="roll" else PEARL
		fx.arc(player+Y*.114,.59,.079,color)
		if s.court_lock=="bind":
			for k in 3:_thread(player+Z.rotated(Y,k*TAU/3.)*.61,player+Y*.69,time,.053,BLOOD,.035)
		if s.court_lock=="stun":_flower(player+Y*1.91,.4,5,MILK,time*6.)
	for key in live.keys():
		if not used.has(key):
			live[key].node.queue_free()
			live.erase(key)

