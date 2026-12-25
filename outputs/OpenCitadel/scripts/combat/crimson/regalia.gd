extends RefCounted
## Logical state lives in the saved run. Only short cosmetic flourishes live on this instance.
const Ink=preload("res://scripts/combat/crimson/regalia_ink.gd")
const U=Vector3.UP
const EPS=.00001
var ink=Ink.new()

static func get_piece(c,slot:String,id:String)->Dictionary:
	var item:Dictionary=c.d.gear.get(slot,{})
	return item if item.get("id","")==id else {}

static func _weapon(c)->Dictionary:
	return {} if c.run.disarmed() else c.d.gear.get("weapon",{})

# The eye opens on each successful direct strike. A shielded zero does not spend a hit.
static func eyes(c,e:Dictionary)->int:
	var jewel:=get_piece(c,"neck","lotus_heart")
	if jewel.is_empty():return 0
	if jewel.get("focus","")!=e.id or jewel.get("until",0.)<=c.d.elapsed+EPS:return 1
	return mini(5,jewel.count_hits+1)

static func _echo(c,e:Dictionary,power:float,repeat_hit:=false):
	if power<=0. or not c._target(e,-INF,INF):return
	var kind=c.DamageKind.ECHO if repeat_hit else c.DamageKind.SECONDARY
	c._damage_enemy(e,c.rules.defend(e,power,false),false,true,0,kind)

func contact(c,e:Dictionary,loss:float,ordinary:bool,cast:Dictionary,stacks:int):
	var t:float=c.d.elapsed
	if stacks==0 and c.d.gear.get("neck",{}).get("id")!="vow_knot" and c.d.gear.get("ring",{}).get("id")!="envoy_ring" and c.d.gear.get("weapon",{}).get("id") not in ["moon_blade","fate_brush"]:return
	var loc:Vector3=ink.surface(c,e)
	var a:Dictionary=c.state.get("v3",{})
	var basic:bool=c.Cave.basic(c,ordinary)
	var blade:=_weapon(c)
	var ring:=get_piece(c,"ring","envoy_ring")
	var knot:=get_piece(c,"neck","vow_knot")
	if stacks>0:
		var lotus:=get_piece(c,"neck","lotus_heart")
		lotus.merge({"focus":e.id,"count_hits":stacks,"until":t+3.},true)
		if stacks==5:ink.flash("flower",loc,t)
	if not knot.is_empty() and not e.dead and knot.get("next_link",0.)<=t+EPS:
		knot.next_link=t+5.
		c.state.silk={"id":e.id,"uid":knot.uid,"end":t+3.}
		ink.flash("knot",loc,t)
	if basic:
		if not ring.is_empty():ring.yin=true
		match blade.get("id",""):
			"moon_blade":
				var serial:int=a.get("serial",c.state.get("cave_swing",0))
				if blade.get("swing",-1)!=serial:
					var previous:int=blade.get("cuts",0) if blade.get("swing",-1)==serial-1 else 0
					blade.swing=serial
					blade.cuts=mini(5,previous+1)
					if blade.cuts==5:ink.flash("ready",c.player.position+U,t)
			"fate_brush":
				if not e.dead:
					var n:int=e.get("seals",0) if e.get("ink_uid","")==blade.uid else 0
					e.ink_uid=blade.uid
					e.seals=mini(5,n+1)
					ink.flash("stamp",loc,t)
	elif ordinary and a.get("action",0)==5 and a.get("slam_step",0)==1 and blade.get("id")=="fate_brush":
		if e.get("ink_uid","")==blade.uid and e.get("seals",0)>0:
			var n:int=e.seals
			e.erase("seals")
			e.erase("ink_uid")
			ink.flash("break",loc,t)
			c.fx.burst(loc,Ink.GOLD,6+n)
			_echo(c,e,c._sheet.atk*.25*n,true)
	elif not ordinary and ring.get("yin",false) and not cast.has("kind"):
		ring.erase("yin")
		c.d.mp=minf(c._sheet.mp,c.d.mp+3.)
		ink.flash("envoys",loc,t)
		_echo(c,e,loss*.3,true)

# Fired from the first active animation frame, even if the physical blade misses.
func release(c,heavy:bool):
	if c._hero_safe:return
	var blade:=_weapon(c)
	var a:Dictionary=c.state.get("v3",{})
	var serial:int=a.get("serial",c.state.get("cave_swing",0))
	if heavy:
		if blade.get("id")!="river_trident" or a.get("ratio",0.)<1. or a.get("slam_step",0)!=1:return
		if c.state.get("trident_serial",-1)==serial:return
		c.state.trident_serial=serial
		_wave(c,"river",c.player.position,c.d.face,.6,6.3)
	elif blade.get("id")=="moon_blade" and blade.get("cuts",0)==5 and blade.get("swing",-1)+1==serial:
		blade.cuts=0
		_wave(c,"moon",c.player.position,c.d.face,1.5,7.4)

static func _wave(c,kind:String,origin:Vector3,face:Vector3,factor:float,reach:float,delay:=0.):
	if not c.state.has("court_waves"):c.state.court_waves=[]
	var rays:=[]
	for angle in ([-.38,0.,.38] if kind=="river" else [0.]):
		rays.append(face.rotated(U,angle).normalized())
	c.state.court_waves.append({"kind":kind,"start":c.d.elapsed+delay,"reach":reach,
		"origin":origin,"rays":rays,"at":0.,"seen":{},"power":c._sheet.atk*factor,"locked":c.d.locked})

