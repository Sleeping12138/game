extends SceneTree

const Run = preload("res://scripts/run/run.gd")
const Transfer = preload("res://tests/transfer_test.tscn")
var root_dir := "user://tests/ledger_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var passed := 0
var failed := 0
var groups := 0

func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		push_error(label)

func close_number(left: float, right: float) -> bool:
	return is_equal_approx(left, right)

func fresh(id: int = 354):
	var run = Run.new(root_dir)
	run.new_game(id)
	return run

func obj(kind: String, pos := Vector3(2,0,2)):
	return {"kind":kind, "pos":pos, "used":false}

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	for suite in [_hero, _skills, _inventory, _economy, _rewards, _altar, _angel, _persistence, _recovery, _transfer]:
		var before := passed
		suite.call()
		print("  ", suite.get_method(), " ", passed - before, " successful checks")
	if groups != 10:
		failed += 1
		push_error("A suite aborted")
	var directory := DirAccess.open(root_dir)
	if directory:
		for f in directory.get_files():
			directory.remove(f)
		DirAccess.remove_absolute(root_dir)
	print("RUN RESULT  ", passed, " passed, ", failed, " failed")
	quit(0 if failed == 0 else 1)

func _hero() -> void:
	var r = fresh()
	var d = r.d
	check(d.level == 1 and d.gold == 0 and d.bag.is_empty() and d.gear.size() == 1 and d.gear.weapon.id == "rust", "starter loadout")
	check(d.hp == 70.0 and d.base.hp == 70.0 and d.base.atk == 6.0, "extreme survival starter stats")
	check(r.stats().hp == 70.0 and r.stats().mp == 50.0 and r.stats().atk == 8.0 and r.stats().def == 5.0, "starter stats with rusty sword")
	check(r.need_xp() == 20 and d.xp == 0 and d.pending == 0, "starter xp")
	r.give_xp(10)
	check(d.pending == 0 and d.xp == 10, "first mob")
	r.give_xp(10)
	check(d.level == 2 and d.pending == 1 and d.xp == 0 and r.need_xp() == 30, "two mobs")
	r.give_xp(30 + 40 + 3)
	check(d.pending == 3 and d.xp == 3 and d.level == 4, "overflow")
	check(r.choose("hp") and d.hp == 70 and d.base.hp == 80, "no free heal")
	check(r.choose("atk") and r.choose("atk") and d.base.atk == 12 and d.pending == 0, "repeat attribute")
	check(not r.choose("crit"), "no negative pending")
	r.give_xp(5000)
	var pending_before:int = d.pending
	var speed_before:float = d.base.speed
	check(not r.choose("speed") and d.pending == pending_before and d.base.speed == speed_before, "speed cannot consume an upgrade")
	check(r.GROWTH.size() == 8 and r.STATS.has("speed"), "eight upgrade options, nine stats")
	for key in r.GROWTH:
		var initial = d.base[key]
		check(r.choose(key) and close_number(d.base[key],initial+r.GROWTH[key]), "upgrade " + key)
	d.base.crit = 1.43
	check(r.stats().crit == 1.0, "crit upper bound")
	d.base.crit = -1
	check(r.stats().crit == 0.0, "crit lower bound")
	d.hp = r.stats().hp
	var full = r.stats()
	check(close_number(r.hurt(20), 20.0 * 100.0 / (100.0 + full.def)), "armor")
	d.hp = full.hp / 2
	check(close_number(r.stats().atk,full.atk * 1.25), "half hp talent")
	d.mp = 0
	r.tick(1)
	check(close_number(d.mp,1.0) and close_number(d.hp,full.hp / 2), "mana regen only")
	for i in 19:
		r.charge()
	check(not r.activate() and d.energy == 95, "ult insufficient")
	r.charge()
	check(r.activate() and d.energy == 0 and d.ult == 5.2, "ult activate")
	check(close_number(r.stats().speed,full.speed) and close_number(r.stats().atk,full.atk*1.25) and close_number(r.stats().haste,full.haste) and close_number(r.stats().reach,full.reach), "storm never applies old transformation")
	check(close_number(r.hurt(25),25.0 * 0.2 * 100.0/(100.0+full.def)), "ult damage reduction")
	r.charge()
	check(d.energy==0, "ult no recharge")
	for i in 311:
		r.tick(1.0 / 60.0)
	check(d.ult > 0.0, "storm remains active through the final blow")
	r.tick(1.0 / 60.0)
	check(d.ult == 0.0 and close_number(r.stats().haste,full.haste) and close_number(r.stats().speed,full.speed) and close_number(r.stats().reach,full.reach), "ult expires after 312 steps")
	groups += 1

