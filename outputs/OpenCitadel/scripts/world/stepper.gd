extends RefCounted
## Lift only on a walkable landing. The three sweeps use the existing capsule,
## so a low ceiling, tall face or a high second riser cannot be skipped.
static func try_step(body:CharacterBody3D, motion:Vector3, max_step:float, lunge:=false) -> bool:
	if motion.length_squared()<.0000001 or not body.is_on_floor(): return false
	var hit:=KinematicCollision3D.new()
	var start:=body.global_transform
	if not body.test_move(start,motion,hit): return false
	# Walking slides along walkable faces. An attack moves by a swept
	# displacement and needs the remaining lift on the rounded lip too.
	if hit.get_normal().y>.70 and (not lunge or hit.get_normal().dot(motion)>=-.00001):return false
	var up:=Vector3.UP*(max_step+.008)
	if body.test_move(start,up): return false
	var raised:=start.translated(up)
	if body.test_move(raised,motion): return false
	# The broad part of a capsule meets the vertical face before its centre
	# reaches the next tread. Probe past that lip without moving horizontally.
	var contact:=raised.translated(motion)
	var forward:=motion.normalized()*.335
	var rise:=_landing(body,contact,forward,up,max_step)
	if rise==0. and hit.get_collider() is StaticBody3D and hit.get_collider().is_in_group(&"azure_terrain"):
		# A diagonal can meet two risers at once. The central probe may
		# hit the second rise, so verify the first tread beside that corner.
		# Probe only. Actual movement still sweeps the original direction.
		var lip:=hit.get_position().y-start.origin.y
		# The 47 cm submerged treads contact the vertical side of the
		# capsule (horizontal normal). Require a swept, walkable landing
		# at the measured lip even then, under the same headroom limit.
		if lip<=.006 or lip>max_step+.003: return false
		var inward:=-hit.get_normal().slide(Vector3.UP).normalized()
		var along:=motion.slide(inward)
		var probe:=inward*.335-along.normalized()*.11
		rise=_landing(body,raised,probe,up,max_step)
		if absf(rise-lip)>.012: return false
	if rise==0.: return false
	body.global_position.y+=rise
	return true

static func _landing(body:CharacterBody3D, start:Transform3D, probe:Vector3, up:Vector3, limit:float) -> float:
	if body.test_move(start,probe): return 0.
	var hit:=KinematicCollision3D.new()
	if not body.test_move(start.translated(probe),-up,hit) or hit.get_normal().y<.72: return 0.
	var rise:=up.y+hit.get_travel().y
	return rise if rise>.006 and rise<=limit+.003 else 0.
