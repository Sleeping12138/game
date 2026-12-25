extends RefCounted
## Project all offsets of a reward onto the connected player-side bank.
## World.ground also samples the moving bridge, unlike the original plan.
const UP=Vector3.UP
const SIDE=[Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]

static func supported(c,p:Vector3)->bool:
	if p.y<-.1 or (c.d.locked and not c.rules.in_bounds(p,.39)):return false
	for dir in SIDE:
		if absf(c.world.ground(p+dir*.37)-p.y)>.4:return false
	return true

static func resolve(c,point:Vector3)->Vector3:
	var bank:Vector3=c.rules.ground(c.player.global_position)
	if not supported(c,bank):
		bank=c.rules.ground(c.d.safe_pos)
	if not supported(c,bank):
		bank=c.rules.ground(c.d.layout.boss if c.d.locked else c.d.layout.spawn)
	var end:Vector3=c.rules.ground(point)
	var steps:=maxi(1,ceili(c.flat(end-bank).length()/.19))
	var last:=bank
	for i in range(1,steps+1):
		var p:Vector3=c.rules.ground(bank.lerp(end,float(i)/steps))
		if absf(p.y-last.y)>.4 or not supported(c,p):break
		if not c.clear_line(last+UP*.52,p+UP*.52):break
		last=p
	# Keep a collision radius between a prize and the first obstruction.
	var pose:Transform3D=c.player.global_transform
	for i in range(8):
		pose.origin=last+UP*.07
		if not c.player.test_move(pose,-UP*.035):return last
		last=c.rules.ground(last.move_toward(bank,.2))
	return bank

static func settle(c,first:int):
	for serial in range(first,c.d.serial+1):
		var obj:Dictionary=c.d.objects.get("loot_%s.%d"%[c.d.run_id,serial],{})
		if obj.get("kind")=="loot":obj.pos=resolve(c,obj.pos)
