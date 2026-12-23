# 幽暗森林水体预览验收记录

> 本文记录确认前的独立预览。随后完成的正式游戏接入及实测数据见[正式版记录](../../systems/water/GAME_INTEGRATION.md)。

2026-12-20 在 macOS 的 Apple M2 上用 Godot 4.8.stable.official.6b1d9928d 运行。预览入口为 [water_preview.tscn](water_preview.tscn)。[操作和调参](README.md) · [源码与 MIT 许可](../../systems/water/third_party/SOURCE.md) · [实测日志](../../../../Docs/Screenshots/WaterPreview/measurements.txt)

本次新增独立水体、预览和测试文件。正式工程仍以 `res://scenes/main.tscn` 启动，未改动工程配置、正式水体、角色、控制器、镜头、地图生成、存档或导出预设。预览不会读写正式进度。

## 实际运行画面

[16 秒实录](../../../../Docs/Screenshots/WaterPreview/water-preview.mp4) 为 1280×720、H.264、30 帧/秒、无声。相机和骑士输入由脚本驱动。Godot 逐帧执行动画、物理和水面模拟，帧后采集 480 张图，用 FFmpeg 编码。固定时间步只用于捕获和功能检查。性能测试独立计时。

[![新水体](../../../../Docs/Screenshots/WaterPreview/overview.png)](../../../../Docs/Screenshots/WaterPreview/water-preview.mp4)

| 检查点 | 画面 |
|---|---|
| 同地形、同机位，顶部原水体，底部新水体 | [上下对照](../../../../Docs/Screenshots/WaterPreview/comparison.png) · [原水体](../../../../Docs/Screenshots/WaterPreview/original.png) · [新水体](../../../../Docs/Screenshots/WaterPreview/overview.png) |
| 岸边、岩石接触和镜像扭曲 | [岸边泡沫](../../../../Docs/Screenshots/WaterPreview/shore.png) · [开启反射](../../../../Docs/Screenshots/WaterPreview/reflection.png) · [关闭反射](../../../../Docs/Screenshots/WaterPreview/reflection_off.png) |
| 角色、浅滩和调试面板 | [涉水](../../../../Docs/Screenshots/WaterPreview/wading.png) · [落水](../../../../Docs/Screenshots/WaterPreview/landing.png) · [运行面板](../../../../Docs/Screenshots/WaterPreview/controls.png) |
| 独立水位、折弯河段与跌水 | [高池](../../../../Docs/Screenshots/WaterPreview/pond.png) · [上游](../../../../Docs/Screenshots/WaterPreview/upstream.png) · [河流](../../../../Docs/Screenshots/WaterPreview/river.png) · [瀑布](../../../../Docs/Screenshots/WaterPreview/waterfall.png) |
| 画质 | [高](../../../../Docs/Screenshots/WaterPreview/high.png) · [中](../../../../Docs/Screenshots/WaterPreview/medium.png) · [低](../../../../Docs/Screenshots/WaterPreview/low.png) |

## 工程基线与适配

- 桌面和移动端均使用 GL Compatibility。实机日志为 OpenGL 4.1 Metal 90.5。窗口 1280×720，游戏按比例在高 360 像素的正交视口绘制并用最近邻放大。正式移动端帧预算提供 360、306、270 三档高度。独立预览使用初始 360 高度，触控默认中档，关闭太阳实时阴影。
- 正式预设 4 的默认生成范围为 340×340 米，配置海拔下限 −3、上限 72 米，台阶 0.30 米。Highlands v7 使用种子和一米格，XZ 是水平面，Y 是高度。每个 8×8 米物理地块带四周一格数据，流式加载可将地块组合为 8、16、24 米块。原生 12 个种子的实测地形高差为 63.6 至 66.9 米。
- 原有 WaterMesh 从湿格和静水位建网，WaterWaves 同步 CPU 波高与 GPU 顶点，用于漂木、角色脚部查询和涟漪。F1 保留原组件及漂木。新模块单独读取 levels、depth 和 surface，保持桥面 ground、碰撞与可通行性。预览沿用原生骑士、正交相机、地块、松树、草、火盆与云影，增加程序化岩石和香蒲，调整局部光照与雾距。未添加天气控制。
- 预览样地按同一格式构建 7×7 个地块，默认种子 354 控制地表变化和植被。湖面 0 米，独立池面 1.05 米，上游从 3.08 米降至 2.8 米，末端有约 4 米宽的瀑布。河道和演示路线经过专门布局，正式随机世界另用地形测试验证。
- 上游和本工程均使用兼容渲染器。移植四向通量及水深更新、泡沫平流与衰减、波列、波面法线、指数吸收、分段调色、像素泡沫和正交镜面。地形固定，高低水位分别计算，瀑布幕面与下游冲击单独生成。去掉泥沙、地貌变化及倒水等玩法。未引入上游场景或操作逻辑。

