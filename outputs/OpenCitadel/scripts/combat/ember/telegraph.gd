extends "field.gd"
## World-space warnings. Never advance RNG, hit ledgers or AI on a preview.
## Timed follow-ups are drawn from the last committed origin/direction.
var progress:=0.

func other(e:Dictionary)->Dictionary:
	var peer:Dictionary=d.enemies.get(Book.twin_id(e.id,e.ember_id),{})
	return {} if peer.get("dead",true) else peer

func landing(e:Dictionary,q:Vector3)->Vector3:
	return q if dry(q) and sight(e.pos,q) and c.rules.continuous(e.pos,q) else e.pos

func sector(p:Vector3,f:Vector3,size:Vector3,role:=Hue.LIGHT):
	warnings.draw_area(p,f,S.sector(size),role,progress,p)
func box(p:Vector3,f:Vector3,size:Vector2,role:=Hue.LIGHT):
	warnings.draw_area(p,f,S.lane(size),role,progress,p)
func circle(p:Vector3,r:float,role:=Hue.DANGER):
	warnings.draw_area(p,S.AXIS,S.ring(r),role,progress)

# Preview paths are pure queries, never serialized. During one wind-up aim
# generally stays fixed. Discard on recast, bridge changes, or a new time step.
var routes:={}
var sequence:int
func aim_toward(delta:Vector3,fallback:Vector3)->Vector3:
	var unit:=flat(delta).normalized()
	return fallback if unit.is_zero_approx() else unit

func path(p:Vector3,f:Vector3,size:Vector3,role:=Hue.LIGHT):
	if f.is_zero_approx():return
	var step:=size.z*(dt if dt>0. else 1./60.)
	var key:=[sequence,p,f,size,step,d.get("ember_drawbridge",false)]
	if not routes.has(key):
		var at:=p
		var left:=size.x
		while left>.001:
			var advance:=minf(step,left)
			var next:=ground(at+f*advance)
			if not dry(next) or not sight(at,next):break
			at=next
			left-=advance
		if routes.size()>=48:routes.clear()
		routes[key]=size.x-left
	var length:float=routes[key]
	if length>0.:
		warnings.draw_area(p,f,S.strip(length,size.y+S.SHOT_PAD),role,progress)

func projected(e:Dictionary,dir:Vector3,travel:float)->Vector3:
	var probe:Dictionary={"id":e.id,"pos":e.pos,"rank":e.rank,"owner":e.owner,"kind":e.kind}
	var count:=maxi(1,ceili(travel/.14))
	for i in count:
		var next:=ground(probe.pos+dir*(travel/count))
		if not c.rules.can_walk(probe,next):break
		probe.pos=next
	return probe.pos

func charge(e:Dictionary,a:Dictionary,size:Vector3):
	if a.get("blocked",false) or a.get("caught",false):return
	var left:=maxf(0.,size.x-dist(e.pos,a.origin))
	if left<.001:return
	var step:=size.x*(dt if dt>0. else 1./60.)/size.z
	var key:=[sequence,e.pos,a.dir,size,step,d.get("ember_drawbridge",false)]
	if not routes.has(key):
		var probe:Dictionary={"id":e.id,"pos":e.pos,"rank":e.rank,"owner":e.owner,"kind":e.kind}
		var remain:=left
		while remain>.0001:
			var stride_len:=minf(step,remain)
			var count:=maxi(1,ceili(stride_len/.14))
			var blocked:=false
			for j in count:
				var next:=ground(probe.pos+a.dir*(stride_len/count))
				if not c.rules.can_walk(probe,next):
					blocked=true
					break
				probe.pos=next
			if blocked:break
			remain-=stride_len
		if routes.size()>=48:routes.clear()
		routes[key]=dist(e.pos,probe.pos)
	var reach:float=routes[key]
	warnings.draw_area(e.pos,a.dir,S.strip(reach,size.y+S.CHARGE_PAD),Hue.DANGER,progress)

func tether(p:Vector3,q:Vector3):
	if sight(p,q):
		warnings.draw_area(p,flat(q-p).normalized(),S.strip(dist(p,q),S.CHAIN_R),Hue.CONTROL,progress)

