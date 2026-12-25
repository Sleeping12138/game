# 原野动态环境

Godot 4.8 stable · GL Compatibility · 布局 v7

![幽暗森林，种子 1436887809 的林间空地](../../Docs/Screenshots/OpenCitadel-forest-clearing.webp)

[早期过河实录](../../Docs/Screenshots/WaterGame/water-in-game.mp4) · [接入与验收记录](systems/water/GAME_INTEGRATION.md) · [独立预览与参数](preview/water/README.md)

## 在游戏里查看

从誓言碑向屏幕左上方走，木桥两侧有浮木和岸线泡沫。下水会出现脚边涟漪。走到桥头草地上可看到草簇弯曲和回弹。入口、林地、遗迹外围与河岸会随种子变化。树干和树叶保持完整。角色被挡住时可按住鼠标右键转动镜头。

在标题或暂停菜单的「设置 → 环境品质」点击切换。正式游戏的桌面端和移动端都默认高档，保留已保存的手动选择。移动端的动态 3D 分辨率仍独立按帧预算在 360、306、270 行间调整，UI 保持原分辨率。

| 参数 | 低 0 | 中 1 | 高 2 |
|---|---:|---:|---:|
| 太阳实时阴影 | 关闭 | 关闭 | 开启 |
| 近处草簇比例 | 37% | 67% | 100% |
| 开始降低草密度的距离 | 8 m | 12 m | 16 m |
| 草地风动步数 / 秒 | 8 | 12 | 16 |
| 树木近景半径 | 6.5 m | 10 m | 15 m |
| 近景单株额外嫩梢簇数 | 6 | 12 | 20 |
| 单株近景三角形数 | 256 | 274 | 298 |
| 活跃浮木上限 | 1 | 3 | 5 |
| 单件采样点 | 1 | 4 | 4 |
| 16 米局部水面模拟 | 关闭 | 64²，15 Hz | 96²，30 Hz |
| 反射 | 天空环境色 | 240 像素宽，15 Hz | 480 像素宽，30 Hz |
| 可见涟漪上限 | 3 | 5 | 8 |
| 单次落水水滴 | 0 | 6 | 12 |

## 幽暗森林光照

正式森林和水体样地共用 [view.gd 的森林光照](scripts/view.gd)。「月色林地」使用主光 #A8D4FA，能量 0.387。环境光 #819ADB，能量 0.218。背景为 #3C576D。高档开启正交实时阴影，不透明度 0.72。标题画面保留原有暖光。

正式山地的透视镜头距离 60 米，深度雾为 #4A748A，密度 0.78，范围为 62.6 到 92 米。独立水体样地使用 #365670，密度 0.42，镜头距离 28.72 米，雾区为 29 到 51 米。改变视角时雾区相对于取景中心保持一致。[调整前的木桥](../../Docs/Screenshots/WaterGame/river.png) · [月色林地原视角](../../Docs/Screenshots/WaterGame/moonlit-bridge.png) · [高树新视角](../../Docs/Screenshots/OpenCitadel-canopy-bridge.jpg)

## 单独运行与调试

在编辑器里打开 [环境综合测试场景](scenes/tests/environment/environment.tscn) 按 F6，或在本目录执行以下命令。本机可将 `godot` 换成 `/Applications/Godot.app/Contents/MacOS/Godot`。

```sh
godot --headless --import
godot --path . scenes/tests/environment/environment.tscn
```

场景使用实际地图、角色、碰撞和原野跟随镜头。它不启动战斗、自动存档或首领锁场，使用独立的临时进度。默认种子 354，先在桥面观察。根节点 Inspector 可改 `map_seed`、`quality` 与 `grass_density`。场景只用于开发，正式包直接进入原游戏。

| 输入 | 操作 |
|---|---|
| WASD、同向连按并按住、K、L | 行走、奔跑、二段跳、翻滚。水中不能跳跃、奔跑或翻滚。触屏可在工具栏之外拖动 |
| 1 / 2 / 3 | 当前预览切换低、中、高 |
| G | 原野 → 风动（蓝至黄）→ 脚印（压弯处红色）→ 光影（灰度云影）|
| R | 木桥、誓言碑、涉水点、树旁循环。改种子后地物可能变化 |
| Z | 初始视野大小 13，缩放在 8 和正式游戏的 16 之间切换 |
| 空格、H、Esc | 暂停或继续、隐藏或显示工具栏、退出预览 |

## 调整材质与代码

材质文件可以直接在 Inspector 调整。世界创建时会复制材质，改默认值后重新运行。调试单局时可在 `field_paint.gd` 访问以下实例，单位为米和秒。

