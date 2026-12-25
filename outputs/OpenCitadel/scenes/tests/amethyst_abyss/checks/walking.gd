extends "base.gd"
## Walk tests from the default demonstration positions. Input is held off
## for a quarter second after a tell is committed. No sprint/roll/invulnerability.
## Rows = id, index, direction in degrees relative to cast, distance,
## last lock (seconds), danger at (seconds), primary region (optional).
const ROUTES=[
	[1,0,90,1.41,0.,.62],
	[2,0,90,1.73,0.,.84],
	[3,0,-90,1.78,0.,1.49],
	[4,0,-90,1.62,0.,1.61,"drill"],
	[5,0,0,1.04,0.,.74],
	[6,0,0,1.21,0.,.82],
	[7,0,0,1.19,0.,.775],
	[7,1,90,1.69,0.,1.17],
	[8,0,-90,1.87,.43,1.43],
	[9,0,90,1.41,0.,.82],
	[9,1,90,1.41,0.,.85],
	[10,0,90,1.74,0.,1.16],
	[11,0,-90,1.5,0.,.89],
	[12,0,-90,1.44,.885,1.592],
	[13,0,-90,1.45,.39,1.15],
	[14,0,0,2.46,0.,1.06],
	[15,0,0,1.6,1.21,1.84,"spin"],
	[16,0,90,1.86,0.,1.2],
	[16,1,0,1.36,0.,.94],
	[16,2,0,1.23,0.,1.],
	[17,0,0,1.71,0.,.91],
	[17,1,90,1.72,0.,.995],
	[17,2,0,1.85,0.,1.02],
	[19,0,0,1.89,0.,.92],
	[19,1,0,2.46,.77,1.67],
	[19,2,90,1.95,.97,1.91],
	[20,0,90,3.95,0.,1.37],
	[20,1,0,1.86,1.24,1.94],
	[20,2,0,1.19,0.,.73],
	[21,0,0,1.52,0.,1.45],
	[21,2,90,1.71,0.,1.12],
	[22,0,-90,2.14,0.,.97],
	[22,1,90,1.64,0.,.875],
	[22,2,0,1.94,0.,1.15],
	[23,1,90,1.58,0.,.98],
	[23,3,90,1.56,0.,.98],
	[23,4,180,2.83,0.,1.33],
	[23,5,0,1.92,0.,1.18],
	[23,8,90,2.59,0.,1.25]
]
func cases():
	var n=0
	for row in ROUTES:
		if not choose(row[0]):continue
		await _walk(row)
		n+=1
	if choose(23):
		for lane in [2.,5.,8.,9.96]:await _echo(lane)
	if choose(14):await _mix()
	if choose(21):await _mirrors()
	if choose(12):await _barrage()
	print("ROUTES ",n)

func forward(u):
	return g.flat(g.hero()-u.p).normalized()

func start_walk(dir:Vector3):
	g.pad.mobile=true
	g.pad.touch(3,"move",Vector2(130,600))
	g.pad.drag(3,Vector2(130,600)+g.pad.view_xy(dir.normalized())*71.)

func release():
	g.pad.release(3)

func _walk(row:Array):
	var id=row[0]
	var k=row[1]
	var u=trial(id,k)
	g.invincible=false
	var label="%02d.%d "%[id,k+1]
	var direction=forward(u).rotated(Vector3.UP,deg_to_rad(row[2]))
	if id==10:direction=Vector3.RIGHT
	if id==22 and k==0:direction=Vector3.RIGHT
	await tick(26)
	ok(u.mode=="action",label+"starts")
	var start=ceili((row[4]+.25)*60.)
	var safe=-1.
	var was_inside=false
	var active=false
	var origin=g.hero()
	var previous=g.hero()
	var distance=0.
	var speed=0.
	var nominal=g._sheet.speed
	var ends=u.a.time
	var deadline=row[5]
	var delta=0.
	var seen=false
	var second_exit=false
	var signal_tag=row[6] if row.size()>6 else ""
	for step in ceili(ends*60.)+18:
		if step==start:
			origin=g.hero()
			start_walk(direction)
			active=true
		if id==23 and k==5 and step==106:
			# The second pool of stones has independently marked our most
			# recent stop. Return to the first, now extinguished, batch.
			start_walk(-direction)
			second_exit=true
		if second_exit and step==131:release()
		if active and distance>=row[3]:
			release()
			active=false
		await tick(1)
		if u.mode!="action":u.cd=30.
		var p=g.hero()
		var d=g.flat(p-previous).length()
		if active:
			distance+=d
			speed=maxf(speed,d/DT)
		previous=p
		var outside=true
		for z in g.field.list:
			if not signal_tag.is_empty() and z.tag!=signal_tag:continue
			if z.amount<=0:continue
			if step<start:continue
			seen=true
			if Z.reachable(g.world,z.shape,p,z.bridge):
				outside=false
				was_inside=true
		if step>=start and seen and outside and safe<0.:
			safe=(step+1.)/60.
	release()
	delta=deadline-safe
	print("WALK ",label," speed=%.2f input=%.3f exit=%.3f limit=%.3f slack=%.3f hits=%d"%( [speed,start/60.,safe,deadline,delta,g.hits] )," inside=",was_inside," travel=",snappedf(distance,.01))
	ok(not g.world.solid(g.hero()) and not g.pad.running(),label+"walkable")
	ok(g.hits==0,label+"sidestep "+str(g.field.history))
	ok(not was_inside or (safe>=0. and delta>=.016),label+"exited after reaction delay")
	ok(speed<=nominal+.16,label+"base speed")

