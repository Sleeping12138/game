# 阶梯山地使用说明 · 0.4.0

## 在正式游戏里看新地形

关闭已经打开的旧窗口，双击桌面「城堡原野试玩」，选择「新的冒险 → 进入随机原野」。**新冒险会替换当前未结束的一局。** 选择「继续游戏」会保留旧局的原地形，包括原来的位置和战斗。无需覆盖进度即可在独立地形场景预览。Godot 4.8 标准版可以直接打开本目录的 [project.godot](project.godot)，按 F5 进入正式场景。

- 走出誓言碑，木桥和浅水都能过河。沿土色转弯山路可走上观景点。绝壁不能直接跨越。高差较大的河岸可以换浅滩或主动跳上去。高处落到下层地面照常着陆，跌入地图外或断桥下的空洞仍按原规则回撤并扣血。
- 桌面端 WASD 移动，同方向连按两下并按住奔跑，J 攻击，K 跳跃，L 翻滚，空格释放大招。按 E 直接拾取或交互，Tab 打开背包，M 查看已探索地图。Android 使用左下摇杆和右侧动作键，点小地图打开地图。
- 低、中、高三档环境品质位于「暂停 → 设置」。地形、树干碰撞、物品与路线不随画质重排。树木和石柱不会因为角色走到后面而被整件隐藏。镜头会抬高，山体挡住角色时只在角色附近开出很小的透视区域。近距离石柱、墙体仍能短暂遮挡角色。
- 地面为固定结构。可以攻击原来的木箱、罐子、裂墙，不能采掘、放置或编辑地形。

## 切换预设与种子

1. 修改 [project.godot](project.godot) 的 `[terrain]` 分组下的 `preset=4`，可选 1 至 4。也可以在项目设置中搜索 `terrain/preset`。修改后重新启动工程并开始新局。打包版本要重新导出。
2. 在 Godot 文件系统选择下面的资源，在检查器中修改参数并保存。悬停参数可看中文说明。字段未显式保存在 tres 时使用 [terrain_settings.gd](scripts/world/terrain_settings.gd) 的默认值。
3. `world_seed=0` 使用游戏随机种子。设置为正整数可固定正式新局的种子。复现本次主图使用第 4 套和 354，恢复随机时改回 0。保持引擎版本、种子和所有生成参数一致。已有 v7 局直接读取落盘地形，调整资源不会改写该局。

| 编号 | 资源 | 种子 354 地表高差 | 用途 |
|---|---|---:|---|
| 01 | [平缓草原](data/terrain/preset_01.tres) | 4.20 m | 练习移动与基础战斗 |
| 02 | [森林丘陵](data/terrain/preset_02.tres) | 20.40 m | 密林、分层草坡与河岸 |
| 03 | [高山峡谷](data/terrain/preset_03.tres) | 86.10 m | 深谷与高崖，测试极端落差 |
| 04 | [综合自然地形](data/terrain/preset_04.tres) | 64.80 m | 默认探索地图，含可走的盘山路 |

## 检查器调参

| 目标 | 设置与含义 |
|---|---|
| 扩大地图 | `map_width`、`map_depth` 为不规则大陆的横纵生成包络。8 米基础地块按 `chunk_size` 的 8、16 或 24 米组合加载。边缘跳台可超出包络。|
| 改变水平尺度 | `cell_size` 控制山体轮廓的水平采样尺度，可选 1、2、4 米。河岸、台阶、物理地表与寻路固定为 1 米细格，避免粗采样抹掉窄路。|
| 抬高主峰 | 同时增加 `mountain_height` 和 `max_height`，后者限制绝对高度。默认 61.5 与 72 米。增加山高时建议预留约 5 米丘陵基底余量。`min_height` 限制水下河床。|
| 增减山群 | `mountain_density` 控制山群候选数量，0 关闭大山。正值按约四倍密度取整，另择址布置登山路线，受空地间距影响。`mountain_frequency` 增大时大尺度山脊噪声变化更快。|
| 配置山坡 | `terrain_amplitude` 调丘陵起伏，`hill_frequency` 调丘陵疏密。`terrain_roughness` 加大轮廓扰动，`flat_area_ratio` 增加平坦区域倾向。|
| 配置断层 | 增大 `cliff_density` 与 `cliff_height` 提高断层出现的强度与可见范围。`canyon_depth` 加深谷切，`plateau_density` 增加平台比例，`terrace_width` 扩宽台面。|
| 配置台阶 | `height_step` 是山地量化单位，默认 0.30 米。`auto_step_height` 是接地自动跨越上限，默认 0.38 米。必经路每级最大取该上限减 0.005 米。单跳初速 8 m/s，重力 20 m/s²，60 Hz 实际升高约 1.67 米，起跳距离和身体半径也影响落点。|
| 河湖和植被 | `water_level` 控制桥区基础水位，沿河降阶，山间池独立定水位。`lake_density` 调额外湖池，`river_width` 调河道宽度。`tree_density` 控制补植山松，`grass_density` 控制草量。地标与额外林木分别处理。|
| 控制可见范围 | `view_distance` 是精细地表显示半径上限。远处谷底使用简化代理，物件、敌人与地图揭雾仍独立判定。|

## 独立场景

在编辑器打开 [terrain_lab.tscn](scenes/tests/terrain_lab.tscn) 按 F6，或在项目目录执行以下命令。Godot 可执行文件未加入 PATH 时，macOS 可用 `/Applications/Godot.app/Contents/MacOS/Godot` 代替 godot。

```sh
godot --headless --import
godot --resolution 1600x900 res://scenes/tests/terrain_lab.tscn
```

使用顶部控件选预设、输入种子、重新生成。按 R 重建，B 鸟瞰，F 出生点，M 最高点，L 最低点，V 切换正交和透视。按住右键转向，滚轮缩放，WASD 移动，Q/E 降低或升高，Shift 加速。C 显示分块，P 显示碰撞，N 显示守卫导航，H 隐藏面板，Esc 退出。调试场景整图驻留，统计全图地表三角形、当前帧绘制调用、帧率与高程，不写正式进度。

[架构说明](ARCHITECTURE.md) · [实测与限制](TEST_REPORT.md) · [文件变动](TERRAIN_FILES.md) · [导出方法](README.md)
