extends Node3D
## Display only. The weapon is never turned into a second inventory item.
const PICKUP_RADIUS := 1.5
const UP := Vector3.UP
var height := 1.4

static func landing(c, impact:Vector3) -> Vector3:
	var origin:Vector3 = c.rules.ground(c.player.global_position)
	var side := UP.cross(impact).normalized()
	if side.is_zero_approx(): side = UP.cross(c.d.face).normalized()
	var wet:bool = c.rules.water != null and c.rules.water.covers_feet(origin)
	# Search sideways first so knockback doesn't deliver the hero to the hilt.
	# On a riverbed widen the search to reach a nearby bank or bridge.
	var radii := [2.2, 1.8, 1.1, .55]
	if wet: radii.append_array([3., 4., 5., 6., 8., 10.])
	for radius:float in radii:
		for step in [0, 4, 1, -1, 3, -3, 2, -2]:
			var p:Vector3 = c.rules.ground(origin+side.rotated(UP,step*PI/4.)*radius)
			if not c.rules.dry(p): continue
			if c.d.locked and not c.rules.in_bounds(p,.6): continue
			if not c.d.locked and not c.d.boss_dead and c.world.in_arena(p): continue
			if c.trails and not c.trails.passable(c.trails.cell(p)): continue
			if not c.rules.continuous(origin,p,not wet): continue
			if not c.clear_line(origin+UP*.7,p+UP*.7): continue
			var pose:Transform3D = c.player.global_transform
			pose.origin = p+UP*.06
			if c.player.test_move(pose,-UP*.04): continue
			# Leave the hilt and its prompt clear of tablets, traps and other loot.
			var occupied := false
			for obj:Dictionary in c.d.objects.values():
				if not obj.used and c.flat(p-obj.pos).length_squared()<1.96:
					occupied = true
					break
			if not occupied: return p
	if c.rules.dry(origin): return origin
	# A mid-air hit over a void or a deep lake must not strand the weapon.
	if c.d.locked: return c.rules.ground(c.d.layout.boss)
	var safe:Vector3 = c.rules.ground(c.d.safe_pos)
	if c.rules.dry(safe): return safe
	return c.rules.ground(c.d.layout.spawn)

func plant(hero:CharacterBody3D, point:Vector3) -> void:
	name = "DroppedWeapon"
	global_position = point
	if not hero.has_method("blade_frame"): return
	var socket:Node3D = hero.get("weapon")
	var held:MeshInstance3D = socket.get_node("Paint")
	socket.hide()
	var blade := MeshInstance3D.new()
	blade.name = "Embedded"
	blade.mesh = held.mesh
	blade.material_override = held.material_override
	blade.skeleton = NodePath()
	add_child(blade)
	# The actual grip transform handles the axe's inverse bind and each shaft
	# length. Seat the lowest vertex in the soil, even for an asymmetric head.
	var grip:Transform3D = held.transform
	if not hero.get("avatar"):
		grip = Transform3D(Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN),Vector3.ZERO)*grip
	blade.transform = Transform3D(Basis(UP,-PI*.25)*Basis(Vector3.BACK,PI-.12),Vector3.ZERO)*grip
	var bottom := INF
	var top := -INF
	for surface in blade.mesh.get_surface_count():
		for vertex:Vector3 in blade.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var y:float = (blade.transform*vertex).y
			bottom = minf(bottom,y)
			top = maxf(top,y)
	blade.position.y -= bottom+.14
	height = top-bottom-.14
	var ring := marker()
	add_child(ring)
	ring.position.y = .045

static func marker() -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var outline := TorusMesh.new()
	outline.inner_radius = .33
	outline.outer_radius = .36
	outline.rings = 32
	outline.ring_segments = 6
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("ffcf64")
	outline.material = gold
	ring.mesh = outline
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring
