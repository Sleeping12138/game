extends RefCounted
## Stable indices 1..15, 16 is U. Time is in simulation seconds.
const U=16
const TWO_HANDS=[6,8,14,U]
static func two_handed(id,chain):
	return id in TWO_HANDS or (id==15 and chain in [3,5])
const NAMES=["普攻","旋风斩","血嗜","连斩","挑飞","战争气怒","裂地斩","破军突击","重力一击","瞬斩","剑气斩","乱剑飞舞","快速位移","双重横斩","崩山刺","三叠斩","狂刃风暴"]
const TYPES=["","中","轻","中","轻","轻","重","重","重","轻","轻","重","轻","中","中","重","绝技"]
const HINT=["","水平旋转上升，卷起周围敌人。到达顶点后可接空中招式。","举剑 0.7 秒后燃血 10 秒。强化移速、攻速、攻击力和暴击率，无法主动关闭。","向前连续出剑 1.5 秒。空中命中能延缓双方下落。","从正面一剑挑过头顶，抛向身后约 3 米。","踏地震开四周敌人，落地后使其倒地 2 秒。","劈出 15 米地裂，沿途震起敌人，在尽头爆开。","一次按下，向前推行敌人，再折返回拉并横扫。","向前翻转两圈，自动前移约 6 米，落地冲击并击倒。","单手直刺，剑尖先行，穿敌 5 米。可存 2 次，遇墙停止。","每按一次释放一道穿透剑气。左右横斩后，第三道纵劈更宽。","锁定起手方向，在前方扇区内交错五斩，期间无敌。","向前突进，遇敌即停，可立即接下一招。无伤害。","先左后右各扫一剑，将敌人聚到面前，适合接旋风斩。","向前跃起，反握下刺。垂直震起落点附近的敌人，包括倒地目标。","连按三次。最后 0.25 秒可接，最后 0.10 秒完美衔接，下一剑增伤 30%。","竖剑蓄势，边走边挥出 11 剑。停顿后重劈震飞。期间霸体、减伤 80%。"]
const COST=[0,12,10,10,5,8,14,16,14,5,4,16,3,9,12,15,0]
const COOLDOWN=[0.,7.,25.,6.,4.,9.,10.,12.,10.,5.,3.,14.,3.,6.,8.,12.,0.]
const CAP={9:2,10:3}
const AIR=[3,8,9,10]
const DURATION=[0.,1.04,.70,1.50,.74,.79,1.03,1.49,1.16,.32,.39,1.32,.245,1.,1.10,.69,5.2]
const TRIPLE=[.67,.68,.86,.68,.86]
const TIME=[[],[.17,.31,.45,.59,.73],[],[.055,.207,.359,.511,.663,.815,.967,1.119,1.271,1.423],[.32],[.34],[.47],[.12,.64,1.23],[.26,.56],[.05],[.147],[.235,.425,.615,.805,.995],[],[.28,.746],[.79],[.31,.273,.53,.273,.53],[.88,1.38,1.78,2.10,2.42,2.74,3.06,3.38,3.70,4.02,4.40,5.02]]
const FAST=[.88,1.38,1.74,1.96,2.18,2.40,2.62,2.84,3.06,3.28,3.50,3.72,3.94,4.16,4.40,5.02]
const POWER=[[],[.55],[],[.38],[1.2],[1.2],[2.4,1.],[1.,1.,2.],[1.,1.,4.5],[1.],[.9,.9,1.5],[.95],[],[1.],[2.5],[2.,3.,5.,3.,5.],[1.5,1.2,6.]]
const REACH=[0.,3.,0.,2.8,2.55,5.,15.,8.,6.,5.,14.,5.6,6.,3.8,7.,3.2,7.]
const BUFF={"time":10.,"drain":.02,"speed":1.6,"haste":1.5,"atk":1.35,"crit":.25}
const ULT={"move":.4,"reduction":.8,"cost":100}
const BASIC=-1
const BUFFER=.20
const SPIN_LINK=.765
# Only the listed follow-through can be skipped with an actual next input.
# Ground impacts count from landing. Buffs and triple's rhythm finish naturally.
const RECOVERY={4:.18,5:.16,6:.17,7:.12,8:.11,9:.04,10:.07,11:.15,13:.17,14:.11}
const COLORS=["ffc878","68e5ef","fc495e","ffbd60","ffe182","ffa756","f78344","ff7855","e591ff","58fadd","73c6ff","ce96ff","6ef2cf","ffa34e","7aaaff","ffce64","48ffe9"]
const SOUNDS=["swing","swing","charged","swing","swing","charged","charged","swing","swing","pierce","cast","swing","roll","swing","cast","swing","charged"]
const PRICE=[0,55,40,55,30,35,80,80,85,40,45,95,25,50,65,90,0]
const POLICY={"limit":4,"blood_lethal":false,"accelerate":false}
const IDS=["","spin","blood","flurry","launch","roar","wave","dash","gravity","blink","arc","dance","step","gather","plunge","triple","storm"]