func _skills() -> void:
	var r = fresh()
	var d = r.d
	check(r.grant_passive("echo") and not r.grant_passive("echo"), "unique passive")
	r.charge()
	check(d.energy == 8, "echo")
	check(r.double_jump(), "natural second jump")
	d.bag.append(r.make_gear("wings"))
	d.bag.append(r.make_gear("boots"))
	check(r.equip(0) and r.double_jump() and r.equip(0) and r.double_jump(), "removing wing boots keeps the second jump")
	check(r.grant_passive("feather") and r.equip(0) and r.equip(0) and r.double_jump(), "feather survives footwear swap")
	d.bag.clear()
	var foreign = r.book("wave")
	foreign.hero = "mage"
	d.bag.append(foreign)
	check(not r.learn(0) and d.bag[0] == foreign, "wrong class retains book")
	d.bag.clear()
	var key = r.drop(r.book("wave"),Vector3.ZERO)
	check(not d.objects[key].used and d.skills.is_empty(), "leave ground book")
	check(r.describe(d.objects[key].item).contains("武功大师"), "book disclosure")
	check(not r.learn_drop(key) and not d.objects[key].used, "unlearned book kept for later")
	r.earn(500)
	check(r.study("wave") and r.learn_drop(key) and d.objects[key].used and not r.learn_drop(key), "ground upgrade once")
	check(r.cast(0) and d.mp == 36 and not r.cast(0) and d.mp == 36 and d.skills[0].cd == 10, "skill debit only when successful")
	r.tick(10)
	d.mp = 11
	check(not r.cast(0) and d.mp == 11 and d.skills[0].cd == 0, "insufficient mana")
	for id in ["spin", "dash", "roar"]:
		check(r.study(id), "master teaches " + id)
	d.bag.append(r.book("arc"))
	var before: int = d.gold
	check(not r.study("arc") and d.gold == before and not r.learn(0) and d.bag[0].id=="arc", "fifth blocked")
	for id in ["wave", "dash", "spin", "roar"]:
		for level in range(r._skill(id).level+1,4):
			d.bag.append(r.book(id))
			check(r.learn(1) and r._skill(id).level == level, "duplicate upgrade " + id)
		d.bag.append(r.book(id))
		check(not r.learn(1) and d.bag[1].id == id and id not in r.book_pool(), "max level no consume " + id)
		d.bag.remove_at(1)
	check(r.book_pool().is_empty(), "maxed no fifth book")
	var old = d.gold
	r._drop_book(Vector3.ZERO)
	check(d.gold == old + 55, "book overflow to coins")
	groups += 1

