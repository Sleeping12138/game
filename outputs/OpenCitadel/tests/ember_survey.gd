extends RefCounted
## Temporary sessions only. Touch each bank, even when it has already been
## revealed by the preceding bank: a lava-only neighbour can lie beyond it.
static func visit_banks(app):
	var d:Dictionary=app.run.d
	for t in d.layout.tiles:
		if t.edge_only:continue
		for i in range(11,89):
			if i%10 in [0,9] or t.rock[i]==255 or t.depth[i]>0.:continue
			app.player.position=t.pos+Vector3(i%10-4.5,t.ground[i],floori(i/10.)-4.5)
			app.world.tick(.4,app.player)
			break
	app.player.position=d.layout.spawn
	app.player.velocity=Vector3.ZERO
	app.world.tick(.4,app.player)
	app.follow(0.,true)