- **林下植被**　[understory.gd](scripts/world/understory.gd) 按地块种子和实际地表高度铺设蕨类、菌菇、树根、岸边植被、碎石路和倒木。桥头、交互点和战斗空地预留空间。装饰不生成碰撞，草地留空范围只存在于渲染层。
- **草地**　[grass.tres](assets/environment/grass/grass.tres) 中 `height` 默认 0.41，`tint` 控制整体颜色，`moss / heath / ash / ruin` 分别为各地貌颜色。`wind_speed` 默认 1，`wind_strength` 默认 0.55，`foot_radius` 默认 1.12。`quantised` 开启阶梯动画。`grass.density` 在 0 到 1 之间缩放整体数量。生产默认值、每地块 306 个候选点及分档参数见 [grass.gd](scripts/environment/grass.gd)。`grass.set_debug(0…3)` 同步地表调试模式。
- **云影**　[grass_clouds.gdshaderinc](shaders/environment/grass_clouds.gdshaderinc) 的 `cloud_light` 用同一世界 XZ、存档时钟和地图相位，8 步每秒，亮度范围 0.76 至 1。地面、草叶和水面共享此投影，中高档云杉也接收云影。低档减少一层风噪声并关闭树上的云影。树下保留合批暗色底影，高档还会投射单株和成片云杉的实时阴影。
- **树木**　[单株场景](scenes/environment/tree.tscn) 可直接实例化，独立使用时会自行驱动风。原野单株和成片树林共用 [近景云杉](assets/environment/trees/spruce.glb)、[远景云杉](assets/environment/trees/spruce_far.glb) 和 [128 × 128 图集](assets/environment/trees/spruce.png)。树干位于图集右下角，另外三格是沿中线下折的针叶枝片。树冠使用双面绘制和 0.45 透明度裁剪。两档原始网格高 4.5 米，加载时抬升为 8.94205 米。保留原种植比例，高度参数仍乘以 `PLANTING_SCALE`（1.55），不改变树位和碰撞。[主体材质](assets/environment/trees/tree.tres) 调 `tint / gain / sky_fill`，[针叶材质](assets/environment/trees/tree_sprigs.tres) 调 `jade / honey / sway_angle`。两材质同时改 `wind_speed / wind_strength`。风摆 12 步每秒，三档光照阈值在 [tree_style.gdshaderinc](shaders/environment/tree_style.gdshaderinc)。[trees.gd](scripts/environment/trees.gd) 管距离，[tree_instance.gd](scripts/environment/tree_instance.gd) 在枝条中线上放置嫩梢。云杉源文件与生成脚本位于本机 `Art/environment/trees/v002/`。旧版山松与 GLB 导入流程见 [stylized-dungeon-trees](../../.agents/skills/stylized-dungeon-trees/SKILL.md)。
- **水面**　v7 原野读取 [dark_forest_water.tres](systems/water/presets/dark_forest_water.tres)，可改颜色、透明度、波浪、流动、泡沫、反射、冲击和模拟预算。「月色林地」反射强度为 0.45。水色和泡沫色已写入预设，近处水面与远景共用同一套水色。原野从游戏设置读取画质，使用每格真实静水位。建议在正式地图保持 Height Offset 为 0，偏移只影响外观。缺少分层河床的早期存档和独立预览 F1 原水体仍用 [water_material.tres](assets/environment/water/water_material.tres)。
- **浮力**　[water_mesh.gd](scripts/world/water_mesh.gd) 提供 `calc_water_height(world_position)` 与 `active_buoys()`。查询要求已确认水域、同一基础水位和世界整数米网格。木桥下默认水位 −0.52 米，河段和湖泊有独立高度。CPU 按新水面顶点和三角形插值求常规波高，局部 GPU 涟漪和喷溅不回写浮力或判定。[water_buoy.gd](scripts/environment/water_buoy.gd) 以浸没量、重力、阻尼和力矩驱动木排上下起伏与俯仰、横摇。水平位置固定，无碰撞，角色可直接穿过。低档改为单点升沉。木排位姿不写入存档，加载时按当前水位初始化。

## 接入与预算

1. [world.gd](scripts/world/world.gd) 在原有 v4/v5 迁移后初始化环境。原野 [field_paint.gd](scripts/world/field_paint.gd) 按已有地块生成草地、云杉、湿格和木排。只创建碰撞的阶段跳过全部新绘制。使用原有树位和树干碰撞，独立播种草簇和河岸细节。没有引入新的导航、刷怪、输入映射或存档字段，环境品质归入现有设置。
2. 每个有草的 8 米地块使用一个 MultiMesh，按可见实例数和距离分级。地块跟随世界显示窗口和视锥裁剪。云杉近景主体为 238 个三角面，单株额外增加 6、12 或 20 簇嫩梢，高档合计 298 个三角面。成片树林直接使用主体网格。远景使用 90 个三角面，保留针叶贴图并去掉额外嫩梢，退出近景时额外保留 1 米缓冲。草、树和针叶均无需透明混合。水面按湿格随地块绘制。中高档全世界共用一个限频镜像相机与一个移动模拟窗口。主视口的第 20 层专供倒影岸壁。模拟和反射均无需逐帧回读。
3. 浮力只更新周围 22 米内可见地块中最近的有限木排。每 0.2 秒或移动超过 1 米重排。单步最长 1/60 秒，长时间中断后重置。所有组件共用 `tick(seconds, player)` 和 `set_quality(0…2)`，由原游戏计时驱动，暂停与受击停顿同步。
4. 游戏的主场景、`project.godot`、输入配置与项目包名均保留。导出配置只加入许可证并排除测试目录。正式 Android 包使用原包名 com.duskkeep.vigil.openland，独立水体预览包使用 com.duskkeep.waterpreview。

## 复测

在工程目录运行。图形检查和性能测试需要图形设备。截图和物理检查使用固定模拟步长，帧率基准使用真实计时。另见 [来源与商业使用说明](THIRD_PARTY_NOTICES.md)。

```sh
mkdir -p /tmp/dusk-env
godot --headless --fixed-fps 60 -s tests/environment_integration_test.gd
ENV_SHOTS=/tmp/dusk-env godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_integration_test.gd
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_grass_test.gd -- /tmp/dusk-env
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_tree_test.gd -- /tmp/dusk-env
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_water_test.gd
godot --audio-driver Dummy --fixed-fps 60 -s tests/water_game_test.gd
godot --headless -s tests/water_geometry_test.gd -- 354 112403 1
godot --headless --fixed-fps 60 -s tests/river_walk.gd
godot --headless --fixed-fps 60 -s tests/open_walk.gd
godot --headless -s tests/world_test.gd
godot --headless -s tests/watershed_test.gd -- 150
godot --audio-driver Dummy -s tests/environment_performance.gd
godot --audio-driver Dummy -s tests/performance.gd -- --quality=2
```