func _inventory() -> void:
	var r = fresh()
	var d = r.d
	var before = r.quality_weights(0)
	var after = r.quality_weights(100)
	check(close_number(before[0],0.65) and close_number(after[1]/after[0],2*before[1]/before[0]), "luck weights")
	for q in 4:
		var piece = r.make_gear("helm",q)
		check(piece.affixes.size()==q and piece.quality==q and not r.describe(piece).is_empty(), "affix count " + str(q))
	var old = d.gear.weapon
	var new_sword = r.make_gear("sword",2)
	var ground = r.drop(new_sword,d.pos)
	for i in 20:
		d.bag.append(r.potion("hp"))
	check(not r.pickup(ground) and not r.wear_drop(ground) and not d.objects[ground].used and d.gear.weapon.uid == old.uid, "full bag cancel")
	check(r.wear_drop(ground,true) and d.objects[ground].used and d.gear.weapon.uid==new_sword.uid and d.bag.size()==20, "full bag swap")
	var dropped = "loot_" + old.uid
	check(d.objects[dropped].item.uid==old.uid and not d.objects[dropped].used, "old weapon on ground")
	d.hp = r.stats().hp
	check(not r.drink("hp") and d.bag.size()==20, "full hp no cost")
	d.hp -= 31
	check(r.drink("hp") and d.hp==r.stats().hp-6 and r.potion_count("hp")==19, "health potion")
	check(r.pickup(dropped) and r.equip(19) and d.bag[19].uid == new_sword.uid, "old weapon pickup")
	check(r.discard(19) and r.pickup(ground) and d.bag[19].affixes == new_sword.affixes, "reuse stable instance")
	d.mp -= 25
	d.bag[0] = r.potion("mp")
	check(r.drink("mp") and d.mp == r.stats().mp-5, "mana potion")
	var extra = r.make_gear("helm",3)
	d.bag.append(extra)
	d.hero = "archer"
	check(not r.equip(19), "armor class lock")
	d.bag[19] = r.make_gear("ring",0)
	check(r.equip(19), "shared accessory")
	groups += 1

func _economy() -> void:
	var r = fresh()
	var d = r.d
	check(r.refresh_cost() == 0 and r.refresh() and r.refresh_cost() == 25, "one free refresh")
	var stock = d.stock.duplicate(true)
	check(not r.refresh() and d.gold == 0 and d.stock==stock and not r.buy(0), "insufficient gold atomic")
	r.earn(725)
	check(r.refresh() and d.gold==700 and r.refresh_cost()==50, "paid refresh")
	var sword = r.make_gear("royal",3)
	d.bag.append(sword)
	var orig_affix = sword.affixes.duplicate()
	var stats = r.item_stats(sword,true)
	check(r.forge(sword) and r.item_stats(sword)==stats and sword.paid==100, "forge preview")
	check(r.forge(sword) and r.forge(sword) and not r.forge(sword) and d.gold==0 and sword.paid==700, "forge charges")
	check(r.sale_price(sword)==550 and sword.affixes==orig_affix and close_number(r.item_stats(sword).atk,13.0+orig_affix.get("atk",0)), "refund math and stable affixes")
	check(r.sell(0) and d.gold == 550 and d.bag.is_empty() and not r.sell(0) and not r.forge(sword), "sold cannot reuse")
	var potion_id = d.stock[0].uid
	check(r.buy(0) and d.bag[0].uid==potion_id and d.gold==500 and d.stock.size()==5, "buy exactly once")
	check(not r.sell(0), "cannot sell consumables")
	r.earn(3100)
	for i in 5:
		check(r.forge(d.gear.weapon) and d.gear.weapon.level==i+1, "forge equipped %d" % i)
	check(r.forge_cost(d.gear.weapon)==-1 and not r.forge(d.gear.weapon) and d.gear.weapon.paid == 3100, "forge max")
	check(d.spent==3875 and d.gold == d.earned-d.spent, "ledger balanced")
	groups += 1