## 性能

Apple M2，窗口 1280×720，实际三维视口 640×360。调试运行，关闭 VSync，默认预览种子，镜头 1，视锥中 12 个水块。角色在浅滩往返奔跑。每档先预热 1.6 秒，再用单调时钟测量 7 秒。每帧从一次 frame_post_draw 到下一次计时，含引擎调度、呈现和限帧等待，未进行截图或纹理读回。两轮都没有被遮挡后强制绘制的帧。全场绘制调用包含地形、植被、UI 及各视口。

| 档位 | 局部模拟 | 共享反射纹理 | 涟漪上限 / 单次水滴 | 限 60 平均 FPS | P95 / P99 / 最长帧（毫秒） | 平均绘制调用 |
|---|---|---|---:|---:|---:|---:|
| 高 | 96²，30 Hz | 480×270，30 Hz | 8 / 12 | 59.98 | 18.86 / 27.20 / 28.22 | 279.0 |
| 中 | 64²，15 Hz | 240×135，15 Hz | 5 / 6 | 59.99 | 19.34 / 27.33 / 28.79 | 246.1 |
| 低 | 关闭 | 天空色与环境高光 | 3 / 0 | 59.99 | 17.94 / 18.44 / 18.81 | 211.0 |

| 不限帧 | 样本数 | 平均 FPS | 平均 / P95 / 最长帧（毫秒） |
|---|---:|---:|---:|
| 高 | 2674 | 381.99 | 2.62 / 4.91 / 10.16 |
| 中 | 2697 | 385.19 | 2.60 / 4.95 / 8.71 |
| 低 | 2901 | 414.37 | 2.41 / 4.68 / 8.89 |

限帧各采到 420 帧，平均接近 60 FPS，但部分帧超过 16.67 毫秒。不限帧数字表示本机小视口的渲染吞吐，不能当作屏幕刷新率、整张地图负载或移动端帧率。模拟按时间限频，帧率越高，包含镜面和模拟的帧占比越低。

初测高、中档首次水花出现约 100 毫秒尖峰。禁用水花的对照测试中尖峰消失。改为小型粒子池，与瀑布飞沫共用网格和材质后，上表路线未复现。没有可见瀑布时首次绘制仍可能产生开销。早期不限帧低档还记录过一次 2235.54 毫秒的停顿，后续没有复现，原因未确定。上述样本不包含首次载入或切档，未进行长时间温升测试。

## 测试结果

