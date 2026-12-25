extends RefCounted
## Eight 20px inventory-scale sprites. Transparent 4-neighbour ink silhouette.
## Each glyph uses a flat, limited ink palette. Rows start at the upper left.
const SIZE := 20
const INK := Color("171526")
const PALETTE := {
	"#":"171d2a",
	"W":"fffdf2","i":"b9ceda","s":"758ca4","d":"405470",
	"p":"ffb9a2","R":"ed554e","r":"9d2d43","o":"be6038",
	"G":"ffcd59","Y":"fff2a1","b":"925739",
	"a":"a7f6ff","C":"34c8f2","B":"2873c7","u":"244580",
	"L":"c0ef86","g":"56bf77","h":"278465",
	"f":"e8c7ff","V":"b38bfb","v":"684496","P":"ff7690","z":"c2386b"
}
const GLYPHS := {
	"hp":[
		"..ppRR...ppRR",
		".pWWRRR.pRRRRr",
		"pWWRRRRRRRRRRRr",
		"pWRRRRRRRRRRRRr",
		"pRRRRRRRRRRRRRr",
		"RRRRRRRRRRRRRrr",
		"rRRRRRRRRRRRRrr",
		".rRRRRRRRRRRrr",
		"..rRRRRRRRRrr",
		"...rRRRRRRrr",
		"....rRRRRrr",
		".....rRRrr",
		"......rrr",
		".......r"],
	"def":[
		"......WW",
		"...WWWiiWWW",
		"WWWiiWiiWiiWWW",
		"WiCCBWiiWBBBii",
		"WiCCBWiiWBuuii",
		"WiCBBWiiWBuuii",
		"WiCBBWiiWBuuii",
		"WiBBBWiiWBuuii",
		"WiBBBWiiWuuuii",
		".WiBBWiiWuuisi",
		".WiBBWiiWuuisi",
		"..WiBWiiWuisd",
		"...WiWiiWis",
		"....Wiiiss",
		".....Wiss",
		"......is"],
	"atk":[
		"..............WW",
		".............WWi",
		"............WWii",
		"...........WWiis",
		"..........WWiis",
		".........WWiis",
		"........WWiis",
		"...Y...WWiis",
		"...YG.WWiis",
		"....YGWiis",
		".....YGGs",
		"....bbGGG",
		"...ob..oGG",
		"..ob.....o",
		".YG",
		".Go"],
	"haste":[
		".........YYYYYY",
		"........YWWWYG",
		".......YWWWYG",
		"......YWWWYG",
		".....YWWWYG",
		"....YWWWYYYYYYY",
		"...YYYYWWWWWWG",
		".......YWWWYG",
		"......YWWWYG",
		"......YWWYG",
		".....YWWYG",
		".....YWYG",
		"....YWYG",
		"....YYG",
		"...YG",
		"...G"],
	"mp":[
		"....GGGGGG",
		"....oooooo",
		"....Waiiii",
		".....Wiis",
		".....Wiis",
		"...WWa..iis",
		"..Wa......is",
		".Wa..aa....is",
		".WaCCCCCaaaCs",
		"WaWWCCCCCCCBas",
		"WaWCCCCCCCBBas",
		"WaCCCCCCCBBBas",
		".WaCCBBBBBBis",
		".WaBBBBBBBuis",
		"..iaBBBBuuis",
		"...iaaaaaas",
		"....ssssss"],
	"luck":[
		".....LL.LL",
		"....LLggggg",
		"....Lgggggh",
		"....Lgggggh",
		".LL..ggggh..LL",
		"LLgg..ggh..Lggg",
		"Lgggg..h..Lgggh",
		".ggggg.W.ggggh",
		"Lgggg..g..ggggh",
		"gggg..Lgg..gghh",
		".hh..Lgggh..hh",
		"....Lgggggh",
		"....ggggggh.g",
		"....ggghggh.hg",
		".....hh.hh...hg",
		"..............h"],
	"crit":[
		"......fff",
		"....fffWfff",
		"...fWffVfffV",
		"..fWVVVvVVVvV",
		".fVVv.....vvvV",
		".fVv...W...vvV",
		"fVV...WWW...vVV",
		"Wfv..WWWWW..vfW",
		"fVV...WWW...vVV",
		".fVv...W...vvV",
		".VVvv.....vvvV",
		"..VVVVVvVVVvv",
		"...VVVvfVvvv",
		"....vvvWvvv",
		"......VVV"],
	"mult":[
		".........P",
		"..P.....PP",
		"..PP....PP...P",
		"...PP..PWP..PP",
		"...PWPPWWPPPP",
		"...PWWWWWWWP",
		"..PPWWWWWWPPPPP",
		"PPWWWWWWWWWPPz",
		"..PPWWWWWWPz",
		"...PWWWWWWPP",
		"...PWWPPWWPPP",
		"..PWPP.PWP..zP",
		"..PP...PPz",
		".P.....Pz",
		".......z"],
	"sprout":[
		"............LL",
		"..........LLLg",
		".........LLggg",
		"........LLg.gg",
		".LLL....Lg.ggh",
		".LgLL...g.ggh",
		"..LgLL..g.h",
		"..gg.Lg.g",
		"...hg.g.g",
		".....hg.g",
		".......Lg",
		".......Lg",
		".......gh"],
	"stone":[
		"...sssssssss",
		"..ssiiissssss",
		".ssiiisssssiis",
		".siisssddsssis",
		"ssisssddddsssss",
		"sssssddddddssss",
		"dsssddddddddssd",
		"ddddddddddddddd",
		"dddddd#ddddddd#",
		"ddddd###ddddd##",
		"#dddd####ddd###",
		"##dd######dd##"],
	"moss":[
		".......ggggg",
		".....gggghhhgg",
		".....ghh...hgh",
		"....gh......gh",
		"....gh.......h",
		"....h...ggg",
		".......ggghh",
		"......gghh.h",
		".......h"]
}

static var _cache := {}

static func stamp(h, key:String, center:Vector2, side:int, tint:=Color.WHITE):
	var token := key + str(side)
	if not _cache.has(token):
		var img := sprite(key)
		img.resize(side,side,Image.INTERPOLATE_NEAREST)
		_cache[token] = ImageTexture.create_from_image(img)
	h.draw_texture(_cache[token], (center-Vector2.ONE*side*.5).round(),tint)

static func sprite(id:String) -> Image:
	var frame := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	var rows:Array = GLYPHS[id]
	var width := 0
	for row in rows: width = maxi(width,row.length())
	var origin := Vector2i((SIZE-width)>>1,(SIZE-rows.size())>>1)
	for y in rows.size():
		for x in rows[y].length():
			var code:String = rows[y][x]
			if code==".": continue
			var pos := origin+Vector2i(x,y)
			for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if frame.get_pixelv(pos+dir).a==0.: frame.set_pixelv(pos+dir,INK)
			frame.set_pixelv(pos,Color(PALETTE[code]))
	return frame
