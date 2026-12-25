extends "base.gd"
## Let an unmodified free-combat AI pursue from the other side of the
## terrain. The hero waits, without phasing or projectile support.
func cases():
	var valid_points=0
	for id in DB.IDS:
		if not choose(id):continue
		var u=trial(id)
		ok(g.world.open(u.p,minf(u.radius*.69,.69)),"spawn clearance "+str(id))
		ok(g.world.open(g.hero(),.29),"hero clearance "+str(id))
		if id==9:
			key(KEY_E)
			await tick(1)
			key(KEY_E,false)
		var points=[Vector3(5.26,0.,-5.21),Vector3(-4.83,0.,-4.17),Vector3(-6.68,0.,5.9),Vector3(6.82,0.,3.91)]
		if id in [4,13,15]:points=[Vector3(2.51,0.,3.62),Vector3(-4.11,0.,-6.11),Vector3(-6.87,0.,4.26),Vector3(7.97,0.,1.37)]
		if id in [11,12,22]:points=[Vector3(3.66,0.,-4.28),Vector3(3.97,0.,5.42),Vector3(-2.5,0.,-6.01),Vector3(5.91,0.,.3)]
		if "wide" in opt or opt.is_empty():
			for j in 8:
				var v=Vector3(sin(j*PI*.25+.23),0.,cos(j*PI*.25+.23))
				var p=g.world.nearest(v*9.53,.47)
				if id in [11,12,22] and g.world.wet(p) and p.x< -4.:p=g.world.nearest(p+Vector3.RIGHT*3.,.47)
				points.append(p)
		if id in [10,23]:points=points.slice(0,1)
		var stalled=[]
		var illegal=[]
		var peak=0
		for index in points.size():
			var to=g.world.nearest(points[index],.39)
			g._warp(to)
			var origin=u.p
			var count=u.counter
			for k in 720:
				await tick(1)
				if g.world.solid(u.p) or g.world.solid(g.hero()) or not g.world._free(u.p,.08):
					illegal.append([index,origin,u.p,g.hero()])
					break
				if "trace" in opt and k%48==0:
					print("STEP ",id,".",index," ",k," ",u.p," dir=",u.face," next=",u.exit_path.slice(0,2)," moving=",u.moving," clear=",g.world.clear(u.p,g.hero(),.54)," path=",u.exit_path.size()," goal=",g.world.nearest(g.hero(),.38,true) if id==11 else g.hero())
				if u.counter>count:
					valid_points+=1
					peak=maxi(k,peak)
					await tick(15)
					break
			if u.counter==count:
				stalled.append([index,origin,u.p,g.hero(),u.pose_clip,u.mode])
		ok(stalled.is_empty(),"chase "+str(id)+" "+str(stalled))
		ok(illegal.is_empty(),"terrain "+str(id)+" "+str(illegal))
		print("CHASE ",id," max ticks=",peak," actions=",u.counter," waypoints=",points.size()," faults=",stalled.size()+illegal.size())
	for j in DB.MATCHES.size():
		if not choose(101+j):continue
		var u=trial(DB.MATCHES[j][0],-1,j)
		var legal=true
		var count=0
		var warnings=0
		for k in 985:
			await tick(1,k%21==1)
			if g.world.solid(g.hero()):legal=false
			for other in g.units:
				if g.world.solid(other.p) or not g.world._free(other.p,.02):legal=false
			if g.field.list.size()>=2:warnings+=1
		for other in g.units:
			if other.counter>0:count+=1
		print("MATCH ",j," actors=",count," contacts=",g.hits," multiple regions (ticks)=",warnings)
		ok(legal,"live ground "+str(j))
		ok(count==g.units.size(),"all take part "+str(j))
	print("VALID ROUTES ",valid_points)
