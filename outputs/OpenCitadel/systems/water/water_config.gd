extends Resource
## 幽暗森林的视觉水体。创建原野或预览时读取，不写入地图或存档。
@export_group("水色与深度")
@export var shallow_color := Color("498F83")
@export var middle_color := Color("276B68")
@export var deep_color := Color("123F48")
@export var abyss_color := Color("092831")
@export_range(0.,1.,.01) var opacity := .95
## 相对每格静水位的微调，单位米。受岸高和河床限制。
@export_range(-.06,.06,.005) var height_offset := 0.
@export_group("波浪与水流")
@export_range(0.,.1,.001) var wave_amplitude := .033
@export_range(.1,4.,.05) var wave_frequency := 1.
@export_range(0.,3.,.05) var wave_speed := .85
## 世界 XZ。零向量使用地块的河道方向，非零只覆盖有流向的河道。
@export var flow_direction := Vector2.ZERO
@export_range(0.,3.,.05) var flow_speed := .85
@export_group("泡沫")
@export var foam_color := Color("C3E8D9")
@export_range(0.,.8,.01) var foam_width := .34
@export_range(0.,2.,.05) var foam_density := 1.
@export_group("倒影")
@export_range(0.,1.,.01) var reflection_strength := .72
## 高画质反射纹理宽度，中画质减半。高度随相机宽高比。
@export_range(128,1024,16) var reflection_resolution := 480
@export_range(1,60,1) var reflection_hz := 30
@export_group("涟漪与水花")
@export_range(0.,2.,.05) var ripple_strength := 1.
@export_range(0,32,1) var splash_count := 12
@export_group("局部模拟与性能")
@export_enum("低:0","中:1","高:2") var quality := 2
## 移动设备默认上限，运行时仍可用预览面板手动切档。
@export_enum("低:0","中:1","高:2") var mobile_quality := 1
@export_range(32,128,8) var simulation_resolution := 96
@export_range(10,60,1) var simulation_hz := 30
