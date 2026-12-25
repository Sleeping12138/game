extends RefCounted
## One batched mesh and one static shape per parcel. Older layouts keep
## their stored continuous slopes and the original cosmetic grass caps.
const Watershed=preload("res://scripts/world/watershed.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const NEIGHBOR=[-10,1,10,-1]
const NORMAL=[Vector3.FORWARD,X,Z,Vector3.LEFT]
const CORNERS=[Vector3.ZERO,X,Vector3(1,0,1),Z]
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var coords:=PackedVector2Array()
var indices:=PackedInt32Array()

# v7 uses a one-cell rim on each side. The higher cell owns a vertical cut,
# including across parcel boundaries. Physics and visuals use the same winding.
const EDGE := [1,10,1,10]
const ACROSS := [X,Z,X,Z]
var shades := PackedColorArray()
var faces := PackedVector3Array()

func _solid(a:Vector3,b:Vector3,c:Vector3,d:Vector3):
	faces.append(a)
	faces.append(b)
	faces.append(c)
	faces.append(a)
	faces.append(c)
	faces.append(d)

func _columns(t:Dictionary,draw:bool):
	var h:PackedFloat32Array=t.surface if draw else t.ground
	var origin_y:float=t.pos.y
	# The cave shader lowers tall rock in front of the camera. Preserve unit
	# edges on both sides of each moving seam, including across parcels.
	var cutaway:bool=draw and t.get("biome") in ["azure","ember","crimson"]
	var used:=PackedByteArray()
	used.resize(100)
	var mask:=PackedByteArray()
	mask.resize(100)
	var rim:=PackedColorArray()
	var path:PackedByteArray
	var rock:PackedByteArray
	var shade:PackedByteArray
	var depth:PackedFloat32Array
	var levels:PackedFloat32Array
	if draw:
		rim.resize(100)
		path=t.trail
		rock=t.rock
		shade=t.shade
		depth=t.depth
		levels=t.get("levels",PackedFloat32Array())
		for z in 9:
			for x in 9:
				var i:=(z+1)*10+x+1
				# Keep the worn track, outcrop and shadow boundaries on merged tops.
				mask[i]=int(path[i]>0)+2*int(rock[i]>136)+4*int(shade[i]>110)+8*int(depth[i]>0.)
				# All columns sharing a corner have the same neighbouring
				# samples. Store the highest in alpha until the top is known.
				var top:=maxf(maxf(h[i],h[i-1]),maxf(h[i-10],h[i-11]))
				var light:=float(shade[i]+shade[i-1]+shade[i-10]+shade[i-11])/1020.
				var hardness:=float(rock[i]+rock[i-1]+rock[i-10]+rock[i-11])/1020.
				rim[i]=Color(hardness,0.,light,top)
	# Merge maximal horizontal rectangles, including flat waterbeds.
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			if used[i]: continue
			var y:=h[i]
			var w:=1
			var length:=1
			var unit:bool=cutaway and y>5.6
			while not unit and x+w<8 and not used[i+w] and h[i+w]==y and mask[i+w]==mask[i]: w+=1
			while not unit and z+length<8:
				var ok:=true
				for dx in w:
					var n:=i+10*length+dx
					if used[n] or h[n]!=y or mask[n]!=mask[i]:
						ok=false
						break
				if not ok: break
				length+=1
			for j in length:
				for dx in w: used[i+10*j+dx]=1
			var a:=Vector3(x-4,y-origin_y,z-4)
			var b:=a+X*w
			var c:=b+Z*length
			var e:=a+Z*length
			if not draw:
				_solid(a,b,c,e)
				continue
			var wet:=1.-smoothstep(-.05,.76,-depth[i])
			# Distant proxies raise the bed to the waterline. Mark their flat
			# surface for a cheap water tint in the same draw call.
			var remote_water:bool=depth[i]>0. and not levels.is_empty() and y==levels[i]
			_quad(a,b,c,e,U,-4. if remote_water else -2.-wet,0.)
			var trail:=float(path[i])/255.
			if mask[i]&1: trail=maxf(.62,trail)
			for k in [i,i+w,i+w+10*length,i+10*length]:
				# At a step the neighbouring column may have a different height.
				var col:=rim[k]
				col.a=smoothstep(0.,1.2,col.a-y)
				if remote_water:
					col.g=.25*(maxf(depth[k],0.)+maxf(depth[k-1],0.)+maxf(depth[k-10],0.)+maxf(depth[k-11],0.))
				else: col.g=trail
				shades.append(col)
	# Merge collinear walls of equal height. No hidden sides or interior cubes.
	for k in 4:
		var off:int=NEIGHBOR[k]
		var stride:int=EDGE[k]
		var span:Vector3=ACROSS[k]
		for row in 8:
			var u:=0
			while u<8:
				var x:=u if stride==1 else row
				var z:=row if stride==1 else u
				var i:=(z+1)*10+x+1
				var top:=h[i]
				var lower:=h[i+off]
				if top<=lower+.001:
					u+=1
					continue
				var w:=1
				while not (cutaway and top>5.6) and u+w<8 and h[i+w*stride]==top and h[i+w*stride+off]==lower: w+=1
				u+=w
				var drop:=top-(-10. if lower<=-98. else lower)
				if drop<.001: continue
				var p:=Vector3(x-4,top-origin_y,z-4)
				var a:Vector3=p+CORNERS[k]
				var b:Vector3=p+CORNERS[(k+1)%4]
				if k<2: b+=span*(w-1)
				else: a+=span*(w-1)
				var down:=U*drop
				if not draw:
					_solid(b,a,a-down,b-down)
					continue
				_quad(b,a,a-down,b-down,NORMAL[k],3.,drop)
				var col:=Color(rock[i]/255.,0.,shade[i]/255.,0.)
				shades.append(col)
				shades.append(col)
				col.a=smoothstep(0.,1.2,drop)
				shades.append(col)
				shades.append(col)

	if cutaway:
		# UV.x is free on the cave mantle. The shared 1 m rim gives the same
		# minimum height at a corner in all parcels, so the shortened wall
		# can never invert through a neighbouring shelf on high ground.
		for k in vertices.size():
			var v:=vertices[k]
			if v.y+origin_y<=5.6: continue
			var i:=(int(v.z)+5)*10+int(v.x)+5
			var base:=0.
			for n in [i,i-1,i-10,i-11]:
				if not rock[n]: base=maxf(base,h[n])
			coords[k].x=base+.18

static func collision(root:Node3D,t:Dictionary):
	if t.has("ground"):
		var columns:=new()
		columns._columns(t,false)
		_attach_shape(root,columns.faces,t.get("biome")=="azure")
		return
	var heights:PackedFloat32Array=t.get("walk",t.heights)
	var points:=PackedVector3Array()
	points.resize(81)
	for z in 9:
		for x in 9:
			var i:=z*9+x
			points[i]=Vector3(x-4,heights[i]-t.pos.y,z-4)
	var faces:=PackedVector3Array()
	faces.resize(384)
	var k:=0
	for z in 8:
		for x in 8:
			var i:=z*9+x
			for a in [0,1,9,1,10,9]:
				faces[k]=points[i+a]
				k+=1
	_attach_shape(root,faces)

static func _attach_shape(root:Node3D,triangles:PackedVector3Array,azure:=false):
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(triangles)
	var node:=CollisionShape3D.new()
	node.shape=shape
	var body:=StaticBody3D.new()
	body.collision_mask=0
	if azure: body.add_to_group(&"azure_terrain")
	body.add_child(node)
	root.add_child(body)

static func cap(depth:float) -> float:
	return Watershed.turf_height(depth)

static func cover_at(t:Dictionary,p:Vector3) -> float:
	if not t.has("depth"): return 0.
	if t.has("deck") and t.deck.grow(.42).has_point(Vector2(p.x+t.pos.x,p.z+t.pos.z)): return -99.
	var i:=clampi(floori(p.z)+5,0,9)*10+clampi(floori(p.x)+5,0,9)
	if t.depth[i]>0.: return -99.
	return top_at(t,i)-t.pos.y

static func top_at(t:Dictionary,i:int) -> float:
	return t.surface[i] if t.has("surface") else cap(t.depth[i])

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,side:float,depth:float):
	var at:=vertices.size()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	for j in 4:
		normals.append(n)
		coords.append(Vector2(side,depth if j>=2 else 0.))
	for j in [0,1,2,0,2,3]:indices.append(at+j)

