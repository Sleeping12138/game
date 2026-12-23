# 幽暗森林水体预览

v7 正式原野已使用这套水体。[正式运行与验证](../../systems/water/GAME_INTEGRATION.md) 记录了流式地块、旧存档及画质切换行为。本页的 F1–F5 只在独立预览中生效。

在 Godot 4.8 中打开原野工程，双击 [water_preview.tscn](water_preview.tscn)，按 **F6** 运行当前场景。运行中按 **F5** 切换交互。编辑器中 F5 仍会启动正式主场景。预览不读取冒险进度，也不写入存档。

[16 秒实录](../../../../Docs/Screenshots/WaterPreview/water-preview.mp4) · [新旧对照，上旧下新](../../../../Docs/Screenshots/WaterPreview/comparison.png) · [测试记录与设备范围](TEST_REPORT.md)

在仓库根目录的 macOS 终端可直接运行以下命令。

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path outputs/OpenCitadel res://preview/water/water_preview.tscn
```

| 操作 | 效果 |
|---|---|
| WASD，双击同一移动键后按住，K 或空格 | 相机方向移动、奔跑、跳跃落水。建议在出生点先跳，再按住 W + D 向湖中走 |
| 右键拖动、滚轮、中键 | 旋转跟随镜头、缩放、恢复跟随 |
| 0 / 1 / 2 / 3 / 4 / 5 | 跟随、总览、湖岸、倒影、浅水、河流。固定镜头时角色仍可走出画面 |
| R / H / Esc | 回到浅滩、显隐面板、退出 |
| F1 / F2 | 同地形切换原水与新水、循环高 → 中 → 低 |
| F3 / F4 / F5 | 新水反射、动态泡沫、角色交互，互相独立。低档 F3 控制天空与环境高光 |
| 手机横屏 | 左侧拖动，回中后快速同向再推奔跑，右侧点按跳跃，底栏可直接点按 |

预览使用原骑士的胶囊、地形碰撞、移动、跨阶和骨骼动画。独立场景不绑定正式游泳模块，以便演示水中奔跑、起跳和落水。正式游戏原有游泳、禁跑禁跳、翻滚、战斗和存档规则均保留。湖心最深约 1.2 米，往世界 −Z 的浅岸可走出。上游与湖面之间是 2.8 米的真实断崖，按 5 可直接查看。

## 调参

选中场景根节点，在 Inspector 展开 **Config**。可将 [dark_forest_water.tres](../../systems/water/presets/dark_forest_water.tres) 另存为自己的副本，也可换用同目录的 lake_water.tres 或 river_water.tres。保存后重新按 F6 构建场景。空白的 3D 编辑器视图是正常的，地块、角色和水面在运行时生成。

| 位置 | 参数用途 |
|---|---|
| 根节点 | World Seed 控制水岸噪声与植被。Lake Level、Pond Level、River Lip 分别设湖面、独立池和瀑布顶沿的绝对高度，默认 0、1.05、2.8 米。微调范围按当前岸顶和床底余量限制 |
| 水色与深度 | 四段色板、Opacity 与 Height Offset。偏移量作用于所有水位，近岸和浅底进一步限幅，不移动碰撞面 |
| 波浪与水流 | 振幅、频率、速度，世界 XZ 水流方向和速度。零向量沿已有河道，非零方向只影响有流量且与指定方向同向的平缓河段 |
| 泡沫与倒影 | 颜色、宽度、密度、反射强度、镜面宽度与刷新率 |
| 涟漪与水花 | Ripple Strength 影响足迹与模拟冲击，Splash Count 为高档单次水滴数 |
| 局部模拟与性能 | Quality、Mobile Quality、Simulation Resolution 与 Simulation Hz。手机默认中档，仍可手动切换。右上显示 FPS、全场绘制调用、视锥内水块、模拟设定与反射纹理宽度 |

## 水体模块约定

- [water_manager.gd](../../systems/water/water_manager.gd) 挂在世界原点。传入 v7 地块数组、正交相机、配置和可选岩石接触圆，每个圆为 Vector3(x,z,半径)。水面与交互只读。每世界一个管理器，setup 调用一次，track(actor) 可注册多个 Node3D，节点原点在脚底。首个角色是模拟中心。untrack(actor) 解除监听，已释放对象自动剔除。
- 使用世界 XZ 米制格，Y 向上。8 米地块围绕 t.pos，10×10 数组含四周各一格。湿格使用 levels、surface 和 depth，桥面 ground 保留给通行。额外 flow 为可选的 100 项 PackedVector2Array。没有流向时，用完整布局从木桥沿主水系定位东端出口，逆向计算下游距离。不能从缺失上游信息的零散块可靠推断整条河的流向。
- 碰撞与可见地形仍由原生 Terraces 生成。每个湿块共用一种材质，岸距及深度在共用边界重算，落差只由较高的一侧生成。远处减少细节，摄像机看不到水面时停止局部模拟和镜面更新。预览一次构建全样地，不接管正式地图的分块加载器。
- 第 1 个可见层为反射对象，第 2 层为地表与草，第 3 层为水和粒子，第 20 层预留给镜头不可见的简化岸壁。所有水体共用一个镜像相机，静水位参与逐点重投影。此方法只面向项目的正交、无滚转相机。
- [来源和移植明细](../../systems/water/third_party/SOURCE.md) 与 [测试记录](TEST_REPORT.md) 分开维护。只有测试和截图脚本会读回纹理。
