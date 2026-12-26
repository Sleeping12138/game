extends Node3D
## One display per combat scene. Never attach moving projectiles, wards, nests
## or return paths to a pooled body. State owns their lifetime, including loads.
const Cast = preload("res://forest_skills/cast.gd")
const Ink = preload("res://forest_skills/ink.gd")
const Status = preload("res://forest_skills/status.gd")
const Quality = preload("res://scripts/environment/quality.gd")
# Hold enough cleared strokes for successive volleys. Only the spare pool
# is bounded. Active warnings, projectiles and impacts are never evicted.
const MAX_IDLE := 4
var active := {}
var _idle: Array[Cast] = []
var _hero := Ink.new()
var _status := Status.new()

func _ready() -> void:
	_hero.name = "HeroStatus"
	_hero.stroke_layers = 2
	add_child(_hero)

func _exit_tree() -> void:
	preload("res://forest_skills/stream.gd").clear_cache()

func _claim(uid:int) -> Cast:
	if active.has(uid): return active[uid]
	var f:Cast
	if _idle.is_empty():
		f = Cast.new()
		# Keep telegraphs on the visible ground, out of the water mirror.
		f.stroke_layers = 2
		add_child(f)
	else:
		f = _idle.pop_back()
		f.show()
	active[uid] = f
	return f

func _recycle(uid:int) -> void:
	var f:Cast = active[uid]
	active.erase(uid)
	f.cancel()
	f.hide()
	if _idle.size()<MAX_IDLE: _idle.append(f)
	else: f.queue_free()

func sync(c) -> void:
	var state:Dictionary = c.state
	var hero:Vector3 = c.player.global_position
	for id in c.actors:
		var actor:Dictionary = c.actors[id]
		if actor.body.visible: actor.model.contact(c.world,actor.body.global_position,c.trails!=null,hero)
	_hero.global_position = hero
	_hero.begin_frame()
	if state.get("poison",0)>0:
		_status.poison(_hero,Vector3.ZERO,state.poison,state.poison_next,state.poison_age)
	if state.get("web",0.)>0.:
		_status.snare(_hero,Vector3.ZERO,1.8-state.web,state.web)
	if state.get("mark",0.)>0.:
		_status.mark(_hero,Vector3.ZERO,3.-state.mark)
	_hero.finish_frame()
	if active.is_empty() and state.casts.is_empty(): return
	var keep := {}
	var quality := Quality.read(c.run.settings)
	for cast in state.casts:
		var e:Dictionary = c.d.enemies.get(cast.owner,{})
		if e.is_empty() or cast.t<0. or cast.t>=cast.duration: continue
		var recipient := hero
		if cast.id==31:
			recipient = c.d.enemies.get(cast.ally,e).pos
		var visible_cast:bool = c.world.visible_at(e.pos)
		if not visible_cast and (cast.t<cast.wind or not c.world.visible_at(recipient if cast.id==31 else cast.point)):
			continue
		keep[cast.uid] = true
		var f := _claim(cast.uid)
		var skeleton:Skeleton3D
		if c.actors.has(cast.owner) and visible_cast:
			skeleton = c.actors[cast.owner].model.rig
		if f.id!=cast.id: f.configure(cast,skeleton)
		elif f.rig!=skeleton: f.bind_rig(skeleton)
		f.telegraphs = e.rank==2
		f.quality = quality
		f.place(cast,c.world,c.trails)
		if cast.id==28: f.trace_fault(c.rules,cast.t)
		f.sac_side = -1. if cast.id==26 and e.eggs>int(cast.released) else 1.
		if cast.get("twin",false): f.sac_side=-f.sac_side
		var event := {}
		if cast.broken>=0.: event.interrupted = cast.broken
		var did_hit:bool = cast.hit
		if cast.id==37:
			# A connection on the first sweep says nothing about the second.
			var slot := 1 if cast.t-cast.wind>=1.1 else 0
			did_hit = cast.hits.get(slot,false)
		f.sample(cast.t,f.to_local(e.pos),f.to_local(recipient),did_hit,event)
	for uid in active.keys():
		if not keep.has(uid): _recycle(uid)