| 内容 | 验证及结果 |
|---|---|
| 正常启动 | 直接启动独立场景 120 帧，未见脚本、资源和 Shader 错误 |
| [水面几何](../../tests/water_geometry_test.gd) | 预览及正式生成种子 354、112403、1，水位偏移 0、+0.06、−0.06 米。累计检查 35,769 次湿格、30,258 个跨块边界顶点和 19,233 个落差三角形。湿格覆盖、波谷净空、流向、退化面、共享属性与输入哈希均通过 |
| [GPU 模拟](../../tests/water_simulation_test.gd) | 实际 GL 读回 18 项通过。含静水、传播和消散、泡沫位移、跨高程隔离、4 米窗口迁移、瀑布源、32² 60 Hz 与 128² 10 Hz 两组边界参数 |
| [交互和切换](../../tests/water_preview_test.gd) | 桌面 28 项通过，含 F1–F5、跑动、落水、静止消退、第二个角色、镜面像素、视锥外暂停、恢复与地形只读。另用注入触摸事件验证 13 项，含双推奔跑、多指跳跃与底栏按钮 |
| 预设与镜头 | 运行湖泊和河流资源，切换三档，检查两组独立水位和极限偏移、128 与 1024 像素反射宽度。验证双击奔跑、起跳、六个镜头及从左右浅滩和湖心走出 |
| 视觉检查 | 对比镜面开关、三档、瀑布上下游、岩石接触、角色半浸与岸边画面。在这些机位未观察到新水面的明显裂缝、岩石前后遮挡反转或角色被整片覆盖。F1 的原水体在该大落差上可看到竖纹和局部闪烁 |
| 原游戏回归 | 移动 52、水中控制 101、游泳 2141、游泳尾迹 10、鼠标相机 28、环境 42、战斗与存读档 27、原水体 15 项均通过。原 GPU 波高与 CPU 对比 4590 个样本，最大差约 1.02 毫米。过桥 96 帧、涉水 127 帧及 12 个种子水系检查均无失败 |

## 适用范围与待验证项

1. 高中档仅模拟首个跟踪角色周围 16×16 米，远景使用简化波纹与环境光。不同高度共享一个正交镜像相机，露出水面的岸壁使用简化几何。高差大、接近视口边缘或转动很快时，可能缺失局部倒影。岩石碰水按接触圆估算。
2. 预览一次创建样地。正式地图的增量加载和卸载仍由原系统处理。无显式流向时根据完整布局和本项目桥位、东端出口重建水流。该推断不适用于任意孤立地块。各水位不交换实际水量。新水体不接管原漂木浮力。
3. 独立场景保留骑士陆地控制，仅在预览里不绑定游泳模块，便于测试跳跃和奔跑。正式游戏的水中移动和战斗逻辑维持原状。
4. [Android ARM64](../../../WaterPreview/DuskKeep-WaterPreview-arm64.apk) 和 [Windows x64](../../../WaterPreview/DuskKeep-WaterPreview-x64.exe) 均为本机独立调试导出物，位于 Git 忽略的 outputs/WaterPreview。仅在临时副本中调整启动场景和应用名。APK 包名为 com.duskkeep.waterpreview，通过 V2、V3 签名与 16 KB 对齐检查。EXE 为 PE32+ 内嵌 PCK。已验证两包的 [SHA256SUMS](../../../WaterPreview/SHA256SUMS)、许可和资源，在 Mac 上读取两个导出包的资源并启动预览，验证 F1 与三档切换。
5. 未在 Windows、Android 或 iOS 设备上运行。ADB 未发现连接的 Mate60 Pro。尚无真机性能、驱动兼容性和持续功耗结论。

## 复现

在仓库根目录运行，图形测试需保留真实显示环境。性能命令不要添加 `--fixed-fps`。

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
cd outputs/OpenCitadel
"$G" --path . --headless -s tests/water_geometry_test.gd -- 354 112403 1
"$G" --path . --audio-driver Dummy --disable-vsync --resolution 320x180 -s tests/water_simulation_test.gd
"$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 60 -s tests/water_preview_test.gd
"$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 60 -s tests/water_preview_test.gd -- --touch
"$G" --path . --audio-driver Dummy --disable-vsync --max-fps 60 -s tests/water_preview_test.gd -- bench
"$G" --path . --audio-driver Dummy --disable-vsync -s tests/water_preview_test.gd -- bench
"$G" --path . --audio-driver Dummy --disable-vsync -s tests/environment_water_test.gd
```

在同一终端可使用 [采集脚本](../../tests/water_capture.gd) 将运行画面另存至临时目录。

```sh
D="$(mktemp -d)"
WATER_SHOTS="$D" "$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 30 -s tests/water_capture.gd
WATER_SHOTS="$D/frames" "$G" --path . --audio-driver Dummy --disable-vsync --fixed-fps 30 -s tests/water_capture.gd -- reel
ffmpeg -framerate 30 -start_number 0 -i "$D/frames/%04d.png" -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart "$D/water-preview.mp4"
```
