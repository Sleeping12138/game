extends "res://tests/combat_test.gd"
## Exercise live Combat on an offset arena. No trial scene or input overrides
## are installed in the game. Cold reloads round-trip only serializable data.
const DB=preload("res://scripts/combat/abyss/roster.gd")
const Stats=preload("res://data/enemies.gd")
const BASE=Vector3(28.5,1.18,-18.5)
const OTHER=Vector3(83.,1.18,19.)
var e:Dictionary
var u
var mine
var samples:=0
var contacts:=0
var moves:=0

class Shelf extends Pad:
	var elevation=1.18
	var stream=false
	func ground(p):return -.18 if stream and p.x<29. else elevation
	func in_arena(p):return p.distance_to(boss_at)<10.3

func build(i:int,axis:Vector3):
	if arena:arena.free()
	arena=Node3D.new()
	root.add_child(arena)
	map=Shelf.new()
	arena.add_child(map)
	map.safe_at=Vector3(-60.,0.,-60.)
	map.boss_at=BASE if i==23 else OTHER
	var pos=BASE
	if i==11:
		map.elevation=.14
		map.stream=true
		pos.y=-.18
	var kind="abyss_%02d"%i
	var item={"id":"abyss_boss" if i==23 else "single","kind":kind,"group":3,"pos":pos}
	if i==22:item.shore=axis
	if i==10:item.rail_end=pos+axis*14.1
	var tiles=[]
	for z in range(-5,1):
		for x in range(1,7):
			var h=PackedFloat32Array()
			var rock=PackedByteArray()
			for k in 100:
				h.append(map.ground(Vector3(x*8+k%10-4.5,0.,0.)))
				rock.append(0)
			tiles.append({"cell":Vector2i(x,z),"ground":h,"rock":rock,"decor":[]})
	r=Run.new(temp)
	r.new_preview(354,2)
	d=r.d
	d.nightmare=false
	d.layout={"spawn":pos+axis*3.,"boss":map.boss_at,"biome":"azure","abyss":true,"arena_radius":10.3,
		"abyss_exit":BASE+X*3.4,"abyss_angel":BASE+Z*4.,"tiles":tiles,"spawns":[item]}
	d.base.hp=10000.
	d.hp=10000.
	d.pos=pos+axis*(2.4 if i!=10 else 6.)
	d.pos.y=map.ground(d.pos)
	d.face=-axis
	hero=CharacterBody3D.new()
	arena.add_child(hero)
	start(item.id)

func start(id:String):
	hero.position=d.pos
	c=Combat.new()
	arena.add_child(c)
	c.setup(r,map,hero)
	e=d.enemies[id]
	u=c.actors[id].model
	mine=c.abyss

func restore_timeline():
	var id=e.id
	var age=u.age
	var mode=u.mode
	var events=mine.field.list.size()
	var before=e.hp
	var count=mine.field.buds.size()
	r.saving.emit()
	d=bytes_to_var(var_to_bytes(d))
	c.free()
	r.d=d
	start(id)
	check(u.mode==mode and is_equal_approx(age,u.age) and u.hp==before and mine.field.list.size()==events and mine.field.buds.size()==count,"恢复移动、攻击、临时对象和生命")

func cast(i:int,k:int,axis:Vector3=X):
	build(i,axis)
	if i==23:
		d.locked=true
		e.phase=1+floori(k/3.)
		u.phase=e.phase
	e.aggro=true
	if i==9:u.wake=true
	mine.director.begin(u,k)
	if i==22 and k==0:check((u.a.dest-u.p).normalized().dot(axis)>.99,"巨蟹沿实际岸线突进")
	var label="%02d "%i+u.info.moves[k]
	var release=u.a.release
	var seconds=u.a.time
	var original=u.counter
	var peak:=0
	var seen:={}
	for step in ceili(seconds*60.)+8:
		sim(1)
		if not e.aggro:break
		for z in mine.field.list:
			if not seen.has(z.id):
				seen[z.id]=true
				check(mine.world.length2(z.shape.p,e.home)<400.,label+" 起点来自当前地图")
			peak=maxi(peak,z.count)
		if step==ceili(release*31.):restore_timeline()
		if (i==23 and k==2 and step==153) or (i==12 and k==0 and step==64):restore_timeline()
		samples+=1
	contacts+=mine.field.history.size()
	check(e.aggro and (u.mode!="action" or u.counter>original) and (not seen.is_empty() or (i==23 and k==6)),label+" 播完单招")
	if i==10:
		check(u.p.distance_to(e.home+axis*14.1)<.05,label+" 正确端点")
		sim(400)
		check(u.p.distance_to(e.home)<.05,label+" 反向行驶")
	if i==23 and k==8:check(not mine.world.blocks.is_empty(),"临时落石")
	if i not in [14,20]:check(peak<=1,label+" 一段只扣一次")
	mine.disengage(e)
	check(mine.field.list.is_empty() and mine.field.buds.is_empty() and mine.world.blocks.is_empty() and not e.has("abyss_record"),label+" 清理")
	moves+=1

func reactions():
	build(9,X)
	check(mine.mimic_near() and mine.use_mimic() and not mine.use_mimic() and u.pose_clip=="reveal","宝箱怪只唤醒一次")
	sim(15)
	check(d.hp==10000.,"唤醒无伤")
	build(8,X)
	e.aggro=true
	mine.director.begin(u,0)
	sim(13)
	c._damage_enemy(e,1.,false,true)
	check(mine.field.list.is_empty() and u.pose_clip=="extinguish","熄灯取消伤害")
	build(19,X)
	e.aggro=true
	c._damage_enemy(e,e.hp*.5)
	check(u.roars==0 and not u.pending,"半血不触发狂暴")
	c._damage_enemy(e,.01)
	check(u.roars==1 and u.pose_clip=="rage","低于半血咆哮")
	sim(104)
	check(u.enraged,"狂暴生效")
	build(23,X)
	sim(2)
	mine.director.begin(u,2)
	sim(135)
	check(not mine.field.buds.is_empty(),"存在可破坏晶簇")
	var bud=mine.field.buds.front()
	mine.hit_objects(1.,X,bud.pos+UP*.85-X*.6)
	check(bud.dead and d.kills==0,"临时晶簇不计入奖励")
	c._damage_enemy(e,e.hp*.7)
	check(u.phase==3 and mine.field.list.is_empty() and mine.field.buds.is_empty(),"跨阶段清场")
	c._damage_enemy(e,e.hp*2.)
	check(e.dead and not mine.by_id.has(e.id) and mine.falling.size()==1,"击败后脱离判定，播放死亡")
	sim(240)
	check(mine.falling.is_empty() and mine.units.is_empty(),"死亡模型回收")

func test():
	await physics_frame
	for i in DB.IDS:
		for k in DB.ROWS[i][7].size():cast(i,k)
		await process_frame
	cast(10,0,-Z)
	reactions()
	print("Abyss live casts=",moves," samples=",samples," contacts=",contacts," checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)
