extends "res://scripts/combat/sweep_fx.gd"
## One shared, transient strip surface, one solid debris surface and one
## capped spark pool for the entire encounter, independent of mob count.
const Profile = preload("profiles.gd")
const Quality = preload("res://scripts/environment/quality.gd")
const Z = Vector3.BACK
var ink := preload("res://forest_skills/ink.gd").new()
var trail := ImmediateMesh.new()
var sheet: MeshInstance3D
var sections := 0
var clock := 0.
var hue: Color
var gold: Color
var glyph: String
var boss := false
var body := 1.
var stamps := 0
var source := 0

func setup(forest: bool):
	var material := ShaderMaterial.new()
	material.shader = preload("stroke.gdshader")
	material.set_shader_parameter("ash", preload("res://assets/warrior_fx/textures/turbulence.png"))
	material.set_shader_parameter("chip", preload("res://assets/warrior_fx/textures/fracture.png"))
	sparks.layers = 2 if forest else 1
	ink.stroke_layers = sparks.layers
	sheet = layer(trail, material, 5, sparks.layers)
	sheet.extra_cull_margin = 1.7
	add_child(ink)

func palette(key: int):
	if key == source: return
	source = key
	var row: Array = Profile.ROWS[key]
	hue = row[0]
	gold = row[1]
	glyph = row[2]
	boss = key in [115,223,324,422]
	body = 1.32 if boss else (1.12 if key in [111,112,113,114,121,122] or key%100>=16 else 1.)

func open_sheet(q: int):
	begin(q)
	sheet.material_override.set_shader_parameter("economy", q == 0)
	stamps = 0
	sections = 0
	trail.clear_surfaces()
	ink.quality = q
	ink.begin_frame()

func close_sheet():
	if sections: trail.surface_end()
	ink.finish_frame()
	finish()
	if not sections and not sparks.used and not ink.vertices: hide()

func flare(p: Vector3, v: Vector3, r: float, power: float):
	var angle: float = sparks.head(v)
	sparks.draw_sprite(2,p,angle,r*1.68,r*1.24,hue,power*.86)
	sparks.draw_sprite(1,p,angle,r,r*.67,gold,power)
	if quality:
		sparks.draw_sprite(1,p,angle+1.14,r*.56,r*.3,hue,power*.83)

func _vertex(p: Vector3, axis: Vector3, u: float, w: float, edge: float):
	trail.surface_set_normal(axis)
	trail.surface_set_uv(Vector2(u,edge))
	trail.surface_set_uv2(Vector2(clock,w))
	trail.surface_add_vertex(p)

func ribbon(points: PackedVector3Array, width: float, tint: Color, power: float, taper := .76):
	var n := points.size()-1
	if n < 1 or power < .018 or width < .008 or sections >= 300 + 315*quality: return
	if not sections: trail.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	trail.surface_set_color(Color(tint,minf(1.,power)))
	var p := points[0]
	var axis := p.direction_to(points[1])
	var w := width*(1.-taper)
	var u := 0.
	for j in range(1,n+1):
		var q := points[j]
		var next := p.direction_to(points[mini(n,j+1)])
		var f := float(j)/n
		var h := width*lerpf(1.,sqrt(maxf(0.,sin(PI*f))),taper)
		_vertex(p,axis,u,w,0.)
		_vertex(p,axis,u,w,1.)
		_vertex(q,next,f,h,0.)
		_vertex(q,next,f,h,0.)
		_vertex(p,axis,u,w,1.)
		_vertex(q,next,f,h,1.)
		p = q
		w = h
		axis = next
		u = f
	sections += n

