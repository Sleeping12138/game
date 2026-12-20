# 暮堡换岗 · 城堡原野试玩

**幽暗森林 · 正式工程工作区**　同一方向连按两次并按住可跑，L 翻滚，J 攻击，K 跳跃，空格开大。原野旧局可从「继续游戏」进入，暂停时按 Esc 或点「继续探索」。选择新冒险并确认覆盖会结束旧局。

## 第一层 · 幽暗森林

新地图有 44 只普通怪、4 只精英和 1 位鹿神。按 Esc 打开「怪物图鉴」查看全部 15 种敌人的 38 招。初始铁剑就能挑战鹿神，也可以在沿途收集装备、升级、学技能。小地图和 M 全图始终标出祭场。

- **林缘**　留意史莱姆压低身体、哥布林举盾。横移躲开扑击，绕到盾侧再按 J。林毒按秒扣血，L 能躲过扣血时刻。身上缠丝时完成翻滚可挣脱，出现黑羽时要离开原位置。
- **精英**　让野猪撞上树干，趁巨人踏震后失去护甲时反击。用普攻斩断任一丝结或打破蛛卵。哥布林圣母摇铃施放庇护时，普攻命中一次就能打断。
- **祭场**　踏入金色边线即封锁。第一阶段横移躲开双线冲锋，第二阶段等根浪接近脚下再按 K，荆棘亮起时走进留白。第三阶段看准双角两次闪光翻滚，避开银白蹄印上的折返鹿影。技能预警和身体动作在静音时仍可见。
- **离场**　击败鹿神后完成加点，找到青色菱形。地上有战利品时先按 E 拾取，再和传送门互动确认结算。无伤击杀保留天使区随机判定。

[技能设计](../../Docs/Monsters/第一层-幽暗森林-怪物技能设计.md) · [鹿影实机画面](../../Docs/Screenshots/OpenCitadel-forest-return.png) · [荆棘预警](../../Docs/Screenshots/OpenCitadel-forest-thorns.png) · [测试报告](TEST_REPORT.md)

城堡原野试玩是唯一维护的游戏工程。后续玩法开发、资源接入、测试和导出均在本目录进行。

金发战士试用 [KayKit 角色动画库](source_art/kaykit_character_animations/README.md) 的行走、奔跑和单手横斩。移动中攻击会继续迈步。原始素材包含 14 个动画 GLB，附[动作名称与时长索引](source_art/kaykit_character_animations/clips.csv)。

## 战士受击

2 秒内遭受三次有效攻击，战士会从轻微后仰、重击踉跄到仰面倒地。在水中会短暂下沉并浮起。恢复操作后，浅蓝光环会在 1 秒内缩短，消失时战斗免伤结束。[查看近景演示方法、规则和动作源文件](source_art/warrior_hurt/README.md)

## 阶梯山地

[四套预设、配置和独立测试场景](TERRAIN.md) · [地形系统架构](ARCHITECTURE.md) · [测试报告](TEST_REPORT.md) · [文件变动](TERRAIN_FILES.md)

此前 0.4.0 的 Windows 和 Android 测试包位于本机 `../Alpine/OpenCitadel/`。Android 使用 `com.duskkeep.vigil.openland` 和本地测试签名。启动后选择「新的冒险」生成山地。此操作会替换未完成的进度。想保留旧局可先在编辑器中打开 `scenes/tests/terrain_lab.tscn` 按 F6 预览。

## 动态环境

金发战士一下水就收起武器游泳，浅滩、河道和山间湖泊都一样。停下时踩水，上岸后恢复持械，桥上照常行走。打开 `scenes/tests/environment/environment.tscn`，按 F6 运行，再按两次 R 可直接到水中。[动作预览与参数](source_art/warrior_swim/README.md)

从誓言碑走向桥畔，试试穿过树下的草地、走上木桥或在浅滩游泳。桌面默认高档，移动端默认中档。在「暂停 → 设置 → 环境品质」切换低、中、高，偏好会自动保存。[桌面运行截图](../../Docs/Screenshots/OpenCitadel-environment.png) · [独立预览、参数与验收](ENVIRONMENT.md) · [资源来源及许可](THIRD_PARTY_NOTICES.md)

