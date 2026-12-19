# 城堡原野试玩 · KayKit 怪物 v001

[原野替换前](OpenCitadel-before.png) · [原野替换后](OpenCitadel-after.png) · [守门人冲锋](OpenCitadel-charge.png) · [Android 群战](OpenCitadel-android.png) · [正侧背](views.png) · [动作关键帧](actions.png)

[OpenCitadel](../../outputs/OpenCitadel/project.godot) 已启用全部八种怪物。下图在 Godot 4.8 的原野起点拍摄。两次使用种子 354、同一正交相机和相同的八个站位。内部画幅 640×360，窗口 1280×720。合影为便于比较而摆放，实际开局仍从安全区出发，在原野各处遇敌。

![连续原野起点的八种新怪物](OpenCitadel-after.png)

## 来源与改动

[Kay Lousberg 的 KayKit Skeletons Free 1.1](https://kaylousberg.itch.io/kaykit-skeletons) 随附 [CC0 许可](../../outputs/OpenCitadel/assets/monsters/KayKit_License.txt)。使用免费版四种角色、武器配件、Idle_A 和 Walking_A。免费版没有守门人，使用 Warrior 改造。泥团、蝠和蘑菇以原物种为基础重新制作，脸部取自 Minion 头骨和眼睛。命中、追击、投射物类型、首领阶段、召唤、掉落和存档 ID 保持原样。

每个角色 GLB 含一个蒙皮网格、一个材质和三个独立动作 `idle`、`walk`、`attack`。下表中高度是 Blender 回读源场景后带装备的待机起始帧，从地面原点到最高顶点。三角面为导出的基础网格，包含武器的行已分列单件和总数。

| 怪物及文件名 | 造型与来源 | 高度（米） | 骨数 | 本体三角面 | 独立挂件三角面 | 合计 |
|---|---|---:|---:|---:|---|---:|
| 卫兵 guard | Minion，红缨盔、肩巾 | 1.734 | 23 | 1,605 | blade 292，buckler 294 | 2,191 |
| 弓手 archer | Rogue，绿兜帽、箭筒，手持弩 | 1.683 | 23 | 1,769 | crossbow 367 | 2,136 |
| 泥团 slime | 绿泥、嫩芽、骨面具 | 0.941 | 4 | 795 | 无 | 795 |
| 钟楼蝠 bat | 折翼、尖耳、獠牙 | 0.779 | 5 | 822 | 无 | 822 |
| 火药蘑菇 mushroom | 红伞盖、金色斑点、引信 | 1.220 | 5 | 895 | 无 | 895 |
| 断旗骑士 knight | Warrior，蓝甲、叉尾战旗 | 2.742 | 23 | 2,008 | longsword 392 | 2,400 |
| 守墓术士 mage | Mage，紫袍、翘帽檐、青色晶石 | 2.748 | 23 | 1,384 | staff 398 | 1,782 |
| 王城守门人 boss | Warrior，重甲、披风、王冠 | 3.638 | 23 | 2,224 | greatsword 392，shield 375，crown 116 | 3,107 |

共 16 个 GLB，合计 1,531,204 字节。每个角色与每件挂件各一份时共 14,128 个三角面。每件装备一个材质，装备和身体在引擎中共用顶点色材质，王冠按阶段切换。卫兵、弓手和骑士本体超过原型软预算。保留了眼眶、手部、骨骼关节和头部轮廓。已合并材质、焊接 UV 缝的重复点并对躯干和四肢减面。行走采样中脚底最深约低于地面 1.7 厘米。飞蝠基础离地高度由原游戏控制，约 1.95 米。

## 接入与回退

- [资源目录](../../outputs/OpenCitadel/assets/monsters/) 的模型局部 +Z 朝前。骨名为 `head`、`weapon_socket`、`shield_socket`。人形保持共用骨架，通过 `BoneAttachment3D` 连接独立挂件。非人形保留 `Body/RightHand` 空节点。
- [视觉层](../../outputs/OpenCitadel/scripts/combat/monster_model.gd) 继续管理血条、影子、遮挡、受击与王冠颜色。[装配与动画](../../outputs/OpenCitadel/scripts/combat/kaykit_rig.gd) 用敌人现有时钟采样，受击、预警、伤害窗口与位移由原战斗系统管理。移除 `LOADOUT` 中任意一项即可单独恢复该种怪物的原程序模型。
- 开发机美术目录为 `Art/monsters/kaykit_skeletons/v001/`，按仓库约定保留在本机，含下载包、可编辑场景、构建脚本、回读结果、独立测试项目及战斗录像。游戏运行无需 Blender。

## 原野验证

Blender 5.3.1 回读了 8 个源场景和 16 个 GLB。逐顶点检查骨骼权重，每点最多 4 根骨骼。Godot 4.8 独立导入后对 24 段动作各采样 61 帧，未测到根节点漂移。原野实景中分别检查待机、行走、蓄力和出招，32 次挂点采样的最大位置误差小于 0.001 毫米。

- 先单独接入卫兵，确认对象池与旧程序模型共存后再接入全组。八种模型通过 [113 项外观测试](../../outputs/OpenCitadel/tests/monster_rig_test.gd) 和 135 项对象池检查。战斗与翻滚 55 项、单局和存档 156 项、拾取与背包 113 项、战士 49 项、界面 74 项、移动 45 项和移动显示 36 项均通过。
- 替换前的原野工程建立独立测试存档，新工程通过“继续游戏”恢复。49 个敌人的状态一致，守门人从第二阶段横扫前摇剩余 0.42 秒继续。建档与恢复检查共 63 项通过。
- 连续原野 100 个种子采样、24 次实际往返、4 个方向的隐藏区往返及两条通关路线均通过。种子 1012 的窗口回放使用初始铁剑击败守门人，完成三阶段战斗、升级和传送门结算。视频为 30 帧每秒的无声实机录制，保存在开发机的 `Art/monsters/kaykit_skeletons/v001/open_field/route/duel.mp4`。
- Apple M2 的桌面窗口测试在探索、群战和守门人各采集 360 帧，均未出现超过 33.34 毫秒的提交间隔。AOSP 35 ARM64 模拟器使用独立压力测试包，2 核、2,560 MiB、Apple M2 主机 GPU。群战最多 14 只活跃敌人，平均 57.86 FPS，最长帧 44.31 毫秒。守门人平均 57.69 FPS，最长帧 219.36 毫秒。两段结束时内部画幅均为 480×270。未测手机真机或 Windows 设备帧率。

在仓库根目录运行以下回归测试。最后两项需要图形窗口。

```sh
cd outputs/OpenCitadel
godot --headless --import
for test in monster_rig_test pool_test combat_test roll_combat_test run_test gold_warrior_test interface_test movement_test pickup_test bag_slots_test bag_test routes open_walk open_secrets
do
    godot --headless --fixed-fps 60 -s "tests/$test.gd" || exit 1
done
godot --fixed-fps 60 --audio-driver Dummy -s tests/mobile_test.gd
godot --fixed-fps 60 --audio-driver Dummy -s tests/route_ui.gd
```

## 历史记录 · 早期地牢测试工程

[王座厅替换前](before.png) · [王座厅替换后](after.png) · [独立游戏角度对照](game.png)

以下数据来自现已移除的地牢工程，供查阅当时的调试过程。

地牢工程的怪物外观检查 113 项、对象池 135 项、战斗与翻滚 55 项、单局和存档 156 项、金发战士 49 项、界面 74 项、移动 45 项、移动显示 36 项均通过。无窗口路线完成 13,014 个物理步。移动显示检查依赖真实绘制和音频，首次以无窗口方式运行时其中 5 项失败，改用图形窗口后全部通过。王座厅窗口路线穿过三个阶段并完成传送门结算。

### Android 模拟器

[最终压测截图](android.png) 使用全新测试包和独立存档。Apple M2 主机 GPU，AOSP 35 ARM64，2 核、2,560 MiB，窗口 1280×720。每个场景约 480 个物理步。群战峰值 14 只活跃敌人，战斗场景最后一帧内部分辨率为 480×270。

| 方案 | 群战平均 FPS | 群战最长帧（毫秒） | 守门人平均 FPS | 守门人最长帧（毫秒） |
|---|---:|---:|---:|---:|
| 原程序模型 | 57.27 | 66.66 | 58.55 | 221.52 |
| 新模型初测 | 57.14 | 108.42 | 46.54 | 2,314.04 |
| 新模型，王冠共用已预热的材质 | 57.97 | 64.42 | 58.66 | 209.82 |

每种方案各列一次新安装后的短测。最后一轮群战 456 帧中有 4 帧超过 33.34 毫秒，守门人 473 帧中有 1 帧超过。没有手机真机、长期发热或 Windows 帧率数据。未更换现有发行包。
