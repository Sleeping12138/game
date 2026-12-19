extends RefCounted
## Modular masonry builders. Render geometry and smooth collision are independent.
const Batch = preload("res://scripts/world/masonry.gd")
const SLATE = ["#5c6075", "#696c80", "#67677d", "#6c6e7f", "#62637b", "#606176"]
const WALL = ["#454461","#4f516a","#585974","#51526a","#4d4f69"]
const DARK = "#323148"
const MORTAR = "#3b3c52"
const TRIM = "#a4a0a0"
const BRASS = "#cf9554"
const GOLD = "#f6cb7c"
const RED = "#9b3855"
const MOSS = "#44746a"
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const F = Vector3.BACK

static func floor_tile(b: Batch, rng: RandomNumberGenerator, span: int, draw := true):
	var length = span * 1.5
	b.solid(-UP * 1.75, Vector3(length,3.5,length))
	if draw:
		b.box(-UP * 2.32, Vector3(length-.23,4.42,length-.23), DARK)
		b.box(-UP * 1.41, Vector3(length+.04,.29,length+.04), MORTAR)
		b.box(-UP * 1.65, Vector3(length+.27,.19,length+.27), WALL[1])
		b.box(-UP * 3.81, Vector3(length-.36,2.1,length-.36), "#24243a")
		b.box(-UP * 5.52, Vector3(length-.5,1.74,length-.5), "#17192e")
		b.box(-UP * .69, Vector3(length+.02,.28,length+.02), MORTAR)
	for i in span:
		for j in span:
			# Wall height and pillar placement consume this same stream. Always draw the
			# same random values, even during collision-only preparation in the fog.
			var tone = SLATE[rng.randi_range(0,SLATE.size()-1)]
			var chipped := rng.randf() < .25
			var p := Vector3.ZERO
			if draw:
				p = Vector3(i*1.5+.75-length*.5,0,j*1.5+.75-length*.5)
				b.box(p - UP*.205, Vector3(1.463,.41,1.463), tone)
				if chipped:
					b.box(p+Vector3(.57,.003,-.56), Vector3(.12,.01,.13), MORTAR, UP*.2)
					b.box(p+Vector3(.4,.003,-.47), Vector3(.07,.01,.08), MORTAR)
			if i != 0 and j != 0 and i != span-1 and j != span-1: continue
			if draw:
				b.box(p-UP*.45, Vector3(1.49,.16,1.49), MORTAR)
				b.box(p-UP*1.02, Vector3(1.48,.38,1.48), WALL[(i+j)%5])
				if i%3==1 or j%3==1:
					b.box(p-UP*2.7, Vector3(1.41,1.99,1.41), WALL[(i+j)%5])
					b.box(p-UP*4.28, Vector3(1.31,1.14,1.31), "#292940")
			if rng.randf() < .35:
				if draw: b.box(p+UP*.015, Vector3(.61,.02,.4), MOSS, UP*.15)
				for k in 5:
					var x := rng.randf_range(-.26,.26)
					var z := rng.randf_range(-.17,.17)
					var h := rng.randf_range(.12,.44)
					var lean := rng.randf_range(-.4,.4)
					if draw: b.box(p+Vector3(x,.06,z), Vector3(.1,h,.08), "#65a27b" if k%2 else MOSS, F*lean)

static func seal(b, center: Vector3, radius: float, tint = BRASS):
	for i in 8:
		var angle = i*PI*.25
		var d = F.rotated(UP,angle)
		b.box(center+d*radius+UP*.014, Vector3(radius*.81,.015,.09), tint, UP*angle)
		if i%2 == 0:
			b.box(center+d*radius*.82+UP*.014,Vector3(.21,.02,.21),tint,UP*.7854)
	b.box(center+UP*.014,Vector3(radius*.61,.018,radius*.61),tint,UP*.7854)

static func pilaster(b: Batch, center: Vector3, height: float, draw := true):
	if draw:
		b.box(center+UP*.14, Vector3(1.23,.28,1.23), MORTAR)
		b.box(center+UP*.33, Vector3(1.1,.12,1.1), TRIM)
		b.box(center+UP*(height*.5), Vector3(.87,height,.87), WALL[2])
		b.box(center+UP*(height-.21), Vector3(1.02,.17,1.02), MORTAR)
		b.box(center+UP*height, Vector3(1.15,.28,1.15), TRIM)
		b.box(center+UP*(height*.51), Vector3(.94,.12,.94), MORTAR)
	b.solid(center+UP*(height*.5), Vector3(1.02,height+.23,1.02))

