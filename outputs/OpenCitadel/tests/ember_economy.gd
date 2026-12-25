extends SceneTree
## Matched seeds, no purchases or XP choices, one learned technique, empty
## bag. Generic enemies use the original three independent loot draws.
const Run=preload("res://scripts/run/run.gd")
const Roster=preload("res://scripts/combat/ember/roster.gd")
const SAMPLES=1024
var temp:=DirAccess.create_temp("kiln_gold")
var run=Run.new(temp.get_current_dir())
var errors:=0
func _initialize():
	call_deferred("probe")

func probe():
	var totals=[]
	for mode in [false,true]:
		var t={"coins":0.,"potions":0.,"books":0.,"gear":0.,"elite_gear":0.,"normal_value":0.,"sales":0.,"bag_free":0.,"overflow":0.,"forges":0.,"empty_elites":0.}
		for n in SAMPLES:
			run.new_preview(n+1,3)
			var d:Dictionary=run.d
			d.layout={"biome":"ember","ember_encounters":true} if mode else {}
			d.skills=[{"id":"wave","level":1}]
			var gear:=0
			for i in range(1,24):
				var id="kiln_%02d"%i
				var kind=Roster.slug(i) if mode else "baseline"
				var rank=int(i>=17)
				d.enemies[id]={"id":id,"kind":kind,"rank":rank,"dead":true,"owner":""}
				if i==23:d.enemies.kiln_25={"dead":true}
				var serial:int=d.serial
				if not run.kill(id,kind,rank,Vector3.ZERO):errors+=1
				for index in range(serial+1,d.serial+1):
					var key="loot_%s.%d"%[d.run_id,index]
					var item=d.objects[key].item
					if item.kind=="gear":
						t.gear+=1
						gear+=rank
					elif item.kind=="potion":t.potions+=1
					elif item.kind=="book":t.books+=1
					if i<=16:t.normal_value+=run.sale_price(item)
					t.sales+=run.sale_price(item)
					if not run.pickup(key):t.overflow+=1
			t.coins+=d.gold
			t.bag_free+=run.Def.BAG_SIZE-d.bag.size()
			t.elite_gear+=gear
			if gear==0:t.empty_elites+=1
			if mode and (gear==0 or d.ember_groups.size()!=7):errors+=1
			for j in range(d.bag.size()-1,-1,-1):
				if d.bag[j].kind in ["trophy","gear"]:run.sell(j)
			while run.forge(d.gear.weapon):t.forges+=1
		for k in t:t[k]=snappedf(t[k]/SAMPLES,.001)
		totals.append(t)
		print("Foundry seeds=1..",SAMPLES," new=",mode," ",t)
	if absf(totals[1].normal_value-88.)>4. or absf(totals[1].elite_gear-1.29)>.11:errors+=1
	print("Economy failures=",errors)
	quit(int(errors>0))
