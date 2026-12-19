# KayKit Character Animations · Free 1.1

[动作索引](clips.csv) · [作者下载页](https://kaylousberg.itch.io/kaykit-character-animations) · [随包 CC0 许可](License.txt)

这里保存 Kay Lousberg 提供的 14 个动画 GLB。Godot 4.8 在独立工程中读到了 173 条片段记录。每套骨架内按名称去重后，中型 132 项、大型 29 项，各计一次 T-Pose。索引保留每个文件内的原名和引擎读取的时长。下表不计各文件重复的 T-Pose。

## 城堡原野试玩

- 骷髅卫兵、弓手、断旗骑士、守墓术士和守门人优先试用 Rig_Medium。[骷髅专用动作](Rig_Medium/Rig_Medium_Special.glb) 包括苏醒、待机、行走、嘲讽、倒地和复活。
- 这五种怪物将 `handslot.r` 和 `handslot.l` 分别改名为 `weapon_socket` 和 `shield_socket`。换名后与中型骨架的 23 个骨名一致。接入时仍需在游戏中检查缩放、握点和命中时机。
- 本目录通过 `.gdignore` 跳过自动导入。需要使用时，将选定的动画复制或提取到运行资源目录，再绑定到目标角色。当前没有修改游戏动作。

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
