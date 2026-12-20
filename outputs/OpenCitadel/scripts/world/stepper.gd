extends RefCounted
## Lift only on a walkable landing. The three sweeps use the existing capsule,
## so a low ceiling, tall face or a high second riser cannot be skipped.
static func try_step(body:CharacterBody3D, motion:Vector3, max_step:float) -> bool:
	if motion.length_squared()<.0000001 or not body.is_on_floor(): return false
	var hit:=KinematicCollision3D.new()
	var start:=body.global_transform
	if not body.test_move(start,motion,hit) or hit.get_normal().y>.70: return false
	var up:=Vector3.UP*(max_step+.008)
	if body.test_move(start,up): return false
	var raised:=start.translated(up)
	if body.test_move(raised,motion): return false
	# The broad part of a capsule meets the vertical face before its centre
	# reaches the next tread. Probe past that lip without moving horizontally.
	var contact:=raised.translated(motion)
	var forward:=motion.normalized()*.335
	if body.test_move(contact,forward): return false
	if not body.test_move(contact.translated(forward),-up,hit): return false
	if hit.get_normal().y<.72: return false
	var rise:=up.y+hit.get_travel().y
	if rise<=.006 or rise>max_step+.003: return false
	body.global_position.y+=rise
	return true
