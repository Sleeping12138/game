# 幽暗森林水体 · 正式游戏接入记录

2026-12-20 · Godot 4.8.stable.official.6b1d9928d · 桌面和移动端均沿用 GL Compatibility

[播放正式游戏实录，16.8 秒](../../../../Docs/Screenshots/WaterGame/water-in-game.mp4) · [出生地](../../../../Docs/Screenshots/WaterGame/entry.png) · [游泳](../../../../Docs/Screenshots/WaterGame/front.png) · [水中挥剑](../../../../Docs/Screenshots/WaterGame/water-attack.png) · [回到桥面](../../../../Docs/Screenshots/WaterGame/deck.png)

[![早期版本的原野木桥，种子 354](../../../../Docs/Screenshots/WaterGame/river.png)](../../../../Docs/Screenshots/WaterGame/water-in-game.mp4)

## 进入游戏

打开 [OpenCitadel 工程](../../project.godot) 按 F5，或重新启动桌面的「城堡原野试玩」。从誓言碑往屏幕左上方走到木桥。标题或暂停菜单的「设置 → 环境品质」可切换三档，沿用原设置。没有环境品质偏好时，桌面和手机都默认高。已选过中、低档的设备会保留原选择。

- 新局与有河床数据的 v7 原野存档自动启用。读档保持原有地形、探索和角色位置。
- 旧原野缺少透明水面下的河床，保留原水体。v4、v5 仍走项目原有的迁移路径。想保留旧进度且单独看效果，可直接在 [水体预览](../../preview/water/water_preview.tscn) 按 F6，避免覆盖当前冒险。F1–F5 调试只在该场景生效。
- 在 Inspector 编辑 [幽暗森林预设](presets/dark_forest_water.tres)，保存后重启场景。可以调色板、透明度、波浪、流向、泡沫、反射、涟漪、水花、模拟分辨率与频率。正式游戏使用环境品质决定档位，预设中的 Quality 和 Mobile Quality 供独立预览选默认档位。各处水位由地形提供，Height Offset 仅在岸顶和水底允许的范围微调显示高度。详见[参数说明](../../preview/water/README.md)。

## 当前森林光照

正式地图与独立预览共用「月色林地」光照，主光和环境光能量分别为 0.387 和 0.218。幽暗森林预设的水面反射强度为 0.45。高档开启太阳实时阴影和宽 480 像素的水面反射。保持原水体着色器。青蓝近雾根据相机到目标的距离偏移，具体数值见[环境设置](../../ENVIRONMENT.md)。[原光照](../../../../Docs/Screenshots/WaterGame/river.png) · [月色林地](../../../../Docs/Screenshots/WaterGame/moonlit-bridge.png)

## 接入位置

| 代码 | 行为 |
|---|---|
| [相机和光照](../../scripts/view.gd)、[环境品质](../../scripts/environment/quality.gd)、[树木](../../scripts/environment/trees.gd) | 先设置森林环境再创建镜面，切档更新实时阴影，回到标题时恢复暖光。 |
| [正式入口脚本](../../scripts/main.gd)、[环境测试场景](../../scenes/tests/environment/environment.gd) | 提供原相机和角色，注册玩家与战斗系统中加载的怪物。脚底接触只产生视觉事件。 |
| [世界](../../scripts/world/world.gd)、[水面](../../scripts/world/water_mesh.gd)、[远景地表](../../scripts/world/soil.gdshader) | 按原野地块生成或隐藏水面，沿用种子、木排和岸饰。远景采用同一色板。碰撞阶段跳过绘制。 |
| [水体管理](water_manager.gd)、[几何](water_geometry.gd) | 对完整布局推导流向，在加载的 8 米地块内按湿格建网，使用两侧共享边界的水深和岸距。高侧独占落差面。沿用原局时钟，暂停或受击停顿时冻结。 |
| [局部模拟](water_simulation.gd)、[镜面](water_reflection.gd)、[水面着色](shaders/water.gdshader)、[交互](water_interaction.gd) | 各水域共用一个 16 米模拟窗口和一个镜像视口。按可见性、距离和档位控制更新。岸石用接触圆参与局部流动。涟漪分水位，水滴使用固定数量的发射器。 |
| [波高采样](../../scripts/environment/water_waves.gd) | 漂木和角色表现按相同波列和三角形插值。GPU 瞬时涟漪不回读。游泳、桥面和寻路仍使用原始静水位和碰撞。 |

本次保留引擎、全局渲染器、主场景文件、输入映射、角色控制器、移动与战斗规则、存档格式和地图生成。原有游泳限制继续生效。独立预览保留奔跑、跳跃落水和新旧水体对比。

[上游提交、移植文件清单和适配说明](third_party/SOURCE.md) · [MIT 原文](third_party/LICENSE) · [工程第三方声明](../../THIRD_PARTY_NOTICES.md) · [环境说明](../../ENVIRONMENT.md)

## 实测与限制

