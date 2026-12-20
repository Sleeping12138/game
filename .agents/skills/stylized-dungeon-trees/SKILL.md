---
name: stylized-dungeon-trees
description: 在暮堡换岗项目中，用 Blender 重建低面数松树、调整树冠轮廓与针叶风摆，或为其他树种制作近远两套 GLB 并在 Godot 原野镜头下验收。适用于树木建模、LOD、散叶、材质和导入复查。
---

# 地牢山松

先阅读项目根目录的 AGENTS.md、[Blender 地牢规范](../blender-dungeon-blockout/SKILL.md) 和当前游戏设计文档。对照 `outputs/OpenCitadel/scripts/world/field_paint.gd` 的种植点与 `scripts/view.gd` 的实际镜头。检查 Git 工作区，保留已有资源和未提交修改。

流程提炼自 [riverfjs/stylized-tree 的 SKILL.md](https://github.com/riverfjs/stylized-tree/blob/2f5241611d8ac9c47ea049581821300dcd576c54/SKILL.md)。生成脚本改编自其 `tree_kit.add_layer`、`Spawn.layer`、`plant_kit.crown_normals`，保留 [MIT 声明](LICENSE)。此版本直接使用 Blender 的 bmesh 和顶点色，无需 MTree、外部照片或 Python 图像包。

## 制作

1. 记录树高、冠幅、第一层枝叶高度、最宽处、主色、亮色和各级轮廓。松树样件使用 4.5 米高的四层不对称树冠、深绿暗面、蜜金新梢和外露根爪。游戏依据地块参数等比缩放。Blender Z 轴向上，原点对准树干底面中心。
2. 修改 [scripts/build.py](scripts/build.py) 中的 `LAYERS`、`BARK` 和 `FOLIAGE`。层参数依次为基部高度、层高、半径和侧枝团数量。先排大体块，再增加侧枝。保留明暗层次与负空间。多层叶团法线部分混入整冠椭球法线。检查枝尖埋入叶团，不出现浮叶或退化面。需要看清的枝条直径至少占两像素，当前 14 米覆盖 360 行，对应约 0.078 米。
3. 保证两档共用轴向、支点、高度、顶点色和主体轮廓。着色器按绿色通道高于红色通道识别叶面，换成秋色时同步更换判断。近景保留根爪、侧枝和针叶，远景保留主冠和树干。近景网格与所有针叶合计目标每株不超过 300 三角面。异形树种同步更新形状断言、散叶范围和测试基准。
4. 从项目根目录在独立后台进程生成。设置 `BLENDER` 和 `GODOT` 为可执行文件路径，本流程验证过 Blender 5.3.1 和 Godot 4.8 GL Compatibility。将示例中的 `v002` 改成未使用的版本号。脚本会拒绝覆盖已有样件。

```sh
skill="$PWD/.agents/skills/stylized-dungeon-trees"
out="$PWD/Art/environment/trees/v002"
"$BLENDER" --background --factory-startup --python-exit-code 1 \
  --python "$skill/scripts/build.py" -- --out "$out"
```

`pine.blend` 内含近景 Pine 和默认隐藏的 PineFar。两份 GLB 各包含一个网格，选中导出，glTF +Y Up，单个材质及 COLOR_0。修改脚本后重新生成，避免手改导出文件。新树种单独命名并更新资源引用。

## 导入与验收

1. 分别按地牢规范在空项目运行 `check_asset.gd` 的 static 检查。核对高度、根部、三角面、材质和导入错误。
2. 在临时游戏副本中试用样件。保留现有 `.glb.import`，使用 PackedScene 导入，关闭自动 LOD、动画和阴影副本。示例从项目根目录执行，使用当前脚本和材质。

```sh
trial=$(mktemp -d)
rsync -a --exclude=.godot/ outputs/OpenCitadel/ "$trial/"
cp "$out"/pine*.glb "$trial/assets/environment/trees/"
"$GODOT" --headless --path "$trial" --import
"$GODOT" --headless --path "$trial" -s tests/environment_tree_test.gd
"$GODOT" --path "$trial" --rendering-method gl_compatibility --windowed \
  --resolution 640x360 --audio-driver Dummy --fixed-fps 60 \
  -s tests/environment_tree_test.gd -- "$out"
```

3. 查看日志及三个实拍文件。检查 `pine-game.png` 的游戏镜头、`pine-turnaround.png` 的正侧背和 `pine-far.png` 的简模。确认远近切换无明显跳动、风动画在暂停时保持、亮部不过曝、枝条不闪烁。无图形设备时将画面检查列为未验证。
4. 只在用户已授权接入时更新指定游戏资源。保留原有地图碰撞、寻路、战斗和存档。复测 `tests/prop_visibility.gd` 及实际原野，核查玩家身前身后均无整株消失。新增外部资源前逐项核实商业许可并更新第三方声明。

## 调整运行效果

在 `outputs/OpenCitadel/` 中使用 `scenes/environment/tree.tscn` 预览单株。地图复用 `scripts/environment/trees.gd`，调用 `build(root, tile, height)`，按现有游戏时钟调用 `tick(seconds, player_global_position)`，用 `set_quality(0…2)` 切档。

- `scripts/environment/tree_instance.gd` 的 `COUNTS` 控制每档针叶簇数。按三角形面积散布、固定种子并共享 MultiMesh。每簇由三片不透明三角形构成。
- `scripts/environment/trees.gd` 的 `NEAR_RADIUS` 控制与玩家的水平距离阈值。远景丢弃针叶，保留主体风动。
- `assets/environment/trees/tree.tres` 与 `tree_sprigs.tres` 共享 `wind_strength` 和 `wind_speed` 参数名。片段颜色分为树身 `tint` 和针叶 `jade`、`honey`。针叶 `sway_angle` 以度为单位。更改风速时同时调整两个材质。保留世界空间云影和统一暂停时钟。
