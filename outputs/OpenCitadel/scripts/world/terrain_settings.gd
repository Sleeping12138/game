extends Resource
## 地形生成参数。仅在创建新局时读取，存档记录实际地形和当时的设置。
const NAMES := ["平缓草原","森林丘陵","高山峡谷","综合自然地形"]
const PATH := "res://data/terrain/"
const BASE_SPAN := 240.0
# Keep the historic noise scale. A 480 m envelope has twice the area
# of the 340 m release, while the same 1 m cells still define collision.
const PREVIOUS_MAX := 352
const MAX_SPAN := 480
# Keep the hidden shelf and border samples inside the working grids.
const GRID_SIZE := MAX_SPAN + 32
@export_group("地图与分块")
## 预设编号。用预设文件切换整套参数。
@export_range(1,4) var preset_id:int=4
## 0 沿用新局随机种子，正数锁定新局种子。
@export_range(0,2147483646,1) var world_seed:int=0
## 大陆东西向生成包络宽度，单位米。边缘另有可选跳台。
@export_range(240,MAX_SPAN,4) var map_width:int=MAX_SPAN
## 大陆南北向生成包络深度，单位米。
@export_range(240,MAX_SPAN,4) var map_depth:int=MAX_SPAN
## 流式加载块边长，按 8 米物理地块的整数倍组合。
@export_enum("8 米:8","16 米:16","24 米:24") var chunk_size:int=8
## 宽阔山地的水平采样格边长。碰撞、河岸与山路保留一米精度。
@export_enum("1 米:1","2 米:2","4 米:4") var cell_size:int=1
## 陆地每层的高度，单位米。必经小路还受自动跨阶能力限制。
@export_range(0.25,0.50,0.01) var height_step:float=0.30
## 河床允许的最小海拔，低于此值为地图外的坠落区。
@export_range(-4.0,-1.5,0.1) var min_height:float=-3.0
## 山顶的绝对高度上限。
@export_range(4.,96.,1.) var max_height:float=72.
## 普通丘陵相对基础地面的起伏倍率。
@export_range(0.1,3.,0.05) var terrain_amplitude:float=1.18
@export_group("山峰、断层与峡谷")
## 主峰目标高度，单位米。
@export_range(0.,92.,0.5) var mountain_height:float=61.5
## 山脊噪声频率，值越小山体越宽。
@export_range(0.008,0.085,0.001) var mountain_frequency:float=.023
## 次峰和山群密度。0 关闭大型山群，保留缓坡。
@export_range(0.,2.,.05) var mountain_density:float=1.0
## 丘陵噪声频率。
@export_range(.01,.14,.001) var hill_frequency:float=.037
## 断层崖线出现的密度。
@export_range(0.,1.,.01) var cliff_density:float=.52
## 每级主要断层的目标高度，单位米。
@export_range(0.,34.,.5) var cliff_height:float=13.5
## 峡谷两岸与谷底的高差，河床不会低于最低海拔。
@export_range(0.,44.,.5) var canyon_depth:float=23.
## 较宽的岩台占比。
@export_range(0.,1.,.01) var plateau_density:float=.42
## 小尺度边缘扰动幅度。
@export_range(0.,1.,.01) var terrain_roughness:float=.58
## 低地中趋于平坦的面积比例，战斗场地独立保护。
@export_range(0.,.9,.01) var flat_area_ratio:float=.23
## 山体宽台阶的目标宽度，单位米。
@export_range(.65,5.,.05) var terrace_width:float=2.15
@export_group("水系与植被")
## 木桥下的基础水位，上游略高、下游略低。
@export_range(-.90,-.28,.01) var water_level:float=-.52
## 独立湖泊与小型池塘密度。
@export_range(0.,1.5,.05) var lake_density:float=1.
## 河道平均宽度，桥区按桥长局部收束。
@export_range(3.,10.,.1) var river_width:float=6.7
## 山林密度，0 关闭额外林木。
@export_range(0.,2.,.05) var tree_density:float=1.
## 密度超过 1 时，在原有林地分组补植。保留出生空地、主路和首领场地。
@export var cluster_trees:bool=false
## 草簇密度，画质仅影响画面中的可见数量。
@export_range(0.,2.,.05) var grass_density:float=1.
@export_group("视野与通行")
## 玩家附近的最大精细地表显示半径，单位米。
@export_range(22.,48.,1.) var view_distance:float=31.
## 角色接地时可直接跨过的最大高差，单位米。
@export_range(.26,.46,.01) var auto_step_height:float=.38

# Do not double the population on a small saved landscape. Intermediate
# inspector dimensions interpolate by area, not by the longer side.
static func area_factor(terrain:Dictionary)->float:
	var area:float=terrain.get("map_width",BASE_SPAN)*terrain.get("map_depth",BASE_SPAN)
	return 1.+clampf(inverse_lerp(PREVIOUS_MAX*PREVIOUS_MAX,MAX_SPAN*MAX_SPAN,area),0.,1.)

static func preset(number:int):
	return load(PATH + "preset_%02d.tres"%clampi(number,1,4)).duplicate()

func values() -> Dictionary:
	var result:={}
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value=get(p.name)
			if p.hint==PROPERTY_HINT_RANGE:
				var limits=p.hint_string.split(",")
				value=clampf(value,float(limits[0]),float(limits[1]))
				if p.type==TYPE_INT: value=int(value)
			result[String(p.name)]=value
	result.cell_size=cell_size if cell_size in [1,2,4] else 1
	result.chunk_size=chunk_size if chunk_size in [8,16,24] else 8
	return result
