# 暗林试炼场

`scripts/stage.gd` 提供三个独立的 3D 预览环境。舞台地面高度为 0，单位为米。预览控制器负责相机、角色、特效和时间。切换环境前先移除旧舞台，避免多个 WorldEnvironment 同时生效。相机的 environment 留空。

```gdscript
var stage := preload("res://scripts/stage.gd").new()
add_child(stage)
stage.setup(1)       # 每个舞台只初始化一次
stage.sample(0.75)   # 播放过程中传入连续秒数，暂停时保持时钟
```

| setup 参数 | 背景 | 检查重点 |
|---|---|---|
| 0 | 深灰 1 米方格 | 轮廓、透明度、尺寸、触地 |
| 1 | 双火盆石庭、苔墙、蘑菇和山松 | 暗林实景模拟、命中可读性、树冠遮挡 |
| 2 | 亮灰 1 米方格 | 浅色刀光和预警边界的对比度 |

## 对照正式游戏

- `outputs/OpenCitadel/scripts/view.gd` 的地形模式低处以 38° 俯视，正交高度 16.8 米，臂长 165 米，远裁面 340 米，目标在脚点上方约 0.77 米。水平相机方向从目标指向 (1, 0, -1)。随海拔上升，正交高度增至 23.8 米，俯角增至 54°，地形遮挡时最高可到 69°。无地形的初始视角高度为 14 米。桌面游戏使用 360 像素高的子视口、最近邻放大，移动端按帧预算调节。实验室高清画面便于检查细节，请同时用远景判断实战可读性。
- 原有环境光为 `#9cb5e8`、强度 0.57，太阳光为 `#fff0e4`、强度 1.06，欧拉角 (-55°, 138°, 0°)。林地沿用色相与方向，强度分别调到 0.50 和 0.96。舞台默认不开 Glow、动态阴影和全屏后处理。
- `Docs/Monsters/第一层-幽暗森林-怪物技能设计.md` 给出怪物设计。未发现可独立启动的同名第一层成品地图。本场地从游戏环境素材和代码副本重新布景，石庭、火盆、残墙、蕨叶、岩石和蘑菇均为预览专用程序几何。场地没有碰撞、导航或战斗脚本。正式地图种子、玩法遮挡、地形起伏、踏草、动态雾和真实战斗负载均需另验。

## 制作与调试

- `stage.gd` 固定独立随机种子 74191。修改 `_grove` 可调整近远树带，`_cover` 控制草簇、岩石和蘑菇，`_ruins` 控制残墙与火盆。火光由不透明模型和 `stage_stone.gdshader` 中的地面光斑模拟。挪动火盆时同步调整两处坐标。512×512 单通道 R8 接触阴影图只在搭建时生成，原始像素约 256 KiB。
- 植被、岩石和砌块按几何种类合并为 MultiMesh。树冠随相机绕行下沉避让，保持中央视野。近景建议俯角 38°、目标高度 0.8 米、正交高度 5.65 米。极低角度下前景墙柱可能遮边。 `stage.sample(t)` 更新 12 Hz 叶片风动和 8 Hz 云影。火盆、火星为静态布景。
- 在 Apple M2 与 Godot 4.8 标准版的独立小工程中，以 1280×720 分别运行 OpenGL Compatibility、Metal Mobile 和 Metal Forward+。三个后端均可生成灰底、明亮、正面与绕行林地和远景截图，未见舞台 Shader 编译错误。检查了三个后端的林地近景及 Compatibility 不同视角。Metal 的树叶略亮。手机实机表现待测。

## 资产和授权

- 直接复制本项目 `outputs/OpenCitadel/assets/environment/trees/pine.glb` 和 `pine_far.glb` 到 `assets/stage/`。使用原 `scripts/environment/grass.gd` 的草簇几何生成方法，移植 `scripts/world/soil.gdshader` 的色块噪声，参考 `scripts/world/masonry.gd` 的砌块造型。实验室没有指向游戏工程的资源引用。
- `shaders/stage_grass.gdshader`、`stage_clouds.gdshaderinc` 来自项目中的草地着色器，保留风动和云影，移除角色交互。原始代码为 [Dylearn，2026，提交 7486b9b](https://github.com/DylearnDev/Dylearn-3D-Pixel-Art-Grass-Demo/tree/7486b9b99834d95c4287cc917971b3d74ba37d8c)，MIT。没有复制上游 CC BY 素材、商标或示例截图。
- `stage_tree.gdshader`、`stage_style.gdshaderinc` 由项目树木着色器调整，增加前景避让和林地色温。山松采用本项目生成的近远两种模型，建模方法和部分着色逻辑可追溯至 [riverfjs，2026，提交 2f52416](https://github.com/riverfjs/stylized-tree/tree/2f5241611d8ac9c47ea049581821300dcd576c54)，MIT。未复制其照片和示例模型。
- 溯源依据为游戏的 `THIRD_PARTY_NOTICES.md`。分发实验室时请保留 `assets/stage/licenses/` 中的 Dylearn.txt、tree-Dylearn.txt、stylized-tree.txt 三份许可和版权声明。导出时显式包含这些文本。其他游戏资产的权利仍按各自声明处理。
