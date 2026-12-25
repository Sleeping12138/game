extends SceneTree
## Godot --headless -s tests/attribute_growth_data_test.gd
## Every save goes to the private temporary directory created below.
const Run = preload("res://scripts/run/run.gd")
const DELTAS := {"hp":10., "mp":5., "atk":3., "def":2., "haste":.05, "crit":.03, "mult":.1, "luck":2.}
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var folder := DirAccess.create_temp("dusk_growth")
	if not folder:
		quit(2)
		return
	var game := Run.new(folder.get_current_dir())
	_growth(game)
	_legacy(game)
	_gear(game)
	print("Attribute data checks=",checks," failures=",failures)
	quit(int(failures > 0))

func _growth(game: Run) -> void:
	game.new_game(354)
	var d := game.d
	check(game.GROWTH == DELTAS and game.STATS.size() == 9 and game.STATS.has("speed"), "only eight selectable stats")
	check(not game.choose("hp") and d.pending == 0, "zero points cannot buy a rank")
	game.give_xp(540)
	check(d.level == 10 and d.pending == 9 and d.xp == 0 and d.skill_points == 3, "nine consecutive levels, separate skill points")
	var before := d.duplicate(true)
	for key in ["speed", "reach", "unknown", ""]:
		check(not game.choose(key) and d == before and game.growth_rank(key) == 0, "reject without mutation: " + key)
	for key in DELTAS:
		var initial: float = d.base[key]
		var points: int = d.pending
		check(game.growth_rank(key) == 0, "new branch " + key)
		check(game.choose(key) and is_equal_approx(d.base[key], initial + DELTAS[key]), "correct increment " + key)
		check(game.growth_rank(key) == 1 and d.pending == points - 1 and d.skill_points == 3, "one point per choice " + key)
	check(d.hp == 70. and d.mp == 50. and d.base.speed == 5., "no heal, refill, or speed gain")
	check(game.save() and game.restore(), "pending point persists on disk")
	d = game.d
	check(d.pending == 1 and game.growth_rank("atk") == 1 and game.choose("atk"), "resume pending choice")
	check(d.base.atk == 12. and game.growth_rank("atk") == 2 and not game.choose("atk"), "repeated attack points")
	d.objects.altar = {"kind":"altar", "used":false, "offer":{"cost":"max_hp", "amount":12, "reward":"echo"}}
	check(game.accept("altar") and d.base.hp == 68. and game.growth_rank("hp") == 1, "sacrifice never removes invested points")
	d.boss_dead = true
	d.objects.portal = {"kind":"portal", "used":false}
	check(game.advance_floor() and game.save() and game.restore(), "cross-floor save")
	check(game.d.floor == 2 and game.growth_rank("atk") == 2 and game.growth_rank("hp") == 1, "cross-floor ranks")
	game.give_xp(15000)
	for i in 35:
		check(game.choose("crit"), "repeat beyond one visible path")
	check(game.growth_rank("crit") == 36 and game.stats().crit == 1., "effective crit rate still caps at 100 percent")
	print("Growth, sacrifice, continued levels and floor transfer tested")

func _legacy(game: Run) -> void:
	game.new_game(23)
	check(game.growth_rank("crit") == 0 and game.growth_rank("hp") == 0, "new run clears every rank")
	# Build an old save with 8 spent points, one pending and a 12 HP sacrifice.
	game.give_xp(540)
	game.d.erase("growth_ranks")
	game.d.pending = 1
	game.d.base.merge({"hp":78., "speed":5.4, "atk":12., "crit":.08, "haste":1.05}, true)
	game.d.gear.feet = game.make_gear("boots", 0)
	var base: Dictionary = game.d.base.duplicate()
	check(game.save() and game.restore(), "read legacy record")
	check(game.d.base == base and game.d.pending == 1 and game.d.skill_points == 3, "base and currency unchanged")
	check(is_equal_approx(game.stats().speed,6.) and not game.choose("speed"), "legacy movement speed plus boots preserved")
	check(game.growth_rank("hp") == 2 and game.growth_rank("atk") == 2 and game.growth_rank("crit") == 1 and game.growth_rank("haste") == 1, "legacy ranks exclude speed and ignore sacrificed HP")
	check(game.choose("hp") and game.save() and game.restore(), "spend and save a restored point")
	check(game.d.base.hp == 88. and game.growth_rank("hp") == 3 and game.d.pending == 0, "restored rank counted exactly once")
	print("Legacy base stats, equipment, retained speed and purchased ranks tested")

func _gear(game: Run) -> void:
	game.new_game(354)
	# Baseline loot stream captured before separating loot from level-up data.
	game._loot.seed = 354
	var expected := [
		{"speed":.2, "mp":4., "def":1.2}, {"crit":.036, "atk":1.8, "hp":10.},
		{"hp":6., "speed":.16, "crit":.018}, {"mult":.1, "mp":4., "crit":.036},
		{"atk":3., "mp":3., "hp":10.}, {"atk":3.6, "luck":2.4, "haste":.05}
	]
	for row in expected:
		var sword := game.make_gear("sword",3)
		check(sword.affixes.keys() == row.keys(), "unchanged roll order")
		for key in row:
			check(is_equal_approx(sword.affixes.get(key,-1.), row[key]), "unchanged affix " + key)
		if row.has("speed"):
			game.d.gear.weapon = sword
			check(is_equal_approx(game.stats().speed, 5. + row.speed), "new speed affix still contributes")
	check(game._loot.state == 4313598041841916576, "identical random stream")
	print("Fixed-seed comparison of six legendary swords tested")
