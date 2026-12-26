extends RefCounted
## Never calls the plan generator. Works on the completed layout and world-space
## visual anchors only. All meshes use one atlas, all LODs share one collision set.
const BANKS=[preload("res://assets/environment/ember/v004/lod0_mesh.glb"),preload("res://assets/environment/ember/v004/lod1_mesh.glb"),preload("res://assets/environment/ember/v004/lod2_mesh.glb"),preload("res://assets/environment/ember/v004/lod3_mesh.glb")]
const Kit=preload("res://scripts/world/ember/kit.gd")
const Plan=preload("res://scripts/world/ember/plan.gd")
const U=Vector3.UP
const R=Kit.R
const SECTOR=12.
var layers:=[]
var zones:={}
var lists:={}
var buckets:={}
var sent:={}
var levels:={}
var mat:=ShaderMaterial.new()
var root:=Node3D.new()
var previous=Vector3.INF
var tier:=2
var force:=-1
var count:=0
var visible_count:=0
var switches:=0
var counts:={}
var occupied:={}
var mobile:=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var last_view_size:=Vector2.ZERO
var lens:Camera3D
var last_lens:=Transform3D.IDENTITY
var last_fov:=-1.
var frame_culled:=0
var surface
func _init(owner):
	root.name="OuterFoundry"
	owner.add_child(root)
	for src in BANKS:
		var lib:={}
		var parent=src.instantiate()
		for item in parent.find_children("*","MeshInstance3D",true,false):
			lib[str(item.name)]=item.mesh
		assert(lib.size()==29)
		layers.append(lib)
		parent.free()
	mat.shader=preload("res://scripts/world/ember/cast_metal.gdshader")
	mat.set_shader_parameter("pigment",preload("res://assets/environment/ember/v004/albedo.png"))
	mat.set_shader_parameter("pore",preload("res://assets/environment/ember/v004/normal.png"))
	mat.set_shader_parameter("orm",preload("res://assets/environment/ember/v004/orm.png"))
	mat.set_shader_parameter("ember",preload("res://assets/environment/ember/v004/fire.png"))
	for name in layers[0]:
		for lod in 4:
			var key=name+str(lod)
			var mesh=layers[lod][name]
			var pack=MultiMesh.new()
			pack.transform_format=MultiMesh.TRANSFORM_3D
			pack.use_custom_data=true
			pack.mesh=mesh
			var node=MultiMeshInstance3D.new()
			node.multimesh=pack
			node.material_override=mat
			node.name=key
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible=false
			root.add_child(node)
			buckets[key]=node
			lists[key]=[]
			sent[key]=[]
func cell(p:Vector3):
	return Vector2i(floori(p.x/SECTOR),floori(p.z/SECTOR))
func put(name:String,pose:Transform3D,rate:=0.,tall:=false,tint:=.86,backdrop:=false):
	var id=cell(pose.origin)
	if not zones.has(id):zones[id]=[]
	var weight:float={"Scarp":.43,"Sulphur":.38,"Kilnhouse":.44,"Stele":.73,"Arcade":.72,"Tie":.28,"Slag":.25,"Column0":.63,"Column1":.63,"Duct":.42,"Link":.54,"Anchor":.86,"Deck":.51,"Lamp":.62,"Curtain":.87,"Pier":.81,"Wheel10":.81,"Wheel12":.81,"Spire":1.16,"Wings":1.45,"Circlet":1.3,"Warden":1.53,"Hearth":1.27}.get(name,1.)
	var bounds:AABB=layers[0][name].get_aabb()
	var radius:float
	var scale=pose.basis.get_scale().abs()
	radius=(bounds.get_center().length()+bounds.size.length()*.5)*scale[scale.max_axis_index()]
	var finish:=.23 if name in ["Link","Anchor"] else (.52 if name=="Stele" else 1.)
	zones[id].append([name,pose,Color(.5+rate/6. if rate!=0. else 0.,tint,1. if tall else (.45 if backdrop else 0.),finish),weight,count,radius])
	count+=1
	counts[name]=counts.get(name,0)+1
