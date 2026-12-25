extends SceneTree
## Verify the real run, world and on-disk saves without using the player's slots.
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const Arts = preload("res://scripts/warrior_skills/book.gd")
var path := "user://tests/warrior_master_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
var checks := 0
var failures := 0
var groups := 0

func _initialize() -> void:
	verify.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func fresh() -> Run:
	var r := Run.new(path)
	r.new_game(354)
	return r

func catalog() -> void:
	var r := fresh()
	check(r.SKILLS.size()==15 and not r.study("storm") and not r.study(""), "15 lessons without ultimate")
	for i in range(1, Arts.U):
		var id: String = Arts.IDS[i]
		var info: Dictionary = r.SKILLS[id]
		r.new_game(i)
		var d := r.d
		check(info.title==Arts.NAMES[i] and info.cd==Arts.COOLDOWN[i] and info.mp==Arts.COST[i], "skill data "+id)
		r.earn(Arts.PRICE[i]-1)
		check(not r.study(id) and not d.skills and d.spent==0, "insufficient gold "+id)
		r.earn(1)
		check(r.study(id) and d.gold==0 and d.spent==Arts.PRICE[i] and d.skills[0].id==id, "study "+id)
		r.earn(200)
		check(not r.study(id) and d.gold==200 and d.skills.size()==1, "no double debit "+id)
		check(r.book_pool()==[id], "only learned book "+id)
		d.mp = info.mp - 1
		check(not r.cast(0) and d.mp==info.mp-1 and d.skills[0].cd==0.0, "insufficient MP "+id)
		d.mp = info.mp
		check(r.cast(0) and d.mp==0.0, "exact MP "+id)
		if i not in [2,15]:
			check(d.skills[0].cd==info.cd, "cooldown on cast "+id)
		else:
			check(d.skills[0].cd==0.0, "deferred cooldown "+id)
			r.finish_cast(id, false)
			check(d.blood==0.0 and d.skills[0].cd==(12.0 if i==15 else 0.0), "interrupted "+id)
	groups += 1

func charges() -> void:
	for id in ["blink", "arc"]:
		var r := fresh()
		r.earn(500)
		check(r.study(id), "learn "+id)
		var cap: int = r.SKILLS[id].cap
		var cd: float = r.SKILLS[id].cd
		var skill: Dictionary = r.d.skills[0]
		check(skill.charges==cap and r.cast(0), "full charges "+id)
		r.tick(0.5)
		for i in cap-1:
			check(r.cast(0), "spend during recharge "+id)
		var mana: float = r.d.mp
		check(skill.charges==0 and skill.cd==cd-0.5 and not r.cast(0) and mana==r.d.mp, "sequential timer "+id)
		check(r.save() and r.restore() and r.d.skills[0]==skill, "save spent charges "+id)
		skill = r.d.skills[0]
		r.tick(cd-0.5)
		check(skill.charges==1 and skill.cd==cd, "first charge "+id)
		r.tick(cd*cap)
		check(skill.charges==cap and skill.cd==0.0, "full recharge "+id)
	groups += 1

