extends RefCounted
## Draw bounded transients into the combat renderer's shared triangle stream.
const UP=Vector3.UP
const ICE=Color("79efff")
const GOLD=Color("ffbe49")
const WHITE=Color("c1f4ff")
const Traits=preload("res://scripts/run/ember_traits.gd")

static func feather(w:Dictionary)->Color:
	return WHITE if w.get("white",false) else Color("ff8b29")

static func flight(c,batch:Dictionary,shot:Dictionary):
	var tip:Vector3=shot.p
	var v:Vector3=shot.v
	var side:Vector3=v.cross(UP).normalized()
	var fx=c.fx
	if batch.sword:
		var edge:=GOLD if shot.returning else ICE
		var base:=tip-v*.91
		var mid:=tip-v*.26
		var guard:=side*.24
		fx.quad(tip,mid+side*.105,base,mid-side*.105,edge)
		fx.beam(tip,base-v*.24,.027,Color("fffbd6"))
		fx.quad(base+guard+v*.09,base+v*.085,base-guard-v*.09,base-v*.085,GOLD)
		for s in [-1,1]:
			fx.quad(base+side*s*.08,base+side*s*.16,base-v*.79+side*s*.16,base-v*.38+side*s*.093,Color(edge,.42))
	else:
		var ink:=feather(batch)
		var rim:=Color("67bcff") if batch.white else Color("fa4827")
		var base:=tip-v*.85
		var mid:=tip-v*.31
		fx.quad(tip,mid+side*.16,base,mid-side*.13,ink)
		for s in [-1,1]:
			for i in 3:
				var p:=mid-v*(.135*i)
				var spread:Vector3=side*s*(.15-i*.023)
				fx.quad(p,p+spread,p+spread*1.28-v*.30,p-v*.134,Color(rim,.84-i*.15))
		fx.beam(tip+UP*.03,base+UP*.03-v*.18,.029,Color("fffad9"))
		fx.beam(base,base-v*.57,.022,Color(ink,.44))

static func signals(c,s:Dictionary,w:Dictionary):
	var now:float=c.d.elapsed
	var hero:Vector3=c.player.position
	var fx=c.fx
	var face:Vector3=c.d.face
	var d:Dictionary=c.d
	var plate:Dictionary=d.gear.get("chest",{})
	var ring:Dictionary=d.gear.get("ring",{})
	var head:Dictionary=d.gear.get("head",{})
	var neck:Dictionary=d.gear.get("neck",{})
	if w.get("id")=="phoenix_sword" and c.player.get("avatar"):
		c.player.avatar.feathers(w)
	if w.get("return_until",0.)>now:
		fx.arc(hero+UP*.34,.67,.05,ICE,face.rotated(UP,now*4.),.76)
		fx.arc(hero+UP*.34,.67,.05,ICE,-face.rotated(UP,now*4.),.76)
	if w.has("links"):
		for id in w.links.keys():
			var e:Dictionary=d.enemies.get(id,{})
			if w.links[id]<=now or e.get("dead",true):
				w.links.erase(id)
			elif c.world.visible_at(e.pos):
				var at:Vector3=e.pos+UP*(e.lift+.72)
				for j in 4:fx.arc(at,.61,.054,GOLD,face.rotated(UP,j*PI*.5+now*2),.53)
		if w.links.is_empty():w.erase("links")
	if c.state.has("chain_cut"):
		var cut:Dictionary=c.state.chain_cut
		if cut.end<=now:c.state.erase("chain_cut")
		else:
			var reach:=Vector3(.81,.85,.28)
			fx.beam(cut.at-reach,cut.at+reach,.082,Color(GOLD,(cut.end-now)*5.))
			reach.y=-.85
			fx.beam(cut.at-reach,cut.at+reach,.061,Color("ffe4bc"))
	if Traits.barrier(d)>0.:
		var dir:=face.rotated(UP,now*1.45)
		for j in 3:
			var axis:=dir.rotated(UP,TAU*j/3.)
			var center:=hero+UP*.86+axis*.76
			var across:=axis.cross(UP)*.115
			fx.arc(hero+UP*.86,.78,.046,GOLD,axis,.83)
			fx.quad(center+UP*.19,center+across,center-UP*.19,center-across,Color("ff893bce"))
		if head.get("flare",0.)>now:fx.arc(hero+UP*.2,1.16-(head.flare-now)*2.,.065,GOLD)
	if plate.get("brace_end",0.)>now:
		for j in 3:
			var r:float=.64+.09*j
			fx.arc(hero+UP*(.46+.24*j),r,.078,Color(ICE,(plate.brace_end-now)*2.4),face,2.6)
	if ring.get("edge_end",0.)>now or ring.get("ward_end",0.)>now:
		var guard:bool=ring.get("ward_end",0.)>now
		fx.arc(hero+UP*.23,.64,.068,GOLD if guard else Color("ff4a3b"),face,1.42)
	if ring.get("flash_end",0.)>now:fx.arc(hero+UP*.45,1.12-(ring.flash_end-now),.084,GOLD)
	if neck.get("mirage_until",0.)>now:
		for j in [-1,1]:
			var wing:Vector3=UP.cross(face)*j
			var a:=hero+UP*.87
			fx.quad(a,a+wing*.55+UP*.13,a+wing*.81+UP*(.35+.12*sin(now*11)),a+wing*.43-UP*.1,Color("ef7ffbc8"))
	if s.get("charging",false) and d.gear.get("hands",{}).get("id")=="forge_gloves":
		var t:float=s.ratio
		fx.arc(hero+UP*.18,.78,.073,Color("fff9b0") if t>=1. else GOLD,face,maxf(.04,PI*t))
