extends "res://tests/warrior_arts_test.gd"
## Real forest combat, deterministic moves, independent user:// save. Optional
## ART_SHOTS uses the same capture folder convention as warrior_arts_test.gd.
func count_fields(kind: String) -> int:
	var count := 0
	for f in s.fields:
		if f.kind == kind: count += 1
	return count

func cast_path(sid: int, branch: int, level := 3):
	await reset([sid])
	d.skills[0].level = level
	d.skills[0].branch = branch
	tap(KEY_U)
	await frames(1)
	check(s.id == sid and s.ctx.branch == branch, "request %d/%d" % [sid, branch])

func wind():
	await cast_path(1, 0)
	await frames(80)
	check(not s.id and count_fields("whirlwind") == 1, "wind survives departure")
	var remaining: float = s.fields[0].span - s.fields[0].age
	shot("whirlwind")
	await read_back()
	check(is_equal_approx(remaining, s.fields[0].span - s.fields[0].age), "residual field restored with clock")
	var hp: float = foe.hp
	await frames(183)
	check(not s.fields and foe.hp < hp, "wind catches enemy and expires after 3 s")

func fighters():
	for rank in [2, 3]:
		await cast_path(3, 1, rank)
		await frames(28)
		shot("flurry%d" % rank)
		await frames(72)
		check(s.ctx.hits == 10 * rank, "repeat all ten cuts with %d extra fighters" % (rank - 1))
		check(is_equal_approx(s.ctx.total, 10.0 * 8.0 * 0.38 * s.ctx.scale * (1 + (rank - 1) * 0.25) * 100.0 / 106.0), "each clone deals 25 percent")
	await cast_path(7, 2)
	await frames(28)
	shot("dash")
	await frames(8)
	check(s.ctx.struck and s.ctx.shadows.size() >= 3 and count_fields("echo") >= 3, "dash echoes strike together on return")
	await cast_path(11, 1)
	await frames(96)
	shot("formation")
	var hp: float = foe.hp
	check(not s.id and count_fields("formation") == 1, "formation persists after skill")
	await frames(116)
	check(not s.fields and foe.hp < hp, "post-cast swords expire after two seconds")
	await cast_path(12, 0)
	await frames(27)
	shot("return")
	check(s.return_time > 0.0, "return marker is active")

func ground():
	await cast_path(4, 1)
	await frames(48)
	var hp: float = foe.hp
	check(count_fields("slam") == 1 and foe.lift > 0.0, "waits for actual landing")
	await frames(46)
	check(not s.fields and foe.hp < hp and foe.fall + foe.down > 0., "throw causes impact and knockdown")
	await cast_path(5, 2)
	await frames(82)
	check(foe.get("gravity_until", 0.) > d.elapsed, "enemy slowed in gravity field")
	shot("gravity")
	await frames(120)
	check(not s.fields and foe.pull > 0.0, "gravity repulls when it expires")
	await cast_path(6, 1)
	await frames(66)
	check(count_fields("magma") >= 4, "lava sampled along terrain")
	shot("lava")
	hp = foe.hp
	await frames(180)
	check(foe.hp < hp and count_fields("magma") <= 4, "fire ticks then erupts")
	await cast_path(6, 2)
	await frames(58)
	check(count_fields("rock") >= 4, "line of spikes")
	shot("rock")
	await frames(24)
	check(count_fields("shards") >= 1, "spikes shatter on delay")
	await cast_path(14, 0)
	await frames(59)
	check(count_fields("outer") == 1 and count_fields("spires") == 1, "first stone circle")
	shot("circle")
	await frames(31)
	check(count_fields("outer") == 0 and count_fields("spires") == 1, "second circle after 0.6 s")

