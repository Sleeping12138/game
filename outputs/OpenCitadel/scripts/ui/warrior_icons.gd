extends RefCounted
## The in-game bar and the master use the same atlas frames, keyed by save ID.
const RUNES = preload("res://assets/ui/skill_bar/runes.svg")
const SWORDS = preload("res://assets/ui/skill_bar/sword_arts.svg")
const ORIGINAL = {"wave":0,"spin":1,"dash":2,"roar":3}
const ARTS = {"blood":0,"flurry":1,"launch":2,"gravity":3,"blink":4,"arc":5,
	"dance":6,"step":7,"gather":8,"plunge":9,"triple":10,"storm":11}

static func draw(h,id:String,box:Rect2,tint:Color=Color.WHITE):
	if ORIGINAL.has(id):
		h.draw_texture_rect_region(RUNES,box,Rect2(ORIGINAL[id]*192,0,192,192),tint)
	else:
		var index:int=ARTS[id]
		h.draw_texture_rect_region(SWORDS,box,Rect2((index%4)*192,(index>>2)*192,192,192),tint)