func _echo(r:float):
	var u=trial(23,7)
	g.invincible=false
	var axis=g.EYE
	g._warp(axis*r)
	await tick(26+15)
	var before=g.hero()
	var side=Vector3.UP.cross(axis)
	start_walk(side)
	var time=0.
	while absf(axis.signed_angle_to(g.flat(g.hero()).normalized(),Vector3.UP))<.36 and time<1.14:
		await tick(1)
		time+=DT
	release()
	var exit=g.hero()
	var first=not g.field.list.any(func(z):return Z.reachable(g.world,z.shape,exit))
	await tick(maxi(0,126-roundi((.25+time)*60.)))
	start_walk(before-g.hero())
	var back=0
	while g.flat(g.hero()-before).length()>.26 and back<66:
		await tick(1)
		back+=1
	release()
	await tick(99)
	print("ECHO r=",r," first exit=",snappedf(time,.01667),"s return=",back," frames hits=",g.hits)
	ok(first and time+.25<1.58,"first resonance lane "+str(r))
	ok(back<66 and g.hits==0,"second resonance lane "+str(r))

func _mix():
	# Enter a real slime field before gas is telegraphed, then leave both
	# with the joystick. Contact history is sampled after the slime hit.
	trial(3,-1,3)
	var snail=g.units[0]
	var sac=g.units[1]
	g.invincible=false
	sac.cd=8.
	snail.cd=8.
	var dir=forward(sac)
	g._warp(sac.p+dir*2.57)
	g.director.begin(snail,0)
	await tick(96)
	ok(is_equal_approx(g.field.slow,DB.SLOW),"overlap entered slime")
	var hits=g.hits
	g.director.begin(sac,0)
	await tick(15)
	start_walk(dir)
	var left=-1
	var speed=0.
	for i in 81:
		var p=g.hero()
		var drag=g.field.slow<1.
		await tick(1)
		if drag:speed=maxf(speed,g.flat(p-g.hero()).length()/DT)
		if left<0 and not g.field.list.any(func(z):return z.tag=="gas" and Z.reachable(g.world,z.shape,g.hero())):left=i+1
	release()
	print("MIX input=.25 speed=",snappedf(speed,.01),"s exit=",left*DT+.25," gas contacts=",g.hits-hits)
	ok(left>0 and left*DT+.25<1.06 and g.hits==hits and speed<=DB.MIN_WALK+.14,"exit gas with slime and stick")
	ok(g.field.slow==1.,"left slow region")

func _mirrors():
	var u=trial(21,1)
	await tick(41)
	var gate=(u.a.placements[0]+u.a.placements[2])*.5
	var d=g.flat(gate-g.hero()).normalized()
	start_walk(d)
	await tick(32)
	release()
	ok(g.flat(g.hero()-gate).dot(d)>0.,"can walk through mirror opening")
	await tick(109)
	ok(g.hits==0,"mirror opening safe")

func _barrage():
	var u=trial(12,1)
	var points=[]
	var on=false
	var previous=-1
	for i in 286:
		await tick(1)
		if u.mode!="action" or u.a.part==previous:continue
		if u.age>.71 and not on:
			points.append(u.a.point)
			previous=u.a.part
			await tick(15)
			start_walk(Vector3.RIGHT if previous%2==0 else Vector3.LEFT)
			await tick(22)
			release()
			if points.size()==3:break
	await tick(38)
	ok(points.size()==3 and g.flat(points[1]-points[0]).length()>1. and g.hits==0,"sidestep all retargeted stones")