# Grass is cut into the same surface as the turf. Each blade faces the
# isometric camera, with darker roots and a pale, leaning tip.
func _grass(r:RandomNumberGenerator,p:Vector3,bank:float):
	var across:=Vector3(.707107,0,.707107)
	var height:=r.randf_range(.24,.55)+.15*bank
	var n:=r.randi_range(5,9)
	for i in n:
		var v:=p+Vector3(r.randf_range(.14,.86),-.012,r.randf_range(.14,.86))
		var dir:=r.randf_range(-1.,1.)
		var size:=height*r.randf_range(.58,1.12)
		var half_width:=across*r.randf_range(.027,.063)
		var at:=vertices.size()
		vertices.append(v-half_width)
		vertices.append(v+half_width)
		vertices.append(v+U*size+across*dir*size*.49)
		for j in 3:
			indices.append(at+j)
			normals.append(U)
			coords.append(Vector2(2.+bank,float(j==2)))

func paint(root:Node3D,t:Dictionary,material:Material,dynamic_grass:bool=false):
	if t.has("surface"):
		_columns(t,true)
		_upload(root,material)
		return
	var depth:PackedFloat32Array=t.depth
	var r:=RandomNumberGenerator.new()
	r.seed=t.seed^0x231F
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			if depth[i]>0: continue
			var y:=cap(depth[i])
			var p:=Vector3(x-4,y-t.pos.y,z-4)
			var damp:=1.-smoothstep(0.,.54,-depth[i])
			_quad(p,p+X,p+X+Z,p+Z,U,-damp,0.)
			if not dynamic_grass:
				var center:Vector2=Vector2(p.x+t.pos.x+.5,p.z+t.pos.z+.5)
				var patch:=sin(center.x*.66+center.y*.48)+cos(center.y*.73-center.x*.25)
				if center.length_squared()>16. and not Watershed.DECK.grow(.52).has_point(center):
					if r.randf()<.225+.16*patch+.42*damp: _grass(r,p,damp)
			for k in 4:
				var other:=cap(depth[i+NEIGHBOR[k]])
				var drop:=y-other
				if drop<.001: continue
				var a:Vector3=p+CORNERS[k]
				var b:Vector3=p+CORNERS[(k+1)%4]
				_quad(b,a,a-U*drop,b-U*drop,NORMAL[k],1.,drop)
	_upload(root,material)

