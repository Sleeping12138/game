extends "telegraph.gd"
## A move snapshots its origin and aim. Its per-hit flags are serialized with
## the actor so a resumed swing cannot inflict the same contact twice.
func due(a:Dictionary,key:String,t:=0.)->bool:
	if a.age+.00001<a.wind+t or a.done.has(key):return false
	a.done[key]=true
	return true

# A charge needs an unobstructed approach and a full step off either side.
func passing_space(e:Dictionary,direction:Vector3,gap:float)->bool:
	var feet:=ground(hero())
	if not c.rules.continuous(e.pos,feet):return false
	for sign_side in [-1.,1.]:
		var step:=ground(feet+direction.cross(U)*sign_side*1.24)
		if not dry(step) or not c.rules.continuous(feet,step) or not sight(feet,step):return false
	return gap>0.

func leave_fire(e:Dictionary,a:Dictionary,size:Vector3,power:float,burn:=true):
	if a.get("blocked",false):return
	var length:=size.x
	var seconds:=size.z
	var was:Vector3=e.pos
	var step:=minf(dt,maxf(0.,seconds-(a.age-a.wind-dt)))
	step=minf(step,seconds*maxf(0.,1.-dist(e.pos,a.origin)/length))
	if step<=0.:return
	if not stride(e,a.dir,length*step/seconds):a.blocked=true
	c.accents.fire_dash(e,a,size)
	# Sweep the entire last step, including the take-off cap. Testing only
	# the new centre leaves a sliver at launch and gaps between fast frames.
	var segment:=S.strip(dist(was,e.pos),size.y+S.CHARGE_PAD)
	if not a.get("caught",false) and S.contains(segment,was,a.dir,hero()):
		a.caught=hit(was,e.kind,power)
	if burn and dist(e.pos,a.last)>.4:
		trail(e,e.pos)
		a.last=e.pos

func link(e:Dictionary,x:Vector3,y:Vector3,delay:float,damage:float,moving:=false):
	field.links.append({"owner":e.id,"key":e.kind,"a":x,"b":y,"delay":delay,"t":delay+1.13,"lifetime":delay+1.13,"hit":false,"slide":moving,"dir":e.face,"damage":damage})

func support_fire(e:Dictionary,distance:float)->Vector3:
	for box in field.zones:
		if box.style=="fire" and dist(box.at,e.pos)<=distance:return box.at
	for pos in d.layout.ember_fires:
		if dist(pos,e.pos)<=distance:return pos
	return Vector3.INF

