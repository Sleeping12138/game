extends SceneTree
## Independent local benchmark. Supply -- --samples=N to change repetitions.
const Run = preload("res://scripts/run/run.gd")
const Plan = preload("res://scripts/world/layout.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const ITERATIONS = 100

func _initialize() -> void:
	var path := "user://tests/benchmark_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var r = Run.new(path)
	r.new_game(20261219)
	var layout = Plan.new()
	var d = r.d
	d.layout = layout.generate(d.seed)
	d.objects = layout.objects
	for tile in d.layout.tiles:
		d.seen[tile.id]=true
	var engine = Combat.new()
	engine.d = d
	for spawn in d.layout.spawns:
		var foe = engine.spawn_enemy(spawn.id,spawn.kind,spawn.pos)
		if spawn.kind != "boss":
			r.kill(foe.id,foe.kind,foe.rank,foe.home)
			foe.dead=true
			foe.hp=0
	engine.fx.free()
	engine.free()
	for id in d.objects.keys():
		var item = d.objects[id]
		if item.kind=="loot" and d.bag.size()<20:
			r.pickup(id)
		if item.kind in ["pot","barrel","crate"]:
			r.broken(id)
	var samples := ITERATIONS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="):
			samples = maxi(1, int(arg.trim_prefix("--samples=")))
	var writer: Array[float] = []
	var reader: Array[float] = []
	var success := true
	for i in range(-5,samples):
		r.d.hp=80 + i%10
		r.d.elapsed += 0.5
		var start = Time.get_ticks_usec()
		success = r.save() and success
		var middle = Time.get_ticks_usec()
		var load_run = Run.new(path)
		success = load_run.restore() and success
		var stop = Time.get_ticks_usec()
		success = success and load_run.d == r.d
		if i >= 0:
			writer.append((middle-start)/1000.0)
			reader.append((stop-middle)/1000.0)
	var bytes := FileAccess.get_file_as_bytes(path+"/run.sav").size()
	print("SAVE: seed=%d tiles=%d enemies=%d objects=%d bag=%d snapshot=%d bytes" % [d.seed,d.layout.tiles.size(),d.enemies.size(),d.objects.size(),d.bag.size(),bytes])
	print("SAVE: samples=",samples," equal=",success)
	for values in [writer,reader]:
		values.sort()
		var avg := 0.0
		for n in values:
			avg += n
		print("%s mean=%.3f p50=%.3f p95=%.3f p99=%.3f peak=%.3f ms" % ["write" if is_same(values,writer) else "read", avg/samples, values[ceili(samples*.5)-1],values[ceili(samples*.95)-1],values[ceili(samples*.99)-1],values.back()])
	var dir := DirAccess.open(path)
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
	quit(0 if success else 1)
