# 金发战士 · 后伸持剑跑步 v001

正式工程使用 `assets/warrior/Sprint.res` 中的 `SwordSprint`。双击同一方向并按住，右手向后持剑，左手随步伐摆动。第 18 帧采用已确认的 v003 跑姿，参考图中朝镜头的一侧为右臂。挥剑、跳跃、翻滚等状态由原控制器接管。

| 内容 | 实现与文件 |
| --- | --- |
| 动作源 | 本机 DuskKeep 根目录下 `Art/animations/warrior_sprint/v001/model/WarriorSprint.blend`，含摄影棚、剑和可编辑的 Vanguard 动作。请从时间轴 0～39 帧循环播放，40 帧用于闭合 |
| 中间文件 | 同目录 `WarriorSprint.glb`，只包含原战士和这条动作。正面 Blender −Y，对应 Godot 模型 +Z。重新导入的参考包围盒为 1.13 × 1.80 × 0.76 米，按 Godot X、Y、Z 计 |
| 资产成本 | 原角色 30,690 三角面、1 个材质、22 根骨骼。正式游戏只增加 14,566 字节的动作库，复用右手 Weapon.R、装备网格、碰撞体和战斗时钟 |
| 动作结构 | 每秒 120 个采样，40 个间隔。胯部仅做垂直位移，19 根骨骼使用局部四元数。前 17 轨与行走顺序一致，颈部、左右锁骨另加 3 轨。按原步相取样，全速一周期约 0.34 秒 |
| 预览 | 同版 `preview/gameplay.mp4` 为主场景 60 Hz 实拍与局部慢放。`stride.mp4` 为 Godot 角色单独慢放。`keyframes.png`、`views.png` 和 `sprint.png` 为引擎内动作、正侧背与参考关键帧。实拍停步时石柱短暂挡住剑尖，保留场景遮挡 |
| 验收 | 同版 `tests/` 存放 Blender 回读、Godot 导入、隔离实拍和正式回归记录。数值与范围见 [测试报告](../../TEST_REPORT.md) |

原始摄影棚与中间文件按仓库现有配置保存在本机 Art 目录，不随运行包发布。正式工程和本目录脚本可直接使用已烘焙资源运行和测试。

## 重建与检查

在隔离的 Godot 工程副本中执行。下例以本机应用路径为例，输出目录取新的版本号。烘焙命令会写入该副本的 Sprint.res。

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
B=/Applications/Blender.app/Contents/MacOS/Blender
SRC=source_art/warrior_sprint
ART="$HOME/Desktop/DuskKeep/Art/animations"
OUT="$ART/warrior_sprint/v002"
mkdir -p "$OUT/model" "$OUT/preview/frames" "$OUT/bridge"
"$B" -b --factory-startup --disable-autoexec --python-exit-code 1 --python "$SRC/build.py" -- "$ART/warrior_run_pose/v003/model/Sprint.blend" "$OUT/model"
"$B" -b --factory-startup --disable-autoexec "$OUT/model/WarriorSprint.blend" --python-exit-code 1 --python "$SRC/check.py"
"$B" -b --factory-startup --disable-autoexec --python-exit-code 1 --python "$SRC/reimport.py" -- "$OUT/model/WarriorSprint.glb"
"$G" --headless --path . --import
"$G" --headless --path . -s "$SRC/bake_sprint.gd" -- "$OUT/model/WarriorSprint.glb"
"$G" --headless --path . --fixed-fps 60 -s tests/warrior_motion_test.gd
"$G" --headless --path . --fixed-fps 60 -s tests/sprint_pose_test.gd
"$G" --headless --path . --fixed-fps 60 -s "$SRC/sweep.gd"
"$G" --path . --fixed-fps 60 --resolution 1280x720 -s "$SRC/gameplay.gd" -- "$OUT/bridge"
"$G" --path . --fixed-fps 60 --disable-vsync -s "$SRC/preview.gd" -- "$OUT/preview" --film
```

`build.py` 从已确认姿势读取世界旋转，在每个采样时刻消除躯干扭转对右臂的影响。手腕随前臂转动，手指、剑柄和武器挂点沿用现有模型。摄影棚的剑只用于核对动作，导出前会移除。导出器对摄影棚材质中多个纹理采样器发出提示，正式游戏仍使用原模型的材质。恢复旧跑姿时可将 `run_clip` 切回原库的 Running_A，同时还原对应的混合与测试逻辑，无需修改存档。