func act(e:Dictionary,a:Dictionary):
	var n:int=a.n
	var f:Vector3=a.dir
	var side:=f.cross(U)
	var q:Vector3=a.target
	var t:float=a.age-a.wind
	var go:=due(a,"start")
	if go:c.accents.fire_release(e,a)
	var label:=str(a.seq)
	match e.ember_id:
		1:
			if go:
				if n==1:projectile(e,f,S.IMP,10.)
				else:
					fx.burst(e.pos+U,ASH,12)
					if dry(a.to) and sight(e.pos,a.to) and c.rules.continuous(e.pos,a.to):c.rules.place(e,a.to)
					fx.burst(e.pos+U,ASH,14)
		2:
			if n==1:leave_fire(e,a,S.CROC,12.,false)
			elif n==2:
				if go:a.bit=swipe(e,f,S.CROC_BITE,8.)
				if a.get("bit",false) and due(a,"roll",.41):swipe(e,f,S.CROC_ROLL,6.)
			elif go:
				swipe(e,f,S.TAIL,11.)
				for v in S.SPLIT:projectile(e,f.rotated(U,v),S.SCALE,4.,label)
		3:
			if n==1:
				for j in 3:
					if due(a,str(j),.24*j):projectile(e,f.rotated(U,(1-j)*.399),S.GOURD,5.)
			else:
				if dist(hero(),e.pos)>1.2 and t<1.8:
					e.face=flat(hero()-e.pos).normalized()
					stride(e,e.face,dt*4.65)
					if c.accents.use(303,t):c.accents.rush(e.pos,e.face,.43,t/1.8,"rush")
				else:
					place_mark(e,e.pos,S.BOMB_R,.95,16.,"bomb")
					c._die(e)
		4:
			if n==1:
				for j in 3:
					if due(a,str(j),.42*j):
						swipe(e,f.rotated(U,S.JAWS[j]),S.FANG,[5.,5.,8.][j])
			else:
				for j in 3:
					var at:=0. if j<2 else .7
					var dir:=f.rotated(U,S.BREATH[j])
					if t>=at and t<at+.32:
						var mouth:Vector3=e.pos+dir*1.42+U*(1.29 if j==2 else 1.06)
						var end:Vector3=e.pos+dir*3.5+U*.44
						var rim:=dir.cross(U)
						for normal:Vector3 in [rim,U]:
							fx.quad(mouth-normal*.078,mouth+normal*.078,end+normal*.27,end-normal*.27,HOT)
						fx.beam(mouth+U*.099,end+U*.125,.092,GOLD)
						if c.accents.use(304,t):c.accents.lane(mouth-U*.74,dir,2.08,.41,0.,t,"jet",true)
						if due(a,"flare"+str(j),at):fx.burst(end,HOT,7)
						if not a.done.has(str(j)) and lane(e.pos,dir,S.FIRE) and hit(e.pos,e.kind,7.):a.done[str(j)]=true
		5:
			if n==1:leave_fire(e,a,S.FOAL,12.)
			elif go:swipe(e,f,S.HOOF,10.,.8)
		6:
			if go:swipe(e,f,S.PUNCH if n==1 else S.FIST,6. if n==1 else 16.,0. if n==1 else 1.2)
			if n==1 and due(a,"right",.45):swipe(e,f,S.RIGHT,8.)
		7:
			if go and n==1:swipe(e,f,S.BELLOWS,4.,1.4)
			if go and n==2 and a.source.is_finite():
				for j in 3:place_mark(e,a.source+f*(j+1)*.5,.46,1.5,3.,"fire")
		8:
			if go:swipe(e,f,S.CLAY,12.)
		9:
			if go:
				var at:=ground(e.pos+f*1.17)
				for mark in field.zones:
					if mark.style=="seal" and mark.owner==e.id:mark.t=minf(mark.t,.85)
				if lane(e.pos,f,S.BRAND):hit(e.pos,e.kind,10.)
				place_mark(e,at,S.SEAL_R,5.85,12.,"seal")
		10:
			if go and n==1:thrust(e,f,S.GUARD,13.)
			if n==2 and a.has("counter") and due(a,"sweep",a.counter):swipe(e,f,S.COUNTER,10.)
		11:
			if n==1:
				if go or due(a,"twice",.65):swipe(e,f,S.SPIN,7.)
			else:
				if t<.25:stride(e,side,dt*5.6)
				if due(a,"cut",.9):swipe(e,aim_toward(q-e.pos,f),S.DANCE,11.)
		12:
			if go and n==1:projectile(e,f,S.BOLT,14.)
			if go and n==2:thrust(e,f,S.RAM,7.,.7)
		13:
			if n==1 and go:swipe(e,f,S.SHEAR,13.)
			if n==2:
				for j in 2:
					if due(a,str(j),j*.55):
						stride(e,f,S.SNIP_STEP)
						swipe(e,f,S.SNIP,6.)
		14:
			if go:a.latched=n==1 and thrust(e,f,S.SNARE,6.)
			if a.latched:
				fx.beam(e.pos+U,hero()+U*.76,.054,TELL)
				c.accents.tether(314,e.pos,hero(),t)
				if evading() or not sight(e.pos,hero()):a.latched=false
				elif due(a,"drag",.7):
					displace(flat(e.pos-hero()).normalized()*clampf(dist(hero(),e.pos)-.85,0.,1.8))
					a.latched=false
		15:
			if n==1:
				for j in 3:
					if due(a,str(j),j*.55):
						var lit:bool=e.get("heat",0.)>0.
						swipe(e,f,S.hot_blade(lit,j),7. if lit else 5.)
						if j==2:e.heat=0.
			elif go:e.heat=6.
		16:
			if go:
				if n==1:swipe(e,f,S.OAR,10.,1.)
				elif n==2:projectile(e,f,S.SPRAY,9.,"",true)
				else:stride(e,side,5.)
		17:
			var heat:=3. if e.get("forged",0)>0 and e.get("heat",0.)>0. else 0.
			if n==1 and go:
				var stamp:Vector3=ground(e.pos+f*S.STAMP_SHIFT)
				fx.arc(stamp+U*.18,1.4,.21,HOT)
				fx.beam(e.pos+U*.17,e.pos+f*5.+U*.17,.143,HOT)
				if dist(hero(),stamp)<S.STAMP_R:hit(e.pos,e.kind,18.+heat)
				elif lane(e.pos,f,S.CRACK):hit(e.pos,e.kind,11.+heat)
			if n==2:
				for j in 3:
					if due(a,str(j),S.RHYTHM[j]):swipe(e,f.rotated(U,S.HAMMERS[j]),S.SMITH,(16. if j==2 else 9.)+heat)
			if n==3 and go and thrust(e,f,S.HORN,12.):c.player.velocity.y=5.
			if n==4 and go:
				e.heat=10.
				e.forged=2
			if go and n<=2:
				e.forged=maxi(0,e.get("forged",0)-1)
				e.hammers=e.get("hammers",0)+1
		18:
			if n==1 and go:
				if lane(q-f*S.WHALE.x*.5,f,S.WHALE):hit(q,e.kind,19.)
			if n==2 and go:
				for j in 3:place_mark(e,q+side*(j-1)*1.53,S.SPOUT_R,j*.55,10.)
			if n==3 and go:
				if dist(hero(),q)<=S.SLAP_R:hit(q,e.kind,16.)
				else:wave(e,5.,9.)
		19:
			if go and n==1:swipe(e,f,S.EXECUTE,14.)
			if n==2:
				if go:a.latched=thrust(e,f,S.HOOK,8.)
				if a.latched and (not sight(e.pos,hero()) or evading()):a.latched=false
				if a.latched and due(a,"drag",.7):displace(-f*2.)
			if go and n==3:thrust(e,f,S.SENTENCE,21.)
			if go and n==4:
				for j in 2:
					var point:=ground(q+f*(j*2-1)*.82)
					link(e,point-side*2.71,point+side*2.71,j*.85,9.)
		20:
			if go and n==1:
				for j in 6:projectile(e,f.rotated(U,(j-2.5)*.325),S.SALVO,9.,"cast"+label)
			if n==2:
				var tool:int=e.get("tool",0)
				if tool==0 and go:swipe(e,f,S.BLADE,11.)
				if tool==1 and due(a,"axe",.5):swipe(e,f,S.AXE,16.)
				if tool==2 and go:thrust(e,f,S.SPEAR,12.)
			if n==3 and (go or due(a,"late",.8)):
				for j in range(0 if go else 3,3 if go else 4):
					var dir:=f.rotated(U,j*PI*.5)
					var origin:=ground(q-dir*2.2)
					if dry(origin):
						projectile(e,dir,S.CROSS,10.,label+str(go))
						field.shots.back().at=origin
			if n==4 and go:
				for blade in field.embers.duplicate():
					if blade[2]!=e.id:continue
					field.embers.erase(blade)
					projectile(e,flat(blade[1]-blade[0]).normalized(),S.returning(dist(blade[0],blade[1])),8.,"back"+label)
					field.shots.back().at=blade[0]
		21:
			if go:
				if n==1:swipe(e,f,S.SEDUCE,12.)
				if n==2:projectile(e,f,S.CHARM,5.)
				if n==3:
					var old:Vector3=e.pos
					if dry(a.to) and sight(old,a.to) and c.rules.continuous(old,a.to):c.rules.place(e,a.to)
					fx.burst(old+U,ASH,21)
				if n==4:
					place_mark(e,q,S.CAGE_R,3.,9.,"cage")
					if not field.zones.is_empty() and field.zones.back().style=="cage":field.zones.back().gap=side
		22:
			if n==1:
				if go and lane(e.pos,f,S.SUCTION):displace(-f*.8)
				if due(a,"jaw",.7):swipe(e,f,S.TEETH,15.)
			if n==2:
				for j in 3:
					if due(a,str(j),j*.5):swipe(e,f,S.FLAME,5.)
			if n==3 and go:thrust(e,f,S.PRESS,19.)
			if n==4 and go and a.source.is_finite():e.hp=minf(e.max_hp,e.hp+e.max_hp*.08)
		23,25:
			var mate:=other(e)
			if n==1:
				if e.ember_id==23 and go:swipe(e,f,S.TWIN_A,8.)
				if (e.ember_id==25 or e.get("inherit",false)) and due(a,"stab",.8 if a.get("paired",false) or e.ember_id==23 else 0.):swipe(e,f,S.TWIN_B,10.)
			if n==2:
				var token:String="twins"+str(a.pair)
				if field.hits.has(token):a.caught=true
				leave_fire(e,a,S.TWINS,13.,false)
				if a.get("caught",false):field.hits[token]=1
			if n==3 and e.ember_id==23 and go and not mate.is_empty():link(e,e.pos,mate.pos,0.,10.,true)
		24:phoenix(e,a,go,t,f,side,q,label)

