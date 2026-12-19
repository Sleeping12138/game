extends SceneTree
const Run=preload("res://scripts/run/run.gd")
const World=preload("res://scripts/world/world.gd")
var loops=8
var times={}
var summary={}
func now(): return Time.get_ticks_usec()
func mark(category,start):
	if not times.has(category):times[category]=[]
	times[category].append(now()-start)
func _initialize(): runbench.call_deferred()
func report():
	for name in times:
		var t=times[name]
		t.sort()
		var avg=0.
		for v in t:avg+=v
		avg/=maxf(1,t.size())
		print(name," n=",t.size()," avg=",snapped(avg/1000.,.001)," median=",t[t.size()>>1]*.001," p95=",t[ceili(t.size()*.95)-1]*.001," p99=",t[ceili(t.size()*.99)-1]*.001," max=",t.back()*.001)
func runbench():
	var run=Run.new("user://world_perftest")
	for k in loops:
		for chosen in [101,1,14,354,2,3,4]:
			run.new_game(chosen)
			var world=World.new()
			root.add_child(world)
			var hero=CharacterBody3D.new()
			root.add_child(hero)
			var start=now()
			world.setup(run)
			mark("setup_random",start)
			summary[chosen]=[world._tiles.size(),world._props.size(),world.find_children("*","CollisionShape3D",true,false).size(),world.find_children("*","MultiMeshInstance3D",true,false).size()]
			var d=run.d
			var p = d.pos
			for i in 180:
				start=now()
				d.elapsed+=1./60
				world.tick(1./60,hero)
				mark("idle",start)
			for idx in 8:
				var t=d.layout.tiles[idx]
				for i in 100:
					d.elapsed+=1./60
					hero.position=p.lerp(t.pos,i*.01)
					start=now()
					world.tick(1./60,hero)
					mark("move",start)
				p=t.pos
			for t in d.layout.tiles:
				d.elapsed+=1./60
				hero.position=t.pos
				start=now()
				world.tick(.4,hero)
				mark("teleport",start)
			world.free()
			hero.free()
			await process_frame
	print(summary)
	report()
	quit()