func add(name:String,p:Vector3,mult:=1.,rot:=Basis.IDENTITY,tall:=false,shade:=.92):
	put(name,Transform3D(rot.scaled_local(Vector3.ONE*mult),p),0.,tall,shade)
func level(score:float,prev:int):
	var boundaries:=[5.8,11.8,19.]
	var index:=prev if prev>=0 else 0
	while index<3 and score>boundaries[index]*(1.09 if prev>=0 else 1.):index+=1
	while index>0 and score<boundaries[index-1]*.91:index-=1
	return index
func refresh(hero:Vector3):
	var center:Vector2i=cell(hero)
	var planes:Array=[]
	frame_culled=0
	if root.is_inside_tree():
		lens=root.get_viewport().get_camera_3d()
		last_view_size=root.get_viewport().get_visible_rect().size
	if is_instance_valid(lens) and lens.is_inside_tree() and force<0:
		last_lens=lens.global_transform
		last_fov=lens.fov
		planes=lens.get_frustum()
		# During room loads the old camera may still point to a distant hub.
		# Wait for the follow pass before rejecting anything.
		for pl in planes:
			if pl.distance_to(hero)>0.:
				planes=[]
				break
	var limit:=30. if not mobile else 25.
	var quality:float=[1.82,1.32,1.][tier]
	if mobile:quality*=1.21
	visible_count=0
	for items in lists.values():items.clear()
	for x in range(center.x-3,center.x+4):
		for z in range(center.y-3,center.y+4):
			for a in zones.get(Vector2i(x,z),[]):
				var offset:Vector3=a[1].origin-hero
				var dist:=Vector2(offset.x,offset.z).length()
				if dist>limit:continue
				# A circumscribed sphere covers all LOD silhouettes and full wheel rotation.
				# Reserve an additional 3.5 m for camera follow, a jump and the next cell step.
				if dist>8. and not planes.is_empty():
					var behind:=false
					for side in range(2,6):
						if planes[side].distance_to(a[1].origin)>a[5]+3.5:
							behind=true
							break
					if behind:
						frame_culled+=1
						continue
				if a[0]=="Slag" and dist>(10. if mobile or tier==0 else 14.):continue
				if a[0]=="Sulphur" and dist>16.:continue
				if a[0]=="Scarp" and dist>(16. if mobile else 22.):continue
				var old:int=levels.get(a[4],-1)
				var lod:int=force if force>=0 else level((dist+.5)*quality/a[3],old)
				if force<0 and a[0]=="Slag":lod=maxi(lod,2)
				if force<0 and a[0] in ["Duct","Tie","Scarp","Link"]:lod=maxi(lod,1)
				if force<0 and a[0]=="Kilnhouse":lod=maxi(lod,2)
				if force<0 and (mobile or tier==0):lod=maxi(lod,1)
				if old!=lod and old>=0:switches+=1
				levels[a[4]]=lod
				lists[a[0]+str(lod)].append(a)
				visible_count+=1
	for key in lists:
		var group:Array=lists[key]
		var node:MultiMeshInstance3D=buckets[key]
		node.visible=not group.is_empty()
		if group.is_empty():continue
		# Entries are immutable for this floor. Re-upload only slots that
		# changed owner, including after a forced LOD or a buffer resize.
		var ids:Array=sent[key]
		var mm=node.multimesh
		if mm.instance_count<group.size():
			mm.instance_count=ceili(group.size()*1.35)
			ids.clear()
		ids.resize(group.size())
		mm.visible_instance_count=group.size()
		for i in group.size():
			if ids[i]==group[i][4]:continue
			ids[i]=group[i][4]
			mm.set_instance_transform(i,group[i][1])
			mm.set_instance_custom_data(i,group[i][2])
	previous=hero
