# 原野动态环境

Godot 4.8 stable · GL Compatibility · 布局 v6

![种子 354 的木桥和誓言碑，实际游戏 HUD](../../Docs/Screenshots/OpenCitadel-environment.png)

## 在游戏里查看

从誓言碑向屏幕左上方走，木桥两侧有浮木和岸线泡沫。下水会出现脚边涟漪。走到桥头草地上可看到草簇弯曲和回弹。入口、林地、遗迹外围与河岸会随种子变化。角色与树冠重叠时，只有角色轮廓范围内的前景树叶和树身会留出棋盘像素。

在标题或暂停菜单的「设置 → 环境品质」点击切换。桌面默认高，移动端默认中。该偏好随原有设置写入，旧设置缺少此项时使用平台默认值。移动端的动态 3D 分辨率仍独立按帧预算在 360、306、270 行间调整，UI 保持原分辨率。

| 参数 | 低 0 | 中 1 | 高 2 |
|---|---:|---:|---:|
| 近处草簇比例 | 37% | 67% | 100% |
| 开始降低草密度的距离 | 8 m | 12 m | 16 m |
| 草地风动步数 / 秒 | 8 | 12 | 16 |
| 树木近景半径 | 6.5 m | 10 m | 15 m |
| 每株近景针叶簇数 | 6 | 12 | 20 |
| 单株近景三角形数 | 254 | 272 | 296 |
| 活跃浮木上限 | 1 | 3 | 5 |
| 单件采样点 | 1 | 4 | 4 |
| 水面每米波纹格 | 8 × 6 | 13 × 9 | 13 × 9，加一层短波 |

## 单独运行与调试

在编辑器里打开 [环境综合测试场景](scenes/tests/environment/environment.tscn) 按 F6，或在本目录执行以下命令。本机可将 `godot` 换成 `/Applications/Godot.app/Contents/MacOS/Godot`。

```sh
godot --headless --import
godot --path . scenes/tests/environment/environment.tscn
```

场景使用实际地图、角色、碰撞和正交镜头。它不启动战斗、自动存档或首领锁场，使用独立的临时进度。默认种子 354，先在桥面观察。根节点 Inspector 可改 `map_seed`、`quality` 与 `grass_density`。场景只用于开发，正式包直接进入原游戏。

| 输入 | 操作 |
|---|---|
| WASD、同向连按并按住、K、L | 行走、奔跑、跳跃、翻滚。水中不可奔跑或翻滚。触屏可在工具栏之外拖动 |
| 1 / 2 / 3 | 当前预览切换低、中、高 |
| G | 原野 → 风动（蓝至黄）→ 脚印（压弯处红色）→ 光影（灰度云影）|
| R | 木桥、誓言碑、涉水点、树旁循环。改种子后地物可能变化 |
| Z | 初始视野大小 13，缩放在 8 和正式游戏的 16 之间切换 |
| 空格、H、Esc | 暂停或继续、隐藏或显示工具栏、退出预览 |

## 调整材质与代码

材质文件可以直接在 Inspector 调整。世界创建时会复制材质，改默认值后重新运行。调试单局时可在 `field_paint.gd` 访问以下实例，单位为米和秒。