func _upload(root:Node3D,material:Material):
	if vertices.is_empty():return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=coords
	data[Mesh.ARRAY_INDEX]=indices
	if not shades.is_empty(): data[Mesh.ARRAY_COLOR]=shades
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.name="TerrainSurface"
	node.add_to_group("terrain_surface")
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)

static func footbridge(b,t):
	if not t.has("deck"): return
	var rect:Rect2=t.deck
	var center:=rect.get_center()
	# Built once on the tile that owns its centre, even when crossing a seam.
	if not Rect2(t.pos.x-4,t.pos.z-4,8,8).has_point(center): return
	var p=Vector3(center.x,0,center.y)-t.pos
	for k in [-1,1]:
		var side=p+X*k*1.22
		b.box(side-U*.22,Vector3(.23,.31,10.2),"#513431")
		for j in [-4.35,-1.56,1.56,4.35]:
			var post=side+Z*j+X*k*.20
			b.box(post-U*.28,Vector3(.22,1.62,.22),"#613c2d")
			b.box(post+U*.52,Vector3(.235,.052,.235),"#efbf76")
			for height in [.31,.375]:
				b.box(post+U*height,Vector3(.25,.057,.25),"#b78956")
	for j in 20:
		var q=p+Z*((j-9.5)*.5)
		b.box(q-U*.058,Vector3(3.06+.15*sin(j*14.),.132,.477),["#b67a47","#946443","#b47342","#c08b55","#a86c3e"][j%5])
		for sign_x in [-1,1]:
			b.box(q+X*sign_x*1.2+U*.015,Vector3(.079,.02,.072),"#43343a")
			b.box(q+X*sign_x*.7+Z*.13+U*.009,Vector3(.42+.29*cos(j),.012,.027),"#704639")
