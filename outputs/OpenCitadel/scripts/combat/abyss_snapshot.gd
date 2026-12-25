extends RefCounted
## Scene ownership stays in the runtime. Save only data and restore links by
## event ID, including shared hit sets, released throws and destructible buds.
const KEYS=[
	"mode","age","life","until","cd","next","counter","phase","exposed","hurt","guard",
	"side","walk","moving","targetable","pose_clip","pose_start","pose_end","pose_to","pose_data",
	"stun","lift","vz","knock","retreat_cd","memory","sense","far","rear","close","blocked","wake",
	"enraged","pending","roars","heat","beams","extended","transition","special","last_shot","last_hit",
	"route","exit_path","path_wait"
]
const LINKS=["spot","projectile","rock"]

static func _data(item:Dictionary)->Dictionary:
	var record:=item.duplicate()
	record.erase("unit")
	record.erase("prop")
	return record

static func write(e:Dictionary,u,room):
	var record:Dictionary=e.get("abyss_record",{})
	for key in KEYS:record[key]=u.get(key)
	record.clip=u.current
	record.stamp=u.stamp
	var action:Dictionary=u.a.duplicate()
	for key in LINKS:
		if action.has(key):
			# An expired spot can still be used for the recovery pose.
			action[key]=_data(action[key])
	record.action=action
	record.events=[]
	for z in room.field.list:
		if z.unit==u and not z.expired:record.events.append(_data(z))
	record.buds=[]
	for b in room.field.buds:
		if b.unit!=u or b.dead:continue
		var bud:=_data(b)
		bud.shot=b.shot.id if b.shot!=null else 0
		record.buds.append(bud)
	record.blocks=[]
	for stone in room.world.blocks:
		if stone.unit==u:record.blocks.append(_data(stone))
	e.abyss_record=record

static func restore(e:Dictionary,u,room):
	var record:Dictionary=e.abyss_record
	e.erase("abyss_record")
	for key in KEYS:u.set(key,record[key])
	u.a=record.action
	var book=room.director.books[u.uid]
	book.a=u.a
	book.k=u.a.get("k",0)
	var live:={}
	var hits:={}
	if u.a.has("hits"):hits[u.counter]=u.a.hits
	for z in record.events:
		if not hits.has(z.cast):hits[z.cast]=z.hits
		z.hits=hits[z.cast]
		z.unit=u
		z.prop=null
		if z.has("thrown") and not z.on:
			room.field.mount_projectile(z)
			if is_instance_valid(z.prop):z.prop.position=z.point
		live[z.id]=z
		room.field.list.append(z)
	for key in LINKS:
		if u.a.has(key):u.a[key]=live.get(u.a[key].id,u.a[key])
	for bud in record.buds:
		bud.unit=u
		bud.shot=live.get(bud.shot,null)
		room.field.buds.append(bud)
	for stone in record.blocks:
		stone.unit=u
		room.world.blocks.append(stone)
	u.visible_pose(record.clip,record.stamp,room.world)
