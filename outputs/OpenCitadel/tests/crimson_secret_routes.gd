extends "res://tests/crimson_generation.gd"
## Check the physical approach to the new relics on different generated maps.
const Secrets=preload("res://scripts/world/crimson/secrets.gd")
const Areas=preload("res://scripts/world/crimson/regions.gd")
func _initialize():
	var plan:=Crimson.new()
	for i in 100:
		current=3*65537+(354 if i==0 else (i-1)*7919)
		var layout:=plan.generate(current)
		if not check(unpack(layout),"parcel coverage"):continue
		landmarks(layout,plan.objects)
		routes(layout,plan.objects)
		var s:={"objects":plan.objects.duplicate(true),"layout":layout}
		var garden:=Districts.new(layout,s.objects)
		var theme:=Areas.new(garden,layout)
		check(theme.landmarks.size()==27+Areas.ROAD_MARKS.size(),"landmarks "+str(theme.landmarks.size()))
		Secrets.install(s,garden)
		check(s.objects.size()==plan.objects.size()+40,"object count "+str(s.objects.size()-plan.objects.size()))
		for t in Secrets.room_tiles():check(not garden.sections.has(t.cell),"annex isolated")
		var occupied:={}
		for id:String in s.objects:
			var o:Dictionary=s.objects[id]
			var p:Vector3=o.pos
			check(p.is_finite(),"finite "+id)
			if id.begins_with("exit_") or id.begins_with("gift_"):continue
			if id in ["door_veil","door_spring"]:
				check(samples[slot(p)].y>0. and is_equal_approx(samples[slot(p)].z,p.y),"underwater "+id)
				continue
			if o.kind!="court":continue
			var reachable:=false
			for off in [0,-1,1,W,-W,W-1,W+1,1-W,-W-1]:
				var j:int=slot(p)+off
				if walk[j]==2 and absf(samples[j].x-p.y)<1.32:reachable=true
			check(reachable and dry(slot(p)),"approach "+id+" "+str(p))
			check(not occupied.has(slot(p)),"overlap "+id+" "+str(occupied.get(slot(p))))
			occupied[slot(p)]=id
	print("Crimson secret routes seeds=100 checks=",checks," failures=",failures)
	quit(int(failures>0))
