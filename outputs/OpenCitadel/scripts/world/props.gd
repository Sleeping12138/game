extends RefCounted
const Icons = preload("res://scripts/ui/bag_icons.gd")
const GearModels = preload("res://scripts/gear_models.gd")
const Batch = preload("res://scripts/world/masonry.gd")
const WarriorMaster = preload("res://scripts/world/warrior_master.gd")
const TravelingMerchant = preload("res://scripts/world/traveling_merchant.gd")
const Castle = preload("res://scripts/world/castle.gd")
const Statues = preload("res://scripts/world/statue_sites.gd")
const STATUE_MODELS = {
	"keeper":preload("res://assets/environment/statues/keeper.glb"),
	"owl":preload("res://assets/environment/statues/owl.glb"),
	"stag":preload("res://assets/environment/statues/stag.glb"),
	"toad":preload("res://assets/environment/statues/toad.glb"),
	"fox":preload("res://assets/environment/statues/fox.glb"),
}
const U = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const WHITE = "#f8ebcd"
const WOOD = "#70402d"
const IRON = "#343346"
const BRASS = "#c08b49"
const GOLD = "#fcd677"
const TEAL = "#65f9d4"
const RED = "#cd405c"
const FACING = Vector3(.707,0,-.707)

static func _part(parent, label):
	var n = Node3D.new()
	n.name = label
	parent.add_child(n)
	return Batch.new(n)