func quality(value):
	tier=clampi(value,0,2)
	previous=Vector3.INF
	mat.set_shader_parameter("grade",tier)
	if surface and tier==0:surface.clouds.visible=false
func tick(time,hero,city):
	mat.set_shader_parameter("clock",time)
	mat.set_shader_parameter("hero",hero)
	mat.set_shader_parameter("seal",city.focus)
	mat.set_shader_parameter("stage",city.furnace)
	if surface:surface.advance(time,hero,city.focus,tier)
	var changed:=previous.distance_squared_to(hero)>.34
	if not changed and force<0 and root.is_inside_tree():
		var viewport=root.get_viewport()
		changed=viewport.get_camera_3d()!=lens or viewport.get_visible_rect().size!=last_view_size
	if not changed and is_instance_valid(lens) and force<0:
		changed=absf(lens.fov-last_fov)>1. or last_lens.origin.distance_squared_to(lens.global_position)>2.25 or last_lens.basis.z.dot(lens.global_basis.z)<.9996
	if changed:refresh(hero)

# Use the generator's final masonry samples. No extra random calls or collision.
var ledges:={}
var haze:=[]
var skyline:={}
func ix(at:Vector3):
	return Vector2i(floori(at.x),floori(at.z))
func populate(layout,city,cinders):
	for t in layout.tiles:
		for a in t.decor:
			if a.kind=="obelisk":continue
			var shape:String="Chalice" if a.kind=="brazier" else ("Column"+str(a.seed&1) if a.kind=="basalt" else "Slag")
			add(shape,a.pos,a.scale,Basis(U,a.yaw))
			if shape=="Chalice":haze.append([a.pos+U*a.scale*2.29,.83*a.scale,1])
		for z in 8:
			for x in 8:
				var j=(z+1)*10+x+1
				var p:Vector3=t.pos+Vector3(x-3.5,t.ground[j],z-3.5)
				var grid=ix(p)
				if t.rock[j]>0 and p.y>=5.95:
					ledges[grid]=p.y
				elif t.depth[j]>0:
					if (grid.x*157+grid.y*37)%7==0 or (p.length()<14. and (grid.x+grid.y)%3==0):
						haze.append([Vector3(p.x,Plan.MAGMA+.17,p.z),1.61,0])
				elif p.length()<15. and p.x<=-7. and absf(p.z)<3. and grid.x>=-13 and absf(p.z)>2.:
					put("Deck",Transform3D(Basis(U,PI*.5).scaled_local(Vector3(.65,.86,1.03)),p-U*.004))
					if grid.x in [-13,-8]:
						add("Lamp",p+U*.052,.64)
						haze.append([p+U*.46,.67,1])
				elif t.trail[j]==255 and (grid.x+grid.y)%4==0 and p.distance_to(layout.boss)>10. and p.length()>15.:
					add("Deck",p-U*.006)
	# Break up the lower courses of the escarpments. All roots are in
	# solid cells. Avoid the authored entrance and the boss clearance.
	for g in ledges:
		if (g.x*23+g.y*43)%7!=0:continue
		var origin:=Vector3(g.x+.5,.18,g.y+.5)
		if origin.length()<17. or origin.distance_to(layout.boss)<15.:continue
		var exposed=false
		for off in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			if not ledges.has(g+off):exposed=true;break
		if not exposed:continue
		var h=1.61+.42*sin(g.y*1.73)
		put("Column"+str(absi(g.x+g.y)%2),Transform3D(Basis(U,g.x*.361).scaled_local(Vector3(1.42,h*1.69,1.48)),origin),0.,true)
	entrance(city.iron)
	preload("masonry_pass.gd").mount(self,layout,city)
	for id in city.hubs:
		var tr:=Transform3D(Kit.axes(),city.pos(id))
		landmark(id,tr)
		horizon(id,tr,layout.boss)
	for flame in city.fires:haze.append([flame[0]+U*.33,flame[1]*.88,1])
	for stack in city.steam:haze.append([stack[0],stack[1],2])
	surface=preload("res://scripts/world/ember/heat_haze.gd").new(root,haze,cinders,mobile)
	refresh(layout.spawn)
	haze.clear()
	ledges.clear()
	occupied.clear()