static func trial(root):
	var b = Batch.new(root)
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	floor_tile(b,rng,12)
	seal(b,Vector3.ZERO,2)
	for x in [-8,8]:
		for z in [-8,0,8]:
			pilaster(b,Vector3(x,0,z),3.2)
	for i in 3:
		var p = Vector3(-4+i*2,.4,4)
		b.box(p,Vector3(1.96,.8,2),TRIM)
	b.solid(Vector3(-2,.4,4),Vector3(6,.8,2))
	b.finish()

enum Build { FULL, COLLISION, VISUAL }

static func build(parent: Node3D, t: Dictionary, mode := Build.FULL, stage := false) -> Callable:
	var b = Batch.new(parent,mode != Build.VISUAL)
	if t.has("axis"):
		_road(b,t,mode != Build.COLLISION)
	elif t.kind == "platform":
		b.solid(-UP*.3,Vector3(3.2,.6,3.2))
		if mode == Build.COLLISION or b.reuse("platform"): return Callable()
		b.box(-UP*.31,Vector3(3.2,.59,3.2),MORTAR)
		b.box(-UP*.8,Vector3(2.4,.74,2.4),WALL[2])
		b.box(-UP*1.23,Vector3(1.6,.7,1.6),DARK)
		for i in [-1,1]:
			for j in [-1,1]:
				b.box(Vector3(.8*i,-.09,.8*j),Vector3(1.55,.18,1.55),TRIM)
		seal(b,Vector3.ZERO,1.1,"#50c3bf")
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = t.seed
		floor_tile(b,rng,roundi(t.size.x/1.5),mode != Build.COLLISION)
		if stage and mode == Build.VISUAL:
			# Preserve the same RNG and batch between ticks. The combined floor
			# and walls still submit as a single box MultiMesh.
			return func():
				_room(parent,b,t,rng,true)
				b.finish()
		_room(parent,b,t,rng,mode != Build.COLLISION)
	b.finish()
	return Callable()

static func _road(b: Batch,t: Dictionary,draw: bool):
	var side = t.axis
	var v = Vector3(side.x,0,side.y)
	var theta = atan2(-v.z,v.x)
	var n = Vector3(-v.z,0,v.x)
	var length = t.size.x if side.x else t.size.y
	var grade = t.grade.dot(Vector2(side))
	var angle = atan(grade)
	var rot = Vector3(0,theta,angle)
	var true_length = length/cos(angle)
	var half = .28
	var depth = Basis.from_euler(rot)*(-UP*half)
	b.solid(depth,Vector3(true_length,2*half,6),rot)
	if not draw or b.reuse(["road",t.kind,side,length,grade]): return
	b.box(depth-UP*.11,Vector3(true_length,2*half,6),DARK,rot)
	var count = 12 if t.kind=="stairs" else 6
	var step = length/count
	for i in count:
		var x = (i+.5)*step-length*.5
		var p = x*(v+UP*grade)
		for k in 4:
			var top = p+n*(k-1.5)*1.5
			if t.kind=="stairs":
				b.box(top-UP*.12,Vector3(step-.014,.26,1.475),SLATE[(i+k)%6],UP*theta)
			else:
				b.box(top+depth+UP*.18,Vector3(step/cos(angle)-.024,.2,1.475),SLATE[(i+k)%6],rot)
		for k in [-1,1]:
			var rim = p+n*k*2.87
			if t.kind=="stairs":
				b.box(rim+UP*.02,Vector3(step-.01,.18,.23),TRIM,UP*theta)
			else:
				b.box(rim,Vector3(step/cos(angle)-.01,.16,.24),TRIM,rot)
	for sign_side in [-1,1]:
		for end in [-1,1]:
			var x = end*(length*.5-.42)
			var p = x*(v+UP*grade)+n*sign_side*2.75
			b.box(p+UP*.25,Vector3(.32,.55,.32),WALL[2])
			b.box(p+UP*.54,Vector3(.39,.14,.39),BRASS)
		b.box(n*sign_side*2.9+depth-UP*.45,Vector3(true_length,.16,.27),WALL[1],rot)

