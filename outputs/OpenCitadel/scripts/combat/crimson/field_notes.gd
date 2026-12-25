extends RefCounted
## Notes describe the playable trial. Stats and move names come from the roster.
const Timing=preload("res://scripts/combat/crimson/patterns.gd")
const NOTES={
	1:["石庭外沿","方头纸人把乌铁剪张到两臂宽。","白纸记下你的旧位置。等脚下的圈停住，走出去再回头出剑。"],
	2:["石桥对岸","刀客提起木首，面盔里两点白光定住。","看清眼光指向，往侧面避开拔刀的直道。"],
	3:["红枫岔路","油纸伞竖起伞骨，白瓷眼盯住落点。","落伞后黑腿还在原处。趁瓷眼转白前挑飞黑腿，就能阻止换位。"],
	4:["神树背坡","花姬扎根不动，长蕊先收紧，外瓣随后绽开。","外圈亮起时靠近花心。等外瓣立起，退到内圈外。"],
	5:["血河上游","船头垂着三枚铜钱，横起的长篙指向浅岸。","沿岸横移，等竹篙推出后从船侧还手。"],
	7:["枫林商道","长鼻扬起，食梦貘开始嗅探脚下的气息。","停步 0.35 秒或转到背后可断开灰气。若被封滚，普攻命中貘即可解除。"],
	8:["红枫花径","红盖头下伸出一双小鞋，掀起盖头才露出瓷面。","连踢有两下。先向侧面走，第二脚落下后再近身。"],
	9:["石庭北阶","瓷偶捧起血珠，为附近受伤的同伴补瓷。","抢先踩碎血珠，或在瓷偶准备吹出血珠时普攻打断。"],
	10:["钟楼古道","舞伎挥开长袖，铜刃绕着身前划出半圈。","舒袖时贴身避开刃口。双袖交叉时走出两条平行线。"],
	11:["钟楼外围","香炉兽停步纳火，随后压低炉嘴。","站进它身旁的月光半秒，能截断蓄火。趁炉盖打开再进攻。"],
	12:["血瀑下潭","人面锦鲤摇动长须，先起旋涡，再翻出黑鳞。","在浅岸打它。水面转动时先离开涡心，再横向避开窄浪。"],
	13:["石桥南坡","纸马散开又聚拢，落地时四蹄一起踏下。","散形时追着红缰绳打马头，能取消落蹄。也可在四蹄落地时起跳。"],
	14:["神社山道","哭丧婆举帕长恸，哭声削弱近处的攻击。","先退出哭声范围。手帕拧紧时，离开泪水的落点。"],
	15:["彼岸花圃","傩面悬在半空，喜、怒、哀三张脸轮换。","喜面吐出两道纸钱，怒面直冲。哀面的两滴泪之间有空隙。"],
	16:["石桥外的宽道","四名纸轿夫齐抬左脚，整座花轿共用一条生命。","横移避开轿杠。落轿先砸中心，再砸四角，等第二次震地再靠近。"],
	17:["花海残碑","绣娘翻出血绸，用巨剪合住前方的扇环。","真身脚下有影，腰间的线轴会转。击中真身能破替身，三圈嫁衣都从同一侧缺口穿过。"],
	18:["断门古道","黑使与白使共用生命，进退方向相反。","三次命中同一位会引出合符。等两人靠拢，再换打另一位，能让双使一起跪地。"],
	19:["血瀑石岸","夜叉横起三叉戟，三道水刃同时向前。","走进水刃之间的空隙。两侧翻浪时，换到刚扫过的半边。"],
	20:["神树后的空地","花盘固定在根座上，外瓣张开时一排眼睛同时睁开。","注视时背向花盘。普攻可打掉根瘤，重击花盘可令三枚一起萎缩。两轮落瓣有一处共同空隙。"],
	21:["钟楼前庭外围","朱笔点下一块墨迹，随后以墨迹为圆心画牢。","点名时离开脚下的圈。画牢只伤环边，可走回墨迹中央。"],
	22:["月下钟楼","盖头落下，石面醒来。最后，长发在庭心扎根。","无冠倒影沿旧方向出手。到三瓣光斑站满 0.45 秒解契，再打白瓷影子。最后三道血潮走白花夹道。"]
}

static func draw(h,o:Vector2,x:float,info:Dictionary):
	var row:Array=NOTES[info.id]
	h.tx(x,o.y+117,info.name,26,h.GOLD)
	h.tx(x+259,o.y+117,["普通","精英","首领"][info.rank]+"    生命 %d    护甲 %d"%[info.hp,info.armor],18,h.GREEN)
	h.draw_line(Vector2(x,o.y+156),o+Vector2(1048,156),h.EDGE,1.)
	h.tx(x,o.y+194,"出没",18,h.GOLD)
	h.tx(x+113,o.y+194,row[0],18,h.PAPER)
	h.para(x,o.y+233,row[1],562,18,h.MUTED)
	if info.rank==2:
		for i in 3:
			var y:=o.y+319.+i*49.
			h.tx(x,y,["迎亲","怨嫁","血月降临"][i],18,h.GOLD)
			h.tx(x+113,y,"    ".join(info.moves.slice(i*4,i*4+4)),17,h.PAPER)
	else:
		h.tx(x,o.y+319,"招式",18,h.GOLD)
		h.tx(x,o.y+377,"起手",18,h.GOLD)
		for i in info.moves.size():
			var at:float=x+113.+i*111.
			h.tx(at,o.y+319,info.moves[i],18,h.PAPER)
			var cue:String="%.2f 秒"%Timing.PREPARE[info.id][i]
			if info.id==4 and i==2:cue="重击触发"
			if info.id==18 and i==3:cue="三击触发"
			h.tx(at,o.y+377,cue,17,h.MUTED)
	h.draw_line(Vector2(x,o.y+457),o+Vector2(1048,457),h.EDGE,1.)
	h.tx(x,o.y+492,"应对",18,h.GOLD)
	h.para(x,o.y+526,row[2],559,18,h.GREEN)
	_drops(h,x,o.y+594,info.id)

const CourtLoot = preload("res://data/crimson_loot.gd")
const Items = preload("res://data/adventure.gd")
const Icons = preload("res://scripts/ui/bag_icons.gd")

static func _drops(h,x:float,y:float,id:int):
	var key:="crimson_%02d"%id
	var normal:bool=key in CourtLoot.NORMAL
	var drops:Array=[CourtLoot.NORMAL[key][0]] if normal else CourtLoot.ELITES.get(key,CourtLoot.BRIDE)
	h.tx(x,y,"专属装备" if id==22 else "掉落",17,h.GOLD)
	for i in drops.size():
		var item:String=drops[i]
		var at:=x+85.+i*161.
		var gear:bool=item in Items.EQUIPMENT
		var label:String=Items.EQUIPMENT[item].title if gear else CourtLoot.TROPHIES[item]
		if normal:label+="   %d%%"%CourtLoot.NORMAL[key][1]
		h.draw_texture_rect(Icons.icon(item),Rect2(at,y-20.,40.,40.),false)
		h.tx(at+44.,y,label,16,h.GOLD if gear else h.PAPER,116.)
