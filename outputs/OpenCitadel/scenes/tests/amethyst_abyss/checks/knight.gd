extends "base.gd"
## Ordinary tap inputs only. The pursuit driver uses the same normalized
## thumb-stick and J inputs as play. No teleporting or stat changes in duels.
func cases():
	for id in DB.IDS:
		if not choose(id):continue
		var u=trial(id)
		# Check a single clean hit at melee range, including weak multipart
		# targets. Flying enemies are exercised in their actual lower stance.
		if id in [2,13,21]:g.director.force(u)
		if id==17:g.director.force(u)
		if id==12:g.director.force(u)
		if id==12:await tick(37)
		if id==23:g.set_phase(u,3,true)
		u.cd=4.
		close_to(u,1.55 if id<16 else 2.04)
		if id in [2,13,21,23]:await tick(59)
		else:await tick(5)
		key(KEY_J)
		await tick(3)
		key(KEY_J,false)
		await tick(25)
		ok(u.count_hit==1,"one clean sword hit "+str(id))
		print("TAP ",id," contacts=",u.count_hit," hero=",g.hero()," enemy=",u.p," HP=",u.hp)
	for id in DB.IDS:
		if choose(id):await duel(id)
	for i in [0,1,2,3,4]:
		if choose(101+i):await duel(DB.MATCHES[i][0],i)
	if not choose(23):return
	# One charged hit, three project-standard pulses against overlapping
	# hit parts. Higher HP ensures the target survives the whole charge.
	var u=trial(23)
	g.set_phase(u,3,true)
	u.cd=5.
	close_to(u,2.12,g.EYE)
	await tick(7)
	key(KEY_J)
	await tick(110)
	key(KEY_J,false)
	await tick(104)
	print("FULL ",u.count_hit," ",u.hp)
	ok(u.count_hit==3,"charged slam pulses")

func duel(id:int,pair:=-1):
	trial(id,-1,pair)
	g.invincible=false
	var elapsed=0
	var hero_path=0.
	var last=g.hero()
	var low=false
	var peak=0
	var last_gap=99.
	var waits=0
	var motion={}
	for j in (4800 if id==23 else 1800):
		await physics_frame
		var u=g.primary()
		var dist=INF
		for m in g.units:
			if m.dead:continue
			var gap=g.flat(m.p-g.hero()).length()
			if gap<dist:
				dist=gap
				u=m
		if dist==INF:break
		var delta=g.flat(u.p-g.hero())
		var dir=delta.normalized()
		var target_dist=maxf(1.23,u.radius+.53)
		var can_hit=dist<g._sheet.reach+u.radius*.55 and g.world.clear(g.hero(),u.p,.55)
		if not can_hit and absf(dist-last_gap)<.014:waits+=1
		else:waits=0
		last_gap=dist
		if waits>26:dir=dir.rotated(Vector3.UP,PI*.396)
		var move=dist>target_dist or dir.dot(g.player.face)<.66
		g.pad.stick=g.pad.view_xy(dir*(1. if dist>target_dist else .32)) if move else Vector2.ZERO
		if j%16==1 and can_hit:key(KEY_J)
		if j%16==4:key(KEY_J,false)
		if u.mode=="mimic":
			if j%19==6:key(KEY_E)
			if j%19==7:key(KEY_E,false)
		g.simulation(DT)
		hero_path+=g.flat(g.hero()-last).length()
		last=g.hero()
		if g.world.solid(g.hero()):low=true
		peak=maxi(peak,g.death_count)
		for mob in g.units:
			if mob.mode=="action":motion[mob.info.moves[mob.a.k]]=1
		elapsed=j
	var label=("pair"+str(pair) if pair>=0 else str(id))
	print("DUEL ",label," s=",snappedf(elapsed*DT,.01)," hits=",g.hero_hits," taken=",g.hits," travel=",snappedf(hero_path,.01)," defeated=",peak,"/",g.units.size()," states=",motion.keys())
	if peak!=g.units.size():
		for u in g.units:print("   ",u.info.name," ",u.mode," ",u.special," hp=",u.hp," pos=",u.p," hero=",g.hero()," face=",g.player.face," path=",g.world.clear(g.hero(),u.p,.54)," water=",g.player.in_water())
	ok(not low,"legal terrain "+label)
	ok(peak==g.units.size(),"ordinary duel "+label)
	ok(g.d.hp>0.,"survives ordinary duel "+label)
	ok(g.d.kills==peak and g.boss_count==(1 if id==23 and peak>0 else 0),"one kill event per actor "+label)
	ok(g.field.list.is_empty() and g.field.buds.is_empty() and g.world.blocks.is_empty(),"clear on final kill "+label)
