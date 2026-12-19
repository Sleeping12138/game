extends RefCounted
## Meter units, action durations in seconds. Nothing scales with the player's level or elapsed time.
const TYPES = {
	"slime": {"title":"泥团怪","rank":0,"hp":22,"armor":0,"speed":1.65,"sight":6.2,"leash":10,"r":.44,"h":.94,"trigger":2.85,"move":"pounce"},
	"guard": {"title":"骷髅卫兵","rank":0,"hp":46,"armor":8,"speed":2.48,"sight":7.8,"leash":13,"r":.37,"h":1.75,"trigger":1.7,"move":"sword"},
	"archer": {"title":"骷髅弓手","rank":0,"hp":30,"armor":2,"speed":1.93,"sight":9.3,"leash":12,"r":.37,"h":1.72,"trigger":8.9,"move":"arrow"},
	"bat": {"title":"钟楼蝠","rank":0,"hp":24,"armor":0,"speed":3.23,"sight":8,"leash":14,"r":.31,"h":.78,"trigger":3.35,"move":"dive"},
	"mushroom": {"title":"火药蘑菇","rank":0,"hp":26,"armor":0,"speed":2,"sight":6.8,"leash":10,"r":.42,"h":1.22,"trigger":1.88,"move":"boom"},
	"knight": {"title":"断旗骑士","rank":1,"hp":122,"armor":16,"speed":2.65,"sight":9,"leash":15,"r":.65,"h":2.75,"trigger":7.1,"move":"rush"},
	"mage": {"title":"守墓术士","rank":1,"hp":104,"armor":6,"speed":2.05,"sight":9.3,"leash":14,"r":.51,"h":2.9,"trigger":8.6,"move":"orb"},
	"boss": {"title":"王城守门人","rank":2,"hp":390,"armor":12,"speed":2.75,"sight":32,"leash":32,"r":.88,"h":3.58,"trigger":8.8,"move":"sweep"}
}
# wind: preparation, duration: action, rest: recovery, radius: horizontal reach or half-width.
const ATTACKS = {
	"pounce": {"wind":.59,"duration":.43,"rest":1.28,"radius":1.12,"height":.88,"damage":6},
	"sword": {"wind":.52,"duration":.19,"rest":1.12,"radius":2.1,"height":1.27,"damage":9},
	"arrow": {"wind":.66,"duration":.1,"rest":1.62,"radius":.13,"height":0,"damage":7},
	"dive": {"wind":.5,"duration":.42,"rest":1.35,"radius":1.13,"height":1.11,"damage":6},
	"boom": {"wind":1.14,"duration":.12,"rest":0,"radius":3.18,"height":2.15,"damage":16},
	"rush": {"wind":1.05,"duration":.55,"rest":1.4,"radius":1.18,"height":2.84,"damage":14},
	"quake": {"wind":.94,"duration":.22,"rest":1.55,"radius":3.95,"height":.67,"damage":13},
	"orb": {"wind":.89,"duration":.25,"rest":1.44,"radius":.35,"height":0,"damage":11},
	"blink": {"wind":.66,"duration":.17,"rest":.47,"radius":.95,"height":0,"damage":0},
	"call": {"wind":1.31,"duration":.17,"rest":1.42,"radius":.88,"height":0,"damage":0},
	"sweep": {"wind":.84,"duration":.22,"rest":1.26,"radius":3.58,"height":1.33,"damage":13},
	"charge": {"wind":1.08,"duration":.61,"rest":1.53,"radius":1.48,"height":3.27,"damage":17},
	"shock": {"wind":1.14,"duration":1.16,"rest":1.35,"radius":10.8,"height":.67,"damage":15},
	"combo": {"wind":.92,"duration":.72,"rest":1.65,"radius":3.24,"height":1.22,"damage":9}
}
const LEVEL_STEP = .18
const PHASES = [.6,.3]
const MIND_INTERVAL = .14
const SWING_BEGIN = .12
const SWING_END = .34
const SWORD_HEIGHT = 1.65
const SWORD_BASE = .16
const SWORD_DOT = .26
const SPIKE_DAMAGE = 14.0
const SPIKE_COOLDOWN = 1.05
const SPIKE_RADIUS = .95
const SPIKE_HEIGHT = .75
const WAVE_SPEED = 12.0
const WAVE_RANGE = [5.6,8.4,8.4]
const WAVE_DAMAGE = 1.5
const SPIN_RANGE = [2.68,2.68,3.8]
const SPIN_TIME = [1.35,2.18,2.18]
const SPIN_INTERVAL = .36
const SPIN_DAMAGE = .56
const DASH_RANGE = [3.45,5.3,5.3]
const DASH_DAMAGE = 1.33
const DASH_SPEED = 15.0
const STUN = 1.24
const ROAR_TIME = [5.0,7.0,7.0]
const ROAR_RANGE = 5.0
const ROAR_POWER = .56
const ROAR_ARMOR = .25
