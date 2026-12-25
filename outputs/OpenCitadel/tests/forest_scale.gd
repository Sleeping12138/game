extends "res://tests/retired_roster_test.gd"
## Compare like-for-like terrain samples. Mount both sizes through World and
## Combat, then read the slot through a fresh Run to test persisted state.
const Plan=World.Plan
class ForcedFallback extends "res://scripts/world/layout.gd":
	func _random_floor(flat=false):
		return super._random_floor(true) if flat else false

func restore_check(run:Run, path:String, count:int):
	var combat:=mount(run)
	var d:=run.d
	var id:String=d.layout.spawns[count-2].id
	check(d.enemies.size()==count,"live roster %d"%count)
	d.enemies.erase(id)
	d.defeated[id]=true
	d.kills=1
	var terrain_hash:=hash(d.layout.tiles)
	var spawn_hash:=hash(d.layout.spawns)
	combat.get_parent().free()
	check(run.save(),"persist %d"%count)
	var loaded:=Run.new(path)
	check(loaded.restore(),"load %d"%count)
	combat=mount(loaded)
	d=loaded.d
	check(hash(d.layout.tiles)==terrain_hash and hash(d.layout.spawns)==spawn_hash,"same terrain and spawn IDs on load")
	check(d.enemies.size()==count-1 and d.kills==1 and not d.enemies.has(id),"no refill or resurrection")
	check(d.enemies.has("morgas") and d.layout.guardians.size()==4,"shrine preserved")
	combat.get_parent().free()

func compare_maps(key:int, path:String):
	var samples:=[]
	for width in [340,480]:
		var cfg=Plan.Settings.preset(4)
		if width==340:
			cfg.map_width=width
			cfg.map_depth=width
		var run:=Run.new(path)
		run.new_game(key)
		var plan:=Plan.new()
		var layout:=plan.generate(key,cfg)
		run.d.layout=layout
		run.d.objects=plan.objects
		check(layout.terrain.map_width==width and layout.terrain.map_depth==width,"map extent")
		check(layout.validation.ok and not layout.fallback,"seed %d connected"%key)
		var count:=181 if width==340 else 361
		check(layout.spawns.size()==count and Plan.Forest.population(layout)==count-1,"area-specific population")
		check(layout.camps.size()==(10 if width==340 else 20) and layout.guardians.size()==4,"camps and blessings")
		if width==480:
			var outer:=[0,0,0,0]
			for s in layout.spawns:
				if s.kind=="morgas":continue
				var p:=Vector2(s.pos.x,s.pos.z)
				if p.length()>130.:outer[int(p.x>0.)+2*int(p.y>0.)]+=1
			check(outer.min()>=10 and outer[0]+outer[1]+outer[2]+outer[3]>=120,"outer forest occupied on all sides")
			print("seed=",key," beyond 130 m per quadrant=",outer)
		samples.append(layout.validation)
		if key==354:restore_check(run,path,count)
	var footprint:float=float(samples[1].cells)/samples[0].cells
	var walkable:float=float(samples[1].accessible)/samples[0].accessible
	check(footprint>1.95 and footprint<2.05,"double land footprint")
	check(walkable>1.85 and walkable<2.15,"double reachable area")
	print("seed=%d land=%.3f reachable=%.3f"%[key,footprint,walkable])

func verify():
	var temp:=DirAccess.create_temp("forest_scale")
	var path:=temp.get_current_dir()
	for key in [354,14,888]:
		compare_maps(key,path)
	var fallback:=ForcedFallback.new().generate(11)
	check(fallback.get("fallback",false) and fallback.validation.ok and fallback.spawns.size()==361,"fallback also has a full, accessible forest")
	check(Plan.Forest.population({})==180 and Plan.Forest.population({"terrain":{"map_width":352,"map_depth":352}})==180,"legacy upper limit")
	print("Forest scale checks=",checks," failures=",failed)
	quit(int(failed>0))
