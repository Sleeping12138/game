extends SceneTree
const Plan=preload("res://scripts/world/azure/plan.gd")
const Pop=preload("res://scripts/world/azure/population.gd")
var errors:=0
var checks:=0
var seed_id:=0
func check(ok:bool,subject:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<=20:printerr("FAIL ",seed_id," ",subject)

func _initialize():
	var args:=OS.get_cmdline_user_args()
	var samples:=int(args[0]) if args else 16
	var plan:=Plan.new()
	var maxes:={}
	for j in samples:
		seed_id=[354,145,0,1,2,16][j] if j<6 else j*7919+11
		var s:=65537+seed_id
		var layout:=plan.generate(s)
		check(layout.hollows.size()==2,"secret count")
		for room in layout.hollows:
			check(plan.seen[Plan.cell(floori(room.prize.x),floori(room.prize.z))]>0,"prize out of reach")
		for key in ["dew_cap","supply","ore_bloom"]:
			check(plan.objects.has(key+"_a") and plan.objects.has(key+"_b"),"missing "+key)
		check(Pop.populate(layout,s,true,plan.objects),"population")
		var after:=Pop.new()
		after._survey(layout,plan.objects,Vector3.INF)
		for room in layout.hollows:
			check(after.route[Pop.cell(room.prize)]!=0,"route lost during grading "+room.kind)
		# The short ramp between the old loading rig and the active line
		# must work head-on, including when the shutter is uphill of it.
		var mine:=after.district("mine")
		var safe:=true
		for z in range(9,15):
			var i:=mine+z*Pop.W
			if absf(after.h[i]-after.h[i+Pop.W])>.36:safe=false
		check(safe,"step from mine to track")
		var distances:={}
		for group in [["entry",11],["entry",12],["grove",14],["mine",10],["sink",22],["lode",17],["heart",23]]:
			var nearest:=INF
			for actor in layout.spawns:
				if actor.kind!="abyss_%02d"%group[1]:continue
				var q:Vector3=actor.pos
				if actor.has("rail_end"):q=q.lerp(actor.rail_end,.5)
				nearest=minf(nearest,Vector2(q.x,q.z).distance_to(layout.regions[group[0]].center))
			distances[group[1]]=snappedf(nearest,.1)
			check(nearest<=20.,"%s %s distance %.2f"%[group[0],group[1],nearest])
			maxes[group[1]]=maxf(maxes.get(group[1],0.),nearest)
		if not j:print("seed 354 ",distances," rooms ",layout.hollows)
	print("Districts ",samples," checks=",checks," failures=",errors," maxima=",maxes)
	quit(int(errors>0))
