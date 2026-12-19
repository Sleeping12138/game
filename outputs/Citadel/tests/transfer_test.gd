extends Node3D
## 仅用于跨层回归。模拟接收英雄并生成独立第二层出生点，没有正式第二层内容。
func enter(run) -> bool:
	if not run.advance_floor():
		return false
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(10, 1, 10)
	floor_body.add_child(collider)
	add_child(floor_body)
	floor_body.position = Vector3(4, 2.5, 7)
	var spawn := floor_body.position + Vector3.UP * 0.5
	run.d.layout = {"generator":"transfer_fixture", "spawn":spawn, "tiles":[{"id":"fixture_2", "pos":spawn}]}
	run.d.pos = spawn
	run.d.safe_pos = spawn
	return true
