extends SceneTree
## Validate all four resource presets, including deterministic object placement.
const Plan=preload("res://scripts/world/layout.gd")
const seeds=[1,2,3,5,8,14,354,888,1012,8871,43412,112403]
var failures:=0
var checks:=0
func check(ok:bool,n:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",n)

# Compare the default forest with the same world before the grouped planting pass.
func check_groves(layout:Dictionary, objects:Dictionary):
	var settings=Plan.Settings.preset(4)
	settings.tree_density=1.
	var base:=Plan.new()
	var prior:=base.generate(354,settings)
	check(layout.spawns==prior.spawns and objects==base.objects,"preserve encounters and objects")
	var total:=0
	var groups:=0
	for t in layout.tiles:
		if t.has("block") and t.prop=="pine":total+=1
		if not t.has("forest"):continue
		var old:PackedVector3Array=prior.tiles[t.id].forest
		total+=t.forest.size()
		for p in old:check(t.forest.has(p),"preserve original grove trees")
		if t.forest.size()<=old.size():continue
		if t.forest.size()>=5:groups+=1
		for p in t.forest:
			if old.has(p):continue
			var q:Vector3=t.pos+p
			var delta:Vector3=q-layout.boss
			check(Vector2(q.x,q.z).length()>=13. and maxf(absf(delta.x),absf(delta.z))>=9., "clear glade and arena")
			var i:=(floori(p.z)+5)*10+floori(p.x)+5
			check(t.depth[i]<=0. and t.trail[i]==0, "dry ground off the trail")
			for offset in [-11,-10,-9,-1,1,9,10,11]:
				check(t.trail[i+offset]==0, "leave trail edges clear")
	check(total>=1250 and total<=1550 and groups>=20,"default density and clustered stands")
	print("seed=354 total trees=",total," dense stands=",groups)

func _initialize():
	for preset in range(1,5):
		var times:=[]
		var signatures:={}
		var retries:=0
		var repaired:=0
		var min_span:=INF
		var max_span:=0.
		for key in seeds:
			var g:=Plan.new()
			var config=Plan.Settings.preset(preset)
			var start:=Time.get_ticks_usec()
			var l:=g.generate(key,config)
			var ms:=(Time.get_ticks_usec()-start)/1000.
			if l.is_empty():
				check(false,"empty layout "+str([preset,key]))
				continue
			times.append(ms)
			var ref:=Plan.new()
			var again:=ref.generate(key,config)
			check(again==l and g.objects==ref.objects,"repeat "+str([preset,key]))
			check(l.terrain.world_seed==key and l.spawn==Vector3.ZERO and not l.fallback,"seed "+str([preset,key]))
			var v:Dictionary=l.validation
			var relief:float=v.high-v.low
			min_span=minf(min_span,relief)
			max_span=maxf(max_span,relief)
			retries+=l.retries.size()
			repaired+=v.repairs
			var signature:=0
			var wet:={}
			var canopy:=0
			var heights:={}
			var cliff:=0.
			for t in l.tiles:
				check(t.get("prop","")!="ruin" and (not t.has("block") or t.get("prop","")=="pine"),"no field columns or reserved blocks")
				if not t.has("ground"):continue
				signature=hash([signature,t.ground,t.depth,t.levels,t.forest])
				canopy+=t.forest.size()
				for z in 8:
					for x in 8:
						var i:=(1+z)*10+1+x
						var h:float=t.ground[i]
						heights[snappedf(h,.01)]=true
						if t.depth[i]>0.:wet[t.levels[i]]=true
						if t.ground[i+1]> -5.:cliff=maxf(cliff,absf(h-t.ground[i+1]))
						if t.ground[i+10]> -5.:cliff=maxf(cliff,absf(h-t.ground[i+10]))
			check(l.spawns.size()==Plan.Forest.FIELD_COUNT+1 and l.spawns.back().pos==l.boss and g.objects.has("portal"),"forest roster and portal")
			check(v.ok and v.targets>=5 and v.low>=config.min_height-.01 and v.high<=config.max_height+.01,"map height, routes")
			check(wet.size()>=3 and canopy>0,"water and forest")
			if preset>=3:
				check(heights.size()>100 and relief>=50.4 and cliff>=8. and l.has("lookout"),"large relief "+str([preset,key,relief,heights.size(),cliff]))
			if preset==1:check(relief<9.,"prairie")
			signatures[signature]=true
			print("preset=%d seed=%d %.2f ms low=%.2f high=%.2f span=%.2f steepest=%.2f levels=%d pines=%d repairs=%d retries=%d"%[preset,key,ms,v.low,v.high,relief,cliff,heights.size(),canopy,v.repairs,l.retries.size()])
			if preset==4 and key==354:check_groves(l,g.objects)
			if key==354:
				config.grass_density=0.
				config.tree_density=0.
				var sparse:=Plan.new()
				var sample:=sparse.generate(key,config)
				check(sample.spawns==l.spawns and g.objects==sparse.objects,"spawns and objects independent of vegetation")
				for t in sample.tiles:
					if t.has("ground"):
						var old=l.tiles[t.id]
						check(t.ground==old.ground and t.depth==old.depth and t.levels==old.levels,"density leaves terrain fixed")
		check(signatures.size()==seeds.size(),"unique maps")
		times.sort()
		print("SUMMARY preset=%d n=%d mean=%.2f range=%.2f..%.2f span=%.2f..%.2f retries=%d repairs=%d"%[preset,times.size(),times.reduce(func(a,b):return a+b,0.)/times.size(),times[0],times[-1],min_span,max_span,retries,repaired])
	var custom=Plan.Settings.preset(4)
	custom.map_width=320
	custom.map_depth=304
	custom.cell_size=2
	custom.chunk_size=16
	custom.world_seed=354
	custom.height_step=.45
	custom.auto_step_height=.29
	var expanded=Plan.new().generate(44,custom)
	check(expanded.terrain.world_seed==354 and expanded.tiles.size()>540 and expanded.validation.ok,"non-default grid, height and seed")
	print("checks=",checks," failures=",failures)
	quit(int(failures!=0))