早期独立环境验证包位于本机 `../Environment/`。Android 测试包名 `com.duskkeep.vigil.openland.environment`，使用独立存档。导出预设仍沿用原包名。

## 河谷原野

草坡和山脊已经抬高。松树与角色投影重叠时仅在角色轮廓内留出棋盘像素，树冠保持可见。石柱或高墙仍可遮挡角色。沿原方向继续走或横向绕出即可。物体的碰撞与破坏规则照常生效。选择「继续游戏」会保留该局的地图。

新局从誓言碑出发，朝屏幕左上方走即可上木桥。也可从桥边直接下水，沿浅滩游到对岸，或沿河岸向高处爬。不同河段与高地湖泊分别定水位，游泳时仍可攻击、跳跃和拾取，没有溺水伤害。普通草坡直接走就能登高，遗迹外侧的独立跳台仍需跳跃。

按 M 或点右上角小地图。蓝色为水域，浅蓝描边为近岸，金黄色为木桥。河道、湖岸和坡形会随种子变化。0.3.6 的存档继续使用旧坡面。若要看出生点，先保存并确认当前进度，新开局会按原规则替换该局。

## 试玩

- 这台 Mac 上双击桌面的「城堡原野试玩.app」，选择「继续游戏」或「新的冒险 → 进入幽暗森林」。启动器使用 /Applications/Godot.app。已有试玩窗口时会切回原窗口，更新后请先保存退出再启动。
- 任意安装 Godot 4.8 的电脑都可直接导入 project.godot，按 F5。旧版 0.4.0 安装包在本机 `../Alpine/OpenCitadel/`，目录中的 `Alpine-OpenCitadel.exe` 和 `Alpine-OpenCitadel-arm64.apk` 分别用于 Windows x86-64 和 Android ARM64。安卓包名为 com.duskkeep.vigil.openland，使用本地调试签名。仅供试玩。上一版安装包保留在 `../Ridges/OpenCitadel/`。
- 新局全部使用连续原野。选择「继续游戏」可加载原野版进度。
- 从誓言碑出发，试试穿过两处火盆、斜穿草甸，或者侧绕残墙前往树林。按 M 后白点代表你，红色鹿角标出首领。探索会逐步揭开地形、商人、铁匠和奖励的位置。击败首领后开启传送门。

## 操作

- 在 0.28 秒内连按两次同一方向键，第二次按住即可奔跑。松开该键结束奔跑。可组合斜向。奔跑为当前移速的 1.6 倍，基础速度从 5 米/秒提高到 8 米/秒。摇杆连续同向推两次，第二次推住。
- 浅滩、河流和湖泊内按正常速度游泳。双击移动键、摇杆连推不会加速，翻滚键不可用。翻滚入水时立即结束位移与闪避，进入收招冷却。上岸或走上桥面后可重新双击奔跑。
- 在地面按 L 朝移动方向翻滚，停下时按最后朝向滚。动作持续 0.54 秒，平地最多前进 3.8 米，从起手算起 0.9 秒后可再次翻滚。长按不会自动连滚。绿色的翻滚提示表示冷却已结束。
- 翻滚第 0.06 秒起至第 0.34 秒前能躲开地刺。起手、收招仍可能受伤。不能滚穿墙壁或免除坠落伤害。翻滚能打断普通攻击，保留原来的攻击间隔。空中和冲锋中无法起滚。

| 动作 | 电脑 | 触屏 |
|---|---|---|
| 走动 | WASD，可组合斜走 | 拖左下摇杆 |
| 奔跑 | 同一方向键连按两次，第二次按住 | 摇杆同向连推两次，第二次推住 |
| 翻滚 | L，可在设置中改键 | 右侧「翻滚」键 |
| 攻击、跳跃、大招 | J、K、空格 | 右下攻击、跳跃、战神 |
| 技能、药水 | U / I / O、1 / 2 | 点击对应按钮 |
| 拾取、交谈、使用传送门 | E | 靠近时点互动按钮 |
| 地图、背包、属性 | M、Tab、P | 点小地图、背包、属性 |
| 暂停、保存 | Esc 打开暂停页 | 点暂停 |

