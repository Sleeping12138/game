extends "strokes.gd"
## Production endpoint. Branch stamps, forge afterimages, triple-link tells and
## delayed projectiles keep their own clocks, even if another art owns the sword.
const Quality=preload("res://scripts/environment/quality.gd")
const Storm=preload("res://assets/warrior_fx/controllers/Tempest.gd")
const Ember=preload("res://assets/warrior_fx/controllers/EmberArts.gd")
var storm
var ember
var s
var p
var arena
var cam
var frozen:=false
var quality:=-1

func attach(arts):
	s=arts
	p=s.p
	arena=terrain
	cam=get_viewport().get_camera_3d()
	storm=Storm.new()
	add_child(storm)
	storm.init(self)
	ember=Ember.new()
	add_child(ember)
	ember.setup(self)
	_quality()
	if cam and DisplayServer.get_name()!="headless":
		preload("warm_passes.gd").prepare(self)

func _quality():
	var level=Quality.read(s.c.run.settings)
	if mobile:level=mini(level,Quality.MEDIUM)
	if level==quality:return
	# Changing the setting cannot free an emitter on an active strike.
	if storm.cast or storm.fading:return
	quality=level
	storm.configure(level)
	ember.q=level
	if DisplayServer.get_name()!="headless":storm.warmup()

func hold(state:bool):
	if frozen==state:return
	frozen=state
	storm.hold(state)

func begin(id,b:=-1):
	super.begin(id,b)
	_quality()
	if id==B.U:
		storm.begin(id,b)
	else:
		ember.begin(id)

func finish():
	if style==B.U:storm.finish()
	elif style:ember.finish(style)
	super.finish()

func clear_all():
	super.clear_all()
	storm.clear_all()
	ember.reset()
	hold(false)

func burst(id,n,pos,axis,heavy):
	if id==B.U:storm.burst(id,n,pos,axis,heavy)
	else:ember.burst(id,n,pos,axis,heavy)

func impact(pos,r,id,branch:=-1):
	# Delayed ground hits carry the position and radius of the source cast.
	ember.slam(pos,r,id)
	if branch>=0:evt("ring",pos,Vector3.BACK,r,id,.32,0,branch)

func shot(j):
	ember.projectile(j)
	if j.ground:super.shot(j)

func hit(pos,id,branch:=-1,cut:=1,face:=Vector3.BACK,first:=true):
	if id==B.U:storm.hit(pos,id,branch,cut,face,first)
	else:
		super.hit(pos,id,branch,cut,face,first)
		ember.hit(pos,id,cut,face,first)

func ribbon(g,h):
	if style==B.U:storm.ribbon(g,h)
	elif style and style!=9:ember.trail.sample(g,h,ember.delta)

func magic(arts):
	if arts.id!=B.U:super.magic(arts)

func color(id):
	if id==style and path_id>=0:return Colors.pigment(id,path_id)
	return Color("ff4156") if red or id==2 else Color("ffa139")

func tick(dt,arts):
	cam=get_viewport().get_camera_3d()
	super.tick(dt,arts)
	if not cam:return
	if storm.cast or storm.fading:storm.tick(dt,arts)
	ember.tick(dt,arts)

func _exit_tree():
	s=null
