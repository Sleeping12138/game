extends Camera3D
var angle:=135.
var pitch:=38.
var height:=.77
func reset(game:=false):
	projection=PROJECTION_ORTHOGONAL
	near=.05
	far=340
	angle=135.
	pitch=38.
	size=16.8 if game else 4.8
	height=.77
	update_view()
func update_view():
	var a:=deg_to_rad(angle)
	var b:=deg_to_rad(pitch)
	var target:=Vector3(0,height,0)
	position=target+Vector3(sin(a)*cos(b),sin(b),cos(a)*cos(b))*165.
	look_at(target)
