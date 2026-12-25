extends RefCounted
## Local balance for a level-one warrior and the rust sword. Rows follow
## the design numbers. Values in metres, seconds and unmitigated HP.
const IDS=[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,19,20,21,22,23]
const MATCHES=[[11,12],[4,13],[10,7],[3,14],[1,1,1],[19],[23]]
const MATCH_NAMES=["瀑布浅滩","柱岩窄道","旧矿轨道","发光矿区","鼠群轮扑","精英平台","晶核大厅"]
# life, armour, speed, body capsule r/h, initial preferred distance, rest,
# base damage by move, contact sheet family
const ROWS={
	1: [25,0,3.65,.43,.89,3.42,1.03,[8],6],
	2: [27,0,3.2,.46,.98,5.45,1.15,[9],0],
	3: [40,6,1.28,.59,1.35,6.65,1.48,[7],0],
	4: [37,4,2.94,.52,1.27,5.8,1.23,[10],1],
	5: [40,9,2.13,.59,.89,2.14,.87,[11],1],
	6: [38,2,3.21,.4,.79,2.05,1.07,[10],6],
	7: [48,5,2.16,.56,1.8,2.16,1.1,[9,14],1],
	8: [25,0,2.36,.4,1.08,6.5,1.61,[11],3],
	9: [54,8,2.03,.79,1.44,3.26,1.01,[12,9],6],
	10:[65,10,0.,.87,1.92,16.,1.24,[13],1],
	11:[27,1,3.06,.5,.85,4.5,1.49,[9],2],
	12:[36,1,2.52,.49,1.45,7.1,1.35,[10,6],0],
	13:[30,2,2.26,.63,1.4,8.24,1.47,[11],0],
	14:[40,0,2.12,.75,1.51,3.48,1.51,[4],4],
	15:[43,7,2.13,.73,1.66,4.5,1.34,[11],7],
	16:[124,13,2.18,.89,1.58,7.6,1.1,[16,13,9],1],
	17:[116,10,2.32,1.02,1.64,3.45,1.04,[9,14,12],0],
	19:[164,9,2.46,1.24,3.9,7.9,1.15,[12,17,15,13],0],
	20:[146,15,1.73,1.35,2.91,6.4,1.09,[12,5,11],5],
	21:[106,5,1.9,.81,2.75,7.45,1.35,[13,12,8],7],
	22:[138,13,2.52,1.06,1.95,3.86,1.27,[13,10,15],2],
	23:[1100,12,0.,1.51,3.,20.,1.3,[8,10,9,11,13,11,0,13,12],8]
}
const APE_RAGE=.50
const RAGE_SPEED=1.28
const RAGE_TIMING=.82
const PHASE_2=.70
const PHASE_3=.35
const WEAK=1.65
const PULL=1.9
const SLOW=.68
const RETREAT_CD=5.25
const GAS_INTERVAL=.52
const HEAT_INTERVAL=.65
const MAX_MUD=2
const MIN_WALK=5.*SLOW
const FORM={1:"刹停",2:"坠地",3:"缩壳",4:"潜地",5:"卡颚",6:"盘身",7:"拔镐",8:"灭灯",9:"显形",10:"制动",11:"探头",12:"后撤",13:"露核",14:"泄压",15:"失速",16:"翻倒",17:"嵌针",19:"狂暴",20:"过热",21:"失准",22:"陷钳",23:"换阶段"}
const CLIP_NAMES={
	"idle":"待机","walk":"移动","hit":"受击","death":"死亡","brake":"刹停","roost":"倒挂","drop":"脱离",
	"glide":"滑翔","grounded":"坠地","retract":"缩壳","peek":"探头","submerge":"潜入","tunnel":"浅掘",
	"shake":"甩石","emerge":"出土","guard":"头甲防御","stuck":"卡住","cling":"贴壁","coil":"弯身",
	"pry":"拔镐","dim":"分火","extinguish":"灭灯","disguise":"伪装","reveal":"显形","ajar":"张口",
	"switch":"切换车灯","uncovered":"暴露晶核","surface":"浮出","slide":"滑回","submerged":"潜泳",
	"retreat":"后撤","huddle":"抱石","fetch":"捡石","aim":"锁定","exposed":"暴露","inflate":"充气",
	"deflate":"泄压","flat":"瘪囊","attract":"磁吸","stall":"失速","fallen":"侧翻","curl":"卷甲",
	"rolling":"滚动","overturned":"翻倒","winded":"喘息","right":"翻身","embedded":"嵌针",
	"unpin":"拔针","high_tail":"抬尾","rage":"咆哮","enraged":"狂暴","pant":"喘息","leap":"起跳",
	"hoist":"拔岩","overheat":"过热","cool":"散热","primed":"预热","misaligned":"失准","align":"归位",
	"buried":"陷钳","pull_free":"拔钳","sidestep":"横撤","split":"开裂","shed":"剥落",
	"phase_2":"裂变","phase_3":"共振","vulnerable":"弱点"
}
static func clip(k:int)->String:
	return "attack" if k==0 else "skill_"+str(k+1)
static func phase(ratio:float)->int:
	return 3 if ratio<=PHASE_3 else (2 if ratio<=PHASE_2 else 1)
static func biome(id:int)->String:
	if id==23:return "heart"
	if id==10:return "rails"
	if id in [11,12,22]:return "river"
	if id in [4,13,15]:return "pass"
	if id in [1,7,8,9,20]:return "mine"
	if id in [3,5,14,17,21]:return "geode"
	return "grotto"