func _rewards() -> void:
	var r = fresh()
	var d = r.d
	var p = Vector3.ZERO
	for id in ["mob_a", "mob_b"]:
		check(r.kill(id,"reward_fixture",0,p) and not r.kill(id,"reward_fixture",0,p), "enemy dedupe " + id)
	check(d.level==2 and d.kills==2 and d.pending==1, "test route xp")
	# This drop is now an upgrade book. It must match the only known skill.
	r.earn(55)
	check(r.study("spin"), "prepare seeded upgrade drop")
	# Old saves can still contain a single shared seal in a clearing.
	for id in ["a","b","c"]:
		d.objects[id] = obj("chest")
		d.objects[id].group = "oath"
	check(r.open_chest("b") and d.choices.oath=="b" and d.objects.a.used and d.objects.c.used, "legacy chest lock")
	var cash = d.gold
	check(not r.open_chest("a") and not r.open_chest("c") and d.gold==cash, "single chest")
	var awards := []
	for event in d.objects.values():
		if event.kind=="loot":
			awards.append(event.item.id)
	check(awards==["hammer","gloves","spin"], "seeded monster and chest drops")
	for id in ["pot", "crate", "barrel", "wall"]:
		d.objects[id] = obj(id)
		check(r.broken(id) and not r.broken(id), "breakable once " + id)
	d.objects.letter = obj("letter")
	check(r.read_letter("letter") and not r.read_letter("letter") and "wings" not in d.pool, "hidden unlock delayed")
	var base = fresh(810)
	for i in 100:
		base.kill(str(i),"reward_fixture",0,p)
	var normal_book := false
	for o in base.d.objects.values():
		normal_book = normal_book or o.item.kind=="book"
	check(not normal_book, "normal loot excludes books")
	check(r.save(), "reward save")
	var loaded = Run.new(root_dir)
	check(loaded.restore() and loaded.d.choices.oath=="b" and not loaded.open_chest("b") and loaded.d.defeated.size()==2, "no reward reset")
	check("wings" in fresh().d.pool, "hidden equipment permanently in pool")
	var field = fresh()
	for id in ["oath_0","oath_1","oath_2"]:
		field.d.objects[id] = obj("chest")
		field.d.objects[id].group = id
	check(field.open_chest("oath_1") and field.save() and field.restore(), "save one open field chest")
	cash = field.d.gold
	check(not field.open_chest("oath_1") and field.d.gold==cash, "field chest cannot pay twice on resume")
	check(field.open_chest("oath_2") and field.open_chest("oath_0") and field.d.gold>=cash+60, "remaining field chests pay independently")
	groups += 1

func _altar() -> void:
	# This ordinary seed takes current HP.
	var r = fresh(363)
	var d = r.d
	d.objects.altar = obj("altar")
	var preview = r.offer("altar")
	check(preview == r.offer("altar") and not d.objects.altar.used and d.hp==d.base.hp, "refuse keeps deal")
	var price=d.objects.altar.offer.amount
	d.hp=price
	check(not r.accept("altar") and d.hp==price and not d.objects.altar.used, "last life forbidden")
	d.hp=price+1
	check(r.accept("altar") and d.hp==1 and not r.accept("altar"), "altar grants once")
	check("echo" in d.passives or d.gold==r.Def.BOOK_TO_GOLD, "altar grants a useful reward")
	r = fresh()
	d = r.d
	d.objects.altar = obj("altar")
	d.objects.altar.offer = {"cost":"hp","amount":15,"reward":"feather"}
	r.earn(55)
	check(r.study("spin"), "prepare altar upgrade book")
	d.base.hp = 100.0
	d.hp = 100.0
	d.base.atk = 10.0
	check(r.save() and r.restore() and r.double_jump(), "old save inherits the second jump")
	check(r.d.hp == 100 and r.stats().hp == 100 and r.d.base.atk == 10 and r.stats().atk == 12, "retain old save stats")
	check("技能书" in r.offer("altar") and r.accept("altar") and r.d.hp==85 and r.d.objects.size()==2, "saved feather offer gives a book at the original price")
	var costs := {}
	for seed_value in range(1,70):
		r = fresh(seed_value)
		d = r.d
		d.bag.append(r.make_gear("axe"))
		d.objects.altar = obj("altar")
		r.earn(100)
		var text = r.offer("altar")
		check(d.objects.altar.offer.reward != "feather", "no redundant altar passive")
		var cost = d.objects.altar.offer.cost
		if not costs.has(cost):
			check(r.save() and r.restore() and r.offer("altar")==text and r.accept("altar"), "confirm persisted " + cost)
			costs[cost]=true
		if costs.size()==4:
			break
	check(costs.size()==4, "all sacrifice alternatives")
	groups += 1

