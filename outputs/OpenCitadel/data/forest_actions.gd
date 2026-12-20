extends RefCounted
## Stable action ids shared with the VFX directory. Cooldown begins at windup.
const SKILLS = [{},
	{"name":"苔团弹扑","wind":0.65,"cd":2.40,"power":6.0,"reach":3.00,"rest":1.20}, # 01
	{"name":"滚露缩身","wind":0.45,"cd":6.00,"power":0.0,"reach":1.40,"rest":0.85}, # 02
	{"name":"卷舌拖拽","wind":0.85,"cd":4.50,"power":6.0,"reach":5.50,"rest":0.85}, # 03
	{"name":"泥沼坐墩","wind":0.95,"cd":3.20,"power":10.0,"reach":2.40,"rest":1.50}, # 04
	{"name":"孢子喷嚏","wind":0.75,"cd":3.40,"power":4.0,"reach":2.60,"rest":0.85}, # 05
	{"name":"菌伞泄压","wind":1.25,"cd":8.00,"power":7.0,"reach":2.20,"rest":0.85}, # 06
	{"name":"束足飞丝","wind":0.70,"cd":5.50,"power":2.0,"reach":5.00,"rest":0.85}, # 07
	{"name":"钩牙侧咬","wind":0.55,"cd":2.20,"power":5.0,"reach":1.55,"rest":0.85}, # 08
	{"name":"敲盾短劈","wind":0.60,"cd":1.90,"power":8.0,"reach":2.00,"rest":0.85}, # 09
	{"name":"偏盾逼近","wind":0.50,"cd":5.00,"power":0.0,"reach":1.60,"rest":0.85}, # 10
	{"name":"松羽直射","wind":0.80,"cd":2.50,"power":7.0,"reach":9.00,"rest":0.85}, # 11
	{"name":"弃位短射","wind":0.60,"cd":6.00,"power":5.0,"reach":4.00,"rest":1.30}, # 12
	{"name":"穿林奔袭","wind":0.80,"cd":4.20,"power":10.0,"reach":4.50,"rest":0.85}, # 13
	{"name":"回首裂爪","wind":0.65,"cd":2.30,"power":8.0,"reach":1.90,"rest":0.85}, # 14
	{"name":"朽枝横抡","wind":0.90,"cd":3.00,"power":11.0,"reach":2.60,"rest":0.85}, # 15
	{"name":"走根裂土","wind":1.10,"cd":5.50,"power":9.0,"reach":5.00,"rest":0.85}, # 16
	{"name":"悬针俯刺","wind":0.70,"cd":3.60,"power":5.0,"reach":4.00,"rest":1.35}, # 17
	{"name":"振翅侧滑","wind":0.35,"cd":5.00,"power":0.0,"reach":1.80,"rest":0.85}, # 18
	{"name":"丧钟落羽","wind":0.85,"cd":5.80,"power":4.0,"reach":6.00,"rest":0.85}, # 19
	{"name":"啄影回掠","wind":0.75,"cd":2.60,"power":8.0,"reach":2.00,"rest":1.40}, # 20
	{"name":"獠牙挑击","wind":0.70,"cd":2.30,"power":11.0,"reach":2.30,"rest":1.10}, # 21
	{"name":"荆棘冲阵","wind":1.15,"cd":6.50,"power":15.0,"reach":7.00,"rest":0.70}, # 22
	{"name":"回马棘鞭","wind":0.90,"cd":4.80,"power":12.0,"reach":3.00,"rest":1.50}, # 23
	{"name":"双螯合剪","wind":0.75,"cd":2.40,"power":9.0,"reach":2.20,"rest":1.10}, # 24
	{"name":"织网封径","wind":1.05,"cd":6.00,"power":0.0,"reach":6.00,"rest":1.10}, # 25
	{"name":"裂囊孵化","wind":1.50,"cd":10.00,"power":0.0,"reach":2.20,"rest":1.10}, # 26
	{"name":"岩拳砸落","wind":0.95,"cd":2.80,"power":14.0,"reach":3.00,"rest":1.40}, # 27
	{"name":"断层踏震","wind":1.20,"cd":6.50,"power":13.0,"reach":6.00,"rest":2.20}, # 28
	{"name":"拔岩投掷","wind":1.25,"cd":5.50,"power":13.0,"reach":8.00,"rest":1.10}, # 29
	{"name":"骨铃圣矢","wind":0.85,"cd":2.60,"power":10.0,"reach":8.00,"rest":1.10}, # 30
	{"name":"摇篮庇护","wind":1.40,"cd":9.00,"power":0.0,"reach":6.00,"rest":1.10}, # 31
	{"name":"送葬晚祷","wind":1.10,"cd":7.00,"power":14.0,"reach":4.20,"rest":1.10}, # 32
	{"name":"古枝横扫","wind":0.85,"cd":2.50,"power":13.0,"reach":3.50,"rest":1.30}, # 33
	{"name":"踏雾奔角","wind":1.10,"cd":5.50,"power":17.0,"reach":8.00,"rest":1.60}, # 34
	{"name":"万根潮生","wind":1.15,"cd":7.00,"power":15.0,"reach":10.80,"rest":1.65}, # 35
	{"name":"林间天隙","wind":1.50,"cd":9.00,"power":12.0,"reach":17.60,"rest":1.50}, # 36
	{"name":"枯荣双角","wind":0.95,"cd":5.00,"power":9.0,"reach":3.30,"rest":1.80}, # 37
	{"name":"鹿影归途","wind":1.20,"cd":12.00,"power":12.0,"reach":8.00,"rest":2.20}, # 38
	{"name":"幼蛛近咬","wind":.65,"cd":2.4,"power":3.0,"reach":1.05,"rest":.85}
]
