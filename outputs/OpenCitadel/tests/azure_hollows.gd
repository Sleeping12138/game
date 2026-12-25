extends "res://tests/azure_walk.gd"
## Place at approach points only. Cross both thresholds and break scenery
## with the normal movement, V3 attack and hold-to-open inputs in a temp run.
var d:Dictionary
var response
const Run=preload("res://scripts/run/run.gd")
const U:=Vector3.UP

func wait_frames(count:int):
	for n in count:await physics_frame

func stand(at:Vector3,face:Vector3):
	app.pad.clear()
	at.y=app.world.ground(at)+.02
	app.player.position=at
	app.player.velocity=Vector3.ZERO
	app.player.face=face
	d.face=face
	app.world.tick(.4,app.player)
	app.follow(0.,true)
	await wait_frames(12)

func swing():
	app.pad.touch(1,"attack",Vector2.ZERO)
	app.pad.release(1)
	await wait_frames(48)

func smash(id:String):
	var o:Dictionary=d.objects[id]
	var face:=Vector3.RIGHT
	await stand(o.pos-face*1.41,face)
	var count:int=d.objects.size()
	var gold:int=d.gold
	await swing()
	check(o.used,"break "+id)
	print(id," at ",o.pos," used=",o.used," change ",d.objects.size()-count)
	check(not app.world._props.has(id),"visual + physics removed "+id)
	if o.kind=="supply":check(d.gold==gold+8 and d.objects.size()==count+1,"supply")
	if o.kind=="ore_bloom":check(d.objects.size()==count+1 and response.pulse.w>0.,"ore burst")
	var before:=[d.objects.size(),d.gold,d.hp]
	await swing()
	check(before==[d.objects.size(),d.gold,d.hp],"strike once "+id)

func explore(room:Dictionary):
	var key:String="hollow_"+room.kind
	var at:Vector3=room.mouth-room.axis*2.14
	await stand(at,room.axis)
	check(not d.objects.has(key),"prize hidden outside "+key)
	if room.kind=="shaft":
		app.pad.stick=app.pad.view_xy(room.axis)
		await wait_frames(34)
		app.pad.stick=Vector2.ZERO
		check((app.player.position-room.mouth).dot(room.axis)<-.22 and not d.objects.has(key),"sealed")
		await swing()
		check(d.objects.ore_shutter.used and not app.world._props.has("ore_shutter"),"clear shutter")
	var goal:Vector3=room.prize-room.axis*1.2
	check(await _drive(xy(goal),.32),"enter "+key)
	app.pad.stick=Vector2.ZERO
	await wait_frames(12)
	app.find_nearby()
	check(d.objects.has(key) and key in app.nearby,"treasure revealed "+key)
	if not d.objects.has(key):return
	app.pad.held["use"]=true
	app.interact(key)
	await wait_frames(86)
	app.pad.held.clear()
	check(d.objects[key].used and not app.run.open_chest(key),"hold and claim once "+key)
	check(await _drive(xy(at),.42),"walk out "+key)
	app.pad.stick=Vector2.ZERO

func _start():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	await wait_frames(3)
	app.start_azure(354)
	await wait_frames(16)
	d=app.run.d
	response=app.world._landscape.feedback
	initial_hp=d.hp
	check(await _drive(Cave.HUB_POOL),"river entry")
	await wait_frames(5)
	check(response.was_wet and response.washed>=1,"entry response")
	check(await _drive(Vector2.ZERO),"river exit")
	check(not response.was_wet and response.washed>=2,"bank response")
	app.pad.stick=Vector2.ZERO
	for room in d.layout.hollows:await explore(room)
	await smash("supply_a")
	await smash("ore_bloom_a")
	d.hp-=30.
	var before:float=d.hp
	await smash("dew_cap_a")
	check(d.hp>before and d.hp<=app.run.stats().hp,"restoring cap")
	check(app.save(),"save discovered state")
	var loaded:=Run.new(dir.get_current_dir())
	check(loaded.restore(),"load discovered state")
	for key in ["ore_shutter","hollow_veil","hollow_shaft","dew_cap_a","ore_bloom_a","supply_a"]:
		check(loaded.d.objects.get(key,{}).get("used",false),"claim persisted "+key)
	check(loaded.d.choices.has_all(["hollow_veil","hollow_shaft"]),"separate rewards")
	app.set_physics_process(false)
	app.sound.stop_all()
	app.free()
	await process_frame
	print("Hollow checks=",checks," failures=",errors)
	quit(int(errors>0))
