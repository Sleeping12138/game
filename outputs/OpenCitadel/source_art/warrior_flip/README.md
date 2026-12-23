# 金发战士二段跳前空翻 · v001

2026-12-20 在 Blender 5.3.1 制作，Godot 4.8 正式主场景实测。首次起跳沿用原动作。在空中松开并再按一次 K，或再次点触跳跃键，二次起跳成功后会收腿、向前翻转一周、伸腿回正。空中可以继续按 J 挥剑，地面 L 的闪避效果仍只属于地面翻滚。

| 项目 | 结果 |
| --- | --- |
| 源资产 | 从工程根目录看，母版在 `../../Art/animations/warrior_flip/v001/model/WarriorFlip.blend`，同目录保留可交换的 `WarriorFlip.glb` |
| 建模基准 | 原金发战士站立包围盒约 1.13 × 1.80 × 0.76 米，Blender 朝 −Y，Godot 模型朝 +Z，游戏角色朝本地 −Z |
| 网格 | 沿用战士本体 30,690 三角面、1 个材质、22 根骨骼。初始剑另有 80 三角面，游戏内两件合计 30,770。已有战士高于粗模软预算，保留原有蒙皮、外观与装备接口，本次未增加角色网格 |
| 动作 | `AirFrontFlip`，第 0～30 帧，60 Hz 共 31 个采样，单次 0.50 秒。固定 Root，Hips 绕收身重心旋转，19 条旋转轨道、1 条髋位移轨道。运行时只增加 10,512 字节的 `assets/warrior/Flip.res` 动画库和对应代码 |
| 武器 | Blender 动作文件只包含身体与骨架。游戏在 Weapon.R 的 SwordSocket 装配当前武器。原画中部分姿势剑尖始终朝前，实机让剑随握剑手转动，主动挥剑时按原攻击弧线调整肩部 |
| 特效 | 两道青绿风环留在二次发力处，六片叶子散开，金色弧光随身体翻转。风环 0.37 秒，叶片最长 0.70 秒。共用一次动态表面更新，峰值 900 个顶点，离场清空 |
| 控制 | 角色控制器继续管理位移、重力、朝向和直立碰撞胶囊。翻转无额外伤害或无敌。落地、入水、击倒、死亡时终止，暂停冻结。战斗存档的可选 air_flip 字段保留起点、时间和混合姿势参数 |
| Godot 预览 | 资产目录的 `preview/gameplay.png` 与 `double_jump.mp4` 来自主场景。视频先是正常速度的默认视角，随后是拉近视角的三分之一速度回放。`keyframes.png` 为五个姿势，`views.png` 为正侧背，`turn.png` 为斜侧六帧。后三张为 Godot 单独布光的动作预览 |
| 实测 | Blender 重开母版和 GLB 后 31 帧方向一致，剑刃中心线到身体网格的最小抽样距离约 0.110 米。Godot 复导入 1 个动作、1 个蒙皮网格、22 根骨骼。实机躯干累计前转 359.54°，二跳高度增加 1.667 米，775 次剑尖采样最大偏角 3.68° |
| 范围 | macOS Apple M2 运行。检查了 Windows 与 Android 资源包，未在 Windows 或手机安装运行。剑身距离来自普通前翻的初始剑中心线抽样，不保证所有换装与攻击时刻都无交叠 |

## 重建和复测

在独立工程副本根目录运行。将 B、G 指向本机可执行文件。先导入原工程，再从战士原始文件构建。烘焙会写入当前副本的 Flip.res。若手工调整了母版，直接从 Blender 导出选择的骨架、网格和同名动作至 GLB，跳过 build.py，避免覆盖手工调整。

```sh
B=/Applications/Blender.app/Contents/MacOS/Blender
G=/Applications/Godot.app/Contents/MacOS/Godot
S="$PWD/source_art/warrior_flip"
OUT="$(mktemp -d)"
"$G" --headless --import --path .
"$B" -b --factory-startup --disable-autoexec --python-exit-code 1 --python "$S/build.py" -- --source "$PWD/assets/warrior/Warrior_Axe_Idle.glb" --out "$OUT"
for fmt in blend glb; do
  "$B" -b --factory-startup --disable-autoexec --python-exit-code 1 --python "$S/check_blender.py" -- "$OUT/WarriorFlip.$fmt"
done
"$G" --headless -s "$S/bake_flip.gd" -- "$OUT/WarriorFlip.glb"
"$G" --headless --fixed-fps 60 -s tests/flip_game_test.gd
"$G" --fixed-fps 60 -s tests/flip_burst_test.gd
"$G" --fixed-fps 60 -s "$S/preview.gd" -- "$OUT"
"$G" --fixed-fps 60 --resolution 1280x720 -s "$S/gameplay.gd" -- "$OUT/frames"
```

只将动作库、角色控制脚本、翻转混合器与特效用于游戏运行时。此目录有 .gdignore，Blender 文件留在 Art 下，测试均使用独立存档。检查记录位于同版本资产目录的 tests 文件夹。
