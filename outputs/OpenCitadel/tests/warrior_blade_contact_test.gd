extends "res://tests/warrior_v3_test.gd"
## godot --headless --fixed-fps 60 -s tests/warrior_blade_contact_test.gd
## Set ART_HZ to 30 or 120 to exercise other physics rates.
## Exercise real J input, skeletal poses, collision, armour and HP in a private run.

func swing(label:String,at:Vector3,hit:bool,haste:=1.,attack:=1,wall:=false):
	d.base.haste=haste
	await reset()
	target("goblin_guard",at)
	var barrier:StaticBody3D
	if wall:
		barrier=StaticBody3D.new()
		var col:=CollisionShape3D.new()
		col.shape=BoxShape3D.new()
		col.shape.size=Vector3(3.,3.,.12)
		barrier.add_child(col)
		app.arena.add_child(barrier)
		barrier.position=Vector3(0,1.4,.95)
		await frames(2)
	# Resume the combo between swings so recoil from an earlier hit cannot
	# displace the target before the particular blade path under test.
	s.combo=attack-1
	s.timer=.7
	loadout=app.run.stats().atk*100./(100.+c.Stats.stats(foe.kind).armor)
	tap(KEY_J)
	await frames(1)
	check(s.action==attack,label+" starts")
	await frames(ceili(Engine.physics_ticks_per_second*.63))
	check_damage(1. if hit else 0.,label)
	if barrier:barrier.free()

func play():
	if OS.has_environment("ART_HZ"):Engine.physics_ticks_per_second=int(OS.get_environment("ART_HZ"))
	app.start(354)
	connect_game()
	await frames(7)
	d.base.crit=0.
	# The step carries the centre outside the cone while the body still
	# straddles the boundary and the blade cuts through it.
	await swing("right edge",Vector3(.95,0,.46),true)
	await swing("left return cut",Vector3(-1.1,0,.50),true,1.,2)
	await swing("outside arc",Vector3(1.68,0,.29),false)
	await swing("inside arc but under blade",Vector3(-1.27,0,1.37),false)
	await swing("behind player",Vector3(0,0,-1.3),false)
	await swing("fast sword",Vector3(0,0,2.1),true,3.)
	await swing("fast sword behind wall",Vector3(0,0,2.1),false,3.,1,true)
	await swing("beyond sword reach",Vector3(0,0,3.1),false,3.)
	# The step ends at phase .65, on or between physics ticks.
	await swing("thrust final frame",Vector3(0,0,2.86),true,1.,3)
	await swing("thrust between frames",Vector3(0,0,2.83),true,2.2,3)
	await swing("past thrust window",Vector3(0,0,2.94),false,2.2,3)
	d.gear.weapon=app.run.make_gear("spear",0)
	p.outfit(d.gear)
	await swing("fast spear",Vector3(0,0,2.6),true,2.95)
	await swing("glancing spear tip",Vector3(0,0,3.05),true,1.5)
	await swing("clear of the spear tip",Vector3(0,0,3.12),false,2.95)
	await swing("beyond spear reach",Vector3(0,0,4.),false,2.95)
	completed=true