# Signature silhouettes. A rotating local frame keeps tiny symbols readable
# from the isometric camera, while the flight path and scattering are in 3D.
func stamp(p: Vector3, v: Vector3, size: float, roll: float, k: float):
	if k<.055 or stamps>=24+quality*27: return
	stamps+=1
	var axis: Vector3 = v.slide(sparks.camera_basis.z).normalized()
	if axis.is_zero_approx(): axis = sparks.camera_basis.y
	var a: Vector3 = axis.rotated(sparks.camera_basis.z,roll)*size
	var b: Vector3 = sparks.camera_basis.z.cross(a)
	var c := Color(hue,k)
	var g := Color(gold,k)
	var pale := Color(gold.lightened(.62),k)
	var dark := Color(hue.darkened(.59),k)
	match glyph:
		"moss","lily","iris","dream","heart","seed","flame":
			if glyph=="heart":
				for side: float in [-1.,1.]:
					ink.leaf(p+b*side*.27,(a+b*side*.46).normalized(),size*1.46,c)
			elif glyph=="iris":
				ink.leaf(p,b.normalized(),size*1.9,g)
				ink.shard(p-a*.67,p+a*.67,size*.31,dark)
			elif glyph in ["flame","seed"]:
				ink.tri(p-a*.5-b*.45,p-a*.5+b*.45,p+a*1.4+b*.33,c)
				ink.leaf(p,a.normalized(),size,g)
			else:
				ink.leaf(p,a.normalized(),size*1.67,c)
				ink.taper(p-a*.77,p+a*.54,size*.19,.01,g)
				if glyph=="lily": ink.line(p+a*.33,p+a+b*.35,.017,g)
		"bubble","spore","coin","lamp","tear","porcelain":
			if glyph=="tear":
				ink.shard(p-a*.95,p+a*.9,size*.5,c)
				ink.line(p-a*.42,p+a*.32,.023,pale)
			elif glyph=="porcelain":
				ink.tri(p-b*.91,p+a+b*.4,p-a*.75,g)
				ink.line(p-a*.13-b*.65,p+a*.19+b*.12,.028,c)
			else:
				ink.orb(p,size*.53,c)
				if glyph in ["spore","lamp"]:ink.taper(p-a*1.24,p,size*.04,size*.27,g)
				if glyph=="coin":ink.quad(p-a*.26,p+b*.26,p+a*.26,p-b*.26,g)
				ink.line(p+b*.29,p+a*.31+b*.16,size*.18,pale)
		"chain","knot","gear","shackle","hoop","eye","seal","shield","mask","censer","yin":
			var w := .74 if glyph in ["eye","seal","shield","hoop","gear","mask","yin"] else .49
			if glyph in ["seal","mask","shield"]:ink.quad(p-a,p-b*w,p+a,p+b*w,dark)
			for side: float in [-1.,1.]:
				ink.line(p+a,p+b*side*w,size*.19,g)
				ink.line(p+b*side*w,p-a,size*.23,c)
			if glyph in ["eye","gear","censer","mask","yin"]:
				ink.orb(p,size*.31,g if glyph!="yin" else dark)
			if glyph in ["chain","shackle","shield","seal"]:ink.line(p-a*1.28,p-a*.56,size*.18,pale)
		"strip","paper","tassel","sleeve","bow","brush","stitch","rail","plate":
			var width := .13 if glyph in ["stitch","tassel","rail"] else .39
			var skew := b*(.46 if glyph in ["sleeve","brush","bow"] else .1)
			ink.quad(p-a-b*width,p-a+b*width,p+a+skew+b*width,p+a+skew-b*width,c if glyph!="paper" else g)
			ink.tri(p+a+skew-b*width,p+a+skew+b*width,p+a*.19,g if glyph!="paper" else c)
			if glyph in ["stitch","tassel","brush"]:ink.taper(p-a,p-a*1.6+b*.41,size*.19,.008,g)
		"quill","feather","wing","fin","vane","scale","rib":
			ink.tri(p-a-b*.14,p+a,p-a*.12+b*.56,c)
			ink.tri(p-a*.72,p+a,p+a*.22-b*.43,g)
			ink.taper(p-a*1.2,p+a,size*.13,.005,pale)
			if glyph in ["feather","quill","wing"]:
				for j in 3:
					var r: Vector3 = p-a*(.6-.34*j)
					ink.tri(r,r+a*.4,r-a*.17+b*(.34+.11*j),g if j==1 else c)
		"antler","thorn","spark","spine","web","trident","barb","claw","paw":
			var tip := p+a+b*.24
			ink.taper(p-a,p,size*.19,size*.26,c)
			ink.taper(p,tip,size*.23,.01,g)
			for side: float in [-1.,1.]:
				var base := p-a*(.33+side*.14)
				var end := p+b*.48*side+a*(.9 if glyph in ["claw","trident","paw"] else .31)
				ink.taper(base,end,size*.17,.008,g)
				if glyph in ["antler","spark","web"]:ink.taper(end,end+a*.58,size*.1,.006,pale)
		"ore","rock","prism","crystal","slag","anvil","fist","hoof","auger":
			var w := .29 if glyph in ["crystal","prism","auger"] else .56
			ink.shard(p-a*.74,p+a,size*w,c)
			ink.tri(p-b*w,p+a,p+a*.11,g)
			if glyph in ["crystal","prism","slag"]:ink.taper(p-b*w,p+a,size*.15,.01,pale)
		"scythe","sickle","tusk","shear","sabre","pincer","tooth","fangs","axe","pick","oar":
			ink.tri(p-a*.84-b*.43,p-a*.8+b*.34,p+a+b*.42,c)
			ink.tri(p-a*.84-b*.43,p+a+b*.42,p-b*.48,g)
			if glyph in ["axe","pick","oar"]:ink.line(p-b,p+b*.78,size*.2,pale)
		"crown","bell":
			ink.tri(p-a*.38-b*.68,p-a*.38+b*.68,p+a*.73,c)
			for j in range(-1,2):ink.taper(p-a*.43,p+b*j*.74+a*(1.-abs(j)*.49),size*.26,.016,g)
			ink.orb(p-a*.62,size*.19,pale)
		_:
			# Needles and blades
			ink.shard(p-a,p+a*1.36,size*.175,g)
			ink.line(p-a*.54+b*.36,p-a*.54-b*.36,size*.17,c)