func entrance(alloy):
	var trim=Kit.new()
	trim.start(root,Vector3.ZERO,alloy,false)
	for s in [-1.,1.]:
		for i in 6:
			var q:=Vector3(-7.5-i,.26*(i+1),s*2.5)
			trim.box(q-U*.12,.99,.27,1.04,Kit.EDGE)
			trim.box(q+Vector3(.48,-.06,0),.056,.12,1.036,Kit.LIP,.56)
			trim.box(q+Vector3(0,.031,s*.43),1.0,.092,.12,Kit.PLATE,.38)
			trim.box(q+Vector3(0,.007,-s*.458),1.,.078,.084,Kit.B,.48)
		for j in 6:
			var q:=Vector3(-7.015-j,.26*j+.202,0)
			trim.box(q,.076,.082,3.96,Kit.SLATE,.33)
			for z in [-1.72,-.65,.65,1.72]:
				trim.box(q+Vector3(.041,0,z),.075,.113,.186,Kit.B,.56)
		for i in 8:
			var q:=Vector3(s*1.64,.022,-5.2-i*1.12)
			trim.box(q,.07,.034,1.09,Kit.EDGE,.31)
			trim.box(q+Vector3(.0,.017,.0),.183,.048,.174,Kit.B,.58)
	trim.bake()
	add("Circlet",Vector3.ZERO)
	add("Warden",Vector3(0,4.05,8.07),1.,Basis(U,PI))
	for s in [-1.,1.]:
		var low:=Vector3(2.2*s,.428,2.8)
		var high:=Vector3(2.8*s,3.59,8.)
		for k in 16:
			var t:=k/15.
			var mid:=low.lerp(high,t)-U*(1.38*t*(1.-t))
			var tangent:Vector3=(high-low-U*(1.38-2.76*t)).normalized()
			var width:=tangent.cross(U).normalized().rotated(tangent,(.175+float(k%2)*.5)*PI)
			add("Anchor",mid,.32,Basis(tangent,width,tangent.cross(width)))
		for i in 2:
			add("Curtain",Vector3(s*(5.42+i*4.8),.23,11.42),1.,Basis(U,PI),true)
		add("Spire",Vector3(s*4.66,5.64,11.86),.79,Basis(U,PI),true)
		add("Vent",Vector3(s*10.94,1.26,11.34),.84,Basis(U,PI),true)
		haze.append([Vector3(s*10.94,6.42,11.34),1.73,2])
	for mark in [Vector3(7.62,0,3.76),Vector3(8.86,0,6.92),Vector3(-5.26,0,6.7),Vector3(-5.46,0,-4.3),Vector3(2.16,0,-8.7),Vector3(-3.17,0,-11.86)]:
		for k in 4:
			var off:=Vector3(sin(3.9*k),0,cos(4.2*k))
			add("Slag",mark+off*.58,.73+.38*cos(k*1.29),Basis(U,k*1.26))
	for i in 7:
		add("Deck",Vector3(.0,-.005,-5.79-i*1.16),.96)
