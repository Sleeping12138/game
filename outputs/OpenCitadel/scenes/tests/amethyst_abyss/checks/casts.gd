extends "base.gd"
## Complete, real-time attack runs. Keep the first recovery, but do not
## request another cast while its own projectile/pool is still being checked.
const EXPECT={
	1:["bite"],2:["dive"],3:["slime"],4:["tunnel drill"],5:["jaw"],6:["hook"],
	7:["swing","pick"],8:["flare"],9:["snap","tongue"],10:["cart"],11:["fish"],
	12:["ore","ore"],13:["arrow"],14:["gas"],15:["pull spin"],
	16:["roll","spade breaker","burst"],17:["shear","jab","whip"],
	19:["fist","leap","boulder","wave"],20:["furnace","droplet","door"],
	21:["refraction","triangle gap","mirror"],22:["skate","pinch","crush"],
	23:["rain","spike","bud shot","splinter","laser","stone","","echo","collapse"]
}
func cases():
	var n=0
	var clips=0
	ok(g.roster.size()==22 and not g.roster.has("18"),"roster count and exclusion")
	for id in DB.IDS:
		if not choose(id):continue
		var u=trial(id)
		var list=u.motions()
		clips+=list.size()
		for clip in list:
			ok(u.anim.has_animation(clip) and u.length_of(clip)>.1 and not u.caption(clip).is_empty(),"clip "+str(id)+" "+clip)
		ok(EXPECT[id].size()==u.info.moves.size(),"moves list "+str(id))
		for i in u.info.moves.size():
			await sequence(id,i)
			n+=1
	print("RUNS ",n," CLIPS ",clips)
	if opt.is_empty():ok(n==46 and clips==200,"all motions accounted for")

func sequence(id:int,move:int):
	var u=trial(id,move)
	var label="%02d/%d "%[id,move+1]
	var expected=EXPECT[id][move].split(" ",false)
	var warned={}
	var fired={}
	var wind={}
	var peak=0
	var trail=0
	var poses={}
	var known={}
	var seen={}
	var combined=0
	var total_frames=0
	var positions=true
	var weak=0
	var bad_frames=0
	var timed=true
	for frame in 520:
		await tick(1,true)
		total_frames=frame+1
		if u.mode=="action":
			poses[u.current]=true
			if u.exposed:weak+=1
		elif u.done_count>0:
			u.cd=30.
			if g.field.list.is_empty() and g.field.buds.is_empty():break
		peak=maxi(peak,g.fx.vertices)
		trail=maxi(trail,u.trails.size())
		if not u.p.is_finite() or g.world.solid(u.p) or not u.global_transform.is_finite():positions=false
		for z in g.field.list:
			if z.age<0.:continue
			if not z.on:
				warned[z.tag]=true
				if not wind.has(z.id):wind[z.id]=frame
			elif not fired.has(z.id):
				fired[z.id]=z.tag
				known[z.tag]=true
				if not wind.has(z.id) or frame-wind[z.id]<2:bad_frames+=1
				if z.cast==u.counter and u.mode=="action" and z.tag not in ["shot","rain","stone","echo"]:
					if absf((z.age+z.delay)-u.age)>.001:timed=false
			if not z.point.is_finite() or not z.shape.p.is_finite() or not z.shape.q.is_finite():positions=false
			if z.on and z.amount>0:combined+=1
	ok(u.last_shot==move and u.done_count>0 and total_frames<520,label+"cast and recover")
	ok(positions,label+"finite coordinates")
	ok(timed and bad_frames==0,label+"animation physics clock")
	ok(peak>150 and poses.size()>0,label+"non-empty geometry and pose")
	ok(warned.size()==expected.size() and known.size()==expected.size(),label+"all warnings and active geometry")
	for tag in expected:ok(warned.has(tag) and known.has(tag),label+tag)
	if id==23 and move==6:ok(weak>124 and g.hits==0 and combined==0,"exposure is a safe interval")
	else:ok(combined>0,label+"active damage window")
	if id==12 and move==1:ok(fired.size()==3 and g.hits==3,"volley has three physical projectiles")
	if id==23 and move==0:ok(fired.size()==12 and g.hits<=2,"two fans")
	if id==23 and move==2:ok(fired.size()==4,"two independently firing buds")
	if id==23 and move==7:ok(fired.size()==10 and g.hits<=2,"two alternating detonations")
	for hit in g.field.history:
		var token=str(hit[2])+" "+hit[3]
		ok(not seen.has(token),label+"unique event "+token)
		seen[token]=true
	print("FX ",label," t=",total_frames," events=",fired.size()," damage=",g.hits," peak=",peak," trails=",trail," fired=",known.keys())
	# Cancel a new cast at wind-up, then rebuild from the same scene.
	u=trial(id,move)
	await tick(41,true)
	ok(u.mode=="action",label+"windup")
	g.die(u)
	await tick(85,true)
	ok(g.field.list.is_empty() and g.field.buds.is_empty() and g.world.blocks.is_empty() and u.trails.is_empty() and g.hits==0,label+"death cancels pending events")
	g._replay()
	ok(g.primary()!=u and g.primary().counter==0 and g.field.list.is_empty() and g.fx.contacts.is_empty() and g.hits==0 and g.death_count==0,label+"replay clean")
