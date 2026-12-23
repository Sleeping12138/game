extends SceneTree
## Headless visual regression using tilted terrain and a rotated combat frame.
## Each sample starts from a saved-style snapshot. No inspection of demo scenes.
const Display=preload("res://forest_skills/display.gd")
const Model=preload("res://forest_skills/model.gd")
const Book=preload("res://forest_skills/book.gd")
const Stats=preload("res://data/enemies.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const ORIGIN=Vector3(5.,2.,-2.)
const FACE=Vector3(.6,0.,.8)
class Hill extends RefCounted:
	var seen:=true
	var ledge:=INF
	func ground(p:Vector3)->float: return 2.+(p.x-5.)*.13-(p.z+2.)*.05
	func visible_at(_p:Vector3)->bool: return seen
	func continuous(a:Vector3,b:Vector3)->bool: return (b-a).dot(FACE)<ledge

var display:=Display.new()
var c:={"world":Hill.new(),"rules":Hill.new(),"state":{"casts":[]},"d":{"enemies":{}},
		"actors":{},"player":Node3D.new(),"run":{"settings":{}},"trails":null}
var errors:=0
var checks:=0
var frames:=0
var peak:=0
var rates:=[30,60] if "--dense" in OS.get_cmdline_user_args() else [12]

func _initialize():
	run.call_deferred()

func verify(ok:bool,context:String):
	checks+=1
	if not ok:
		if errors<16: push_error(context)
		errors+=1

func mount(kind:String):
	var body:=Node3D.new()
	var model:=Model.new()
	var profile:Dictionary=Stats.TYPES[kind]
	body.add_child(model)
	model.setup(kind,profile.h,profile.r,profile.rank==1)
	body.position=ORIGIN
	root.add_child(body)
	c.actors[kind]={"body":body,"model":model}
	c.d.enemies[kind]={"pos":ORIGIN,"eggs":0,"aggro":false,"phase":1,"mode":"idle","time":0.}
	var e:Dictionary=c.d.enemies[kind]
	var size:float=[1.,1.7,2.0][profile.rank]
	var mesh_size:=Model.BABY_SCALE if kind=="spiderling" else size
	model.pose(FACE,.25,0.,0.,0.,0.,0.,e)
	verify(model.player.current_animation=="idle" and model.rig.find_bone("head")>=0,kind+" rig")
	verify(model.figure.scale.is_equal_approx(Vector3.ONE*mesh_size) and model.figure.position.is_zero_approx(),kind+" idle size and footing")
	model.pose(FACE,.25,0.,.38,0.,0.,0.,e)
	verify(model.player.current_animation=="walk" and model.global_basis.z.is_equal_approx(FACE),kind+" walk")
	verify(model.figure.scale.is_equal_approx(Vector3.ONE*mesh_size),kind+" walk size")
	verify(is_equal_approx(model.bar.position.y,profile.h*size+.39),kind+" health bar height")
	if profile.rank>0:
		model.pose(FACE,.25,0.,0.,0.,0.,.6,e)
		verify(is_equal_approx(model._coat.get_shader_parameter("flash"),.6),kind+" hit flash")
		model.pose(FACE,.25,0.,0.,0.,0.,0.,e)
		verify(is_zero_approx(model._coat.get_shader_parameter("flash")),kind+" flash clears")
	model.set_hp(.38,false)
	verify(model.bar.visible==(kind!="morgas") and is_equal_approx(model.bar.material_override.get_shader_parameter("fraction"),.38),kind+" hp")

func make_cast(id:int)->Dictionary:
	var a:=Book.profile(id if id!=39 else 8)
	var kind:String=Book.MODELS[a.species] if id!=39 else "spiderling"
	if id==39:
		a.id=39
		a.wind=.65
		a.end=Z*1.05
		a.duration=1.68
	var point:Vector3=ORIGIN+Basis(Y,atan2(FACE.x,FACE.z))*a.end
	point.y=c.world.ground(point)
	a.merge({"uid":id,"owner":kind,"origin":ORIGIN,"face":FACE,"point":point,
		"dist":a.end.x if id==18 else a.end.z,"hit":false,"hits":{},"broken":-1.,"t":0.,
		"start":ORIGIN+Y*.79,"stop":point+Y*.76,"ally":"goblin_guard" if id==31 else "",
		"from":ORIGIN,"from_yaw":-FACE,"released":false})
	return a

func draw(a:Dictionary,t:float):
	a.t=t
	a.released=t>=a.wind
	var model:Model=c.actors[a.owner].model
	var e:Dictionary=c.d.enemies[a.owner]
	e.phase=3 if a.id>=37 else 2 if a.id>=35 else 1
	var q:=clampf((a.t-a.wind)/maxf(.001,a.flight),0.,1.)
	e.pos=ORIGIN
	if a.id in [1,2,4,10,13,17,18,20,22,34,38]:
		e.pos=ORIGIN.lerp(a.point,q)
		if a.id in [1,4]: e.pos.y+=4.2*q*(1.-q)
	if a.id==26: e.eggs=int(t>=a.wind)
	if a.id==31: c.d.enemies.goblin_guard.pos=a.point+X*.22
	c.actors[a.owner].body.position=e.pos
	c.player.position=a.point
	model.pose(FACE,t,0.,0.,0.,0.,0.,e,a)
	display.sync(c)
	frames+=1
	var f=display.active.get(a.uid)
	if not f or not f.vertices: return 0
	var bounds:AABB=f._brush.get_aabb()
	verify(f._brush.get_surface_count()==1 and bounds.is_finite() and bounds.size.length()<40.,"geometry %d @%.2f"%[a.id,t])
	peak=maxi(peak,f.vertices)
	return f.vertices

func signature(f)->int:
	if not f.vertices: return 0
	var data:Array=f._brush.surface_get_arrays(0)
	return hash([data[Mesh.ARRAY_VERTEX],data[Mesh.ARRAY_COLOR]])

func sample_cast(id:int):
	var a:=make_cast(id)
	c.state.casts=[a]
	var model:Model=c.actors[a.owner].model
	for quality in 3:
		c.run.settings.environment_quality=quality
		for rate:int in rates:
			var visible_frames:=0
			for i in range(ceili(a.duration*rate)):
				if draw(a,float(i)/rate)>0: visible_frames+=1
			verify(visible_frames>3,"empty cast %d q%d"%[id,quality])
		draw(a,a.wind*.62)
		var f=display.active[id]
		verify(f.rig==model.rig and f.global_basis.z.is_equal_approx(FACE),"bone binding %d"%id)
		verify(model.player.current_animation=="attack","attack %d"%id)
		var p:Vector3=f.to_global(f.floor_at(Vector3(.5,.1,1.5)))
		verify(is_equal_approx(p.y,c.world.ground(p)+.1),"surface %d"%id)
		draw(a,a.peak)
		var saved:=signature(f)
		draw(a,.076)
		draw(a,a.peak)
		verify(saved!=0 and signature(f)==saved,"seek %d"%id)
		a.hit=true
		draw(a,a.wind+a.flight+.105)
		a.hit=false
		if id==38:
			draw(a,a.wind+a.flight+1.45)
			verify(f.ghost.visible and is_equal_approx(f.ghost.position.z,6.),"reverse charge")
			verify(f.ghost.scale.is_equal_approx(model.figure.scale),"spirit matches Morgas size")
			var p0:Vector3=f.ghost.global_position
			verify(is_equal_approx(p0.y,c.world.ground(p0)),"spirit terrain")
		if id==31: verify(f.to_global(f.target).is_equal_approx(c.d.enemies.goblin_guard.pos),"moving ward")
		if id in [7,25,26,31]:
			a.broken=.19
			verify(draw(a,a.wind+.2)>0,"break %d"%id)
			a.broken=.56
			verify(draw(a,a.wind+.6)==0,"break clears %d"%id)
			a.broken=-1.
	if id in [7,11,12,19,30]:
		a.impact_at=a.flight*.31
		a.impact=a.start.lerp(a.stop,.31)
		draw(a,a.wind+a.impact_at+.03)
		var shot=display.active[id]
		verify(shot.to_global(shot.aim).is_equal_approx(a.impact) and shot.flight==a.impact_at,"early impact %d"%id)
	if id==26:
		draw(a,a.wind+.1)
		verify(model._sacs.size()==2 and not model._sacs[0].visible and model._sacs[1].visible,"first sac")
		var e:Dictionary=c.d.enemies[a.owner]
		e.eggs=2
		model.pose(FACE,a.t,0.,0.,0.,0.,0.,e)
		verify(not model._sacs[1].visible,"second sac")
		e.eggs=0
		model.pose(FACE,0.,0.,0.,0.,0.,0.,e)
		verify(model._sacs[0].visible and model._sacs[1].visible,"fresh brood")
	if id in [11,12]:
		draw(a,a.wind)
		verify(not model._arrow.visible,"one arrow %d"%id)
		model.pose(FACE,0.,0.,0.,0.,0.,0.,c.d.enemies[a.owner])
		verify(model._arrow.visible,"arrow restored")
	if id==37:
		a.hit=true
		a.hits={0:true,1:false}
		draw(a,a.wind+1.22)
		var miss:=signature(display.active[id])
		a.hits[1]=true
		draw(a,a.wind+1.22)
		verify(signature(display.active[id])!=miss,"independent second impact")
	if id==38:
		a.dist=3.8
		draw(a,a.wind+a.flight+1.31)
		verify(not display.active[id].ghost.visible,"short charge")
	var released=display.active[id]
	c.state.casts.clear()
	display.sync(c)
	verify(display.active.is_empty() and not released.rig and not released.visible and released.vertices==0,"cancel %d"%id)

func terrain_and_phase():
	var fault:=make_cast(28)
	c.rules.ledge=2.5
	c.state.casts=[fault]
	draw(fault,fault.wind+.95)
	var f=display.active[28]
	verify(f.clipped_fault and f.fault_limits[0]<=2.51 and f.fault_limits[30]==6.,"cliff stops wave")
	var bounded:=true
	for p:Vector3 in f._brush.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.z>3.: bounded=false
	verify(bounded,"no crest across ledge")
	c.rules.ledge=INF
	c.state.casts.clear()
	display.sync(c)
	var e:Dictionary=c.d.enemies.morgas
	var model:Model=c.actors.morgas.model
	for skill in [{},make_cast(33)]:
		var looks:={}
		for stage in range(1,4):
			e.phase=stage
			model.pose(FACE,1.,0.,0.,0.,0.,0.,e,skill)
			looks[signature(model._crown)]=true
		verify(looks.size()==3 and not looks.has(0),"crown follows actual stage")

func run():
	root.add_child(c.player)
	root.add_child(display)
	root.add_child(Camera3D.new())
	for kind in Book.MODELS.slice(1): mount(kind)
	mount("spiderling")
	# The hero can move behind a stationary enemy between consecutive frames.
	for offset in [X,Z]:
		c.player.position=ORIGIN+offset
		display.sync(c)
		for kind in c.actors:
			if Stats.TYPES[kind].rank==0: continue
			var coat=c.actors[kind].model._coat
			verify(coat.get_shader_parameter("hero")==c.player.global_position,kind+" tracks hero")
	for id in range(1,Book.ROWS.size()): sample_cast(id)
	terrain_and_phase()
	for id in [25,26,28,31,35,38]:
		var a:=make_cast(id)
		a.t=a.wind*.78
		c.state.casts.append(a)
	display.sync(c)
	verify(display.active.size()==6,"concurrent casts")
	c.world.seen=false
	display.sync(c)
	verify(display.active.is_empty() and display._idle.size()==Display.MAX_IDLE,"hide and cap pool")
	c.state.casts.clear()
	c.state.merge({"poison":3,"poison_next":.35,"poison_age":1.65,"mark":2.1,"web":1.4})
	display.sync(c)
	var status_3:=display._hero.vertices
	c.state.poison=1
	display.sync(c)
	verify(status_3>display._hero.vertices and display._hero.vertices>0,"independent hero status")
	c.state.poison=0
	c.state.mark=0.
	c.state.web=0.
	display.sync(c)
	verify(display._hero.vertices==0,"status cleared")
	print("FOREST ART models=22 + spiderling skills=56 + bite checks=%d frames=%d peak=%d failed=%d"%[checks,frames,peak,errors])
	quit(1 if errors else 0)