func phoenix(e:Dictionary,a:Dictionary,go:bool,t:float,f:Vector3,side:Vector3,q:Vector3,label:String):
	match a.n:
		1:
			if go:
				var landed:=strike_sector(e,f,S.WING,16.)
				wing.release(e.pos,f,hero() if landed else Vector3.INF,c.run.settings)
		2:
			if go:
				for angle in S.FAN_ANGLES:projectile(e,f.rotated(U,angle),S.FAN,10.,label)
		3:
			if go:
				swipe(e,f,S.BEAK,10.)
				a.second=aim_toward(hero()-e.pos,f)
			if due(a,"again",.75):swipe(e,a.second,S.PECK,12.)
		4:
			if go:
				for j in 3:place_mark(e,a.traces[j],S.PRINT_R,1.4+j*.45,10.)
		5:leave_fire(e,a,S.DIVE,17.)
		6:
			for j in 2:
				if due(a,str(j),1.2*j):
					for k in [-1,0,1]:place_mark(e,hero()+side*k*1.96,S.RAIN_R,1.2,9.)
		7:
			if go:wave(e,4.,13.,f)
		8:
			if go:
				for sign_side in [-1,1]:
					var p:Vector3=e.pos+side*.875*sign_side
					field.zones.append({"style":"vortex","spin":sign_side,"dir":f,"t":3.,"at":p,"r":.85,"key":e.kind,"owner":e.id,"damage":9.})
		9:
			if go:
				if S.shelter(a.safe,hero()):return
				hit(e.pos,e.kind,22.)
		10:
			for j in 3:
				var lock:float=j*1.19
				if j>0 and due(a,"lock"+str(j),lock-.75):a.dir=aim_toward(hero()-e.pos,f)
				for k in 3:
					if due(a,"plume%d%d"%[j,k],lock+k*.22):projectile(e,a.dir,S.WISPS,5.,"nova"+label+"_"+str(j))
		11:
			if go:
				c.rules.place(e,landing(e,q))
				c.accents.emit_track(324,"burst","sun",e.pos,f,S.SUN_R)
				a.direct=dist(hero(),e.pos)<=S.SUN_R and hit(e.pos,e.kind,20.)
				fx.burst(e.pos+U,HOT,30)
			if due(a,"pulse",.8) and not a.direct:wave(e,5.,10.)
