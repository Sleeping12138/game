extends SceneTree
## Test slot identity independently of the dense array used by the rest of the game.
const Run = preload("res://scripts/run/run.gd")
const SIZE = Run.Def.BAG_SIZE
var folder := "user://tests/bag_slots_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0

func check(ok: bool, desc: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(desc)

func _initialize():
	var completed := 0
	for suite in [_move_and_restore, _stationary, _consumables, _equipment, _full, _organize]:
		if suite.call() == true: completed += 1
	check(completed == 6, "all suites completed")
	var dir = DirAccess.open(folder)
	if dir:
		for file in dir.get_files(): dir.remove(file)
		DirAccess.remove_absolute(folder)
	print("Bag slots checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func fresh():
	var r = Run.new(folder)
	r.new_game(354)
	return r

func take(r, item):
	return r.pickup(r.drop(item, r.d.pos))

func at(r, cell):
	var index = r.bag_grid()[cell]
	return "" if index < 0 else r.d.bag[index].uid

func valid(r):
	var grid = r.bag_grid()
	if grid.size() != SIZE: return false
	var seen = {}
	for index in grid:
		if index == -1: continue
		if index < 0 or index >= r.d.bag.size(): return false
		var uid = r.d.bag[index].uid
		if seen.has(uid): return false
		seen[uid] = true
	for item in r.d.gear.values():
		if seen.has(item.uid): return false
	return seen.size() == r.d.bag.size()

func _move_and_restore():
	var r = fresh()
	check(r.bag_grid().count(-1) == SIZE and valid(r), "empty grid")
	var pot = r.potion("hp")
	var book = r.book("spin")
	check(take(r,pot) and take(r,book) and at(r,0)==pot.uid and at(r,1)==book.uid, "fill first two slots")
	check(r.move_slot(0,SIZE-1) and at(r,0)=="" and at(r,SIZE-1)==pot.uid, "move to empty last cell")
	check(r.move_slot(r.bag_grid()[1],SIZE-1) and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid, "swap occupied cells")
	check(not r.move_slot(-1,0) and not r.move_slot(2,0) and not r.move_slot(0,-1) and not r.move_slot(0,SIZE), "reject invalid slots and indexes")
	check(valid(r) and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid and r.save(), "invalid moves leave sparse grid intact")
	r = Run.new(folder)
	check(r.restore() and valid(r) and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid and at(r,0)=="", "sparse grid survives disk reload")
	var helm = r.make_gear("helm",0)
	check(take(r,helm) and at(r,0)==helm.uid and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid, "pickup fills first hole")
	check(r.sell(r.bag_grid()[0]) and at(r,0)=="" and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid, "sale preserves positions")
	r.earn(2000)
	check(r.buy(0) and at(r,0)!="" and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid and valid(r), "purchase fills hole")
	r.d.objects.portal = {"kind":"portal","used":false,"pos":Vector3.ZERO}
	r.d.boss_dead = true
	check(r.advance_floor() and at(r,1)==pot.uid and at(r,SIZE-1)==book.uid and valid(r), "floor transition preserves slots")
	return true

func _stationary():
	# No drag or sort. Removing one item must not shuffle newly acquired neighbours.
	var r = fresh()
	var book = r.book("wave")
	var purchase = r.d.stock[0].uid
	var sword = r.d.gear.weapon.uid
	r.earn(2000)
	check(take(r,r.potion("hp")) and take(r,book) and r.buy(0), "collect and buy without arranging")
	check(r.wear_drop(r.drop(r.make_gear("axe",0), r.d.pos)) and at(r,3)==sword, "old weapon fills next free cell")
	r.d.hp = 50
	check(r.drink("hp") and at(r,0)=="", "consuming first item leaves an empty cell")
	check(at(r,1)==book.uid and at(r,2)==purchase and at(r,3)==sword and valid(r), "unmoved loot, purchases and equipment retain their cells")
	var fill = r.potion("mp")
	check(take(r,fill) and at(r,0)==fill.uid and at(r,1)==book.uid, "new pickup fills hole before neighbours")
	return true

func _consumables():
	var r = fresh()
	var first = r.potion("hp")
	var second = r.potion("hp")
	var book = r.book("wave")
	take(r,first)
	take(r,second)
	take(r,book)
	r.move_slot(1,12)
	check(not r.drink("hp",r.bag_grid()[12]) and at(r,12)==second.uid, "full health prevents use")
	r.d.hp = 10
	check(not r.drink("hp",r.bag_grid()[2]) and not r.drink("hp",99) and r.d.hp==10, "wrong selection cannot consume another potion")
	check(r.drink("hp",r.bag_grid()[12]) and r.d.hp==35 and at(r,0)==first.uid and at(r,12)=="", "use selected duplicate exactly")
	check(not r.learn(r.bag_grid()[2]) and at(r,2)==book.uid,"upgrade requires prior learning")
	r.d.gold+=r.SKILLS.wave.price
	check(r.study("wave") and at(r,2)==book.uid and r.learn(r.bag_grid()[2]) and at(r,2)=="" and r.d.skills[0].level==2, "upgrade from book without shifting")
	check(not r.drink("hp") and at(r,0)==first.uid,"shared potion cooldown")
	r.tick(Run.Nightmare.POTION_DELAY)
	check(r.drink("hp") and r.d.hp==60 and r.d.bag.is_empty() and valid(r), "quick drink still works")
	return true

func _equipment():
	var r = fresh()
	var starter = r.d.gear.weapon.uid
	var axe = r.make_gear("axe",1)
	var helm = r.make_gear("helm",0)
	take(r,axe)
	take(r,helm)
	r.move_slot(0,15)
	check(r.equip(r.bag_grid()[15]) and r.d.gear.weapon.uid==axe.uid and at(r,15)==starter, "weapon goes to vacated cell")
	check(not r.unequip("weapon") and not r.unequip("weapon",7) and not r.unequip("weapon",1) and r.d.gear.weapon.uid==axe.uid, "no empty or incompatible weapon swap")
	check(r.unequip("weapon",15) and r.d.gear.weapon.uid==starter and at(r,15)==axe.uid, "reverse weapon exchange")
	check(r.equip(r.bag_grid()[1]) and at(r,1)=="" and r.stats().hp==r.d.base.hp+10, "equip into empty head slot")
	r.d.hp = r.stats().hp
	check(not r.unequip("feet") and not r.unequip("head",15) and not r.unequip("head",SIZE) and r.d.gear.head.uid==helm.uid, "reject missing, occupied wrong type and invalid cells")
	check(r.unequip("head",17) and at(r,17)==helm.uid and not r.d.gear.has("head") and r.d.hp==r.d.base.hp, "specific empty slot and hp clamp")
	check(r.equip(r.bag_grid()[17]) and r.unequip("head") and at(r,0)==helm.uid and valid(r), "automatic unequip fills first hole")
	check(r.discard(r.bag_grid()[15]) and at(r,15)=="" and r.pickup("loot_"+axe.uid) and at(r,1)==axe.uid and valid(r), "discard and pick up into free slot")
	return true

func _full():
	var r = fresh()
	var old = r.make_gear("helm",0)
	var better = r.make_gear("helm",2)
	take(r,old)
	r.equip(0)
	take(r,better)
	take(r,r.make_gear("spear",1))
	while r.d.bag.size()<SIZE: r.d.bag.append(r.potion("mp"))
	check(valid(r) and not r.unequip("head") and r.d.gear.head.uid==old.uid, "no auto-unequip when full")
	check(not r.unequip("head",2) and at(r,0)==better.uid, "full cannot overwrite potion")
	check(r.unequip("head",0) and r.d.gear.head.uid==better.uid and at(r,0)==old.uid, "full same-slot swap")
	check(r.equip(r.bag_grid()[1]) and r.d.gear.weapon.id=="spear" and r.d.bag.size()==SIZE, "full weapon swap")
	var drop = r.drop(r.book("spin"),r.d.pos)
	check(not r.pickup(drop) and not r.d.objects[drop].used and valid(r), "overflow remains on ground")
	check(r.move_slot(r.bag_grid()[0],SIZE-1) and at(r,SIZE-1)==old.uid and r.save(), "full grid swap and save")
	r = Run.new(folder)
	check(r.restore() and valid(r) and r.d.gear.head.uid==better.uid and at(r,SIZE-1)==old.uid and not r.d.objects[drop].used, "full grid reload preserves all owners")
	return true

func _organize():
	var r = fresh()
	var potion = r.potion("mp")
	var book = r.book("spin")
	var helm = r.make_gear("helm",0)
	var axe = r.make_gear("axe",3)
	for item in [potion,helm,book,axe]: take(r,item)
	r.move_slot(1,18)
	check(r.sort_bag() and valid(r), "sort sparse bag")
	check(at(r,0)==axe.uid and at(r,1)==helm.uid and at(r,2)==book.uid and at(r,3)==potion.uid and at(r,18)=="", "sort by kind then descending quality")
	check(r.save(), "save sorted grid")
	r = Run.new(folder)
	check(r.restore() and at(r,0)==axe.uid and at(r,1)==helm.uid and at(r,2)==book.uid and at(r,3)==potion.uid and valid(r), "sorted order survives reload")
	return true
