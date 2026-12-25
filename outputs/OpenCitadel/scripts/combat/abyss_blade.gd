extends "res://scripts/warrior_v3/sweep.gd"
## Resolve the actual moving plate, stinger, fin or exposed core under the
## blade. Part data is frame-local. Neither bone nodes nor it enter the save.
func targets(c)->Array:
	var all:=[]
	for e in c.near:
		if e.dead or not c.abyss.targetable(e):continue
		for volume in c.abyss.parts(e):
			volume.target=e
			volume.id=e.id
			volume.kind=e.kind
			all.append(volume)
	return all

func capsule(e:Dictionary)->Dictionary:return e.shape

func contact(w,e:Dictionary,point:Vector3):
	var actor:Dictionary=e.target
	actor.part=e.part
	w.strike(actor,point)
	actor.erase("part")
