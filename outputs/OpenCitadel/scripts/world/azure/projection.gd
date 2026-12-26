extends RefCounted
## Orthographic proxy of the light sources, height and their occlusion.
## R = tinted reflection class, G = height/8, B = contact, A = cast.
const Plan=preload("plan.gd")
const R:=3
const WIDTH:=R*Plan.N
const EDGE:=Vector2.ONE*WIDTH*.5
var stamp:=Image.create_empty(WIDTH,WIDTH,false,Image.FORMAT_RGBA8)

func _dot(at:Vector3,rad:float,height:float,code:float,weight:float):
	var p:=Vector2(at.x,at.z)*R+EDGE
	var width:=R*rad
	var e:=ceili(width)
	for y in range(maxi(0,int(p.y)-e),mini(WIDTH,int(p.y)+e+1)):
		for x in range(maxi(0,int(p.x)-e),mini(WIDTH,int(p.x)+e+1)):
			var d:=Vector2(x+.5,y+.5).distance_to(p)/width
			if d>1.:continue
			var c:=stamp.get_pixel(x,y)
			var f:=1.-smoothstep(.03,1.,d)
			var h:=height*(1.-.54*d)
			if code>0. and h>c.g*8.:
				c.r=code;c.g=h*.125
			c.b=maxf(c.b,weight*f)
			if weight<0.:c.a=maxf(c.a,-weight*f)
			stamp.set_pixel(x,y,c)

func bake(layout:Dictionary,stone:ShaderMaterial,water:ShaderMaterial):
	for t in layout.tiles:
		for item in t.decor:
			var s:float=item.scale
			var code:=0.
			var h:=0.
			match item.kind:
				"amethyst":code=.99;h=4.34
				"crystal":code=.72;h=3.91
				"canopy":code=.48;h=3.56
				"mushroom":code=.48;h=1.42
				"spire":code=.13;h=3.31
				"mine":
					for ob in Plan.shapes(item):_dot(ob[0],ob[1]*2.,0.,0.,.86)
					continue
				"coral","tube","fern","star","stone":
					_dot(item.pos,s*(.69 if item.kind=="coral" else .51),0.,0.,.73)
					continue
				_:continue
			var r:=1.26*s
			if item.kind=="mushroom":r*=.71
			if item.kind=="canopy":r*=1.41
			_dot(item.pos,r,h*s,code,.92)
			_dot(item.pos-Vector3(.1,0,-.29)*s*h,1.29*r,0.,0.,-.67)
		for fall in t.falls:
			_dot(fall.at,.944,fall.rise,.26,.33)
	var atlas:=ImageTexture.create_from_image(stamp)
	for mat in [stone,water]:
		mat.set_shader_parameter("reflection_map",atlas)
	stone.set_shader_parameter("mineral_relief",load("res://assets/amethyst/v002/normal.png"))
	water.set_shader_parameter("floor_detail",load("res://assets/amethyst/v002/albedo.png"))
	stone.set_shader_parameter("mineral_color",load("res://assets/amethyst/v002/albedo.png"))
