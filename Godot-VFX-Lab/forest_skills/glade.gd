extends "res://scripts/stage.gd"
## Keep the laboratory floor, light rig and art. Reserve a larger clearing in
## the centre so objects do not mask either end of a 10.8 m travelling wave.
var clearance:=5.5

func _grove():
	_tree=ShaderMaterial.new()
	_tree.shader=FOLIAGE
	_tree.set_shader_parameter("tint",Color("8bb9d2"))
	var grove:Array=[]
	for row in 3:
		var radius:=clearance+2.0+row*2.36
		var n:=roundi(TAU*radius/2.12)
		for i in n:
			var p:=_at(sin(i*TAU/n+row),cos(i*TAU/n+row))*(radius+_n(-.41,.57))
			var scale_m:=_n(.58,.83)+row*.22
			if p.z+p.x>0.: scale_m*=.62
			grove.append(Transform3D(Basis(UP,_n(-PI,PI)).scaled(Vector3.ONE*scale_m),p))
			grove.append(Color.WHITE)
			_shadow(p,1.5*scale_m)
	_instances(_pine_mesh(PINE),_tree,grove)

func _ruins():
	for j in 17:
		var a:=TAU*j/17.
		var p:=_at(sin(a),cos(a))*(clearance+_n(.1,1.72))
		_pillar(p,1 if p.x+p.z>0. else _rng.randi_range(1,5))

func _part(kind:String,p:Vector3,sz:Vector3,tint:String,yaw:=0.,lean:=0.):
	if kind=="stone" and p.length()<clearance: return
	super._part(kind,p,sz,tint,yaw,lean)
