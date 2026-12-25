extends "base.gd"
## Measure each effect in isolation. An idle glow, the contact sheet, a
## different projectile or an actor shadow must not mask a missing effect.
var total=0
var timed=0
var volleys=0
var materialized=0
var active_shapes=0
var move_count=0

func cases():
	var fx=g.fx
	ok(fx.ATLAS.get_width()%6==0 and fx.ATLAS.get_height()%9==0,"nine contact sequences")
	for id in DB.IDS:
		if not choose(id):continue
		for move in g.roster[str(id)].moves.size():
			await measure(id,move)
			move_count+=1
	print("VISUALS moves=",move_count," events=",total," with damage=",timed," active samples=",active_shapes," launches=",volleys," contact styles=",materialized)
	if opt.is_empty():
		ok(move_count==46 and total>=90,"complete move list")

func measure(id:int,move:int):
	var u=trial(id,move)
	var note="%02d.%d "%[id,move+1]
	var warnings={}
	var active={}
	var allowed={}
	var required={}
	var casts={}
	var missiles={}
	var tagged={}
	var safe=0
	var fx=g.fx
	var bad=[]
	var blade=false
	for i in 530:
		await tick(1)
		if u.done_count>0:
			u.cd=30.
			if g.field.list.is_empty() and g.field.buds.is_empty() and fx.contacts.is_empty():break
		for z in g.field.list:
			if z.age<0.:continue
			var key=z.id
			fx.begin_frame()
			if z.on:
				fx.live(z)
				active_shapes+=1
				active[key]=maxi(active.get(key,0),fx.vertices)
				casts[key]=z.tag
				if z.amount>0:required[key]=true
				if z.tag in ["ore","slime","boulder","droplet","stone","collapse","breaker","jab","pick","fist","leap","crush","spike","bud","flare","echo","wave","burst","drill"]:
					allowed[z.tag]=true
			else:
				fx.prediction(z)
				warnings[key]=maxi(warnings.get(key,0),fx.vertices)
				if z.flight>0. and z.has("thrown"):
					var before=fx.vertices
					fx.projectile(z)
					missiles[key]=maxi(missiles.get(key,0),fx.vertices-before)
			fx.finish_frame()
		for flash in fx.contacts:
			var spr=flash.node
			if not spr.visible or spr.texture!=fx.ATLAS or spr.frame/6!=flash.row or not spr.global_position.is_finite() or flash.age>=.5:
				bad.append(i)
			if flash.tag!="":tagged[flash.tag]=true
		if id==23 and move==6 and u.exposed and u.mode=="action":
			fx.begin_frame()
			fx._heart(u)
			if fx.vertices>0 and g.field.list.is_empty():safe+=1
			fx.finish_frame()
		if i%7==0:
			fx.draw_all()
			if not u.trails.is_empty():blade=true
	for event in active:
		ok(warnings.get(event,0)>=3 and active[event]>=3,note+casts[event]+" visible warning and live volume "+str(event))
	for event in missiles:ok(missiles[event]>0,note+"visible projectile in flight")
	for tag in allowed:ok(tagged.has(tag),note+"contact flash "+tag)
	if id==23 and move==6:
		ok(active.is_empty() and safe>128,note+"safe core pulse")
	else:ok(not required.is_empty(),note+"damaging effect")
	ok(bad.is_empty() and fx.contacts.is_empty(),note+"finite contact positions, frames and lifetimes")
	ok(fx.pool.all(func(spr):return not spr.visible),note+"all pooled sprites hidden")
	var elapsed=g.d.elapsed
	var hp=g.d.hp
	var hits=g.hits
	for j in 3:fx.draw_all()
	ok(g.d.elapsed==elapsed and g.d.hp==hp and g.hits==hits,note+"redraw never steps damage")
	total+=active.size()
	timed+=required.size()
	volleys+=missiles.size()
	materialized+=allowed.size()
	print("LOOK ",note," warnings=",warnings.size()," live=",active.size()," damage events=",required.size()," flash=",tagged.keys()," flight=",missiles.size()," ribbon=",blade)
