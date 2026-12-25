extends SceneTree
## Transactions must be safe independently of the disabled state of UI controls.
const Run = preload("res://scripts/run/run.gd")
const Growth = preload("res://scripts/warrior_skills/growth.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize():
	var folder := DirAccess.create_temp("dusk_skill_progress")
	if not folder:
		quit(2)
		return
	var game := Run.new(folder.get_current_dir())
	_paths(game)
	_payment(game)
	_migration(game)
	_charges(game)
	_buffs(game)
	print("Skill progress checks=",checks," failures=",failures)
	quit(int(failures > 0))

func _paths(game: Run):
	check(Growth.PATHS.size()==15 and game.SKILLS.size()==15, "only the 15 trainable moves")
	var titles := {}
	for id in game.SKILLS:
		check(Growth.PATHS[id].size()==3,"three choices "+id)
		for route in 3:
			var entry: Array = Growth.PATHS[id][route]
			check(entry.size()==4 and not titles.has(entry[0]), "distinct branch "+id)
			titles[entry[0]]=true
			game.new_game(354)
			game.earn(game.SKILLS[id].price+60+game.manual_price(id))
			game.give_xp(50)
			check(game.study(id) and game.d.skill_points==1 and game.d.pending==2, "independent points "+id)
			check(game.upgrade_skill(id,route,"points",1) and game.branch_rank(id,route)==2, "advance "+id)
			check(game.buy_manual(id) and game.d.gold==0 and game.manual_count(id)==1, "targeted book "+id)
			var old := game.d.duplicate(true)
			check(not game.upgrade_skill(id,(route+1)%3,"book",2) and game.d==old,"no reroute "+id)
			check(game.upgrade_skill(id,route,"book",2) and game.d.bag.is_empty(), "master "+id)
			check(game.d.spent==game.d.earned and game.d.pending==2 and game.d.skill_points==0, "debit once "+id)
			check(game.save() and game.restore() and game.branch_rank(id,route)==3 and game.d.skill_points==0, "no restored free points "+id)
			game.earn(999)
			game.d.bag.append(game.book(id))
			old = game.d.duplicate(true)
			check(not game.buy_manual(id) and not game.upgrade_skill(id,route,"book",3) and game.d==old,"cap "+id)

func _payment(game: Run):
	game.new_game(11)
	game.earn(55+59)
	check(not game.buy_manual("spin") and game.study("spin"),"book requires lesson")
	game.give_xp(540)
	check(game.d.skill_points==3 and game.d.level==10 and game.next_skill_level()==12,"grant all crossed tiers")
	var foreign := game.book("spin")
	foreign.hero="other"
	game.d.bag.append(foreign)
	game.d.bag.append(game.book("blood"))
	var old := game.d.duplicate(true)
	for invalid in [["spin",1,"points",1],["spin",1,"book",1],["spin",2,"legacy",1],["spin",9,"book",1],["spin",1,"bogus",1],["storm",0,"points",1]]:
		check(not game.upgrade_skill.callv(invalid) and old==game.d,"no debit "+str(invalid))
	game.earn(1)
	check(game.upgrade_skill("spin",2,"points",1) and game.d.gold==0 and game.d.skill_points==2,"exact gold")
	game.earn(300)
	game.d.bag.append(game.book("spin"))
	old = game.d.duplicate(true)
	check(not game.buy_manual("spin") and game.d==old,"no redundant purchase")
	check(not game.upgrade_skill("spin",2,"points",1) and game.d==old,"ignore repeated confirmation")
	check(game.upgrade_skill("spin",2,"book",2) and game.d.bag==[foreign,old.bag[1]] and game.d.gold==300 and game.d.skill_points==2, "match class and skill")
	check(game.study("arc"),"prepare full bag")
	while game.d.bag.size()<game.Def.BAG_SIZE: game.d.bag.append(game.potion("hp"))
	old = game.d.duplicate(true)
	check(not game.buy_manual("arc") and game.d==old, "bag full")
	var where := game.drop(game.book("arc"),game.d.pos)
	check(game.upgrade_skill("arc",1,"book",1,where) and game.d.objects[where].used,"full bag ground upgrade")
	old = game.d.duplicate(true)
	check(not game.upgrade_skill("arc",1,"book",2,where) and game.d==old,"spent drop not reused")
	game.new_game(17)
	check(game.d.skill_points==0 and game.d.skills.is_empty(),"no carry to new run")

func _migration(game: Run):
	game.new_game(45)
	game.d.level=9
	game.d.erase("skill_points")
	game.d.skills=[{"id":"blink","level":3,"charges":1,"cd":2.},{"id":"wave","level":2,"cd":.2}]
	game.d.bag.append(game.book("wave"))
	check(game.save() and game.restore(),"pre-board save loads")
	check(game.d.skill_points==3 and game.d.skills[0].level==3 and game.d.skills[0].charges==1,"preserve progress and backfill")
	check(game.upgrade_skill("blink",0,"legacy",3) and game.d.skills[0].charges==2 and game.d.skills[0].cd==2.,"select one free path and preserve recharge")
	check(not game.upgrade_skill("blink",1,"legacy",3),"no free respec")
	check(not game.upgrade_skill("wave",2,"book",2) and game.upgrade_skill("wave",2,"legacy",2) and game.manual_count("wave")==1,"pick without paying")
	check(game.upgrade_skill("wave",2,"book",2) and game.d.skill_points==3,"master old skill")
	game.d.boss_dead=true
	game.d.objects.portal={"kind":"portal","used":false}
	check(game.advance_floor() and game.save() and game.restore() and game.d.skill_points==3 and game.branch_rank("wave",2)==3,"survive floor change")

func _charges(game: Run):
	game.new_game(44)
	game.give_xp(440)
	game.earn(800)
	check(game.study("step") and game.cast(0) and game.upgrade_skill("step",2,"points",1),"upgrade while cooling")
	var step: Dictionary=game.d.skills[0]
	check(step.charges==1 and game.cast(0) and step.charges==0 and not game.cast(0),"one new charge, never duplicate")
	game.tick(step.cd)
	check(step.charges==1 and is_equal_approx(step.cd,game.cooldown(step)),"next recharge uses new cooldown")
	game.tick(10.)
	check(step.charges==2 and step.cd==0.,"sequential restore")
	check(game.study("blink") and game.upgrade_skill("blink",0,"points",1) and game.upgrade_skill("blink",0,"points",2),"three charged stab")
	var blink: Dictionary=game.d.skills[1]
	for i in 3: check(game.cast(1),"consume charge")
	game.skill_kill()
	game.skill_kill()
	check(blink.charges==1 and blink.cd==5.,"one kill refill per 2s")
	game.tick(2.)
	game.skill_kill()
	check(blink.charges==2 and blink.cd==3.,"kill keeps fractional recharge")

func _buffs(game: Run):
	game.new_game(10)
	game.earn(500)
	game.give_xp(770)
	check(game.study("blood") and game.upgrade_skill("blood",0,"points",1),"start leech path")
	game.d.hp=20.
	game.finish_cast("blood",true)
	game.blood_leech(100.,false,70.)
	check(game.d.hp==20.,"no skill leech before mastery")
	game.blood_leech(100.,true,70.)
	check(game.d.hp==25.,"normal hits leech")
	check(game.upgrade_skill("blood",0,"points",2),"master leech")
	game.blood_leech(100.,false,70.)
	game.blood_leech(100.,true,70.)
	check(is_equal_approx(game.d.hp,29.2),"leech cap")
	check(game.save() and game.restore(),"reload buff")
	game.blood_leech(100.,false,70.)
	check(is_equal_approx(game.d.hp,29.2),"cap persists")
	check(game.study("roar") and game.upgrade_skill("roar",1,"points",1) and game.upgrade_skill("roar",1,"points",2),"learn shield")
	game.roar_buff()
	check(game.armored() and game.hurt(10.)==0. and game.d.combat.roar_shield>0.,"shield absorbs")
	check(game.hurt(10.)>0. and not game.armored() and game.d.combat.shield_burst,"break on overflow")
