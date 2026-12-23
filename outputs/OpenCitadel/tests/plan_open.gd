extends SceneTree
const Plan=preload("res://scripts/world/layout.gd")
func _initialize():
	var retry=0
	var fallback=0
	var n=0
	var left=0
	var right=0
	for i in range(1,502):
		var plan=Plan.new()
		var d=plan.generate(i)
		if d.is_empty() or not Plan.valid(d):
			printerr("Invalid ",i)
			quit(1)
			return
		if not d.open_field:
			printerr("Not a continuous field ",i)
			quit(1)
			return
		n+=1
		retry+=d.retries.size()
		fallback+=int(d.fallback)
		left+=d.tiles.size()
		right+=d.links.size()
		if d.spawns.size()!=Plan.Forest.FIELD_COUNT+1 or d.spawns.back().kind!="morgas" or d.spawns.back().pos!=d.boss or not plan.objects.has("portal"):
			printerr("Unexpected spawns or missing portal ",i)
			quit(1)
			return
		if i in [1,14,354]:print("Seed ",i," landmarks ",d.boss,plan.objects.shop.pos,plan.objects.forge.pos," ",d.tiles.size()," parcels ",d.links.size()," links ",d.retries)
	print("SEEDS OK ",n," retries=",retry," fallback=",fallback," mean terrain grids=",left/float(n)," mean links=",right/float(n))
	quit()
