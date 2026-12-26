extends RefCounted
## Reuse an unshadowed pair for nearby actors. The architecture itself uses the
## same heat field at every tier, including when no local lights are enabled.
var lamps: Array[OmniLight3D]=[]
var cells:={}
var previous:=Vector3.INF
var near:=[]
func store(at:Vector3,strength:float):
	var key:=Vector2i(floori(at.x/8.),floori(at.z/8.))
	if not cells.has(key):cells[key]=[]
	cells[key].append([at,strength])
func _init(root,layout,sources,mobile):
	for entry in sources:
		store(entry[0],clampf(entry[1]*.87,.42,1.24))
	for tile in layout.tiles:
		for a in tile.decor:
			if a.kind=="brazier":store(a.pos+Vector3.UP*(a.scale*1.95),.91)
	# Pool independent of scene complexity and never attached to a save object.
	for i in (1 if mobile else 2):
		var l:=OmniLight3D.new()
		l.visible=false
		l.shadow_enabled=false
		l.light_bake_mode=Light3D.BAKE_DISABLED
		l.light_color=Color("ff8a3f")
		l.omni_range=5.7
		l.omni_attenuation=1.54
		l.light_specular=.48
		root.add_child(l)
		lamps.append(l)
func disable():
	for l in lamps:l.visible=false
func update(clock:float,hero:Vector3,tier:int,focus:float):
	if tier==0 or focus>.38:
		disable()
		return
	if previous.distance_squared_to(hero)>.64:
		previous=hero
		near.clear()
		var cell:=Vector2i(floori(hero.x/8.),floori(hero.z/8.))
		var centre:=hero+Vector3.UP
		for x in range(-1,2):
			for z in range(-1,2):
				for pt in cells.get(cell+Vector2i(x,z),[]):
					var d:=centre.distance_squared_to(pt[0])
					if d<39.:near.append([d,pt[0],pt[1]])
		near.sort_custom(func(a,b):return a[0]<b[0])
	for i in lamps.size():
		var l:=lamps[i]
		l.visible=i<near.size() and i<tier
		if l.visible:
			var p:Vector3=near[i][1]
			l.position=p
			l.light_energy=near[i][2]*(.71+.08*sin(4.33*clock+p.z)+.053*sin(7.76*clock+p.x))*(1.-smoothstep(3.3,5.9,p.distance_to(hero+Vector3.UP)))
