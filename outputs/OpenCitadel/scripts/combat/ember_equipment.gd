extends RefCounted
## Simulation hooks for the eight forge items. Only successful direct damage
## calls contact(). Echoes go straight to the ordinary death/reward pipeline.
const Traits = preload("res://scripts/run/ember_traits.gd")
const Motion = preload("res://data/movement.gd")
const Stats = preload("res://data/enemies.gd")
const Art = preload("res://scripts/combat/ember_gear_fx.gd")
const UP = Vector3.UP
const EPS = .00001

static func begin(c) -> void:
	var ring := Traits.slot(c.d,"ring","twins_ring")
	if ring.is_empty():return
	var now:float=c.d.elapsed
	var period:=Motion.cooldown(c.d)
	if Motion.phase(c.d.roll_cd,period)>=0.:
		c.state.twin_roll=ring.uid
	elif c.state.has("twin_roll"):
		var finish:float=now-maxf(0.,period-c.d.roll_cd-Motion.DURATION)
		if ring.uid==c.state.twin_roll and maxf(ring.get("twin_ready",0.),ring.get("ward_end",0.))<=finish+EPS:
			ring.edge_end=finish+2.
		c.state.erase("twin_roll")

static func dodge(c,source:String,amount:float):
	if source=="spike" or amount<=0. or not Motion.evading(c.d.roll_cd,Motion.cooldown(c.d)):return
	var neck:=Traits.slot(c.d,"neck","mirage_neck")
	if neck.is_empty() or neck.get("mirage_ready",0.)>c.d.elapsed+EPS:return
	neck.mirage_ready=c.d.elapsed+5.
	neck.mirage_until=c.d.elapsed+3.
	c.d.mp=minf(c.run.stats().mp,c.d.mp+5.)
	c.fx.burst(c.player.position+UP*.63,Color("ff8bdb"),10)

static func interrupt(c):
	var weapon:Dictionary=c.d.gear.get("weapon",{})
	if weapon.has("plumes"):
		weapon.erase("plumes")
		weapon.erase("feather_swing")

static func on_cast(c,cast:Dictionary):
	interrupt(c)
	if cast.id<=0 or cast.id>15:return
	var now:float=c.d.elapsed
	var sword:=Traits.slot(c.d,"weapon","return_sword")
	if not sword.is_empty() and not c.run.disarmed() and sword.get("return_ready",0.)<=now+EPS:
		sword.return_until=now+3.
	var neck:=Traits.slot(c.d,"neck","mirage_neck")
	if neck.get("mirage_until",0.)>now+EPS:
		cast.mirage=neck.uid
		neck.erase("mirage_until")

static func boosted(c,cast:Dictionary)->bool:
	return cast.has("mirage") and cast.get("hits",0)==0 and cast.mirage==c.d.gear.get("neck",{}).get("uid","")

static func _bonus(c,e:Dictionary,amount:float,echo:=false,tint:=Art.GOLD):
	if e.get("ember_id",0)==26 or not c._target(e,-INF,INF):return
	var kind=c.DamageKind.ECHO if echo else c.DamageKind.SECONDARY
	c._damage_enemy(e,amount if echo else c.rules.defend(e,amount,false),false,true,0,kind,tint)

static func contact(c,e:Dictionary,loss:float,ordinary:bool,cast:Dictionary):
	if not ordinary:
		if boosted(c,cast):
			cast.erase("mirage")
			c.fx.burst(e.pos+UP*(e.lift+.74),Color("ff77cb"),12)
		return
	if c.run.disarmed():return
	var s:Dictionary=c.state.get("v3",{})
	var cut:int=s.get("action",0)
	var weapon:Dictionary=c.d.gear.get("weapon",{})
	var now:float=c.d.elapsed
	var at:Vector3=e.pos+UP*(.65+e.lift)
	if weapon.get("id")=="chain_blade":
		if cut==4 and not e.dead:
			if not weapon.has("links"):weapon.links={}
			weapon.links[e.id]=now+2.
			c.fx.burst(at,Color("ff9b51"),6)
		elif cut==6 and weapon.get("links",{}).get(e.id,0.)>now+EPS:
			weapon.links.erase(e.id)
			c.state.chain_cut={"end":now+.19,"at":at}
			c.fx.burst(at,Color("ffd486"),15)
			_bonus(c,e,c._sheet.atk*.8)
	if cut not in [1,2,3,4]:return
	if weapon.get("id")=="phoenix_sword" and cut<4 and weapon.get("feather_swing",-1)!=s.serial:
		weapon.feather_swing=s.serial
		weapon.plumes=mini(3,weapon.get("plumes",0)+1)
		c.fx.burst(at,Art.feather(weapon),6)
	var ring:=Traits.slot(c.d,"ring","twins_ring")
	if ring.get("edge_end",0.)>now+EPS:
		ring.erase("edge_end")
		ring.ward_end=now+3.
		c.fx.burst(at,Color("ff6250"),8)
		_bonus(c,e,loss*.25,true)

