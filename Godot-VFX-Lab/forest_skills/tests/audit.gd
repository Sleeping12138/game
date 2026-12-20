extends SceneTree
const Demo=preload("res://forest_skills/demo.gd")
const Book=preload("res://forest_skills/book.gd")
var fails:=0
var frames:=0
var demo=Demo.new()
var peak:=[0,0,0]

func _initialize():
	call_deferred("run")

func verify(ok:bool,context:String):
	if not ok:
		fails+=1
		if fails<=15: push_error(context)

func signature():
	var m:ImmediateMesh=demo.cast._brush
	if m.get_surface_count()==0: return 0
	var rows=m.surface_get_arrays(0)
	return hash([rows[Mesh.ARRAY_VERTEX],rows[Mesh.ARRAY_COLOR]])

func run():
	root.add_child(demo)
	var start:=Time.get_ticks_msec()
	var names:Dictionary={}
	var kinds:Dictionary={}
	for id in range(1,39):
		demo.select(id)
		var f=demo.cast
		names[Book.ROWS[id][0]]=true
		kinds[demo.spec.species]=true
		verify(f.wind>=.3 and f.duration>f.wind+f.flight,"timing %d"%id)
		verify(demo.skeleton.find_bone("head")!=-1,"rig %d"%id)
		if id in [11,12,26]: verify(demo.gear!=null,"missing mesh on %d"%id)
		for quality in 3:
			f.quality=quality
			var n:=0
			for rate in [30,60]:
				for i in ceili(f.duration*rate):
					demo.sample(float(i)/rate)
					frames+=1
					if f.vertices>0:
						n+=1
						peak[quality]=maxi(peak[quality],f.vertices)
						verify(f._brush.get_surface_count()==1 and f.vertices%3==0,"bad surface %d"%id)
						var bounds:AABB=f._brush.get_aabb()
						verify(bounds.is_finite() and bounds.size.length()<40.,"bounds %d @%d"%[id,i])
					if id==38 and f.u>=2.08 and f.u<3.08:
						verify(f.ghost.visible and is_equal_approx(f.ghost.position.z,8.-(f.u-2.08)*8.) and f.pos.is_equal_approx(f.end),"ghost %d"%i)
			verify(n>10,"absent effect %d"%id)
			demo.sample(demo.spec.peak)
			var saved=signature()
			verify(saved!=0,"peak %d"%id)
			demo.sample(.071)
			demo.sample(demo.spec.peak)
			verify(saved==signature(),"non-deterministic seek %d q%d"%[id,quality])
			demo.hit=false
			demo.sample(f.wind+f.flight+.16)
			demo.hit=true
			demo.sample(f.duration)
			verify(f.vertices==0 and (not f.ghost or not f.ghost.visible),"tail %d"%id)
		if id==26:
			demo.sample(f.wind+2.49)
			verify(not demo.gear.visible and not demo.babies[0][0].visible,"egg premature")
			demo.sample(f.wind+2.65)
			verify(demo.babies[0][0].visible and demo.babies[1][0].visible,"egg missing babies")
		if demo.ALTERNATE.has(id):
			demo.alternate=true
			if demo.BREAK_AT.has(id):
				var broken:float=f.wind+demo.BREAK_AT[id]
				demo.sample(broken+.15)
				verify(f.vertices>0,"missing break particles %d"%id)
				demo.sample(broken+.62)
				verify(f.vertices==0,"break did not clear %d"%id)
				if id==26:
					demo.sample(f.wind+2.8)
					verify(not demo.babies[0][0].visible and not demo.babies[1][0].visible,"broken egg hatched")
			else:
				demo.sample(f.wind+f.target.z/(8. if id==35 else 5.))
				verify(demo.subject.position.y>1. and not f.hit,"jump missed %d"%id)
			demo.alternate=false
		demo.sample(demo.spec.peak)
		f.cancel()
		f.sample(.1,Vector3.ZERO,Vector3.ZERO)
		verify(f.vertices==0 and f._brush.get_surface_count()==0 and (not f.ghost or not f.ghost.visible),"cancel %d"%id)
		print("OK %02d %s"%[id,Book.ROWS[id][0]])
	verify(kinds.size()==15 and names.size()==38,"catalog")
	var fx=demo.cast
	fx.configure(Book.profile(38,3.8))
	fx.sample(fx.wind+fx.flight+1.28,fx.end,Vector3.ZERO)
	verify(not fx.ghost.visible,"short charge")
	fx.configure(Book.profile(36))
	for quality in 3:
		fx.quality=quality
		for t in [1.2,1.63]:
			fx.sample(t,Vector3.ZERO,Vector3.ZERO)
			var v=fx._brush.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for p in v:
				if p.z>2.55 and p.z<9.55 and p.y<.12:
					verify(absf(p.x)>1.36 and absf(p.x)<3.45,"corridor %s"%str(p))
	print("AUDIT creatures=%d skills=%d variants=7 sampled_frames=%d max_vertices=%s failed=%d time_ms=%d"%[kinds.size(),names.size(),frames,peak,fails,Time.get_ticks_msec()-start])
	quit(1 if fails else 0)