func _advance(c,w:Dictionary)->bool:
	var elapsed:float=c.d.elapsed-w.start
	var root:Vector3=w.origin+U*.76
	if c.d.locked!=w.locked:return true
	if elapsed<0.:
		ink.shade(c.fx,root,w.rays[0],elapsed+0.5,false)
		return false
	var tip:=minf(w.reach,elapsed*(11. if w.kind=="shade" else 15.))
	var radius:float={"moon":.99,"river":.32,"shade":.53}[w.kind]
	# Resolve the active hurt volumes once per sweep. Never serialize the temporary
	# back references from recipients, and share a single hit set across lanes.
	var bodies:Array=c.rules.recipients(root,true) if c.procession else c.near
	for dir in w.rays.duplicate():
		var src:Vector3=root+dir*w.at
		var dest:Vector3=root+dir*tip
		if not c.clear_line(src,dest) or c.world.is_safe(dest):
			w.rays.erase(dir)
			continue
		ink.wave(c.fx,w.kind,dest,dir,minf(1.,(w.reach-tip)*2.),tip)
		for e in bodies:
			if w.seen.has(e.id) or not c._target(e,root.y-.4,root.y+.48):continue
			var offset:Vector3=c.flat(e.pos-root)
			var along:float=offset.dot(dir)
			var r:float=e.shape.r if e.has("shape") else c.Stats.stats(e.kind).r
			if along<maxf(0.,w.at-r) or along>tip+r:continue
			if absf(offset.dot(dir.cross(U)))>radius+r:continue
			var hit:Vector3=e.pos+U*(e.lift+.68)
			if not c.melee_line(src,hit):continue
			if c.procession and e.has("court_owner"):
				# Cloth is a decoy, petals and the two envoys share their owner's life.
				if e.zone=="gown":continue
				if not c.rules.select_part(e,false,0,{}):continue
				c.rules.part_id=""
				c.rules.part_name=""
			w.seen[e.id]=true
			c.fx.burst(hit,Ink.JADE if w.kind=="shade" else Ink.ROSE,6)
			_echo(c,e.get("court_owner",e),w.power)
	w.at=tip
	return tip>=w.reach or w.rays.is_empty()

func _thread(c,rolling:bool):
	var link:Dictionary=c.state.silk
	var target:Dictionary=c.d.enemies.get(link.id,{})
	var a:Vector3=c.player.position+U*.82
	if link.end<=c.d.elapsed+EPS or target.is_empty() or not c._target(target,-INF,INF) or get_piece(c,"neck","vow_knot").get("uid")!=link.uid:
		c.state.erase("silk")
		return
	var b:Vector3=target.pos+U*(.84+target.lift)
	if not c.clear_line(a,b):
		c.state.erase("silk")
		return
	if rolling and not c.state.get("court_roll",false):
		c.state.erase("silk")
		ink.flash("snap",ink.surface(c,target),c.d.elapsed,a)
		c.fx.burst(b,Ink.RED,9)
		_echo(c,target,c._sheet.atk)
	else:
		ink.cord(c.fx,a+ink.right.cross(ink.up)*.35,ink.surface(c,target),c.d.elapsed)

func _step(c,rolling:bool):
	var point:Vector3=c.player.position
	var boots:=get_piece(c,"feet","shade_boots")
	if boots.is_empty():
		c.state.erase("footprint")
		return
	if not c.state.has("footprint") or not rolling:
		c.state.footprint={"last":point,"spent":false}
		return
	var f:Dictionary=c.state.footprint
	var prev:Vector3=f.last
	f.last=point
	var movement:Vector3=c.flat(point-prev)
	if c._hero_safe or f.spent or movement.length_squared()>.81 or movement.is_zero_approx():return
	var dir:=movement.normalized()
	var bodies:Array=c.rules.recipients(point,true) if c.procession else c.near
	for e in bodies:
		if e.get("zone","")=="gown":continue
		if not c._target(e,point.y,point.y+1.18):continue
		var offset:Vector3=c.flat(e.pos-prev)
		if offset.dot(dir)<0. or offset.dot(dir)>movement.length()+EPS:continue
		var r:float=e.shape.r if e.has("shape") else c.Stats.stats(e.kind).r
		if absf(offset.dot(dir.cross(U)))>r+.14:continue
		var launch:Vector3=prev-dir*.77
		if not c.melee_line(launch+U*.66,e.pos+U*.66):launch=prev
		_wave(c,"shade",launch,dir,.6,3.8,.5)
		f.spent=true
		return

func advance(c,rolling:bool):
	if c.state.has("silk"):_thread(c,rolling)
	if c.state.has("footprint") or c.d.gear.get("feet",{}).get("id")=="shade_boots":_step(c,rolling)
	if rolling and c.d.gear.get("neck",{}).get("id")=="vow_knot":c.state.court_roll=true
	elif c.state.has("court_roll"):c.state.erase("court_roll")
	if not c.state.has("court_waves"):return
	var waves:Array=c.state.court_waves
	for i in range(waves.size()-1,-1,-1):
		if _advance(c,waves[i]):waves.remove_at(i)
	if waves.is_empty():c.state.erase("court_waves")

func draw(c):
	if c.state.erase("court_substitute"):
		ink.flash("double",c.player.position+U*.78-c.d.face*.91,c.d.elapsed,c.d.face)
		c.fx.burst(c.player.position+U*.7,Ink.GOLD,14)
	ink.draw(c,_weapon(c))