# Projectiles are emitted at the active frame, even if the melee sweep misses.
static func swing(c,s:Dictionary):
	var w:Dictionary=c.d.gear.get("weapon",{})
	if w.get("id") not in ["phoenix_sword","return_sword"] or w.get("fired_swing",-1)==s.serial:return
	w.fired_swing=s.serial
	if c._hero_safe or c.run.disarmed():
		interrupt(c)
		return
	if w.id=="phoenix_sword" and s.action==4:
		var count:int=w.get("plumes",0)
		interrupt(c)
		if count>0:_fire(c,w,count,false)
	elif w.id=="return_sword" and w.get("return_until",0.)>c.d.elapsed+EPS:
		w.erase("return_until")
		w.return_ready=c.d.elapsed+4.
		_fire(c,w,1,true)

static func _fire(c,w:Dictionary,count:int,flying:bool):
	if not c.state.has("ember_volley"):c.state.ember_volley=[]
	var start:Vector3=c.player.global_position+UP*.83
	var shots:=[]
	for j in count:
		var dir:Vector3=c.player.face.rotated(UP,(j-(count-1)*.5)*.21).normalized()
		shots.append({"p":start,"v":dir,"left":5. if flying else 4.,"returning":false,"hit":{}})
	c.state.ember_volley.append({"sword":flying,"white":w.get("white",false),"counts":{},"shots":shots,
		"power":c._sheet.atk*(.30 if flying else .40)})
	c.fx.burst(start,Art.ICE if flying else Art.feather(w),8)

# Sweep each segment against the terrain, then capsules. Per-leg and per-volley
# ledgers survive serialization without relying on Dictionary reference identity.
static func _travel(c,batch:Dictionary,shot:Dictionary,dt:float)->bool:
	var a:Vector3=shot.p
	var distance:float=shot.left
	if shot.returning:
		var delta:Vector3=c.player.global_position+UP*.83-a
		if delta.length()<.09:return false
		shot.v=delta.normalized()
		distance=minf(distance,delta.length())
	var step:=minf(distance,dt*(13. if batch.sword else 11.))
	var b:Vector3=a+shot.v*step
	var ray:=PhysicsRayQueryParameters3D.create(a,b,1)
	var wall:Dictionary=c.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():b=wall.position-shot.v*minf(.035,a.distance_to(wall.position))
	for e in c.near:
		if e.get("ember_id",0)==26 or shot.hit.has(e.id) or batch.counts.get(e.id,0)>=2:continue
		if not c._target(e,minf(a.y,b.y)-.24,maxf(a.y,b.y)+.24):continue
		var point:Vector3=Geometry3D.get_closest_point_to_segment(c.flat(e.pos),c.flat(a),c.flat(b))
		var radius:float=Stats.stats(e.kind).r+.16
		if (point-c.flat(e.pos)).length_squared()>radius*radius:continue
		if not c.clear_line(a,Vector3(e.pos.x,clampf(a.y,e.pos.y+e.lift+.15,e.pos.y+e.lift+Stats.stats(e.kind).h),e.pos.z)):continue
		shot.hit[e.id]=true
		batch.counts[e.id]=batch.counts.get(e.id,0)+1
		_bonus(c,e,batch.power,false,Art.ICE if batch.sword else Art.feather(batch))
		c.fx.burst(b,Art.ICE if batch.sword else Art.feather(batch),5)
	shot.p=b
	shot.left-=step
	Art.flight(c,batch,shot)
	if wall.is_empty() and step+EPS<distance:return true
	if batch.sword and not shot.returning:
		shot.returning=true
		shot.left=8.
		shot.hit.clear()
		c.fx.burst(b,Art.ICE,7)
		return true
	if not wall.is_empty():c.fx.burst(b,Art.ICE if batch.sword else Art.feather(batch),5)
	return false

static func tick(c,dt:float):
	var w:Dictionary=c.d.gear.get("weapon",{})
	var s:Dictionary=c.state.get("v3",{})
	if w.has("plumes") and (s.get("combo",0)==0 or c.run.disarmed()):interrupt(c)
	Art.signals(c,s,w)
	if not c.state.has("ember_volley"):return
	var batches:Array=c.state.ember_volley
	for j in range(batches.size()-1,-1,-1):
		var shots:Array=batches[j].shots
		for i in range(shots.size()-1,-1,-1):
			if not _travel(c,batches[j],shots[i],dt):shots.remove_at(i)
		if shots.is_empty():batches.remove_at(j)
	if batches.is_empty():c.state.erase("ember_volley")
