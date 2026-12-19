extends SceneTree
const Combat = preload("res://scripts/combat/combat.gd")
const Run = preload("res://scripts/run/run.gd")
class Pad extends Node3D:
	func visible_at(_p): return true
	func ground(_p): return 0.
	func in_arena(_p): return false
	func is_safe(_p): return false
	func spikes(): return []

func _initialize():
	bench.call_deferred()

func bench():
	var arena := Pad.new()
	root.add_child(arena)
	var hero := CharacterBody3D.new()
	arena.add_child(hero)
	var c = Combat.new()
	arena.add_child(c)
	var r = Run.new("user://spawn_bench_"+str(Time.get_ticks_usec()))
	r.new_game(354)
	var d = r.d
	d.layout = {"spawn":Vector3.ZERO,"boss":Vector3.ZERO,"spawns":[]}
	c.setup(r,arena,hero)
	for i in 12:
		var kind=["guard","slime","archer","knight","bat","mage"][i%6]
		var p=(Vector3.FORWARD*4.5).rotated(Vector3.UP,i*TAU/12)
		c.spawn_enemy("stress"+str(i),kind,p)
	var wake = []
	var retire = []
	for i in 105:
		hero.position=Vector3.ZERO
		var t=Time.get_ticks_usec()
		c._wake()
		var elapsed=Time.get_ticks_usec()-t
		if i>=5:
			wake.append(elapsed)
		assert(c.actors.size()==12)
		await physics_frame
		hero.position=Vector3(80,0,80)
		t=Time.get_ticks_usec()
		c._wake()
		elapsed=Time.get_ticks_usec()-t
		if i>=5:
			retire.append(elapsed)
		assert(c.actors.is_empty())
		await physics_frame
	wake.sort()
	retire.sort()
	print("12 enemies, warmed up 5, n=100. wake/retire median %d/%d, p95 %d/%d us"%[wake[50],retire[50],wake[95],retire[95]])
	arena.free()
	quit()
