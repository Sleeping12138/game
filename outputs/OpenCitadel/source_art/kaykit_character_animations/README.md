# KayKit Character Animations · Free 1.1

[动作索引](clips.csv) · [作者下载页](https://kaylousberg.itch.io/kaykit-character-animations) · [随包 CC0 许可](License.txt)

这里保存 Kay Lousberg 提供的 14 个动画 GLB。Godot 4.8 在独立工程中读到了 173 条片段记录。每套骨架内按名称去重后，中型 132 项、大型 29 项，各计一次 T-Pose。索引保留每个文件内的原名和引擎读取的时长。下表不计各文件重复的 T-Pose。

## 金发战士试接

| 操作 | Rig_Medium 原动作 | 游戏中的播放方式 |
|---|---|---|
| WASD | `Walking_B` | 原地走，按战士的腿长调整步幅 |
| 双击同方向并按住 | `Running_A` | 保持左右脚相位，从行走平滑切到奔跑 |
| J | `Melee_1H_Attack_Slice_Horizontal` | 反向采样横斩，让剑尖沿原刀光方向扫过正前方 |

[转换脚本](bake_warrior.gd) 将中型人偶的动作转到战士原有的 22 根骨骼上。游戏只需加载 [KayKit.res](../../assets/warrior/KayKit.res)。原始 GLB 仍由 `.gdignore` 隔离。待机沿用战士模型的 `Idle`，跳跃、受击和翻滚保留原动作。攻击读取战斗进度，站立时双脚撑地，跑动和空中挥击时下半身保留当前动作。武器和护甲沿用原挂点。

要恢复原有的程序动作，将 [gold_warrior.gd](../../scripts/gold_warrior.gd) 中的 `USE_KAYKIT` 改为 `false` 后重启游戏。无需更换模型或存档。

日常运行直接使用现成动画库。更新源动作或骨架时，在 `outputs/OpenCitadel` 下用 Godot 4.8 重新生成并检查。

```sh
godot --headless --import
godot --headless -s source_art/kaykit_character_animations/bake_warrior.gd
godot --headless --fixed-fps 60 -s tests/warrior_motion_test.gd
godot --headless --fixed-fps 60 -s tests/gold_warrior_test.gd
```

## 怪物适配参考

- 骷髅卫兵、弓手、断旗骑士、守墓术士和守门人优先试用 Rig_Medium。[骷髅专用动作](Rig_Medium/Rig_Medium_Special.glb) 包括苏醒、待机、行走、嘲讽、倒地和复活。
- 这五种怪物将 `handslot.r` 和 `handslot.l` 分别改名为 `weapon_socket` 和 `shield_socket`。换名后与中型骨架的 23 个骨名一致。接入时仍需在游戏中检查缩放、握点和命中时机。

## 源文件清单

| 骨架 | 分类与文件 | 片段数 |
|---|---|---:|
| Rig_Medium | [通用](Rig_Medium/Rig_Medium_General.glb) | 14 |
| Rig_Medium | [基础移动](Rig_Medium/Rig_Medium_MovementBasic.glb) | 10 |
| Rig_Medium | [进阶移动](Rig_Medium/Rig_Medium_MovementAdvanced.glb) | 12 |
| Rig_Medium | [近战](Rig_Medium/Rig_Medium_CombatMelee.glb) | 21 |
| Rig_Medium | [远程与施法](Rig_Medium/Rig_Medium_CombatRanged.glb) | 19 |
| Rig_Medium | [日常互动](Rig_Medium/Rig_Medium_Simulation.glb) | 13 |
| Rig_Medium | [特殊动作](Rig_Medium/Rig_Medium_Special.glb) | 14 |
| Rig_Medium | [工具](Rig_Medium/Rig_Medium_Tools.glb) | 28 |
| Rig_Large | [通用](Rig_Large/Rig_Large_General.glb) | 5 |
| Rig_Large | [基础移动](Rig_Large/Rig_Large_MovementBasic.glb) | 2 |
| Rig_Large | [进阶移动](Rig_Large/Rig_Large_MovementAdvanced.glb) | 4 |
| Rig_Large | [近战](Rig_Large/Rig_Large_CombatMelee.glb) | 15 |
| Rig_Large | [日常互动](Rig_Large/Rig_Large_Simulation.glb) | 1 |
| Rig_Large | [特殊动作](Rig_Large/Rig_Large_Special.glb) | 1 |

## 原始文件

本机完整源包保存在仓库根目录下的 `Art/animations/kaykit_character_animations/v001/source/`。free/ 里有完整的 GLB、FBX、两种示例人偶、贴图与许可。

原包 `KayKit_Character_Animations_1.1.zip` 的 SHA-256 为 `65882f31f905ad2e953819648a59287cdeab8f623908d5ef701971d3758be20f`。