static func build(node: Node3D, o: Dictionary, biome: String = "", moon=null):
	var b = Batch.new(node)
	if moon!=null and moon.props(node,o,b):return
	match o.kind:
		"shutter","dew_cap","ore_bloom","supply":
			preload("azure/forage.gd").build(node,b,o)
		"barrel","crate","pot":
			b.solid(U*.53,Vector3(1,1.06,1))
			if b.reuse(o.kind): return
			if o.kind=="crate":
				b.box(U*.52,Vector3.ONE,WOOD)
				for sign_side in [-1,1]:
					b.box(U*.52+X*sign_side*.49,Vector3(.11,.99,.13),BRASS,X*.71)
					b.box(U*.52+Z*sign_side*.49,Vector3(.13,.99,.11),BRASS,Z*-.71)
					b.box(U*(.52+sign_side*.43),Vector3(1.055,.11,1.055),"#9f6741")
			elif o.kind=="barrel":
				b.add("oct",U*.52,Vector3(1,1.04,1),"#a96339")
				for y in [.15,.84]:
					b.add("oct",U*y,Vector3(1.055,.126,1.055),IRON)
				b.add("oct",U*1.045,Vector3(.71,.02,.71),WOOD)
			else:
				b.add("oct",U*.38,Vector3(.95,.71,.95),"#ad674c")
				b.add("oct",U*.88,Vector3(.51,.35,.51),"#cf855c")
				b.add("oct",U*.56,Vector3(.99,.14,.99),WHITE)
				b.add("oct",U*1.05,Vector3(.6,.09,.6),BRASS)
				b.add("oct",U*1.1,Vector3(.42,.03,.42),IRON)
		"chest":
			node.rotation.y = -.7854
			if b.reuse(o.kind): return
			b.box(U*.4,Vector3(1.3,.75,.9),WOOD)
			b.box(U*.78,Vector3(1.22,.4,.82),"#ae4a36")
			for i in [-1,1]:
				b.box(U*.5+X*i*.51,Vector3(.13,.99,.96),BRASS)
			b.box(U*.63,Vector3(1.34,.11,.96),BRASS)
			b.add("*box",U*.56-Z*.52,Vector3(.23,.23,.07),GOLD,Z*.785)
		"altar","angel","tablet","letter":
			var hue = TEAL if o.kind=="angel" else "#fd4268"
			if o.kind=="angel": _sanctuary(b)
			if moon==null:
				b.add("oct",U*.18,Vector3(1.6,.36,1.6),IRON)
				b.add("oct",U*.52,Vector3(1.23,.38,1.23),Castle.TRIM)
				b.add("oct",U*.77,Vector3(1.45,.16,1.45),BRASS)
			node.rotation.y = -.7854
			if o.kind=="tablet":
				b.box(U*1.47,Vector3(1.1,1.29,.39),Castle.WALL[2])
				for i in 4: b.box(U*(1.16+i*.184)-Z*.21,Vector3(.66-.05*i,.055,.05),GOLD)
			elif o.kind=="letter":
				b.box(U*.89,Vector3(.85,.07,.6),WHITE)
				b.box(U*.95,Vector3(.17,.05,.17),RED,U*.785)
			else:
				b.add("*box",U*1.48,Vector3.ONE*.51,hue,Vector3(.63,.09,.77))
				for side in [-1,1]:
					b.add("box",U*1.48+X*side*.65,Vector3(.21,1.01,.29),WHITE,Z*-.61*side)
		"statue":
			var model:Node3D=STATUE_MODELS[o.statue].instantiate()
			model.rotation.y=o.yaw
			model.position.y=o.get("lift",0.)
			node.add_child(model)
			var body:=StaticBody3D.new()
			body.collision_mask=0
			var shape:=CylinderShape3D.new()
			shape.radius=Statues.RADIUS[o.statue]
			var footing:float=o.get("footing",0.)
			if footing>0.:
				# The garden builds the visible masonry around this recessed core.
				var diameter:=shape.radius*2.06
				var size:=Vector3(diameter,footing+.016,diameter*.83)
				b.add("oct",U*(model.position.y-footing*.5),size,"#363d48",U*(o.yaw+PI/8.))
			shape.height=Statues.HEIGHT[o.statue]+footing
			var hit:=CollisionShape3D.new()
			hit.shape=shape
			hit.position.y=shape.height*.5-footing+model.position.y
			body.add_child(hit)
			node.add_child(body)
		"master":
			# A non-blocking floor seal, with the staff and feet at the same height.
			if moon==null:
				b.add("oct", U*.012, Vector3(1.94,.024,1.94), BRASS)
				b.add("oct", U*.026, Vector3(1.84,.012,1.84), IRON)
			var master := WarriorMaster.new(biome)
			master.position = U*.032
			node.add_child(master)
		"shop":
			_sanctuary(b)
			var vendor := TravelingMerchant.new(biome)
			# The ember market rug is 0.029 m thick, centered 0.016 m above the site.
			if biome == "ember": vendor.position.y = .031
			node.add_child(vendor)
		"forge":
			_sanctuary(b)
			var trader = _part(node,"Stall")
			trader.root.position = -FACING*1.84
			_blacksmith(trader)
			trader.finish()
		"portal":
			node.rotation.y = -.7854
			if moon==null:b.add("oct",U*.16,Vector3(3.35,.31,3.35),IRON)
			var core = _part(node,"Core")
			core.root.position = U*1.78
			for i in 12:
				var theta = i*TAU/12
				var axis = U.rotated(Z,theta)
				if moon==null:b.box(U*1.78+axis*1.59,Vector3(.78,.35,.45),Castle.WALL[2],Z*theta)
				core.add("*box",axis*1.26,Vector3(.68,.11,.12),TEAL,Z*theta)
				core.add("*box",axis*.93,Vector3(.12,.12,.11),WHITE,Z*theta)
			core.finish()
		"spike":
			if not b.reuse("spikes_b"):
				b.add("oct",U*.025,Vector3(1.95,.05,1.95),IRON)
				b.add("oct",U*.037,Vector3(1.77,.05,1.77),"#594654")
				for j in range(-1,2):
					for i in range(-1,2):
						b.add("oct",U*.066+X*i*.5+Z*j*.5,Vector3(.36,.02,.36),"#201a2a")
						b.add("oct",U*.08+X*i*.5+Z*j*.5,Vector3(.12,.02,.12),"#cf844f")
			var thorns = _part(node,"Thorns")
			if not thorns.reuse("spikes_thorns"):
				for i in range(-1,2):
					for j in range(-1,2):
						thorns.add("cone",U*.36+X*i*.5+Z*j*.5,Vector3(.33,.76,.33),"#d5c6bb")
				thorns.finish()
			var warning = _part(node,"Warning")
			if not warning.reuse("spikes_warning"):
				warning.add("*oct",U*.115,Vector3(1.87,.035,1.87),"#ff453c")
				warning.finish()
		"wall":
			node.rotation.y = atan2(-o.normal.z,o.normal.x)
			if o.get("wide",false):
				for s in [-1,1]:
					Castle.pilaster(b,Z*s*3.65,3.8)
			b.solid(U*1.9,Vector3(.95,3.8,6.4))
			var upper = _part(node,"High")
			upper.box(U*2.25,Vector3(.82,3.02,6.38),IRON)
			for i in 5:
				var piece = b if i==0 else upper
				for j in 6:
					piece.box(U*(i*.75+.38)+Z*(j-2.5)*1.06,Vector3(.92,.719,1.03),Castle.WALL[(i+j)%5])
				for side in [-1,1]:
					piece.add("*box",U*(i*.71+.39)+X*.51*side+Z*(i%2)*.12,Vector3(.065,.79,.11),GOLD,X*(.41 if i%2 else -.41))
					if i==2:
						piece.add("*box",U*1.82+X*.51*side-Z*.49,Vector3(.07,.1,1.11),GOLD,X*.58)
			upper.finish()
			for k in 5:
				b.box(-X*(.69+k*.11)+U*.06+Z*(k-2)*.35,Vector3(.22,.11,.31),Castle.TRIM,U*k)
		"loot":
			var item = o.item
			var color = [WHITE,"#81d0ff","#dc8efa",GOLD][int(item.get("quality",0))]
			var has_model:=GearModels.MODELS.has(item.id)
			if item.kind=="trophy" or has_model or Icons.CAVE.has(item.id) or Icons.REGALIA.has(item.id) or Icons.EMBER.has(item.id):
				if not has_model:
					var icon:=Sprite3D.new()
					icon.texture=Icons.icon(item.id)
					icon.pixel_size=.032
					icon.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
					icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
					icon.position.y=.68
					node.add_child(icon)
				else:
					var mesh:=GearModels.attach(node,item.id)
					if item.get("white",false) and item.id=="phoenix_sword":
						mesh.material_override=GearModels.spine(true)
					mesh.scale=Vector3.ONE*.68
					mesh.rotation.z=-.47
					mesh.position.y=.50 if item.slot=="weapon" else .69
				if b.reuse(["gear_ring",color]): return
				b.add("*oct",U*.21,Vector3(.78,.06,.78),color)
				b.finish()
				return
			if b.reuse(["loot",item.kind,color,item.id=="hp"]): return
			if item.kind=="potion":
				b.add("oct",U*.39,Vector3(.52,.53,.52),RED if item.id=="hp" else "#61b5ff")
				b.box(U*.73,Vector3(.26,.22,.26),BRASS)
			elif item.kind=="book":
				b.box(U*.61,Vector3(.68,.79,.18),"#41558d",Z*.2)
				b.add("*box",U*.61-Z*.1,Vector3(.33,.33,.05),GOLD,Z*.985)
			else:
				b.box(U*.69,Vector3(.51,.51,.51),BRASS,Vector3(.51,0,.78))
				b.add("*box",U*1.13,Vector3.ONE*.17,color,Z*.785)
			b.add("*oct",U*.21,Vector3(.78,.06,.78),color)
	b.finish()

