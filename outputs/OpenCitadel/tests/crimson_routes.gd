extends "res://tests/crimson_rites.gd"
## Probe actual, loaded terrain in several branch layouts, not just spawn coordinates.
func verify():
	var tight:=17
	var open:=0
	for map_seed in [354,527,700]:
		temp=DirAccess.create_temp("court_routes")
		await boot()
		app.start_crimson(map_seed)
		await frames(7)
		bind_game()
		r=c.rules
		check(d.floor==4 and d.seed==map_seed and d.enemies.size()==42,"independent preview map")
		for who in [3,17,18,21]:
			var enemy:=await enter(who,2.)
			var paths:=0
			for i in 16:
				var v:=Vector3.BACK.rotated(Y,TAU*i/16.)
				var p:Vector3=r.ground(enemy.pos+v*3.3)
				if r.path_clear(enemy.pos,p,.42):paths+=1
				var dist:=2.8 if who==17 else 3.
				var to:Vector3=r.landing(enemy.pos,v,dist,dist)
				if to!=enemy.pos:check(r.path_clear(enemy.pos,to,.29) and absf(c.flat(to-enemy.pos).length()-dist)<.01,"safe displacement")
			open=maxi(open,paths)
			tight=mini(tight,paths)
			print(map_seed," #",who," walkable directions ",paths,"/16")
			check(paths>0,"walkable exit")
		var sedan:=await enter(16,2.1)
		var moves:=0
		for k in 16:
			sedan.face=Vector3.BACK.rotated(Y,TAU*k/16.)
			var u:Vector3=r._path_lane(sedan,5.,1.1)
			if u==Vector3.ZERO:continue
			moves+=1
			var side:=Y.cross(u)*1.82
			var b:Vector3=r.ground(sedan.pos+u*5.)
			check(r.path_clear(sedan.pos,b,1.1) and (r.path_clear(r.ground(sedan.pos+side),r.ground(b+side),.7) or r.path_clear(r.ground(sedan.pos-side),r.ground(b-side),.7)),"legal charge and 1.4 m escape")
		print(map_seed," charge directions ",moves)
		var boss:=await enter(22,3.1)
		check(d.locked,"boss arena")
		for k in 16:
			boss.face=Vector3.BACK.rotated(Y,k*TAU/16.)
			hero.position=r.ground(boss.home+boss.face*7.65)+Y*.03
			var sites:Array=r._moon_spots(boss)
			check(sites.size()==2 and c.flat(sites[0]-hero.position).length()<=5. and r.path_clear(r.ground(hero.position),sites[0],.43) and r.path_clear(r.ground(hero.position),sites[1],.43),"both sites reachable")
			var aisle:Vector3=r._moon_axis(boss)
			check(r.path_clear(boss.pos,r.ground(boss.pos+aisle*8.05),1.2),"unobstructed full moon")
		await close_game()
	check(tight<open,"different branch widths")
	print("Crimson routes directions=",tight,"..",open," checks=",checks," failures=",failed)
	quit(int(failed>0))
