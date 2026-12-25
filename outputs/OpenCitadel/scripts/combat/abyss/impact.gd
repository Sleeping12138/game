extends "res://forest_skills/ink.gd"
## The nine six-frame contact sequences come from the offline Maneki rig.
## Ribbons, telegraphs and hazards below are all world-space, never screen FX.
const DB=preload("roster.gd")
const ZONE=preload("footprint.gd")
const ATLAS=preload("vfx/contacts.png")
const TONES=[Color("cc88ff"),Color("ffbc61"),Color("6ce3ff"),Color("71ffce"),Color("cced69"),Color("ff7a31"),Color("ff7062"),Color("68ffff"),Color("ffe6a7")]
const LIGHT=Color("fff4d5")
const WARNING=Color("ff6043")
const RIM=Color("ffcf7c")
const DARK=Color("641f38")
var c
var contacts=[]
var pool=[]
var now=0.

func setup(scene):
	c=scene

func reset():
	for o in contacts:
		o.node.hide()
		pool.append(o.node)
	contacts.clear()
	erase()
	now=0.

func pop(point:Vector3,family:int,scale_factor:=1.,tag:="",radius:=0.):
	var sprite:Sprite3D
	if not pool.is_empty():sprite=pool.pop_back()
	else:
		sprite=Sprite3D.new()
		sprite.texture=ATLAS
		sprite.hframes=6
		sprite.vframes=9
		sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sprite.shaded=false
		sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.render_priority=4
		add_child(sprite)
	sprite.show()
	sprite.pixel_size=.0114*scale_factor
	sprite.position=point+UP*.14
	sprite.frame=family*6
	contacts.append({"node":sprite,"age":0.,"row":family,"tag":tag,"radius":radius})

func step(delta:float):
	now=c.d.elapsed
	for o in contacts:
		o.age+=delta
		if o.age>=.5:
			o.node.hide()
			pool.append(o.node)
		else:o.node.frame=o.row*6+floori(o.age*12.)
	contacts=contacts.filter(func(o):return o.age<.5)

func foot(p:Vector3)->Vector3:return c.world.surface(p)
func along(p:Vector3)->float:return atan2(p.x,p.z)
func flat(p:Vector3)->Vector3:return Vector3(p.x,0,p.z)
func width(a:Vector3,b:Vector3)->float:return flat(a-b).length()