static func _room(parent: Node3D, b: Batch, t: Dictionary, rng: RandomNumberGenerator, draw: bool):
	var half = t.size.x*.5
	if t.kind == "boss" and draw:
		seal(b,Vector3.ZERO,4.65,"#be6c59")
		seal(b,Vector3.ZERO,3.7,"#aa4b51")
	elif t.kind == "entry" and draw:
		seal(b,Vector3.ZERO,2.24)
		seal(b,Vector3.ZERO,1.72,TRIM)
		for i in 8:
			var a=i*PI*.25
			var v=F.rotated(UP,a)
			b.box(v*2.22+UP*.032,Vector3(.35,.024,.35),DARK,UP*(a+.7854))
			b.box(v*2.22+UP*.049,Vector3(.2,.016,.2),GOLD,UP*(a+.7854))
			b.box(v*1.95+UP*.035,Vector3(.069,.014,.45),BRASS,UP*a)
		b.box(UP*.035,Vector3(1.14,.022,1.14),DARK,UP*.7854)
		b.box(UP*.053,Vector3(.78,.019,.78),BRASS,UP*.7854)
	elif draw and t.kind in ["reward","altar","hidden"]:
		seal(b,Vector3.ZERO,3.55)
	elif t.kind=="hall":
		var motif := rng.randi_range(0,3)
		match motif if draw else -1:
			0: seal(b,Vector3.ZERO,3.2,WALL[0])
			1:
				b.box(UP*.015,Vector3(3.65,.02,11.0),"#76384d")
				for j in [-1,1]:
					b.box(UP*.026+X*1.68*j,Vector3(.07,.015,10.8),BRASS)
				seal(b,UP*.022+Z*3.6,1.14)
	var occluders: Array = parent.get_meta("occluders",[])
	var next_part := 0
	for i in 4:
		var d = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][i]
		var v = Vector3(d.x,0,d.y)
		var n = Vector3(-d.y,0,d.x)
		var start = v*(half-.38)
		var front = v.x>0 or v.z<0
		var arch = t.exits.has(d)
		var length = roundi(t.size.x/1.5)
		var theta = atan2(-v.z,v.x)
		var high = t.kind=="boss" or not front
		if high and draw:
			for side in [-1,1]:
				var p = start+n*side*(half-2.05)-v*.58
				for j in 4:
					b.box(p-v*.18*j+n*sin(j*7)*.36+UP*(.11-.017*j),Vector3(.45,.27,.32)*(.92-.11*j),WALL[(j+i)%5],UP*(theta+j*1.64))
				for j in 3:
					var h = 1.03+.64*j+sin(i*5+j)*.41
					b.box(p+v*.127+n*j*.17+UP*h*.5,Vector3(.09,h,.15),MOSS,UP*theta)
					for k in 3:
						b.box(p+v*.09+n*(j*.17+cos(k*3)*.13)+UP*(h*.64+.18*k),Vector3(.11,.16,.21),"#79a76e",Vector3(.57*k,theta,.09))
		var base_height = 4 if high else 1
		for j in length:
			var u = (j+.5)*1.5-half
			if arch and absf(u)<3.0: continue
			if absf(u)>half-1.5: continue
			if not arch and t.kind=="hall" and j==2: continue
			var rows = base_height+rng.randi_range(-1,1)
			var p = start+n*u
			# Low parapets in front keep the silhouette legible; tall pieces hide
			# individually when the camera ray overlaps the player.
			if rows<=0: continue
			var a = b
			var origin = p
			if front and rows>=3:
				var tower := _part(parent,occluders,next_part,p+UP*rows*.30,3.5)
				next_part += 1
				a = Batch.new(tower,b.with_collision)
				origin = -UP*rows*.30
			for k in rows:
				var tint = WALL[rng.randi_range(0,4)]
				if k%2 == 0:
					if draw: a.box(origin+UP*(.595*k+.28),Vector3(.81,.57,1.47),tint,UP*theta)
				else:
					var other = WALL[rng.randi_range(0,4)]
					if draw:
						var brick = origin+UP*(.595*k+.28)
						a.box(brick-n*.376,Vector3(.81,.57,.725),tint,UP*theta)
						a.box(brick+n*.376,Vector3(.81,.57,.725),other,UP*theta)
			if draw: a.box(origin+UP*(rows*.595+.045),Vector3(.94,.15,1.45),SLATE[1],UP*theta)
			a.solid(origin+UP*(rows*.3),Vector3(.82,rows*.6+.2,1.5),UP*theta)
			if a!=b: a.finish()
		var corner = start+n*(half-.49)-v*.11
		var h = rng.randf_range(2.0,4.7) if high else 1.45
		var pillar := _part(parent,occluders,next_part,corner+UP*h*.5,h*.81)
		next_part += 1
		var pillar_batch = Batch.new(pillar,b.with_collision)
		pilaster(pillar_batch,-UP*h*.5,h,draw)
		pillar_batch.finish()
		if not draw: continue
		if arch:
			# Paired guiding stripes and a copper threshold.
			for s in [-1,1]:
				b.box(v*(half-1.92)+n*1.39*s+UP*.015,Vector3(3.78,.02,.09),BRASS,UP*theta)
				b.box(v*(half-1.92)+n*1.54*s+UP*.015,Vector3(3.78,.02,.06),DARK,UP*theta)
			b.box(start+UP*.023,Vector3(.14,.02,3.22),BRASS,UP*theta)
			if high:
				for s in [-1,1]:
					if t.kind=="entry":
						var post = start+n*s*3.41
						b.box(post+UP*1.85,Vector3(.84,3.66,.77),WALL[1],UP*theta)
						b.box(post+UP*3.54,Vector3(1.02,.23,.99),BRASS,UP*theta)
						b.box(post+UP*3.81,Vector3(1.21,.33,1.14),SLATE[2],UP*theta)
						b.box(post+UP*2.17-v*.53,Vector3(.09,1.88,.65),RED,UP*theta)
						b.box(post+UP*2.91-v*.61,Vector3(.08,.32,.32),GOLD,Vector3(.7854,theta,0))
						b.box(post+UP*3.03-n*.61*s,Vector3(.67,.55,.56),WALL[3],UP*theta)
						b.box(post+UP*3.48-n*.84*s,Vector3(.92,.52,1.03),WALL[3],UP*theta)
					brazier(parent,b,start-v*.92+n*s*3.71, t.kind=="boss")
		elif high:
			var p = start-v*.48
			b.box(p+UP*1.29,Vector3(.08,1.9,1.10),RED,UP*theta)
			b.box(p+UP*2.23,Vector3(.12,.13,1.47),BRASS,UP*theta)
			b.box(p-v*.055+UP*1.36,Vector3(.06,.62,.62),BRASS,Vector3(.785,theta,0))
			brazier(parent,b,p-v*.53+n*1.9,t.kind=="boss")
	parent.set_meta("occluders",occluders)