func sky():
	await cast_path(8, 1)
	await frames(49)
	shot("lightning")
	check(count_fields("bolt") == 1, "lightning on landing")
	await cast_path(8, 2)
	await frames(51)
	check(count_fields("cracks") == 1 and s.fields[0].tips.size() == 8, "eight outward fractures")
	shot("cracks")
	await cast_path(11, 0)
	await frames(65)
	check(count_fields("blade") == 1, "eighth hit summons sword")
	shot("giant")
	var hp: float = foe.hp
	await frames(23)
	check(foe.hp < hp and not s.fields, "delayed sword impacts")
	await cast_path(13, 0)
	await frames(65)
	check(count_fields("vortex") == 1 and foe.pull > 0., "vacuum on second cut")
	await cast_path(13, 1)
	await frames(57)
	check(count_fields("cross") == 1, "cross pending")
	hp = foe.hp
	await frames(23)
	check(not s.fields and foe.hp < hp, "delayed cross explodes")
	await cast_path(9, 1)
	await frames(10)
	hp = foe.hp
	check(count_fields("rift") == 1, "rift pending")
	await frames(17)
	check(foe.hp < hp and not count_fields("rift"), "rift cuts after delay")
	p.face = Vector3.FORWARD
	tap(KEY_U)
	await frames(14)
	check(not foe.has("rift_until") and s.ctx.hits > 0, "second pass detonates mark")

func chain_lightning():
	# No release-time targets: the chain must strike from the landing position.
	await cast_path(8, 1)
	var fixtures := []
	for i in 7:
		var at := Vector3.BACK * 6.0 + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7) * 2.8
		var target = c.spawn_enemy("spark_%d" % i, "goblin_guard", at)
		target.max_hp = 2000.
		target.hp = 2000.
		target.wait = 70.
		fixtures.append(target)
	var longest := 0
	var unique := true
	for frame in 91:
		await physics_frame
		for f in s.fields:
			if f.kind != "lightning": continue
			longest = maxi(longest, f.targets.size())
			unique = unique and not f.targets.is_empty() and f.targets.count(f.targets.back()) == 1
	check(unique, "chain never revisits an enemy")
	check(longest == 5, "lightning reaches exactly five of seven eligible targets")
	for target in fixtures:
		c._retire(target.id)
		d.enemies.erase(target.id)

func interruptions():
	await cast_path(11, 1)
	await frames(20)
	s.end(false)
	await frames(1)
	check(not count_fields("formation"), "interruption retires the unreleased sword formation")
	await cast_path(1, 0)
	await frames(16)
	s.end(false)
	check(not count_fields("whirlwind"), "cancelled launch leaves no lingering wind")
	await cast_path(6, 1)
	await frames(32)
	check(s.fields and s.jobs, "projectile has a live trail")
	await read_back()
	var previous: float = s.jobs[0].next_tile
	await frames(3)
	check(s.jobs[0].next_tile >= previous and count_fields("magma") < 6, "resumed projectile does not replay tiles")
	s.clear()
	check(not s.fields and not s.jobs, "cleanup of projectile and residual fields")

func ranks():
	await cast_path(6, 2, 2)
	await frames(84)
	check(count_fields("rock") > 0 and not count_fields("shards"), "rank two rocks do not explode")
	await cast_path(11, 1, 2)
	await frames(91)
	check(not count_fields("formation"), "rank two ghosts stop with the warrior")
	await cast_path(8, 0)
	await frames(50)
	check(s.ctx.drop < 3. and not count_fields("meteor"), "flat ground roll cannot trigger high fall bonus")
	await reset([8])
	d.skills[0].level = 3
	d.skills[0].branch = 0
	p.position.y = 4.
	foe.pos = Vector3.BACK * 5.5
	tap(KEY_U)
	await frames(61)
	check(s.ctx.drop > 4. and count_fields("meteor") == 1, "meteor delayed blast from an actual fall")
	var hp: float = foe.hp
	await frames(22)
	check(not count_fields("meteor") and foe.hp < hp, "second wave caused damage")

func play():
	Engine.physics_ticks_per_second = 60
	app.start(354)
	connect_app()
	await frames(6)
	await wind()
	await fighters()
	await ground()
	await sky()
	await chain_lightning()
	await interruptions()
	await ranks()
	completed = true