退出时可选「保存并返回主菜单」，在同一试玩版本中点「继续游戏」。开新局前注意是否有存档覆盖提示。

## 拾取与背包

- 靠近地面装备、技能书或药水，按 **E** 或点手机上的拾取按钮。背包有空位时，每按一次收取最近的一件并保存。长按不会重复拾取。金币自动入账。商人、宝箱和传送门仍按原规则互动。
- 按 **Tab** 或点右上角「背包」。世界暂停，左上显示当前战士和 8 个装备位。点角色可回到属性页。下方物品栏共 10 列、2 行，每件占一格。穿戴中的装备和金币不占格。
- 点击物品可对比同部位装备，绿色数字代表增加，红色代表降低。「详情」显示基础属性、词条与说明。点按钮可穿戴、学习或饮用。电脑也能右键快速操作。
- 按住并拖动物品可换位。把装备拖到人物或对应槽位即可穿戴。将已穿戴防具或饰品拖回空格可以卸下。主武器只可替换。手动位置随存档保存。「整理」会按装备、技能书、药水重新排布，同类优先高品质。
- 底部前三格显示已学技能，点击查看效果和冷却。后两格显示药水总量，点击或按 1 / 2 饮用。关闭背包后再施放技能。点右上角叉号、按 Tab 或返回键关闭背包。
- 拖出面板不会丢失物品。选「丢弃」并确认后可在地面重新拾取。满包时物品仍在地面，可直接学习或穿戴。若需把旧装备放下，会先询问你。

## 复现与导出

在工程目录中运行 `godot --path . -- --continue` 可直接载入有效存档并停在暂停页。没有有效存档时显示主菜单。桌面启动器默认保留主菜单。下列旧发布包均未包含本次幽暗森林内容。

在本目录执行，命令中的 godot 指向 Godot 4.8，导出需要匹配版本的模板。Android 还需配置 JDK、Android SDK 和测试签名。导出到新的本地目录，避免覆盖交付包。

```sh
godot --headless --import
godot --headless --fixed-fps 60 -s tests/warrior_motion_test.gd
godot --headless --fixed-fps 60 -s tests/gold_warrior_test.gd
godot --headless --fixed-fps 60 -s tests/retired_roster_test.gd
godot --headless --fixed-fps 60 -s tests/combat_test.gd
godot --headless --fixed-fps 60 -s tests/watershed_test.gd -- 501 1
godot --headless --fixed-fps 60 -s tests/river_walk.gd
godot --headless --fixed-fps 60 -s tests/prop_visibility.gd
godot --headless --fixed-fps 60 -s tests/open_walk.gd
godot --headless --fixed-fps 60 -s tests/open_secrets.gd
godot --fixed-fps 60 -s tests/mobile_test.gd
godot -s tests/play_seed.gd -- 354
mkdir -p ../test-build
godot --headless --export-release "Windows Desktop" ../test-build/OpenCitadel.exe
godot --headless --export-debug Android ../test-build/OpenCitadel-debug.apk
```

交付 APK 使用 Release 模板。在专用构建副本禁用自动签名后导出，执行 zipalign -f -P 16 4，使用 apksigner 和本机调试证书签名，复核签名和对齐。源码中不含密钥。Mac 启动器的源码在 ../../Launchers，安装 Xcode 命令行工具后可运行该目录的 build.sh 重新生成本地签名的启动器。

## 金发战士接入 · 2026-12-19

本工程已启用桌面 GoldWarrior 中的金发战士。主菜单展示双刃战斧，选人页和新开局仍是生锈铁剑。装备「工兵斧」后可在战斗中使用原模型自带的战斧。无需安装 Blender，键位与旧存档兼容。当时的 Windows 和 Android 包存放在 ../GoldWarrior/OpenCitadel/，此前文档所列 0.3.1 与原野初版安装包为历史交付。