- **草地**　[grass.tres](assets/environment/grass/grass.tres) 中 `height` 默认 0.41，`tint` 控制整体颜色，`moss / heath / ash / ruin` 分别为各地貌颜色。`wind_speed` 默认 1，`wind_strength` 默认 0.55，`foot_radius` 默认 1.12。`quantised` 开启阶梯动画。`grass.density` 在 0 到 1 之间缩放整体数量。生产默认值、每地块 192 个候选点及分档参数见 [grass.gd](scripts/environment/grass.gd)。`grass.set_debug(0…3)` 同步地表调试模式。
- **云影**　[grass_clouds.gdshaderinc](shaders/environment/grass_clouds.gdshaderinc) 的 `cloud_light` 用同一世界 XZ、存档时钟和地图相位，8 步每秒，亮度范围 0.76 至 1。地面、草叶和水面共享此投影，中高档山松也接收云影。低档减少一层风噪声并关闭树上的云影。树下使用合批暗色底影，不开启额外实时阴影图。
- **树木**　[单株场景](scenes/environment/tree.tscn) 可直接实例化，独立使用时会自行驱动风。[主体材质](assets/environment/trees/tree.tres) 调 `tint`，[针叶材质](assets/environment/trees/tree_sprigs.tres) 调 `jade / honey / sway_angle`。两材质同时改 `wind_speed / wind_strength`。风摆 12 步每秒，三档光照阈值在 [tree_style.gdshaderinc](shaders/environment/tree_style.gdshaderinc)。[trees.gd](scripts/environment/trees.gd) 管距离，[tree_instance.gd](scripts/environment/tree_instance.gd) 管叶簇。新物种、Blender 生成与 GLB 导入见 [stylized-dungeon-trees](../../.agents/skills/stylized-dungeon-trees/SKILL.md)。
- **水面**　[water_material.tres](assets/environment/water/water_material.tres) 可改 `shallow_color / deep_color / foam_color`、`opacity`（0.93）、`height_scale`（0.088，上限 0.1）、`wave_speed`（0.071）、`v_noise_tile`（12）和 `foam_width`（0.18）。`water_debug` 设为 1 看高度，设为 2 看泡沫，0 恢复。两份 FastNoiseLite 参数在同目录。CPU 和 GPU 共用两张 64 × 64 R8 噪声、相位和三角形内插值。改波形公式时同时改 [water_waves.gd](scripts/environment/water_waves.gd) 与 [water.gdshader](shaders/environment/water.gdshader) 并复测。
- **浮力**　[water_mesh.gd](scripts/world/water_mesh.gd) 提供 `calc_water_height(world_position)` 与 `active_buoys()`。查询要求已确认水域、同一基础水位和世界整数米网格。原野静水位为 −0.52 米。[water_buoy.gd](scripts/environment/water_buoy.gd) 以浸没量、重力、阻尼和力矩驱动木排上下起伏与俯仰、横摇。水平位置固定，无碰撞，角色可直接穿过。低档改为单点升沉。木排位姿不写入存档，加载时按当前水位初始化。

## 接入与预算

1. [world.gd](scripts/world/world.gd) 在原有 v4/v5 迁移后初始化环境。原野 [field_paint.gd](scripts/world/field_paint.gd) 按已有地块生成草地、山松、湿格和木排。只创建碰撞的阶段跳过全部新绘制。使用原有树位和树干碰撞，独立播种草簇和河岸细节。没有引入新的导航、刷怪、输入映射或存档字段，环境品质归入现有设置。
2. 每个有草的 8 米地块使用一个 MultiMesh，按可见实例数和距离分级。地块跟随世界显示窗口和视锥裁剪。树木远景降至 90 个三角面，去掉针叶，退出近景时额外保留 1 米缓冲。草、树和针叶均无需透明混合。水面只绘制湿格单层，泡沫沿四邻干湿交界着色，无额外摄像机或屏幕读取。
3. 浮力只更新周围 22 米内可见地块中最近的有限木排。每 0.2 秒或移动超过 1 米重排。单步最长 1/60 秒，长时间中断后重置。所有组件共用 `tick(seconds, player)` 和 `set_quality(0…2)`，由原游戏计时驱动，暂停与受击停顿同步。
4. 游戏的主场景、`project.godot`、输入配置与项目包名均保留。导出配置只加入许可证并排除测试目录。当前额外生成的 Android 试玩包在构建副本中改用独立包名。

## 复测

在工程目录运行。图形检查和性能测试需要图形设备。截图和物理检查使用固定模拟步长，帧率基准使用真实计时。另见 [来源与商业使用说明](THIRD_PARTY_NOTICES.md)。

```sh
mkdir -p /tmp/dusk-env
godot --headless --fixed-fps 60 -s tests/environment_integration_test.gd
ENV_SHOTS=/tmp/dusk-env godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_integration_test.gd
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_grass_test.gd -- /tmp/dusk-env
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_tree_test.gd -- /tmp/dusk-env
godot --audio-driver Dummy --fixed-fps 60 -s tests/environment_water_test.gd
godot --headless --fixed-fps 60 -s tests/river_walk.gd
godot --headless --fixed-fps 60 -s tests/open_walk.gd
godot --headless -s tests/world_test.gd
godot --headless -s tests/watershed_test.gd -- 150
godot --audio-driver Dummy -s tests/environment_performance.gd
godot --audio-driver Dummy -s tests/performance.gd -- --quality=2
```
