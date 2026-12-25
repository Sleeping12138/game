extends "res://tests/crimson_preview.gd"
## Run against the real player, map, UI and imported scenes in a temporary save.
const Roster=preload("res://scripts/combat/crimson/roster.gd")
const Stats=preload("res://data/enemies.gd")
const Patterns=preload("res://scripts/combat/crimson/patterns.gd")
const DT=1./60.
var d:Dictionary
var c
var hero
var viewed:=0

func bind_game():
	app.set_physics_process(false)
	d=app.run.d
	c=app.combat
	hero=app.player
	app.lasting=0.

func tick(n:=1,attack:=false):
	for i in n:
		d.elapsed+=DT
		c.tick(DT,attack and i==0)
	d.pos=hero.position
	d.face=hero.face

func visit(e:Dictionary,span:float):
	# Prefer a dry approach facing uphill. Never move an encounter anchor.
	var theta:=Vector3(.707,0,-.707).normalized()
	if span>1.65:
		theta=theta.rotated(Vector3.UP,.84 if e.rank!=2 else .37)
	if e.court_id==5:theta=Vector3(1.,0.,-.42).normalized()
	if e.court_id==12:theta=Vector3(.52,0.,-1.).normalized()
	var point:Vector3=e.pos
	for i in 24:
		var angle:=PI*ceili(i*.5)/12.*(-1. if i%2 else 1.)
		var q:Vector3=c.rules.ground(e.pos+theta.rotated(Vector3.UP,angle)*span)
		if not c.rules.dry(q) or absf(q.y-e.pos.y)>1.08:continue
		point=q
		break
	hero.position=point+Vector3.UP*.038
	hero.velocity=Vector3.ZERO
	hero.face=c.flat(e.pos-point).normalized()
	d.face=hero.face
	d.pos=hero.position
	app.world.tick(.4,hero)
	app.follow(0.,true)
	tick(2)
	await frames(2)

