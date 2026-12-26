extends SceneTree
const Feedback=preload("res://scripts/warrior_v3/feedback.gd")
const DT=1./60.
var checks=0
var failures=0
class World:
	func ground(_p:Vector3):
		return -1.75
func _initialize():
	run.call_deferred()
func check(v,what):
	checks+=1
	if not v:
		failures+=1
		print("FAIL ",what)
func run():
	var v=Feedback.new()
	root.add_child(v)
	var pos=Vector3(103.2,-1.75,51.1)
	var face=Vector3.FORWARD
	var combat={"d":{"ult":0.},"player":{"global_position":pos,"face":face},"run":{"settings":{}},"world":World.new()}
	v.setup(combat)
	var state={"action":0,"serial":0,"phase":0.,"angle":0.,"ratio":0.,"charging":false,"period":.175}
	var pts:=PackedVector3Array([pos,pos,pos+Vector3.UP,pos+Vector3.UP*1.2,pos])
	for tier in 3:
		combat.run.settings.environment_quality=tier
		var peak=0
		var rings=0
		var meshes=0
		var peak_time=0
		var full=0
		for id in range(1,7):
			var spec=load("res://data/warrior_v3/attack_0%d.tres"%id)
			v.cut()
			if id==5:
				state.action=0
				state.charging=true
				for f in 180:
					state.ratio=clampf(f/90.,0.,1.)
					v.update(DT,state,null,pts,false)
				check(v.rings.size()>0 and v.particles.size()>0,"charge")
				state.charging=false
			state.serial+=1
			state.action=id
			var active=0
			for frame in 46:
				state.phase=(frame/45.)
				state.angle=(state.phase-spec.active.x)/(spec.active.y-spec.active.x)*3.*TAU if id==6 else 0.
				var angle=state.angle if id==6 else state.phase*PI
				var axis=Vector3.LEFT
				var p=pos+Vector3.UP*.9+Vector3.UP.rotated(axis,angle)*1.2
				pts[2]=p+Vector3.RIGHT*.06
				pts[3]=p
				if frame==19: v.contact(p,spec)
				var start=Time.get_ticks_usec()
				v.update(DT,state,spec,pts,id in [4,5] and frame==24)
				var elapsed=Time.get_ticks_usec()-start
				peak_time=maxi(peak_time,elapsed)
				if v.history.size()>1:active+=1
				if frame==24 and id in [4,5]:
					check(v.dirt.visible_instance_count>0,"stones")
					if id==5:check(v.rings.size()>0,"shock")
				peak=maxi(peak,v.particles.size())
				rings=maxi(rings,v.rings.size())
				if v.ribbon.get_surface_count():
					var n=v.ribbon.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
					meshes=maxi(meshes,n)
					check(n>0,"mesh")
					check(v.ribbon.get_surface_count()==1,"batch")
				if id==6:full=maxi(full,v.history.size())
			check(active>0,"active stroke id="+str(id))
			state.action=0
			for frame in 36:
				v.update(DT,state,null,pts,false)
			check(v.particles.is_empty() and v.history.is_empty() and v.rings.is_empty() and not v.ribbon.get_surface_count() and not v.dirt.visible_instance_count,"drained")
		check(peak<=v.MAX_SPARKS[tier],"particle cap")
		print("TIER ",tier," max particles ",peak," rings ",rings," vertices ",meshes," wheel samples ",full," peak step us ",peak_time)
	v.cut()
	v.free()
	print("checks ",checks," failed ",failures)
	quit(1 if failures>0 else 0)
