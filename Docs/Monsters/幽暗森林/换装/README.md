# 幽暗森林 · 战利品与换装 v001

[正式工程背包](inventory.png) · [战利品售价](trophy.png) · [实战视角](field.png) · [地面掉落](drops.png) · [全部图标](../物品图标/图标总览.png)

![Godot 试穿](loadouts.png)

## 击败怪物后

普通怪中，苔藓史莱姆、巨型毒蜂、枯木树精各有 20% 概率掉落凝胶、尾针、树皮，哥布林战士与哥布林狂战士各有 15% 概率掉落生锈的徽章和破损的兽牙项链。其余普通怪只给金币与经验。召唤物无奖励。鹿神沿用现有首领奖励。

精英只判定一次物品掉落，另外 30% 无物品。金币与经验独立结算。专属武器为传说品质，仅从对应精英掉落。宝箱、普通商店库存和铁匠铺仍按原规则生成或处理装备。

| 精英 | 稀有 35% | 史诗 25% | 专属 10% | 武器特点 |
|---|---|---|---|---|
| 荆棘野猪骑士 | 野猪獠牙 | 黄金獠牙 | 獠牙骑士枪 | 攻距 3.2 米 |
| 剧毒蛛母 | 剧毒腺囊 | 蛛母之眼 | 蛛牙长剑 | 普攻造成生命伤害后有 25% 概率附毒，3 秒内每秒 2 点 |
| 岩石巨人 | 古老矿石 | 大地核心 | 碎山巨锤 | 普攻击退力度提高 45%，保留免疫规则 |
| 哥布林圣母 | 祭祀银币 | 黄金祭祀面具 | 血祭重剑 | 按普攻实际造成的生命伤害回复 5% |
| 诅咒熊王 | 熊王利爪 | 完整的熊王皮 | 熊王战斧 | 生命低于 30% 时额外提高 35% 攻击力 |
| 丧钟守林人 | 破碎铜铃 | 亡魂结晶 | 丧钟巨镰 | 攻距 3 米，附加暴击倍率 |

战利品只能出售或放下。同类每格最多 20 个，满格后仍可补入未满的同类堆，装不下的数量留在地面。在旅行商人处切换到背包，选择战利品即可整组出售。普通、稀有、史诗分别为每个 10、30、80 金币。

## 模型与挂点

[游戏角度](angle.png) · [正侧背](turn.png) · [行走](step.png) · [单次挥击](slash.png)

全部为 Blender 5.3.1 分色静态网格，1 米为 1 单位。每个 GLB 只有一个顶点色材质，无独立骨架、动画、碰撞和相机。武器握点在原点，尖端朝挂点局部 +Y，护甲面朝对齐挂点的 +Z。左右腿和双脚共享各自的网格。实战与背包都用英雄原有的 22 骨骨架和同一套装配逻辑。

| 物品 | GLB | 挂点 | X × Y × Z（米） | 单网格三角面 |
|---|---|---|---|---:|
| 獠牙骑士枪 | [tusk_lance](../../../../outputs/OpenCitadel/assets/gear/tusk_lance.glb) | Weapon.R | 0.65 × 1.93 × 0.37 | 336 |
| 蛛牙长剑 | [spider_sword](../../../../outputs/OpenCitadel/assets/gear/spider_sword.glb) | Weapon.R | 0.58 × 1.53 × 0.20 | 292 |
| 碎山巨锤 | [mountain_maul](../../../../outputs/OpenCitadel/assets/gear/mountain_maul.glb) | Weapon.R | 0.82 × 1.44 × 0.49 | 348 |
| 血祭重剑 | [blood_greatsword](../../../../outputs/OpenCitadel/assets/gear/blood_greatsword.glb) | Weapon.R | 0.62 × 1.66 × 0.29 | 288 |
| 熊王战斧 | [bear_axe](../../../../outputs/OpenCitadel/assets/gear/bear_axe.glb) | Weapon.R | 0.87 × 1.44 × 0.29 | 380 |
| 丧钟巨镰 | [bell_scythe](../../../../outputs/OpenCitadel/assets/gear/bell_scythe.glb) | Weapon.R | 1.12 × 1.74 × 0.26 | 356 |
| 火羽盔 | [helm](../../../../outputs/OpenCitadel/assets/gear/helm.glb) | Head | 0.86 × 0.87 × 0.98 | 290 |
| 钟塔胸甲 | [plate](../../../../outputs/OpenCitadel/assets/gear/plate.glb) | Chest | 0.80 × 0.32 × 0.52 | 268 |
| 禁军护腿 | [legs](../../../../outputs/OpenCitadel/assets/gear/legs.glb) | Thigh.L / R | 0.32 × 0.18 × 0.51 | 124 |
| 哨兵皮靴 | [boots](../../../../outputs/OpenCitadel/assets/gear/boots.glb) | Foot.L / R | 0.32 × 0.26 × 0.41 | 178 |
| 信使翼靴 | [wings](../../../../outputs/OpenCitadel/assets/gear/wings.glb) | Foot.L / R | 0.42 × 0.40 × 0.51 | 246 |

11 个网格合计 3,106 个三角面。英雄原有身体网格实测 30,690 面，已超粗模预算，此次保留。包含双腿、双脚和单把武器的全身穿戴合计 32,140～32,368 面，按可见实例计，不含特效。单件装备与武器均在粗模预算内。

本机美术源位于 `Art/equipment/forest_gear/v001/`，含 `forest_gear.blend`、`build.py`、`export.py`、`inspect.gd` 和运行网格副本。正式资源位于 `outputs/OpenCitadel/assets/gear/`。图标字符与色表保存在 `data/forest_icons.gd`。掉落和售价见 `data/forest_loot.gd`，武器基础属性见 `data/adventure.gd`。

## 检查记录

macOS Apple M2，Godot 4.8。先单独试制蛛牙长剑，再将 11 件全部回读并逐件导入独立工程。试穿图在 Godot 隔离场景使用金发战士和正式动画拍摄，实战、背包和地面掉落图在正式工程的独立测试存档内摆放示例装备拍摄。未覆盖 Windows、Android 真机或全部技能组合。

- `tests/forest_gear_test.gd` 覆盖掉落各区间、实际击杀、拾取、同槽替换、商店整组出售、背包与场景一致性、存读档。6 把武器的待机、移动和单次普攻共 834 次握点采样，最大偏差在 0.001 毫米以内。
- `tests/forest_weapon_test.gd` 核对护盾、吸血、中毒持续和读档、残血加成、长柄武器攻距、召唤物奖励。
- 旧版脚本生成的独立测试存档在新版恢复后，装备、背包、地上物品、随机状态与金币逐项一致。启动文件和用户原有存档均未更改。