func landmark(id,tr:Transform3D):
	if id=="foundry":
		tr.origin-=tr.basis.z*(preload("res://scripts/world/boss_arena.gd").EMBER-8.1)
		add("Wings",tr*Vector3(0,4.85,-10.65),1.31,tr.basis,true)
		for s in [-1.,1.]:
			add("Sluice",tr*Vector3(s*6.92,.41,-10.18),1.,tr.basis,true)
			add("Spire",tr*Vector3(s*10.84,4.79,-12.24),1.06,tr.basis,true)
			haze.append([tr*Vector3(s*6.92,-1.41,-9.82),2.26,2])
		return
	if id=="altar":add("Wings",tr*Vector3(0,3.64,-7.32),.83,tr.basis,true)
	if id=="forge":add("Wings",tr*Vector3(.1,5.29,-5.52),.74,tr.basis,true)
	if id=="pyre":add("Wings",tr*Vector3(0,2.43,-5.08),.64,tr.basis,true)
	for s in [-1.,1.]:
		match id:
			"master":add("Lamp",tr*Vector3(6.26*s,6.57,-4.27),1.13,tr.basis)
			"shaft":add("Lamp",tr*Vector3(5.1*s,6.08,-3.4),.94,tr.basis)
			"cache_a":add("Sluice",tr*Vector3(4.6*s,1.17,-4.24),.88,tr.basis)
			"shop":add("Spire",tr*Vector3(7.08*s,.73,-5.71),.72,tr.basis,true)
			"quay","depot":add("Vent",tr*Vector3(s*6.37,.64,-4.56),.72,tr.basis,true)
			"forge":add("Lamp",tr*Vector3(.1+s*2.62,6.64,-4.94),.91,tr.basis)
			"sentence":add("Lamp",tr*Vector3(s*3.51,4.74,-3.14),.91,tr.basis)
			"bastion":add("Spire",tr*Vector3(s*4.32,.41,-2.73),.51,tr.basis,true)
			"maw":add("Vent",tr*Vector3(s*3.56,1.32,-3.49),.496,tr.basis,true)
			"dike":add("Lamp",tr*Vector3(s*3.91,2.63,-3.4),.63,tr.basis)
			"stocks":add("Lamp",tr*Vector3(s*4.07,2.37,-3.78),.54,tr.basis)
			"stamps":add("Lamp",tr*Vector3(2.91+s*1.56,2.37,-3.8),.54,tr.basis)
			"winch":add("Lamp",tr*Vector3(s*4.,5.58,-3.5),.73,tr.basis)
			"watch":add("Lamp",tr*Vector3(-3.26+s*1.56,2.37,-3.6),.54,tr.basis)
			"coal","race","twin_rail":
				for i in 4:
					add("Deck",tr*Vector3(s*(.55+i),-.004,(-1.57*s if id=="twin_rail" else -3.78)),.94,tr.basis)
			"cache_b":add("Lamp",tr.origin+Vector3(s*2.25,4.52,3.97),.79)
func horizon(id,tr:Transform3D,boss:Vector3):
	var n:=0
	for j in range(-2,3):
		for i in range(7,19):
			var pos:=tr*Vector3(j*4.27,0,-i)
			var slot=ix(pos)
			if not ledges.has(slot) or pos.distance_to(boss)<12. or pos.length()<15.:continue
			var hit:=false
			for p in occupied:
				if p.distance_squared_to(slot)<12:hit=true;break
			if hit:continue
			var style:String="Curtain" if j%2==0 else ("Vent" if id in ["dike","wharf","quench","forge","bellows","landing","master","twin_rail","coal","shaft","race"] else "Spire")
			var scale:=.92 if style=="Curtain" else .73+.12*cos(slot.x+slot.y)
			if style=="Curtain":
				var left=ix(pos+R*1.87)
				var right=ix(pos-R*1.87)
				if not ledges.has(left) or not ledges.has(right):
					if id=="foundry":continue
					style="Pier"
					scale=1.37
			pos.y=ledges[slot]-(2.18 if style=="Curtain" else (1.21 if style=="Pier" else 2.54))
			scale*=1.18
			add(style,pos,scale,tr.basis,true,.56)
			if style=="Vent":haze.append([pos+U*6.18*scale,scale*1.86,2])
			occupied[slot]=true
			n+=1
			break
	skyline[id]=n