func _angel() -> void:
	for scenario in ["unhurt","pure","healed","never"]:
		var r = fresh()
		var d = r.d
		r.hurt(18)
		d.locked=true
		d.flawless=true
		if scenario == "pure":
			r.hurt(1,true)
		if scenario == "healed":
			r.hurt(1)
			d.hp=r.stats().hp
		d.objects.angel=obj("angel")
		check(r.kill("leader1","rank_fixture",2,Vector3.ZERO, 0.0 if scenario=="never" else 1.0), "rank 2 ledger " + scenario)
		check(d.boss_dead and not d.locked and d.angel_rolled==(scenario in ["unhurt","never"]) and d.angel==(scenario=="unhurt"), "no damage " + scenario)
		check(not r.kill("leader2","rank_fixture",2,Vector3.ZERO,1.0) and r.bless("angel")== (scenario=="unhurt") and not r.bless("angel"), "unique angel " + scenario)
		if scenario=="unhurt": check(d.passives==["echo"], "blessing skips redundant feather")
	groups += 1

func _persistence() -> void:
	var r = fresh()
	var d = r.d
	d.pos=Vector3(32.25,2.5,-49.0)
	d.layout={"spawn":Vector3.ZERO, "tiles":[{"id":12,"pos":d.pos}]}
	d.seen[12]=true
	r.earn(80)
	check(r.study("dash"), "learn for persistence")
	d.bag.append(r.book("dash"))
	check(r.learn(0) and r.cast(0), "save upgraded skill on cooldown")
	r.give_xp(95)
	d.combat={"swing":0.4,"timers":[2.5]}
	r.earn(100)
	r.refresh()
	r.refresh()
	r.buy(1)
	r.activate()
	r.settings.keys = {"jump":KEY_T}
	check(r.save_settings() and r.save() and r.save() and d.revision==2, "atomic save revisions")
	var backup = d.duplicate(true)
	var rng_next = [r.randf_combat(),r.roll_world(),r.make_gear("sword")]
	var other = Run.new(root_dir)
	check(other.can_continue() and other.restore() and other.d==backup and other.d.pending==3, "snapshot restore pending, layout, shop, skills")
	check([other.randf_combat(),other.roll_world(),other.make_gear("sword")]==rng_next, "three rng streams")
	check(other.settings.keys.jump==KEY_T and other.refresh_cost()==50, "bindings + paid refresh persisted")
	var previous = other.d.run_id
	var old_blob = FileAccess.get_file_as_bytes(root_dir + "/run.sav")
	other.hurt(1000,true)
	check(other.end_run("death") and not other.end_run("death") and not other.can_continue(), "terminal idempotent")
	check(not FileAccess.file_exists(root_dir+"/run.sav") and not FileAccess.file_exists(root_dir+"/run.sav.bak"), "death removes snapshots")
	var f = FileAccess.open(root_dir+"/run.sav.bak",FileAccess.WRITE)
	f.store_buffer(old_blob)
	f.close()
	var restart=Run.new(root_dir)
	check(not restart.can_continue() and not restart.restore() and restart.settings.keys.jump==KEY_T and restart.profile.history[0].run_id==previous, "old backup cannot revive, profile persists")
	restart.new_game(354)
	check(restart.d.run_id!=previous and restart.d.level==1 and restart.d.pending==0 and restart.d.gold==0 and restart.d.skills.is_empty() and restart.d.seen.is_empty() and restart.d.enemies.is_empty() and restart.d.bag.is_empty(), "fresh run no leakage")
	groups += 1

