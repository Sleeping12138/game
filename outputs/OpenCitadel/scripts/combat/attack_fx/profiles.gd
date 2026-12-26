extends RefCounted
## Floor and species are stable art IDs. Each row holds shell, accent,
## signature debris and motion in roster order. Summons keep their own key.
const ROWS = {
	101: [Color("57cc56"), Color("ddff78"), "moss", ["leap", "curl"]], # 苔藓史莱姆
	102: [Color("dd547b"), Color("fff599"), "bubble", ["tongue", "splash"]], # 沼泽巨蛙
	103: [Color("b144c8"), Color("e4ff51"), "spore", ["mist", "bloom"]], # 剧毒蘑菇怪
	104: [Color("7171ff"), Color("89fff1"), "web", ["bolt", "pinch"]], # 剧毒蜘蛛
	105: [Color("f07c1d"), Color("fff695"), "plate", ["slash", "guard"]], # 哥布林战士
	106: [Color("60bc45"), Color("f5ff93"), "barb", ["bolt", "bolt"]], # 哥布林弓箭手
	107: [Color("db1b28"), Color("ff9639"), "claw", ["rush", "rake"]], # 幽暗狼人
	108: [Color("84902b"), Color("ffd359"), "thorn", ["lash", "root"]], # 枯木树精
	109: [Color("f9990e"), Color("fff6a8"), "needle", ["rush", "slip"]], # 巨型毒蜂
	110: [Color("7241d0"), Color("e4b7ff"), "quill", ["bolt", "dive"]], # 诅咒乌鸦
	111: [Color("b94b21"), Color("ffd65c"), "tusk", ["rise", "rush", "whip"]], # 荆棘野猪骑士
	112: [Color("5937bd"), Color("ff89f0"), "knot", ["pinch", "lattice", "brood"]], # 剧毒蛛母
	113: [Color("cb672f"), Color("ffe1a7"), "rock", ["smash", "wave", "lob"]], # 岩石巨人
	114: [Color("d49523"), Color("fffed7"), "bell", ["bolt", "ward", "chime"]], # 哥布林圣母
	115: [Color("37d99d"), Color("ffe974"), "antler", ["bough", "rush", "roots", "aisle", "crown", "phantom"]], # 幽林鹿神·莫尔加斯
	116: [Color("15c681"), Color("cdff39"), "scale", ["bite", "bolt"]], # 翡翠双头蛇
	117: [Color("e72220"), Color("ffb13e"), "axe", ["chop", "enrage"]], # 哥布林狂战士
	118: [Color("b9862f"), Color("edff80"), "sickle", ["slash", "cross"]], # 枯叶螳螂
	119: [Color("246dff"), Color("5cffff"), "spark", ["bolt", "surge"]], # 雷纹蝾螈
	120: [Color("8527ad"), Color("fce266"), "stitch", ["bolt", "lattice"]], # 诅咒稻草人
	121: [Color("a21e44"), Color("ff8453"), "paw", ["fault", "leap", "roar", "enrage"]], # 诅咒熊王
	122: [Color("4757b4"), Color("92fffa"), "chain", ["lash", "reel", "knell", "soul"]], # 丧钟守林人
	123: [Color("a852c0"), Color("f8d9ff"), "tooth", ["bite"]], # 幼蛛
	201: [Color("bd572f"), Color("ffd771"), "tooth", ["dash"]], # 噬矿鼠
	202: [Color("663ff6"), Color("7deaff"), "wing", ["dive"]], # 晶翼蝙蝠
	203: [Color("28c4b2"), Color("d6ff9a"), "bubble", ["slime"]], # 晶壳蜗牛
	204: [Color("d06624"), Color("fff2b2"), "auger", ["drill"]], # 铁爪鼹鼠
	205: [Color("ed9226"), Color("fffc68"), "tusk", ["pinch"]], # 食金甲虫
	206: [Color("51a277"), Color("e4ff8d"), "spine", ["lash"]], # 岩缝蜈蚣
	207: [Color("df5214"), Color("ffdf67"), "pick", ["slash", "smash"]], # 失心矿工
	208: [Color("14abc5"), Color("aaffcf"), "lamp", ["flare"]], # 矿灯幽魂
	209: [Color("cf2445"), Color("ffd344"), "coin", ["dash", "tongue"]], # 宝箱怪
	210: [Color("c7460a"), Color("ffe86b"), "rail", ["ram"]], # 暴走矿车
	211: [Color("1886da"), Color("69fffb"), "fin", ["dive"]], # 地底盲鱼
	212: [Color("396bce"), Color("ffcb6d"), "ore", ["lob", "volley"]], # 掷石水獭
	213: [Color("ab3dea"), Color("ffcaff"), "eye", ["ray"]], # 浮游晶眼
	214: [Color("97b631"), Color("f5ff6d"), "spore", ["mist"]], # 瓦斯气囊兽
	215: [Color("e6487d"), Color("66e7ff"), "gear", ["spin"]], # 磁力齿轮怪
	216: [Color("b36e3b"), Color("ffe596"), "plate", ["roll", "lash", "quake"]], # 裂山穿山甲
	217: [Color("9027eb"), Color("ff7ee7"), "scythe", ["cross", "stab", "slash"]], # 紫晶巨蝎
	219: [Color("6685d2"), Color("f2ffff"), "fist", ["smash", "leap", "lob", "quake"]], # 白鬃穴猿
	220: [Color("f94c13"), Color("ffec50"), "slag", ["jet", "rain", "rush"]], # 熔金炉兽
	221: [Color("29cfd1"), Color("ff82fe"), "prism", ["ray", "converge", "reel"]], # 千面棱镜
	222: [Color("1e8fb7"), Color("e9ffeb"), "pincer", ["rush", "pinch", "smash"]], # 深潭巨钳蟹
	223: [Color("6844f5"), Color("75faff"), "crystal", ["volley", "spike", "bud", "fission", "laser", "fall", "pulse", "resonate", "collapse"]], # 矿脉之心·奥瑞斯
	301: [Color("ff3010"), Color("ffc847"), "flame", ["bolt", "blink"]], # 赤焰小恶魔
	302: [Color("c53428"), Color("ffaf2c"), "scale", ["bite", "roll", "lash"]], # 黑曜熔鳄
	303: [Color("f86204"), Color("eefd53"), "seed", ["volley", "bomb"]], # 爆炎南瓜魔
	304: [Color("de2523"), Color("ffd148"), "fangs", ["bite", "jet"]], # 地狱三头犬
	305: [Color("f15819"), Color("ffde76"), "hoof", ["rush", "rise"]], # 炽蹄火驹
	306: [Color("ef420f"), Color("ffff92"), "fist", ["jab", "punch"]], # 烈焰独眼魔
	307: [Color("ff862a"), Color("fff6bf"), "vane", ["gust", "kindle"]], # 风箱小鬼
	308: [Color("ab463d"), Color("fbc783"), "plate", ["pinch", "mend"]], # 铸铁陶俑
	309: [Color("d82b1b"), Color("ffd55b"), "seal", ["stamp", "seal"]], # 烙印匠
	310: [Color("d68c35"), Color("c0eeff"), "spear", ["lance", "slash"]], # 无头禁卫
	311: [Color("d3105e"), Color("ffbb51"), "hoop", ["spin", "slash"]], # 流火舞姬
	312: [Color("ee501f"), Color("fff89b"), "barb", ["bolt", "ram"]], # 赤铜弩炮
	313: [Color("c61e3e"), Color("ffe5bd"), "shear", ["pinch", "cross"]], # 活体剪刀
	314: [Color("d44631"), Color("fbbf7c"), "chain", ["hook", "reel"]], # 锁链狱卒
	315: [Color("c12e8d"), Color("ffd659"), "sword", ["slash", "kindle"]], # 噬火魔剑
	316: [Color("be3616"), Color("7df4ff"), "oar", ["lash", "bolt", "slip"]], # 熔河摆渡人
	317: [Color("fd4c0c"), Color("fffe83"), "anvil", ["fault", "chop", "rise", "forge"]], # 黑砧牛魔
	318: [Color("f95816"), Color("ffb96a"), "fin", ["leap", "geyser", "smash"]], # 熔河巨鲸
	319: [Color("c32129"), Color("ffb940"), "shackle", ["spin", "hook", "chop", "link"]], # 断链行刑官
	320: [Color("eb461a"), Color("ffe696"), "sword", ["volley", "shift", "converge", "reel"]], # 百兵魔匣
	321: [Color("c50361"), Color("ff88be"), "heart", ["whip", "charm", "blink", "cage"]], # 炼狱魅魔
	322: [Color("d94015"), Color("ffea64"), "tusk", ["bite", "mist", "ram", "ward"]], # 兽面吞火门
	323: [Color("fb5415"), Color("fff0aa"), "shield", ["guard", "rush", "link", "enrage"]], # 赤焰双生子·盾兄
	324: [Color("ff410e"), Color("ffe456"), "feather", ["wing", "volley", "beak", "brand", "dive", "rain", "halo", "vortex", "sky", "pursuit", "sun", "rebirth"]], # 焚冠不死鸟·烬翎
	325: [Color("ef195a"), Color("ffc876"), "sabre", ["slash", "cross", "link", "enrage"]], # 赤焰双生子·刃弟
	401: [Color("e54339"), Color("f6e8c9"), "paper", ["mark", "cross", "pinch"]], # 剪影纸童
	402: [Color("b51630"), Color("ffd4be"), "katana", ["ward", "draw", "stab"]], # 无头刀客
	403: [Color("f32250"), Color("ffc877"), "rib", ["spin", "slip", "pinch"]], # 赤伞妖
	404: [Color("d01554"), Color("ff9974"), "lily", ["bloom", "bud", "wilt"]], # 彼岸花姬
	405: [Color("16aaab"), Color("ffe2ac"), "oar", ["lane", "splash", "lash"]], # 渡魂船夫
	407: [Color("8237ce"), Color("88ffee"), "dream", ["mark", "inhale", "jab"]], # 食梦貘
	408: [Color("d82936"), Color("ff9a77"), "bow", ["dash", "rise", "scream"]], # 红盖头怨童
	409: [Color("2379be"), Color("fff4df"), "porcelain", ["tear", "mend", "smash"]], # 泣血瓷偶
	410: [Color("e6174d"), Color("ffa6be"), "sleeve", ["silk", "weave", "lash"]], # 赤衣舞伎
	411: [Color("d07b29"), Color("fff288"), "censer", ["ward", "ash", "ram"]], # 拜月香炉兽
	412: [Color("d33029"), Color("72ffea"), "scale", ["whirl", "surf", "rush"]], # 人面锦鲤
	413: [Color("c8863c"), Color("fffddd"), "strip", ["gather", "stomp", "kick"]], # 送葬纸马
	414: [Color("305fae"), Color("b6ffff"), "tear", ["dirge", "fall", "smash"]], # 哭丧婆
	415: [Color("ba3631"), Color("fce75d"), "mask", ["weave", "ram", "fall"]], # 镇魂傩面
	416: [Color("93283e"), Color("ffb74d"), "tassel", ["march", "hook", "stomp", "procession"]], # 鬼抬轿
	417: [Color("e51351"), Color("ffd1cf"), "stitch", ["weave", "scissors", "shift", "veil"]], # 剥皮绣娘
	418: [Color("65558e"), Color("edffff"), "yin", ["shift", "pinch", "writ", "link"]], # 无常双使
	419: [Color("117ab5"), Color("61fff3"), "trident", ["flood", "splash", "lance", "surf"]], # 镇河夜叉
	420: [Color("b01a65"), Color("ff9b6b"), "iris", ["glare", "bud", "bloom", "petals"]], # 百目肉莲
	421: [Color("b11722"), Color("ffdd83"), "brush", ["dot", "circle", "stamp", "draw"]], # 司命判官
	422: [Color("d90737"), Color("ffc259"), "crown", ["silk", "pearls", "veil", "march", "dual", "mirror", "lily", "oath", "procession", "eclipse", "weep", "sleep"]], # 血河新娘·绛离
}
