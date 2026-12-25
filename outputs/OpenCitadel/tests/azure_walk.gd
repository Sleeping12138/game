extends SceneTree
## Real character controller replay, fixed 60 Hz. All positions except spawn
## are reached via the ordinary movement stick and collision resolution.
const Main:=preload("res://scenes/main.tscn")
const Cave:=preload("res://scripts/world/azure/plan.gd")
var app
var dir:=DirAccess.create_temp("cavern_replay")
var errors:=0
var steps:=0
var flooded:=0
var initial_hp:=0.
var checks:=0
var cells:={}
var solid:={}
var walk:={}
var shifts:=[Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]
var travel:=0.

func _initialize(): _start.call_deferred()
func check(value:bool,msg:String):
	checks+=1
	if not value:
		errors+=1
		printerr("FAIL ",msg," pos ",app.player.position)

func xy(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func _survey():
	for t in app.run.d.layout.tiles:
		for z in 8:
			for x in 8:
				var i:=(z+1)*10+x+1
				if t.ground[i]>=6. or t.depth[i]>0.:continue
				cells[Vector2i(t.cell)*8+Vector2i(x-4,z-4)]=true
		for f in t.decor:
			for form in Cave.shapes(f):
				var p:=xy(form[0])
				for z in range(-4,5):
					for x in range(-4,5):
						var q:=Vector2i(p.floor())+Vector2i(x,z)
						if p.distance_to(Vector2(q)+Vector2(.5,.5))<form[1]+.82:solid[q]=true
	for k in cells:
		if solid.has(k):continue
		var vacant:=true
		for side in shifts:
			if not cells.has(k+side):vacant=false
		if vacant:walk[k]=true

func _route(at:Vector2,dest:Vector2)->Array:
	var from:=Vector2i(at.floor())
	var last:=Vector2i(dest.floor())
	var prior:={from:from}
	var queue:=[from]
	var n:=0
	while n<queue.size() and not prior.has(last):
		var k:Vector2i=queue[n]
		n+=1
		for step in shifts:
			var next:Vector2i=k+step
			if prior.has(next) or not walk.has(next):continue
			queue.append(next)
			prior[next]=k
	var result:=[]
	if prior.has(last):
		while last!=from:
			result.push_front(Vector2(last)+Vector2(.5,.5))
			last=prior[last]
	return result

func _drive(destination:Vector2,tolerance:=.21):
	for i in 270:
		var pos:=xy(app.player.position)
		var delta:=destination-pos
		if delta.length()<tolerance: return true
		app.pad.stick=app.pad.view_xy(Vector3(delta.x,0.,delta.y).normalized())
		await physics_frame
		var after:=xy(app.player.position)
		travel+=after.distance_to(pos)
		steps+=1
		if app.player.in_water():flooded+=1
		if app.run.d.enemies.size()>0 or app.run.d.hp!=initial_hp or app.page()!="":return false
	return false

func _go(id:String,dest:Vector2):
	var route:=_route(xy(app.player.position),dest)
	check(not route.is_empty(),"find route "+id)
	for q in route:
		if not await _drive(q):
			check(false,"real movement blocked toward "+id+" "+str(q))
			return false
	app.pad.stick=Vector2.ZERO
	for i in 9:await physics_frame
	check(xy(app.player.position).distance_to(dest)<.6,"arrival "+id)
	check(app.player.is_on_floor() and app.world.visible_at(app.player.position),"floor and fog "+id)
	check(not app.run.d.locked and app.run.d.enemies.is_empty(),"no sealed arena "+id)
	print(id,": ",steps," ticks, ",roundi(travel)," metres, revealed ",app.run.d.seen.size()," tiles")
	return true

func _start():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for i in 3:await process_frame
	app.start_azure(354)
	var d:Dictionary=app.run.d
	for i in 5:await physics_frame
	check(d.floor==2 and d.enemies.is_empty() and d.layout.spawns.is_empty(),"empty cavern")
	initial_hp=d.hp
	check(app.player.is_on_floor() and not app.player.in_water(),"dry spawn")
	check(is_equal_approx(app.camera.fov,rad_to_deg(2*atan(app.camera.size/120.))),"forest lens")
	_survey()
	check(await _drive(Cave.HUB_POOL),"swim to deep centre")
	app.pad.stick=Vector2.ZERO
	for i in 30:await physics_frame
	check(flooded>30 and app.player.swim.in_water and app.player.position.y < -2.,"swim state over actual deep bed")
	check(app.save(),"save at depth")
	check(await _drive(Vector2.ZERO),"climb bank")
	app.pad.stick=Vector2.ZERO
	for i in 18:await physics_frame
	check(not app.player.in_water() and app.player.is_on_floor(),"dry after exit")
	var wet:=flooded
	for id in ["master","cache_b","shop","cache_c","summit","cache_a","forge"]:
		var dest:Vector3=d.layout.boss if id=="summit" else d.objects[id].pos
		if not await _go(id,xy(dest)):break
		if id=="cache_b":
			app.find_nearby()
			check(id in app.nearby,"reachable chest")
			app.pad.held["use"]=true
			app.interact(id)
			for frame in 90:await physics_frame
			app.pad.held.clear()
			check(d.objects[id].used,"open by holding interaction")
		if id in ["master","shop","forge"]:
			app.find_nearby()
			check(id in app.nearby,"interact "+id)
			app.interact(id)
			check(app.page()==id,"open "+id)
			app.back()
			check(app.page()=="","back "+id)
	check(flooded==wet and steps>3000,"dry routes and travel length")
	check(d.hp==initial_hp and d.enemies.is_empty(),"no fall damage or spawns")
	check(app.save(),"final save")
	print("Cavern travel ",roundi(travel)," m, ",steps," physics steps, ",flooded," in water; checks=",checks," failures=",errors)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit(int(errors>0))