# Reuse the exact same occluder/collider nodes when their visual pass runs.
static func _part(parent: Node3D, parts: Array, index: int, pos: Vector3, radius2: float) -> Node3D:
	if index < parts.size(): return parts[index]
	var node := Node3D.new()
	node.position = pos
	node.set_meta("radius2",radius2)
	parent.add_child(node)
	parts.append(node)
	return node

static func brazier(parent, b, p: Vector3, hostile: bool):
	b.box(p+UP*.37,Vector3(.38,.74,.38),WALL[1])
	b.box(p+UP*.15,Vector3(.53,.25,.53),DARK)
	b.add("oct",p+UP*.8,Vector3(.71,.21,.71),BRASS)
	b.add("oct",p+UP*.95,Vector3(.83,.13,.83),MORTAR)
	b.add("*cone",p+UP*1.39,Vector3(.57,.89,.57),"#ff583b" if hostile else "#ff913d",F*.165)
	b.add("*cone",p+UP*1.32+Vector3(.13,0,-.09),Vector3(.38,.67,.38),"#ffefa6",F*-.11)
	b.add("*box",p+UP*1.99,Vector3.ONE*.09,"#ffbd5c",UP*.5)
	b.add("*box",p+UP*2.17+X*.19,Vector3.ONE*.05,"#ffcaaa")
	var light = OmniLight3D.new()
	light.omni_range = 5.1
	light.light_energy = 2.7
	light.light_color = Color("#ff5641" if hostile else "#ffb063")
	light.position = p+UP*1.53
	light.shadow_enabled = false
	parent.add_child(light)
	var sparks = Node3D.new()
	light.add_child(sparks)
	var embers = Batch.new(sparks)
	if not embers.reuse("embers"):
		embers.add("*box",UP*.55+X*.16,Vector3.ONE*.11,"#ffac46")
		embers.add("*box",UP*.23-X*.25,Vector3.ONE*.08,"#ffe8b8")
		embers.add("*box",UP*.87-X*.19,Vector3.ONE*.06,"#ffde84")
		embers.finish()
	var lamps = parent.get_meta("flames",[])
	lamps.append(light)
	parent.set_meta("flames",lamps)
