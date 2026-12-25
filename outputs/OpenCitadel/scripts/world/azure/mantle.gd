extends "res://scripts/world/terraces.gd"
## Fully solid parcels aren't saved. At an oblique angle the camera can see
## across an omitted corner and into the back of a cliff. Close the exposed
## rock in one visual batch, leaving collision, discovery and saves alone.
const SIDES:=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const HEIGHT:=12.
const INK:=Color(1.,0.,0.,0.)

func mount(host:Node3D,layout:Dictionary,stone:Material):
	var present:={}
	var missing:={}
	for t in layout.tiles:present[t.cell]=t
	for cell:Vector2i in present:
		for z in range(-1,2):
			for x in range(-1,2):
				var key:=cell+Vector2i(x,z)
				if not present.has(key):missing[key]=true
	for key:Vector2i in missing:
		_cover(key,present,missing)
	if vertices.is_empty():return
	shades.resize(vertices.size())
	shades.fill(INK)
	_upload(host,stone)

func _cover(key:Vector2i,present:Dictionary,missing:Dictionary):
	# Share the same one-metre perimeter and vertex cutaway as the solid
	# columns. The inside of the cap needs only one fan, even at a turn.
	var center:=Vector3(key.x*8,HEIGHT,key.y*8)
	var origin:=center-4.*(X+Z)
	var start:=vertices.size()
	vertices.append(center)
	normals.append(U)
	coords.append(Vector2.ZERO)
	for k in 4:
		var a:Vector3=origin+CORNERS[k]*8.
		var dir:Vector3=CORNERS[(k+1)%4]-CORNERS[k]
		for j in 8:
			vertices.append(a+dir*j)
			normals.append(U)
			coords.append(Vector2.ZERO)
			indices.append(start)
			indices.append(start+1+k*8+j)
			indices.append(start+1+(k*8+j+1)%32)
	for k in 4:
		var next:Vector2i=key+SIDES[k]
		if missing.has(next):continue
		var neighbor:Dictionary=present.get(next,{})
		var a:Vector3=origin+CORNERS[k]*8.
		var dir:Vector3=CORNERS[(k+1)%4]-CORNERS[k]
		for j in 8:
			var b:=a+dir
			var floor_y:=0.
			if neighbor:
				var mid:Vector3=(a+b)*.5+NORMAL[k]*.5-neighbor.pos
				var slot:=(floori(mid.z)+5)*10+floori(mid.x)+5
				floor_y=neighbor.surface[slot]
			var down:=U*(HEIGHT-floor_y)
			_quad(b,a,a-down,b-down,NORMAL[k],0.,HEIGHT-floor_y)
			a=b