static func _sanctuary(b):
	for i in 32:
		var theta = i*TAU/32
		b.add("*box",Z.rotated(U,theta)*4.2+U*.019,Vector3(.76,.029,.055),TEAL,U*theta)
		if i%4==0:
			b.box(Z.rotated(U,theta)*3.98+U*.017,Vector3(.26,.023,.26),BRASS,U*(theta+.785))

static func _blacksmith(b):
	b.root.rotation.y = -.7854
	b.box(U*.89+Z*.37,Vector3(.88,1.26,.62),"#854132")
	b.box(U*1.67+Z*.31,Vector3(.74,.71,.76),"#cf905d")
	b.box(U*2+Z*.31,Vector3(.935,.21,.94),IRON)
	for i in [-1,1]:
		b.box(U*1.69+X*i*.15-Z*.073,Vector3(.075,.088,.055),IRON)
		b.box(U*1+X*i*.47+Z*.16,Vector3(.28,.54,.31),WOOD)
	b.box(U*1.33-Z*.104,Vector3(.61,.36,.24),WHITE)
	b.box(U*.57-Z*.61,Vector3(2.15,.94,.73),WOOD)
	b.box(U*1.05-Z*.61,Vector3(2.36,.12,.83),BRASS)
	b.box(U*1.29-Z*.64,Vector3(.54,.46,.45),IRON)
	b.box(U*1.46-Z*.64,Vector3(1.05,.26,.51),IRON)
	b.add("*box",U*1.61-Z*.64,Vector3(.64,.08,.21),"#ff9931")

# A low, continuous line with raised leaf pairs. The combat controller clips
# movement to this square, so there is no extra physics body to block aiming.
static func boundary(node:Node3D, half:float):
	var b:=Batch.new(node,false)
	if b.reuse(["shrine",half]): return
	for j in 4:
		var angle:=j*PI*.5
		var normal:=Z.rotated(U,angle)
		var tangent:=X.rotated(U,angle)
		var midpoint:=normal*half
		b.add("*box",midpoint+U*.079,Vector3(half*2.,.055,.104),"#ffe79b",U*angle)
		var marks:=roundi(half/1.74)
		for k in range(-marks,marks):
			var root:=midpoint+tangent*(k+.5)*half/marks
			for side in [-1.,1.]:
				var tip:Vector3=root+tangent*side*.097+U*.197
				b.add("*box",tip,Vector3(.088,.334,.082),"#98efb4",Vector3(0.,angle,-side*.76))
			b.add("*box",root+U*.33,Vector3(.072,.162,.072),"#fff3be",U*angle)
	b.finish()
