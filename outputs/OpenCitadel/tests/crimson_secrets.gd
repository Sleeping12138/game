extends "res://tests/floor_visitors_test.gd"
## Godot --headless --fixed-fps 60 --path . -s tests/crimson_secrets.gd
const Secrets=preload("res://scripts/world/crimson/secrets.gd")
const Areas=preload("res://scripts/world/crimson/regions.gd")
const Z=Secrets.Z
var stamp:=0

func visit_relic(id:String,offset:=Vector3.ZERO):
	check(d.objects.has(id),"placed "+id)
	if not d.objects.has(id):return
	var o:Dictionary=d.objects[id]
	await approach(o.pos,offset,8)
	check(app.world.visible_at(o.pos),"visible "+id)
	check(app.world._props.has(id) and app.world._props[id].get_child_count()>0,"render "+id)
	check(id in app.nearby,"reach "+id+" "+str(o.pos)+" "+str(app.player.position)+" "+str(app.nearby))
	if id not in app.nearby:return
	if app.nearby.size()==1 and app.current==id:app.action("use")
	else:app.interact(id)
	await wait_frames(3)

func resume_check():
	check(app.save(),"save")
	var old:Dictionary=d
	app.start(354,true)
	d=app.run.d
	check(not is_same(old,d) and app.page()=="pause","reload")
	if app.page()=="pause":app.back()
	await wait_frames(7)
	check(stamp==hash(d.layout),"unchanged layout")
	check(d.choices==old.choices,"independent progress")

func room(key:String):
	var tag:="door_"+key
	var treasure:="gift_"+key
	var way:="exit_"+key
	await visit_relic(tag)
	check(d.choices.get("court_room")==key,"enter "+key+" "+app.toast)
	if d.choices.get("court_room")!=key:return
	check(app.current==treasure and way not in app.nearby,"arrival offers gift before return "+key)
	var at:Vector3=d.choices.court_back
	check(d.pos.distance_to(Secrets.ROOMS[key][1])<2. and app.player.is_on_floor(),"indoor footing "+key)
	var seen:int=d.seen.size()
	if key=="spring":await resume_check()
	var before:int=d.objects.size()
	await visit_relic(treasure,Z*.82)
	check(d.objects[treasure].used and d.objects.size()>before,"reward "+key)
	check(app.world.active(d.objects[way]),"return always open "+key)
	if key=="chime":await resume_check()
	await visit_relic(way,-Z*.52)
	check(not d.choices.has("court_room") and d.pos.distance_to(at)<.8,"back "+key)
	check(d.seen.size()==seen,"room stays off surface chart "+key)
	await visit_relic(tag)
	check(not app.world.active(d.objects[treasure]),"no duplicate "+key)
	await visit_relic(way,-Z*.52)

func run_cases():
	await start_floor(4)
	stamp=hash(d.layout)
	var count:int=d.objects.size()
	Secrets.install(d,app.world._landscape.districts)
	check(count==d.objects.size(),"idempotent upgrade")
	check(d.enemies.size()==42 and d.choices.is_empty(),"no bonus granted")
	var sectors:=[]
	for p in [d.pos,Vector3(8,0,0),d.objects.cache_a.pos,d.objects.master.pos,d.objects.shop.pos,
			d.objects.forge.pos,Vector3(-1.5,0,-13.5),d.layout.boss]:
		sectors.append(Areas.title({"objects":d.objects,"layout":d.layout,"pos":p}))
	check(sectors==Areas.NAMES,"eight districts")
	await visit_relic("door_chime")
	check(not d.choices.has("court_room") and app.toast==Secrets.CLUE,"locked inscription")
	await visit_relic("note_0")
	check(d.choices.court_note==0,"wrong sequence")
	await visit_relic("note_2")
	await resume_check()
	await visit_relic("note_0")
	await visit_relic("note_1")
	check(d.choices.has("court_chime"),"music puzzle")
	await room("chime")
	await visit_relic("door_roots")
	check(not d.choices.has("court_room"),"sealed roots")
	await visit_relic("knot_-1")
	await visit_relic("knot_1")
	await room("roots")
	check("神树心珀" in app.run.profile.achievements,"permanent amber")
	await room("veil")
	await room("spring")
	await visit_relic("pale_bloom")
	check(d.objects.has("flower_cache") and app.run.open_chest("flower_cache") and not app.run.open_chest("flower_cache"),"flower cache appears once")
	for k in Secrets.SILKS:await visit_relic("silk_"+k)
	await visit_relic("nameless")
	check(d.choices.has("court_grave"),"collect and read epitaph")
	await visit_relic("trade_silk")
	d.bag.append(app.run.trophy("ferry_coin",0))
	await visit_relic("trade_silk")
	check(d.objects.trade_silk.used,"one exchange")
	await visit_relic("ferry")
	await visit_relic("ferry")
	check(d.pos.distance_to(d.objects.crossing.pos)<1.,"ferry out")
	await visit_relic("crossing")
	check(d.pos.distance_to(d.objects.ferry.pos)<1.,"ferry back")
	for k in Secrets.FLAMES:await visit_relic("lamp_"+k)
	check(d.enemies.has("night_parade") and d.enemies.size()==43,"parade leader")
	check(app.run.broken("relic_shop0") and not app.run.broken("relic_shop0"),"breakable once")
	await resume_check()
	check(d.enemies.has("night_parade") and d.choices.has("night_parade"),"leader persists")
	var ledger:int=d.kills
	app.combat._die(d.enemies.night_parade)
	check(d.kills==ledger+1 and d.defeated.has("night_parade") and not d.defeated.has("crimson_16"),"independent encounter payout")
	check(not app.run.kill("night_parade","crimson_16",1,d.pos),"no double reward")
	check("神树心珀" in app.run.profile.achievements,"amber retained")
	check(d.layout.spawns.size()==42 and not d.objects.has("portal"),"original boss contract")
	await dispose()
	print("Crimson secrets checks=",checks," failures=",errors)
	quit(int(errors>0))
