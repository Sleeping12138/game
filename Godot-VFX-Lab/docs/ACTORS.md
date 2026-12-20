# 角色副本、运动轨迹与后续挂点

本工程在 `scripts/actors.gd` 内组装角色。所有引用都指向实验室自己的 `res://assets/actors/`。没有实例化正式战斗脚本、地图、伤害判定、碰撞体或存档。修改这里的时间只影响演示。

## 资源与许可

| 副本 | 项目内来源 | 用途 |
|---|---|---|
| `Warrior_Axe_Idle.glb` 与导入时解出的 4 张贴图 | `outputs/OpenCitadel/assets/warrior/` | 项目自有金发战士和双刃战斧。身高约 1.80 m，22 骨，持斧共 33,346 三角面。含 4 s 待机。战斧长约 0.645 m，武器网格 2,656 三角面。沿用项目权利范围，未向第三方另行授权。 |
| `KayKit.res` | 同目录的项目重定向动作库 | 横斩与步行。源动画为 Kay Lousberg 的 KayKit Character Animations 1.1，CC0 1.0，原许可见 `Animations_License.txt`，复制自项目的 `source_art/kaykit_character_animations/License.txt`。 |
| `guard.glb`、`blade.glb`、`buckler.glb`、`mushroom.glb` | `outputs/OpenCitadel/assets/monsters/` | 骷髅卫兵高 1.734 m，含剑盾 2,191 三角面。火药蘑菇高 1.220 m，895 三角面。本项目根据 Kay Lousberg 的 KayKit Skeletons Free 1.1 改制。原包为 CC0 1.0，许可见同目录 `KayKit_License.txt`。 |

来源记录可在原工作区的 `Art/GoldWarrior/README.md` 和 `Docs/Monsters/README.md` 复核。动画和怪物的上游许可不覆盖项目中其他原创资产。战士和盾剑均使用游戏原网格，07 借用有引信的火药蘑菇作预览载体。08 只演示根刺，未增加树人角色。

## 运动与采样

新建节点后先加入场景树，再调用一次 `setup(id, quality, variant)`。每帧先用实验室时钟调用 `sample(t, dt, envelope)`，再取 `grip`、`tip`、`focus`。三个点均在该节点的局部空间，跨层级使用 `to_global()` 转换。时钟以秒计，`restart()` 回到 0 秒。切换特效时重新创建节点。角色使用手动采样，不依赖墙上时钟。

* 01 从 `Vanguard/Skeleton3D` 读取 `Weapon.R`。手柄原点为 `grip`，沿此骨本地 +Y 走 0.30 m 获得斧头中心 `tip`。战斧所有顶点原本刚性绑定到此骨，乘以逆绑定变换可直接还原姿态。尾迹的艺术扩展长度不代表武器物理尺寸。横斩采用正式 `gold_warrior.gd` 的 `Melee_1H_Attack_Slice_Horizontal` 关键帧 9.03 → 8 → 7.18，脚步固定在源第 4 帧。演示把挥砍窗重排至 0.20–0.47 s，0.78 s 收招。
* 02 在原骨架上按模型空间旋转躯干、四肢与手腕，保留原骨长和握柄关系。蓄力、下砸与回收是本实验室的程序化演示。0.54 s 触地，1.42 s 结束。当前比例下斧刃最低顶点为 `(-0.0386, 0.0061, 0.1433)` m，`focus` 在其下方约 3 mm。若更换武器或改动角色比例，应重新测量。
* 03、04 在 0.18 s 启动卫兵受击和短闪，`focus` 取胸前高度 1 m。05 每 3.2 s 往返，步行动作与位移同相，`focus` 跟随脚底，`actor_ember.gdshader` 按斧刃绑定坐标标记两侧红色边缘，由 `envelope` 控制强度。
* 06 对身体、`weapon_socket` 的剑和 `shield_socket` 的盾共用 `actor_guard.gdshader`，统一转换到怪物局部空间。0.16 s 后，A 从脚向上分块消隐，B 沿斜向噪声裂纹从头向下蚀解，C 从胸腔向四周分两次剥落并轻微收缩。低档使用格点散列，中档插值噪声，高档加细节层。A 始终使用廉价格点。全程使用不透明裁切，细边自发光，不依赖 Bloom。
* 07 每个 4 s 演示周期循环两次原始待机。10 仅保留原斧网格，绕 Y 轴 4 s 一周，漂浮中心高度 0.77 ± 0.072 m。脚底接触影使用 `actor_contact.gdshader`，消散时渐隐。

