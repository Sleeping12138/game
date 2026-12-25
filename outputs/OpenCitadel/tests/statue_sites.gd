extends SceneTree
## godot --headless --fixed-fps 60 -s tests/statue_sites.gd
const Plan=preload("res://scripts/world/layout.gd")
const Sites=Plan.Statues
const Grid=Plan.Highlands
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	failures+=1
	if failures<=10:printerr("FAIL ",label)

func inspect(seed_number:int):
	var cfg=Plan.Settings.preset(3)
	cfg.map_width=240
	cfg.map_depth=240
	var plan:=Plan.new()
	var field:=plan.generate(seed_number,cfg)
	var before:=Plan.new()
	var bare:=before.generate(seed_number,cfg,true,false)
	check(not field.is_empty() and not bare.is_empty(),"compact terrain")
	if field.is_empty() or bare.is_empty():return
	var props:=plan.objects.duplicate()
	var occupied:={}
	var placed:=[]
	var grid:=Plan.Forest.new()
	grid._survey(field,props,false)
	for key in Sites.IDS:
		var id:String="statue_"+key
		var o:Dictionary=props.get(id,{})
		var label:="%d %s "%[seed_number,key]
		check(not o.is_empty(),label+"present")
		if o.is_empty():continue
		props.erase(id)
		check(not o.has("footing") and not o.has("lift"),label+"no podium")
		var center:=Grid.at(o.pos)
		var radius:=2 if seed_number==32 and key=="stag" else 1
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var j:=center+z*Grid.N+x
				check(absf(grid.height[j]-o.pos.y)<.001 and not grid.wet[j] and not grid.solid[j],label+"clear level base")
				if absi(x)<=1 and absi(z)<=1:occupied[j]=true
		for d in Grid.AROUND:
			check(grid.height[center+d*5]>-5.,label+"set back from void")
		var approach:Vector3=Vector3.FORWARD.rotated(Vector3.UP,o.yaw)
		for distance in [2.,3.]:
			var j:=Grid.at(o.pos+approach*distance)
			check(not grid.solid[j] and not grid.wet[j] and grid.height[j]>-5.,label+"clear approach")
		for other in placed:
			check(((o.pos-other)*Sites.FLAT).length()>(28. if seed_number==32 else 11.),label+"spacing")
		placed.append(o.pos)
		for obj in before.objects.values():
			if obj.kind in ["barrel","pot","crate","chest"]:
				check(((o.pos-obj.pos)*Sites.FLAT).length()>5.,label+"prop clearance")
	check(props==before.objects and field.spawns==bare.spawns and field.camps==bare.camps and field.mists==bare.mists,"encounters and loot unchanged")
	var changes:=0
	for t in field.tiles:
		if not t.has("ground"):continue
		var old:Dictionary=bare.tiles[t.id]
		check(old.trail==t.trail and old.levels==t.levels,"preserve roads and water")
		for z in 10:
			for x in 10:
				var n:=z*10+x
				var cell:=Grid.at(t.pos)+(z-5)*Grid.N+(x-5)
				if occupied.has(cell):
					check(t.ground[n]==grid.height[cell] and t.surface[n]==grid.height[cell],"neighbour seams")
					check(not t.trail[n] and t.depth[n]<=0.,"dry and off route")
				if t.ground[n]==old.ground[n]:continue
				check(occupied.has(cell) and absf(t.ground[n]-old.ground[n])<=grid.limit,"adjust within footprint only")
				if x>0 and x<9 and z>0 and z<9:
					changes+=1
					for delta in Grid.DIR:
						check(absf(grid.height[cell+delta]-grid.height[cell])<=grid.limit,"walkable transition")
	print("seed=",seed_number," sites=",placed.size()," adjusted cells=",changes)

func repair():
	var cfg=Plan.Settings.preset(3)
	cfg.map_width=240
	cfg.map_depth=240
	var plan:=Plan.new()
	var field:=plan.generate(32,cfg)
	var d:={"floor":1,"layout":field,"objects":plan.objects,"pos":field.spawn,"safe_pos":field.spawn,"enemies":{}}
	var original:=Vector3(13.5,1.8,70.5)
	d.objects.statue_stag={"kind":"statue","statue":"stag","used":false,"pos":original,"yaw":-1.02,"footing":.6,"lift":.3}
	var snapshot:=d.duplicate(true)
	Sites.restore(d)
	check(d.layout==snapshot.layout,"old terrain unchanged")
	for id in d.objects:
		if id!="statue_stag":check(d.objects[id]==snapshot.objects[id],"keep "+id)
	check(d.objects.statue_stag.pos!=original and not d.objects.statue_stag.has("footing"),"replace exposed plinth")
	var saved:=d.duplicate(true)
	Sites.restore(d)
	check(saved==d,"stable on next load")

func _initialize():
	for key in [32,1,72,108,111,118]:inspect(key)
	repair()
	print("Site checks=",checks," failures=",failures)
	quit(int(failures>0))