func blood() -> void:
	var r := fresh()
	r.earn(500)
	r.d.gear.head = r.make_gear("helm",0)
	r.d.hp = r.stats().hp
	var base := r.stats()
	check(r.study("blood") and r.cast(0), "start blood")
	r.tick(0.7)
	check(r.d.hp==80.0 and r.d.blood==0.0 and r.d.skills[0].cd==0.0, "no drain during start")
	r.finish_cast("blood",true)
	var enhanced := r.stats()
	check(enhanced.atk==base.atk*1.35 and enhanced.speed==base.speed*1.6 and enhanced.haste==base.haste*1.5 and enhanced.crit==base.crit+0.25, "blood modifiers")
	check(r.d.blood==10.0 and not r.cast(0), "cannot restart blood")
	r.d.energy = 100
	check(r.activate(), "overlap blood and ultimate")
	r.tick(1.25)
	check(is_equal_approx(r.d.hp,78.) and is_equal_approx(r.stats().atk,base.atk*1.0125*1.35), "max HP drain ignores mitigation, talent once")
	r.d.combat.arts = {"id":16}
	check(r.save() and r.restore() and r.d.ult>0. and r.d.blood==8.75, "active skills survive save")
	r.tick(8.75)
	check(is_equal_approx(r.d.hp,64.) and r.d.blood==0.0 and r.d.skills[0].cd==25.0, "blood cost and cooldown")
	r.tick(25.0)
	r.d.bag.append(r.book("blood"))
	check(r.learn(0) and r.cooldown(r.d.skills[0])==22.5, "non-damaging upgrade")
	r.d.hp = 2.0
	r.finish_cast("blood", true)
	r.tick(10.0)
	check(r.d.hp==1.0 and r.d.skills[0].cd==22.5, "blood never kills")
	r.d.combat.art_invincible = true
	check(r.hurt(200.0)==0.0 and r.d.hp==1.0, "dance protects from incoming damage")
	r.d.combat.art_invincible = false
	check(r.hurt(200.0)==1.0 and r.d.hp==0.0, "ordinary damage can still kill")
	groups += 1

func migration() -> void:
	var r := fresh()
	r.d.skills = [{"id":"spin","level":3,"cd":2.0}, {"id":"wave","level":1,"cd":0.0}, {"id":"dash","level":2,"cd":0.5}]
	r.d.ult = 4.5
	r.d.erase("blood")
	r.d.bag.append(r.book("wave"))
	r.d.combat.art_invincible = true
	check(r.save() and r.restore(), "legacy restore")
	check(not r.d.ult and not r.d.blood and not r.d.combat.get("art_invincible",false), "no legacy buff")
	check(r.d.skills[0].level==3 and r.d.skills[0].cd==2.0 and r.d.skills[0].charges==1, "legacy skill, level and cooldown")
	check(r.learn(0) and r.d.skills[1].level==2, "saved book still upgrades")
	r.earn(500)
	check(r.study("roar") and r.d.skills.size()==4 and not r.study("arc"), "fourth slot opens")
	var gold: int = r.d.gold
	r.saving.connect(func(): r.d.combat.arts={"id":16},CONNECT_ONE_SHOT)
	r.d.ult = 3.75
	check(r.save() and r.restore() and r.d.ult==3.75 and r.d.gold==gold, "pre-save hook captures legitimate storm")
	groups += 1

func sites() -> void:
	var r := fresh()
	r.earn(200)
	r.study("arc")
	r.cast(0)
	for i in 3:
		var w := World.new()
		root.add_child(w)
		w.setup(r)
		var master: Dictionary = r.d.objects.master
		var at: Vector3 = master.pos
		var start: Vector3 = r.d.layout.spawn
		check(w._props.has("master") and w.visible_at(at) and w.active(master), "visible master")
		check(is_equal_approx(w.ground(at),at.y), "master stands on the ground")
		if r.d.floor==1:
			check(at.distance_to(start)<3.5 and not w.is_safe(start), "forest master near the spawn seal")
		else:
			# The second teacher is on the far shelf. azure_walk covers the dry approach.
			check(w.is_azure() and r.d.layout.validation.ok and at.distance_to(start)>20., "cavern master along the validated route")
		check(r.d.skills[0].charges==2 and r.d.skills[0].cd==3., "charges through floor changes")
		w.free()
		if i==0:
			r.d.objects.erase("master")
			check(r.save() and r.restore(), "load layout predating master")
		elif i==1:
			r.d.boss_dead = true
			check(r.descend_to_azure(World.prepare_azure) and r.d.floor==2, "transfer to the cavern with skills")
		else:
			check(not r.d.objects.has("portal") and not r.advance_floor(), "no further exit in the cavern")
	groups += 1

func verify() -> void:
	catalog()
	charges()
	blood()
	migration()
	sites()
	check(groups==5, "all groups finished")
	var directory := DirAccess.open(path)
	if directory:
		for file in directory.get_files():
			directory.remove(file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("WARRIOR MASTER checks=", checks, " failures=", failures)
	quit(int(failures>0))