## 将来获准后可对接的位置

以下均为建议，没有向正式游戏写入代码。所有状态来自游戏，视觉效果只消费这些状态。

| 编号 | 实际脚本与建议事件 |
|---|---|
| 01 | 战士装备 `axe` 时读取 `gold_warrior.gd` 的 `SwordSocket` 和 `Weapon.R`。按 `combat/combat.gd` 的 `_swing()` 归一化阶段及 `data/enemies.gd` 中 0.12–0.34 的有效窗重定时，避免固定秒数脱离攻速。 |
| 02 | 保留为独立动作候选。当前战士没有同名重击技能。将来由获准技能的落地事件提供地表命中点和法线，避免从演示的落点反推伤害范围。 |
| 03、04 | `combat/combat.gd` 的 `_hit()` 带攻击方向，`_damage_enemy()` 确认有效伤害与 `crit` 后选普通或暴击。按 `e.pos + UP * (e.lift + h * 0.5)` 定位，不替换提示数字。 |
| 05 | `run/hero.gd` 的 `activate()` 成功并发出 `ult` 反馈后挂至战士脚底和持斧骨。以 `d.ult` 剩余时间关闭。现有状态持续 10 s，3.2 s 只代表可重复播放的视觉周期。 |
| 06 | `combat/combat.gd` 的 `_die()` 在 `_retire(e.id)` 前只复制可见模型的姿态和挂件，后续用独立视觉对象溶解。敌人仍按原时序回收、掉落。复用对象时重置覆盖材质。 |
| 07 | 如将来有毒蘑菇区域技能，可在 `combat/brain.gd` 的预警、`_launch()` 与结束事件对齐。现有火药蘑菇为 `boom` 自爆，持续毒区会误导玩家，建议暂留实验室。 |
| 08 | 将来由树人技能的 `wind` 阶段给出实际目标、半径与剩余时间，发招时根刺破土。当前 Boss 是王城守门人，已有 `shock` 前摇 1.14 s，与这版 0.8 s 预警不同。 |
| 09 | 在 `scripts/world/world.gd` 的地形可见区按块播放，随 `set_environment_quality()` 分级，移出可见范围后回收。 |
| 10 | 使用 `run/hero.gd` 的 `drop()` 创建的对象 ID，在 `world/props.gd` 的 `loot` 分支按真实物品品质附着。拾取、跨层、不可见或 `used` 时关停。 |

## 验证范围

在隔离的 Godot 4.8 标准版测试工程中以 Compatibility / Apple M2 实际渲染了战士、卫兵、蘑菇和战斧，检查过关键帧与三种消散轮廓。以 0.01 s 步长采样 01、02、05 动作检查四元数与轨迹，三者在重播开始处的斧头位置差为 0 m。10 的首尾斧头位置差小于 0.000001 m。上述结果描述实验室中的姿态演示，尚未验证与正式角色在疾跑、跳跃、游泳或受击取消时的混合，也不能推断 Android 性能。

另外用同一台 Mac、同一灰底环境、同一组光照，固定 A 为 0.49 s、B 为 0.56 s、C 为 0.50 s，比较卫兵蚀解的三种造型和三档质量。Compatibility 采用 OpenGL 4.1，Mobile 和 Forward+ 采用 Metal 4.0，共 27 个样本，均能显示身体、剑和盾的裁切与紫色边缘，日志未报着色器错误。相同光照下 Metal 的骨面亮度较高，白色细节较少。若要切换渲染器，应重新检查明亮背景下的命中闪光。此次专项检查不含烟雾、碎片和同屏压力测试。