Apple M2，macOS，OpenGL 4.1 Metal 90.5。输出 1280×720，3D 视口 640×360。正式游戏种子 354，关闭垂直同步，限制 60 FPS。每档预热 60 个物理帧，然后使用相同摇杆路线过桥、入水、上岸、上坡和返回，每档约 14 秒。测量整场帧间隔，包含 HUD、植物、地形加载和战斗系统。该路线各档都记录到桥上 96 个、涉水 127 个物理帧。性能测试不采集画面。

| 画质 | 模拟 | 共享反射 | 帧数 | 平均 FPS | P95 / P99 毫秒 | 最长帧毫秒 | 超过 33.34 毫秒的帧数 |
|---|---|---|---:|---:|---:|---:|---:|
| 高 | 96²，30 Hz | 宽 480，30 Hz | 818 | 59.01 | 18.95 / 23.13 | 140.53 | 5 |
| 中 | 64²，15 Hz | 宽 240，15 Hz | 828 | 59.72 | 19.32 / 30.28 | 71.05 | 7 |
| 低 | 关闭，保留简单涟漪 | 环境色 | 832 | 60.04 | 18.17 / 20.19 | 34.80 | 1 |

- 三档均有长帧。旧水体对照也在上岸后的相近位置出现约 115 毫秒的长帧，原因尚未完全定位。当前数据只能说明这段路线的表现。
- 镜面针对当前正交相机，以各水面的高度重投影，共享简化岸壁。跨高度遮挡和画面边缘的倒影会有近似。CPU 波高不含局部扰动。
- [实测日志](../../../../Docs/Screenshots/WaterGame/measurements.txt) 以本次默认光照的结果开头，末尾保留上一次水体接入时的原始数据。视频另用固定物理步长驱动正式场景，按脚本输入摇杆与攻击，再把 505 张实际渲染帧编码为 30 FPS、1280×720、无声 H.264。
- [Android ARM64 调试包](../../../WaterIntegrated/DuskKeep-WaterIntegrated-arm64.apk) 与 [Windows x64 调试包](../../../WaterIntegrated/DuskKeep-WaterIntegrated-x64.exe) 在本机导出至 Git 忽略的目录，附 [SHA256SUMS](../../../WaterIntegrated/SHA256SUMS)。Android 沿用正式包名 com.duskkeep.vigil.openland、0.4.0、版本码 10，签名与本机旧版一致，可覆盖同包旧安装。独立预览包名不同。此次没有安装到设备。
- 核对了 APK 签名 v2/v3、对齐、Windows PE 与内嵌 PCK、两包入口和 MIT 许可。分别用 Mac 的 Godot 加载导出资源、打开主菜单和木桥、切换三档。Windows、Android、华为 Mate60 Pro、iOS 的实际运行和性能均待设备验证。

## 回归和复测

- [环境集成](../../tests/environment_integration_test.gd) 图形 89 项、无窗口 83 项通过。包括首次进入高档、切档与读档、主光、环境光、近雾、返回标题恢复暖光。在种子 354 入口固定时钟与机位，单独开关松树投影，640×360 视口有 7,494 个像素的亮度下降超过 0.014。再次开启时与第一次结果一致。
- [正式水体集成](../../tests/water_game_test.gd) 图形模式 100 项、无窗口 98 项通过。覆盖种子 354、35、112403，桥面、涉水、高湖、恢复与暂停、怪物注册、画质持久化、可见湿地块匹配和地形数据一致性。另用临时生成的 v6 存档验证经典水面和两次读档。
- [波高一致性](../../tests/water_height_test.gd) 关闭瞬时扰动，读取真实顶点着色器插值结果，在三个时刻共取 37,050 个样本，最大差 0.833 毫米以内。GPU 模拟 18 项、预览 28 项、原水面 15 项通过。
- 三个种子的几何测试检查了 35,769 个湿格、30,258 个共享顶点、19,233 个落差三角形。四套地形预设与 12 个流域种子通过边界检查。游泳录像测试通过 2,654 项检查。移动、相机、水中操作、战斗、地图存取和森林升级回归通过。

在 OpenCitadel 目录执行下列命令。带窗口的测试要求图形设备，使用临时测试进度。

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p /tmp/dusk-forest-shots
ENV_SHOTS=/tmp/dusk-forest-shots "$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 60 -s tests/environment_integration_test.gd
"$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 60 -s tests/water_game_test.gd
"$G" --path . --headless --fixed-fps 60 -s tests/water_game_test.gd
"$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 60 -s tests/water_height_test.gd
"$G" --path . --audio-driver Dummy --disable-vsync --resolution 320x180 -s tests/water_simulation_test.gd
"$G" --path . --headless -s tests/water_geometry_test.gd -- 354 112403 1
"$G" --path . --headless -s tests/alpine_chunk_test.gd -- 354
"$G" --path . --audio-driver Dummy --disable-vsync --max-fps 60 -s tests/environment_performance.gd
```

[独立预览实测、瀑布、新旧对比和录像](../../preview/water/TEST_REPORT.md)