func picture(title:String):
	app.lasting=0.
	app.follow(0.,true)
	app.ui.refresh_play()
	app.ui.queue_redraw()
	await frames(4)
	await shot(title)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	app.start_crimson(354)
	await frames(7)
	bind_game()
	check(d.floor==4 and c.procession and d.enemies.size()==42 and d.layout.spawns.size()==42,"42 court actors mounted")
	if not c.procession or d.enemies.size()!=42:
		quit(1)
		return
	check(not d.enemies.has("crimson_06") and c.spawn_enemy("stray","crimson_06",d.pos).is_empty(),"excluded art ID")
	check(c.spawn_enemy("foreign","morgas",d.pos).is_empty() and c.spawn_enemy("foreign","abyss_23",d.pos).is_empty(),"foreign spawns refused")
	check(not Stats.allowed({"biome":"crimson"},"crimson_22") and not Stats.allowed({},"crimson_01"),"roster is local")
	check(not c.fighting and not d.locked and d.hp==app.run.stats().hp and c._hero_safe and app.world.is_safe(d.objects.master.pos),"safe landing and master")
	check(not app.run.kill("crimson_01","crimson_01",0,d.pos),"no live payout")
	for ch in "血河新娘绛离迎亲怨嫁血月降临红绫夺命凤冠落珠神树泣血永世同眠":
		check(app.ui.font.has_char(ch.unicode_at(0)),"font "+ch)
	await picture("arrival-fight")
	await key(KEY_ESCAPE)
	app.action("bestiary")
	await frames()
	check(app.page()=="bestiary" and app.ui.shows("血泣神庭") and app.ui.shows("剪影纸童"),"local field guide")
	var entries:=[]
	for pair in app.ui.actions:
		if str(pair[1]).begins_with("field_note/"):entries.append(pair[1])
	check(entries.size()==21 and not entries.has("field_note/6"),"no retired entry")
	for key in Roster.ROWS:
		var info:Dictionary=Roster.ROWS[key]
		app.action("field_note/%d"%info.id)
		await frames(2)
		check(app.ui.field_note==info.id and app.ui.shows(info.moves[0]),"note "+key)
	await picture("guide")
	app.pad.mobile=true
	app.ui.refresh_insets()
	await frames(4)
	await touch("field_note/16")
	check(app.ui.shows("阴兵过道") and app.ui.shows("1.20 秒"),"sedan on touch")
	await picture("guide-touch")
	await touch("back")
	check(app.page()=="pause","guide closes to pause")
	app.pad.mobile=false
	await key(KEY_ESCAPE)
	check(app.page()=="","resume after field guide")
	var paper:Dictionary=d.enemies.crimson_01
	await visit(paper,1.25)
	var before:float=paper.hp
	tick(39,true)
	print("sword ",before," -> ",paper.hp," pos=",hero.position," vs ",paper.pos," mode=",paper.mode)
	check(paper.hp<before,"warrior sweep hit")
	var lost:float=d.hp
	tick(200)
	print("paper ",paper.special," ",lost," -> ",d.hp)
	check(d.hp<lost,"a stationary target takes delayed damage")
	await visit(paper,3.)
	await picture("paper")
	var levels:=[0,0,0]
	var moves:=0
	for key in Roster.ROWS:
		var row:Dictionary=Roster.ROWS[key]
		levels[row.rank]+=1
		if row.rank==2:continue
		var unit:Dictionary=d.enemies[key]
		if unit.dead:continue
		for other in c.near:
			if other.aggro:c.rules.disengage(other)
		await visit(unit,3.45 if row.id not in [5,12] else 2.65)
		var active:bool=c.actors.has(unit.id) and c.actors[unit.id].body.visible
		check(active,"visible "+key)
		if not active:continue
		var model=c.actors[unit.id].model
		check(model.kind==key and model.anim!=null and model.figure.find_child("*Skeleton*",true,false)!=null,"live rig "+key)
		check(c._target(unit,hero.position.y-.3,hero.position.y+1.72),"player can target "+key)
		for index in row.moves.size():
			var clip:="attack" if index==0 else "skill_%d"%(index+1)
			check(model.anim.has_animation(clip),"action clip "+key+" "+clip)
			unit.aggro=true
			unit.face=c.flat(hero.position-unit.pos).normalized()
			unit.recoil=Vector3.ZERO
			if row.id==9 and index==0:
				unit.tear=unit.pos
				unit.tear_time=5.
			c.rules._cast(unit,index)
			tick(2)
			check(model.clip==clip and unit.volumes.size()>0 and unit.special==row.moves[index],"windup "+key+" "+clip)
			if index==0 and row.id in [3,5,8,12,16,18,20]:
				tick(19)
				await picture(row.model)
			moves+=1
			c.rules.interrupt(unit,.03)
			check(unit.volumes.is_empty() and not unit.wind,"interrupt "+key)
			tick(3)
		if row.id in [5,12]:
			var drop:Vector3=c.rules.shore_drop(unit)
			check(c.rules.dry(drop) and drop.distance_to(unit.home)<4.4,"dry and reachable drops "+key)
		if row.id in [4,5,12,20]:
			check(not c.rules.launch_enemy(unit,2.,hero.face),"rooted "+key)
		viewed+=1
	check(levels==[14,6,1] and viewed==20,"14 common 6 elite 1 boss")
	var sedan:Dictionary=d.enemies.crimson_16
	await visit(sedan,2.2)
	var old_kills:int=d.kills
	c._damage_enemy(sedan,999.)
	check(d.kills==old_kills+1 and d.defeated.has(sedan.id) and not c.actors.has(sedan.id) and c.rules.fading.size()==1,"one kill four carriers")
	check(not app.run.kill(sedan.id,sedan.kind,1,sedan.pos),"no duplicate payment")
	tick(70)
	check(c.rules.fading.is_empty(),"retired after death animation")
	while d.pending>0:
		if not app.run.choose("atk"):break
	var boss:Dictionary=d.enemies.crimson_boss
	await visit(boss,4.9)
	for outsider in c.near:
		if outsider.rank<2:check(not c.actors[outsider.id].body.visible,"outside the bell court "+outsider.id)
	check(d.locked and boss.aggro and boss.phase==1 and c.actors.has(boss.id),"arena and first phase")
	tick(60)
	await picture("bride")
	check(app.ui.shows("绛离") and app.ui.shows("迎亲"),"boss panel")
	var model=c.actors[boss.id].model
	check(model.veil.size()>0 and model.veil[0].visible and model.tree_parts.size()>0 and not model.tree_parts[0].visible,"veil and roots initially")
	for index in 12:
		# The clip survey interrupts the preceding swipe before contact.
		if index==5:boss.memory={"axis":boss.face,"code":2204}
		c.rules._cast(boss,index)
		tick()
		check(model.clip==("attack" if index==0 else "skill_%d"%(index+1)) and not boss.volumes.is_empty(),"boss clip %d"%index)
		moves+=1
	# Remove cooldowns introduced by the forced animation survey.
	boss.cooldown.clear()
	c.rules._cast(boss,0)
	tick(60)
	check(boss.volumes[0].done and not boss.volumes[1].done,"first ribbon spent")
	var age:float=boss.age
	var hp:float=paper.hp
	check(app.save(),"save between waves")
	await close_game()
	await boot()
	app.start_crimson(354)
	await frames(4)
	bind_game()
	boss=d.enemies.crimson_boss
	model=c.actors[boss.id].model
	check(app.page()=="pause" and d.locked and is_equal_approx(age,boss.age),"restore paused")
	check(boss.volumes[0].done and not boss.volumes[1].done and d.enemies.crimson_01.hp==hp,"no replay or healed targets")
	check(d.defeated.has(sedan.id) and not c.actors.has(sedan.id),"sedan stays dead")
	await key(KEY_ESCAPE)
	check(app.page()=="","resume "+str(app.pages))
	boss.hp=840.
	tick()
	check(boss.phase==2 and boss.volumes.is_empty() and not model.veil[0].visible,"70% cancels old windups and removes veil")
	tick(114)
	await picture("unveiled")
	boss.hp=420.
	tick()
	check(boss.phase==3 and model.tree_parts[0].visible and boss.pos==boss.home,"35% roots")
	tick(141)
	await picture("bloodmoon")
	app.pad.mobile=true
	app.ui.refresh_insets()
	await picture("bloodmoon-touch")
	check(app.ui.shows("血月降临") and app.ui.shows("万魂送嫁"),"touch boss cue")
	app.pad.mobile=false
	c.rules._reset_move(boss)
	boss.used_once=false
	boss.wait=0.
	boss.hp=180.
	tick(75)
	check(boss.used_once and boss.move_index==11 and boss.volumes.size()==3,"15% final tide")
	check(Patterns.passage(boss.volumes[0],boss.pos+boss.face*6.),"tidal opening")
	await picture("tides")
	c._damage_enemy(boss,9999.)
	tick(70)
	check(d.boss_dead and d.defeated.has(boss.id) and not d.locked and boss.volumes.is_empty() and not d.objects.has("portal"),"defeat clears warnings and seal")
	check(not app.run.kill(boss.id,boss.kind,2,boss.pos),"no duplicate boss payout")
	check(moves==78,"all 78 move slots")
	await close_game()
	print("Crimson combat checks=",checks," failures=",failed," actors=",viewed+1," moves=",moves)
	quit(int(failed>0))
