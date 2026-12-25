extends "res://scripts/warrior_v3/sweep.gd"
## Only the tested capsule is transient. Skill ledgers, rewards and status always
## use the owner id. Never put a back reference into a save dictionary.
var tip:=Vector3.ZERO

func _sweep(w,path:Array[PackedVector3Array]):
	tip=path[-1][3]
	super(w,path)

func targets(c)->Array:
	return c.rules.recipients(tip if c.warrior.s.action!=5 else c.player.position,c.warrior.s.action in [5,6])

func capsule(e:Dictionary)->Dictionary:
	if e.has("shape"):return e.shape
	return super(e)

func contact(w,part:Dictionary,point:Vector3):
	var owner:Dictionary=part.get("court_owner",part)
	if owner.dead:return
	if not w.c.rules.select_part(part,true,w.s.action,{}):
		w.c.state.hit[owner.id]=true
		return
	w.strike(owner,point)