func _recovery() -> void:
	var r = fresh()
	check(r.save(), "recovery first save")
	r.earn(50)
	check(r.save(), "recovery second save")
	var f = FileAccess.open(root_dir + "/run.sav", FileAccess.WRITE)
	f.store_32(0)
	f.close()
	check(r.restore() and r.d.gold==0 and r.d.revision==1, "checksum fallback")
	r.earn(80)
	check(r.save(), "resave after recovery")
	DirAccess.rename_absolute(root_dir+"/run.sav",root_dir+"/run.sav.tmp")
	check(r.restore() and r.d.gold==80 and r.d.revision==2, "temporary snapshot recover")
	r.earn(10)
	check(r.save() and r.restore() and r.d.gold==90 and r.d.revision==3, "recovered revision increment")
	# 人为将档案回退到结算之前，模拟写完终态但尚未写完档案时断电。
	var previous_profile = FileAccess.get_file_as_bytes(root_dir + "/profile.sav")
	var count = r.profile.history.size()
	check(r.end_run("restart"), "persist result before cleanup")
	f = FileAccess.open(root_dir + "/profile.sav", FileAccess.WRITE)
	f.store_buffer(previous_profile)
	f.close()
	var recovered = Run.new(root_dir)
	check(recovered.profile.history.size()==count+1 and recovered.profile.history[0].run_id==r.d.run_id and recovered.profile.history[0].reason=="restart", "recover interrupted settlement")
	check(Run.new(root_dir).profile.history.size()==count+1, "settlement replay is idempotent")
	groups += 1

func _transfer() -> void:
	var next = Transfer.instantiate()
	root.add_child(next)
	var r = fresh()
	var d = r.d
	check(not next.enter(r), "missing portal prevents transfer")
	d.objects.chest=obj("chest")
	d.objects.chest.group="oath"
	r.open_chest("chest")
	d.enemies.old={"dead":true}
	d.layout={"generator":"old"}
	d.seen[1]=true
	r.refresh()
	r.grant_passive("echo")
	r.earn(80)
	check(r.study("wave"), "learn for floor transfer")
	d.bag.append(r.book("wave"))
	check(r.learn(0) and r.cast(0), "transfer upgraded skill on cooldown")
	d.bag.append(r.potion("mp"))
	d.objects.portal=obj("portal")
	check(not next.enter(r), "live guardian prevents transfer")
	d.boss_dead=true
	r.give_xp(r.need_xp())
	check(not next.enter(r), "must resolve pending levels")
	while d.pending>0:
		r.choose("atk")
	d.motion = Vector3(0,2,1)
	d.jumps = 1
	check(r.save(), "first floor autosave")
	var old= d.duplicate(true)
	check(next.enter(r) and d.floor==2 and d.pos==Vector3(4,3,7), "second scene receives player")
	for key in ["run_id","base","hp","mp","xp","level","gear","bag","skills","passives","gold","elapsed"]:
		check(old[key]==d[key], "retain " + key)
	check(not d.boss_dead and not d.angel and d.refreshes==0 and d.seen.is_empty() and d.objects.is_empty() and d.choices.is_empty() and d.enemies.is_empty() and d.defeated.is_empty(), "floor events cleared")
	check(r.save() and r.restore() and r.d.layout.generator=="transfer_fixture" and not next.enter(r) and not r.end_run("portal"), "no return or free next floor")
	check(r.d.jumps==0 and r.d.motion==Vector3.ZERO, "motion reset on transfer")
	DirAccess.remove_absolute(root_dir+"/run.sav")
	check(FileAccess.file_exists(root_dir+"/run.sav.bak") and not Run.new(root_dir).can_continue(), "stale previous-floor backup rejected")
	next.free()
	var final_run = fresh()
	final_run.d.objects.portal=obj("portal")
	while final_run.d.pending>0:
		final_run.choose("def")
	check(not final_run.end_run("portal") and not final_run.profile.ended.has(final_run.d.run_id), "no free exit")
	final_run.kill("morgas","morgas",2,Vector3.ZERO)
	while final_run.d.pending>0: final_run.choose("def")
	check(final_run.end_run("portal") and not final_run.can_continue() and final_run.profile.history.front().kills==1 and final_run.profile.history.front().boss_dead, "exit after guardian defeated")
	groups += 1
