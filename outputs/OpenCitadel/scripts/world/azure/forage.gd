extends RefCounted
## Physical objects share the run's ordinary melee arc, sight and save ledger.
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const TINT={"dew_cap":Color("70ffbc"),"ore_bloom":Color("d793ff"),"shutter":Color("ffb65c"),"supply":Color("ffcb73")}

static func build(node:Node3D,b,o:Dictionary):
	if o.kind=="shutter":
		node.rotation.y=atan2(o.axis.x,o.axis.z)
		b.solid(U*1.92,Vector3(3.04,3.95,.44))
		for j in 7:
			var p:=X*(j-3)*.426
			var top:=2.88+.14*sin(j*7.2)
			b.add("*box",p+U*top*.5,Vector3(.39,top,.19),"875030" if j%2 else "5b3941")
			b.add("*box",p+X*.145+U*top*.5-Z*.104,Vector3(.036,top,.016),"b67d4c")
		for sign0 in [-1,1]:
			var brace:Vector3=U*1.43-Z*(.19+.049*sign0)
			b.add("*box",brace,Vector3(3.57,.28,.127),"bb7940",Z*sign0*.696)
			for side in [-1,1]:
				b.add("*box",brace+Vector3(1.15*side,.954*side*sign0,-.074),Vector3(.124,.124,.028),"33384c",Z*.7)
		b.add("*box",U*1.44-Z*.34,Vector3(.55,.55,.07),"513045",Z*.785)
		b.add("*box",U*1.44-Z*.39,Vector3(.36,.36,.06),"ffce6a",Z*.785)
		for j in 7:
			b.add("*oct",X*(j-3)*.4+U*2.94,Vector3(.66,.98+.42*cos(j),.76),"364761",Z*.15*sin(j))
	elif o.kind=="supply":
		b.solid(U*.409,Vector3(.92,.82,.92))
		b.add("*box",U*.404,Vector3(.88,.778,.88),"824633")
		for j in 4:
			b.add("*box",U*(.102+.20*j),Vector3(.901,.047,.901),"a57046")
		for s in [-1,1]:
			b.add("*box",U*(.4+s*.35),Vector3(.961,.105,.961),"473342")
			b.add("*box",X*(s*.319)+U*.41,Vector3(.082,.842,.936),"dea355")
			b.add("*box",Z*(s*.46)+U*.41,Vector3(.87,.105,.054),"dc9d51",Z*s*.746)
		b.add("*box",U*.84,Vector3(.286,.066,.286),"ffe4a2",U*.785)
	elif o.kind=="dew_cap":
		for j in 3:
			var p:=Vector3(.395*cos(j*2.4),0,.395*sin(j*2.4)) if j else Vector3.ZERO
			var s:=.57 if j else 1.
			b.add("*oct",p+U*.37*s,Vector3(.226,.79,.226)*s,"70c8b8")
			b.add("*oct",p+U*.704*s,Vector3(1.14,.102,1.14)*s,"51f7ac")
			b.add("*oct",p+U*.813*s,Vector3(1.04,.168,1.04)*s,"22876e")
			b.add("*cone",p+U*1.04*s,Vector3(1.03,.352,1.03)*s,"44c593")
		for j in 7:
			b.add("*box",Vector3(.374*cos(j*.897),.963,.374*sin(j*.897)),Vector3(.085,.054,.085),"ebffb1")
		b.add("*box",U*1.365,Vector3(.12,.212,.12),"ceff8c",X*.63+Z*.72)
	else:
		for j in 6:
			var tilt:=Basis(U,j*1.26)*Basis(Z,.58 if j else .0)
			var length:=.62+.29*sin(3.7*j) if j else 1.18
			var pos:=tilt.y*length*.5
			var v:=Vector3(.274,length,.274)
			b.add("*oct",pos,v,"9a4cc5",tilt.get_euler())
			b.add("*cone",pos*2.+tilt.y*.14,Vector3(.282,.29,.282),"f5baff",tilt.get_euler())
			b.add("*oct",pos,Vector3(.29,.076,.29),"ffd079",tilt.get_euler())
		b.add("*oct",U*.11,Vector3(1.14,.197,1.14),"56476d")

static func discover(d:Dictionary,p:Vector3):
	for pocket in d.layout.get("hollows",[]):
		var key:String="hollow_"+pocket.kind
		if d.objects.has(key) or (pocket.kind=="shaft" and not d.objects.ore_shutter.used):continue
		var v:Vector3=p-pocket.mouth
		var t:=v.dot(pocket.axis)
		if t<.48 or t>10.55 or absf(v.y)>2.8 or absf(v.dot(pocket.axis.cross(U)))>(1.51 if t<2.5 else 3.51):continue
		d.objects[key]={"kind":"chest","pos":pocket.prize,"group":key,"used":false}

static func strike(c,o:Dictionary,where:Vector3):
	if o.used or c.d.locked or c.d.hp<=0.:return
	o.used=true
	var tint:Color=TINT[o.kind]
	c.fx.burst(where,tint,22)
	c.world._landscape.scatter(c.d.elapsed,where,tint,o.kind)
	match o.kind:
		"dew_cap":
			var top:float=c.run.stats().hp
			if c.d.hp>=top:
				c.run.drop(c.run.potion("hp"),o.pos)
			else:
				c.d.hp=minf(top,c.d.hp+top*.18)
		"supply":
			c.run.earn(8)
			c.run.drop(c.run.trophy("old_copper",0),o.pos)
		"ore_bloom":
			c.run.drop(c.run.trophy("violet_shard",0),o.pos)
			# The mineral burst ignores the player, neutrals and bosses. Use
			# normal shield/death handling, without triggering weapon passives.
			for e in c.near:
				if e.dead or e.rank==2 or e.pos.distance_squared_to(o.pos)>4.25*4.25:continue
				if not c._target(e,o.pos.y-1.,o.pos.y+2.3):continue
				if c.clear_line(o.pos+U*.77,e.pos+U*(.74+e.lift)):
					c._damage_enemy(e,24.,false,true,0,c.DamageKind.SECONDARY)
