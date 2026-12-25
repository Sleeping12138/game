extends RefCounted
## Shared by the board icons and the real-time sword, wake and contact effects.
const TEAL := "43dfde"
const FIRE := "fb8b5c"
const SKY := "7cc6ff"
const MINT := "6ee8b2"
const AMBER := "ffbf61"
const LILAC := "bb9fee"
const BLOOD := "ee5f71"

# Each row follows the saved route order in growth.gd.
# Entries are the icon mask name and its sRGB ink.
const BRANCHES := {
	"spin":[["vortex",MINT],["blades",FIRE],["feather",SKY]],
	"blood":[["drain",BLOOD],["fury",FIRE],["flame",LILAC]],
	"flurry":[["slashes",AMBER],["echo",LILAC],["fan",SKY]],
	"launch":[["rise",AMBER],["drop",FIRE],["break",TEAL]],
	"roar":[["horns",FIRE],["shield",AMBER],["sink",LILAC]],
	"wave":[["rift",TEAL],["lava",FIRE],["stone",AMBER]],
	"dash":[["ram",AMBER],["rush",FIRE],["rush_echo",SKY]],
	"gravity":[["meteor",FIRE],["bolt",LILAC],["quake",AMBER]],
	"blink":[["flash",SKY],["portal",LILAC],["sheathe",AMBER]],
	"arc":[["rays",TEAL],["curve",SKY],["moon",LILAC]],
	"dance":[["swords",AMBER],["twins",SKY],["execute",BLOOD]],
	"step":[["shade",LILAC],["hunt",AMBER],["wind",MINT]],
	"gather":[["vacuum",TEAL],["cross",AMBER],["tear",BLOOD]],
	"plunge":[["spikes",AMBER],["vault",SKY],["crush",FIRE]],
	"triple":[["stack",AMBER],["swordstar",SKY],["endless",TEAL]]
}

const BOOK=preload("book.gd")
static func pigment(id:int, branch:int) -> Color:
	if id<1 or id>15 or branch<0 or branch>2:return Color.WHITE
	return Color(BRANCHES[BOOK.IDS[id]][branch][1])