func telegraph(e:Dictionary,a:Dictionary):
	if e.rank!=2:return
	sequence=a.seq
	var i:int=e.ember_id
	var n:int=a.n
	var p:Vector3=e.pos
	var f:Vector3=a.dir
	var side:=f.cross(U)
	var q:Vector3=a.target
	var t:float=a.age-a.wind
	var wind:=t<0.
	progress=clampf(a.age/a.wind,0.,1.)
	match i:
		1:
			if n==1 and wind:path(p,f,S.IMP)
			elif n==2 and wind:fx.arc(landing(e,a.to)+U*.15,.32,.08,ASH)
		2:
			if n==1:charge(e,a,S.CROC)
			if n==2:
				if wind:sector(p,f,S.CROC_BITE)
				elif a.get("bit",false) and t<.41:sector(p,f,S.CROC_ROLL)
			if n==3 and wind:
				sector(p,f,S.TAIL,Hue.DANGER)
				for angle in S.SPLIT:path(p,f.rotated(U,angle),S.SCALE)
		3:
			if n==1:
				for j in 3:
					if t<j*.24:path(p,f.rotated(U,(1-j)*.399),S.GOURD)
			else:
				circle(p,S.BOMB_R+S.MARK_PAD)
		4:
			if n==1:
				for j in 3:
					if t<.42*j:
						sector(p,f.rotated(U,S.JAWS[j]),S.FANG)
						break
			else:
				for j in 3:
					var at:=0. if j<2 else .7
					if t<at+.32 and not a.done.has(str(j)) and (j<2 or not wind):
						box(p,f.rotated(U,S.BREATH[j]),S.FIRE,Hue.FIRE)
		5:
			if n==1:charge(e,a,S.FOAL)
			elif wind:sector(p,f,S.HOOF)
		6:
			if wind:sector(p,f,S.PUNCH if n==1 else S.FIST,Hue.LIGHT if n==1 else Hue.DANGER)
			elif n==1 and t<.45:sector(p,f,S.RIGHT)
		7:
			if n==1 and wind:sector(p,f,S.BELLOWS,Hue.CONTROL)
			if n==2 and wind and a.source.is_finite():
				for j in 3:
					var mark:=ground(a.source+f*(j+1)*.5)
					if dry(mark):circle(mark,.46+S.MARK_PAD,Hue.FIRE)
		8:
			if wind:sector(p,f,S.CLAY)
		9:
			if wind:box(p,f,S.BRAND)
		10:
			if wind and n==1:box(p,f,S.GUARD)
			elif n==2 and a.has("counter") and t<a.counter:sector(p,f,S.COUNTER)
			elif n==2 and not a.has("counter"):fx.arc(p+U*.72,.74,.08,Color("c48fff"),f,acos(.47))
		11:
			if n==1 and t<.65:sector(p,f,S.SPIN)
			if n==2 and t<.9:
				var at:=projected(e,side,maxf(0.,.25-maxf(0.,t))*5.6) if t<.25 else p
				sector(at,aim_toward(q-at,f),S.DANCE)
		12:
			if wind and n==1:path(p,f,S.BOLT,Hue.DANGER)
			if wind and n==2:box(p,f,S.RAM)
		13:
			if n==1 and wind:sector(p,f,S.SHEAR)
			if n==2 and t<.55:sector(projected(e,f,S.SNIP_STEP),f,S.SNIP)
		14:
			if n==1 and wind:box(p,f,S.SNARE,Hue.CONTROL)
		15:
			if n==1 and t<1.1:
				var j:=0 if wind else (1 if t<.55 else 2)
				sector(p,f,S.hot_blade(e.get("heat",0.)>maxf(0.,j*.55-t),j))
			elif n==2 and wind and a.source.is_finite():fx.beam(a.source+U*.65,p+U,.07,HOT)
		16:
			if n==1 and wind:sector(p,f,S.OAR)
			if n==2 and wind:path(p,f,S.SPRAY)
		17:
			if n==1 and wind:
				warnings.draw_area(p+f*S.STAMP_SHIFT,S.AXIS,S.ring(S.STAMP_R),Hue.DANGER,progress,p)
				box(p,f,S.CRACK)
			if n==2:
				for j in 3:
					if t<S.RHYTHM[j]:
						sector(p,f.rotated(U,S.HAMMERS[j]),S.SMITH,Hue.DANGER if j==2 else Hue.LIGHT)
						break
			if n==3 and wind:box(p,f,S.HORN,Hue.CONTROL)
			if n==4 and wind:fx.arc(p+U*.55,.86,.08,GOLD)
		18:
			if not wind:return
			if n==1:warnings.draw_area(q-f*S.WHALE.x*.5,f,S.lane(S.WHALE),Hue.DANGER,progress,q)
			if n==2:
				for j in 3:
					var at:=ground(q+side*(j-1)*1.53)
					if dry(at):circle(at,S.SPOUT_R+S.MARK_PAD)
			if n==3:warnings.draw_area(q,S.AXIS,S.ring(S.SLAP_R),Hue.DANGER,progress,q)
		19:
			if not wind:return
			match n:
				1:sector(p,f,S.EXECUTE,Hue.DANGER)
				2:box(p,f,S.HOOK,Hue.CONTROL)
				3:box(p,f,S.SENTENCE,Hue.DANGER)
				4:
					for j in [-1,1]:
						var point:=ground(q+f*j*.82)
						tether(point-side*2.71,point+side*2.71)
		20:
			if n==1 and wind:
				for j in 6:path(p,f.rotated(U,(j-2.5)*.325),S.SALVO)
			if n==2:
				match e.get("tool",0):
					0:
						if wind:sector(p,f,S.BLADE)
					1:
						if t<.5:sector(p,f,S.AXE,Hue.DANGER)
					2:
						if wind:box(p,f,S.SPEAR)
			if n==3 and t<.8:
				for j in range(0 if wind else 3,3 if wind else 4):
					var dir:=f.rotated(U,j*PI*.5)
					var at:=ground(q-dir*2.2)
					if dry(at):path(at,dir,S.CROSS)
			if n==4 and wind:
				for blade in field.embers:
					if blade[2]==e.id:path(blade[0],flat(blade[1]-blade[0]).normalized(),S.returning(dist(blade[0],blade[1])))
		21:
			if not wind:return
			if n==1:sector(p,f,S.SEDUCE)
			if n==2:path(p,f,S.CHARM,Hue.CONTROL)
			if n==4 and dry(q):warnings.draw_area(q,-side,S.ring(S.CAGE_R+S.CAGE_HALF,S.CAGE_R-S.CAGE_HALF,-S.CAGE_COS),Hue.CONTROL,progress)
		22:
			if n==1 and wind:box(p,f,S.SUCTION,Hue.CONTROL)
			elif n==1 and t<.7:sector(p,f,S.TEETH,Hue.DANGER)
			if n==2 and t<1.:sector(p,f,S.FLAME,Hue.FIRE)
			if n==3 and wind:box(p,f,S.PRESS,Hue.DANGER)
			if n==4 and wind and a.source.is_finite():fx.beam(a.source+U*.65,p+U,.07,HOT)
		23,25:
			if n==1:
				if i==23 and wind:sector(p,f,S.TWIN_A)
				elif (i==25 or e.get("inherit",false)) and t<(.8 if a.get("paired",false) or i==23 else 0.):sector(p,f,S.TWIN_B)
			if n==2:charge(e,a,S.TWINS)
			if n==3 and wind and i==23 and not other(e).is_empty():tether(p,other(e).pos)
		24:
			match n:
				1:
					if wind:sector(p,f,S.WING,Hue.DANGER)
				2:
					if wind:
						for angle in S.FAN_ANGLES:path(p,f.rotated(U,angle),S.FAN)
				3:
					if wind:sector(p,f,S.BEAK)
					elif t<.75 and a.has("second"):sector(p,a.second,S.PECK)
				4:
					if wind:
						for at in a.traces:
							if dry(at):circle(at,S.PRINT_R+S.MARK_PAD,Hue.FIRE)
				5:charge(e,a,S.DIVE)
				6:
					# Each group locks once when placed, then the mark itself counts down.
					if wind or (t>.38 and t<1.2):
						for j in [-1,0,1]:
							var at:=ground(hero()+side*j*1.96)
							if dry(at):circle(at,S.RAIN_R+S.MARK_PAD,Hue.FIRE)
				7:
					if wind:warnings.draw_area(p,-f,S.ring(.24+S.WAVE_HALF,0.,-S.WAVE_COS),Hue.FIRE,progress)
				8:
					if wind:
						for sign_side in [-1,1]:circle(p+side*.875*sign_side,S.WHIRL_R,Hue.FIRE)
				9:
					if not wind:return
					var pads:Array=a.safe
					warnings.ink.set_shader_parameter("refuges",Vector4(pads[0].x,pads[0].z,pads[1].x,pads[1].z))
					warnings.draw_area(d.layout.boss,S.AXIS,Vector4(S.EXCEPT_SAFE,d.layout.arena_radius,S.SANCTUARY,0.),Hue.DANGER,progress)
					for at in pads:circle(at,S.SANCTUARY,Hue.SAFE)
				10:
					if t<2.82:path(p,f,S.WISPS)
				11:
					if wind:circle(landing(e,q),S.SUN_R)
