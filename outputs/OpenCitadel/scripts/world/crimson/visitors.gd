extends RefCounted
## The game still owns all interactions and distance checks. Only the
## fourth-floor presentation changes.
const Smith=preload("res://assets/npc/bellsmith/bellsmith.glb")
const Fabric=preload("res://scripts/world/warrior_master.gdshader")
const Merchant=preload("res://scripts/world/traveling_merchant.gd")
const Master=preload("res://scripts/world/warrior_master.gd")
const Props=preload("res://scripts/world/props.gd")

static func build(node:Node3D,o:Dictionary,land):
	if o.has("art"):
		node.set_meta("form",o.art)
		land.place(node,o.art,Vector3.ZERO)
		return
	match o.kind:
		"chest","altar":
			land.place(node,"chest" if o.kind=="chest" else "offering",Vector3.ZERO)
		"master":
			var teacher:=Master.new("crimson")
			teacher.position.y=.031
			node.add_child(teacher)
		"shop":
			var vendor:=Merchant.new("crimson")
			vendor.position.y=.025
			node.add_child(vendor)
		"forge":
			var actor:Node3D=Smith.instantiate()
			actor.rotation.y=PI*.77
			actor.name="Bellsmith"
			var material:=ShaderMaterial.new()
			material.shader=Fabric
			for part in actor.find_children("*","MeshInstance3D",true,false):
				part.material_override=material
			var player:AnimationPlayer=actor.find_children("*","AnimationPlayer",true,false)[0]
			player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			node.add_child(actor)
			for name in [&"idle",&"greet"]:player.animation_set_next(name,&"idle")
			player.play(&"idle")
			player.advance(0.)
			node.set_meta("action",player)
		_:Props.build(node,o)

static func animate_relic(node:Node3D,o:Dictionary,t:float,land):
	if node.get_meta("form")!=o.art:
		for child in node.get_children():child.queue_free()
		build(node,o,land)
	if o.has("struck"):
		var age:float=t-o.struck
		node.rotation.z=.18*sin(age*15.)*exp(-age*2.6)
	if o.art in ["ribbon","lit","diving","letter","gift_chime"]:
		node.position.y=o.pos.y+sin(t*2.1+o.pos.x)*.074

static func pose(node:Node3D,t:float,offset:Vector3):
	var actor:Node3D=node.get_node("Bellsmith")
	var animation:AnimationPlayer=node.get_meta("action")
	var dt:=clampf(t-float(node.get_meta("clock",t)),0.,.1)
	node.set_meta("clock",t)
	var near:=offset.length_squared()<10.
	if near and not node.get_meta("greeted",false):
		node.set_meta("greeted",true)
		animation.play(&"greet",.16)
	elif offset.length_squared()>17.64:
		node.set_meta("greeted",false)
	var target:=PI*.77
	if near:target=atan2(offset.x,offset.z) if offset.length_squared()>.1 else actor.rotation.y
	actor.rotation.y=rotate_toward(actor.rotation.y,target,dt*3.6)
	animation.advance(dt)
