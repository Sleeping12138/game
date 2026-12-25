# 城堡原野试玩测试

## 幽暗森林 v001 · 正式接入与首次过桥

- 已验收视角的木桥、空地、鹿神祭坛和云杉林截图逐字节相同。接入前生成的桥上存档可以恢复。原摇杆路线 828 个物理步的位置与生命值一致，21 次自动回归共 14,091 项检查通过，含图形与触控复测。
- Apple M2 上，桌面高画质三轮桥面最慢帧的中位数从 124.4 降至 19.0 毫秒。触控中画质模拟从 118.2 降至 16.0 毫秒。桌面从脚本启动到首幅森林画面的中位时间增加约 0.36 秒。未实测 Mate60 Pro。
- [逐帧对照](../../Docs/Screenshots/forest-moonwood-v001/crossing.html) · [实拍与复测方法](../../Docs/Screenshots/forest-moonwood-v001/README.md)

## 紫晶矿渊美术 v001

2026-12-24，Godot 4.8，Apple M2。正式工程从森林传送门进入二层，种子 354，193 个敌人。14 个机位在后续楼层改动合并后复拍，PNG 与已确认的 v001 验证版逐字节一致。原工程制作的临时二层存档在新版中可以继续，核对地图、敌人、物体、位置、发现记录、装备、技能、背包与本局标识后，移动并再次保存成功。

- `godot --headless --path outputs/OpenCitadel --fixed-fps 60 -s tests/azure_scenery.gd` 通过 165 项检查，覆盖分档几何、共用材质、三档画质、锚点可见性、祭坛消耗和读档。另有 100 个地图种子、732 米行走、103.93 米水道、22 类近战目标与奥瑞斯三阶段验证。重新测试二至四层场景和换层均通过。
- Windows x64 已核验内嵌资源、原主场景与读档，在 macOS 上使用同版本引擎加载包内资源。Android ARM64 测试签名，Android 15 模拟器安装、继续、触控移动、保存返回、覆盖安装和再次继续均通过。两个最终包各有 590 条资源映射，均解析成功。未验证原生 Windows 运行及 Mate60 Pro 持续 60 FPS。

## 血泣神庭「月下血河」正式接入

2026-12-24，Godot 4.8。换层与结算 133 项、场景桌面 165 项和触控模拟 141 项通过。另已核对旧档、100 个地图种子、24 组同机位截图与两平台导出资源。[正式版实拍与测试记录](../../Docs/Screenshots/crimson-v001/README.md)提供实测帧时、复测命令与真机验证范围。

## 第二至第四层精英体型

2026-12-24，Apple M2、Godot 4.8、Compatibility 渲染，固定 60 Hz 测试步长，使用临时档案。未在 Windows 或 Android 真机复测，固定步长不能说明实际设备帧率。

### 同镜头实测

在 384 × 384 透明视口下逐个加载游戏中的角色，固定待机采样时刻，使用正交镜头，每米 32 像素，视线向下约 31°。下表记录含武器的可见轮廓高度中位数，去除血条和地面阴影。高度是画面像素，最后一列用精英中位数除以同层普通怪中位数。90 个模型中仅目标 20 个发生变化。下方分层图用相同的角色资源分别渲染原倍率和新倍率，图中的比例尺独立于测量视口。

| 楼层 | 调整模型数 | 普通怪 | 精英调整前 | 精英调整后 | 调整后相对普通怪 |
|---|---:|---:|---:|---:|---:|
| 幽暗森林 | 0 | 49 | 130.5 | 130.5 | 2.66 倍 |
| [紫晶矿渊](../../Docs/Screenshots/elite-scale/floor2.png) | 6 | 52 | 118 | 141 | 2.71 倍 |
| [赤焰熔都](../../Docs/Screenshots/elite-scale/floor3.png) | 8 | 65 | 105.5 | 145 | 2.23 倍 |
| [血泣神庭](../../Docs/Screenshots/elite-scale/floor4.png) | 6 | 57.5 | 109 | 141 | 2.45 倍 |

### 战斗与数量

共 19 个不同的 Godot 测试脚本通过。可在工程目录运行 `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s tests/elite_scale.gd`，将文件名替换为下表其他脚本即可复查。

| 测试脚本（省略 .gd） | 结果 |
|---|---|
| elite_scale | 旧版的首次检查检出 20 个未放大模型。修改后 20 个通过，覆盖巨蝎落针、棱镜分离、双生子武器继承、绣娘替身、无常双使位置和倒地缩放。 |
| forest_art_test、soft_contact_test、warrior_blade_contact_test | 第一层表现、近身推挤和战士刀刃接触通过。 |
| abyss_actions、abyss_streaming、abyss_melee、abyss_duel | 矿渊 47 次施招、加载与恢复、近战和首领战通过。 |
| ember_ranges、ember_encounters、ember_melee、ember_duel、ember_population | 预警与扣血边界 130 个样本、275 项检查通过。另测 100 个种子共 4,900 个战斗实体。 |
| crimson_combat、crimson_moves、crimson_rites、crimson_sword、crimson_tactics、crimson_regalia | 神庭 78 个招式、109 个伤害区域、反制、近战、战术与装备测试通过。 |

四层均用种子 354、14、888 比较调整前后生成数量，各层普通怪、精英、首领数一致。第二至第四层的精英实体数依次为 12、16、6。第三层的两组双生子分别计入盾兄和刃弟，奖励规则不变。

### 地图实战复查

[全组截图](../../Docs/Screenshots/elite-scale/overview.png) · [穿山甲](../../Docs/Screenshots/elite-scale/abyss_16.png) · [双生子](../../Docs/Screenshots/elite-scale/OpenCitadel-ember-twin-warn.png) · [无常双使](../../Docs/Screenshots/elite-scale/crimson-18.png)

在 1280 × 720 窗口的实际地图上复查。初次截图发现牛魔举锤、巨鲸扬尾与血条重叠，调整留高后以相同站位与动作时刻重测，血条与轮廓已分开。见[牛魔举锤](../../Docs/Screenshots/elite-scale/OpenCitadel-ember-anvil_minotaur.png)和[巨鲸扬尾](../../Docs/Screenshots/elite-scale/OpenCitadel-ember-caldera_whale.png)。第三层临时截图脚本初次退出时有资源释放提示，按项目测试程序等待音频线程结束后复测，日志干净。

## 幽暗森林面积与遇敌分布

2026-12-24，在 Apple M2 上使用 Godot 4.8，物理步长为 1/60 秒。使用独立测试存档，未读写正式冒险槽位。[种子 354 等比例地形与初始怪物位置图](../../Docs/Screenshots/OpenCitadel-forest-scale.png)由生成数据绘制，正常游玩时仍有战争迷雾。

### 同种子对照

默认综合自然地形对比改动前后的 354、1、14、888、8、42、315、75、303、512、112403、96。以一米地形网格计算，按地形生成器从出生点验证的连通格统计可达面积。它不包含玩家跳跃可能抵达的所有额外地点。各地图轮廓和通道会随种子变化。

| 指标 | 扩建前 | 扩建后 |
|---|---:|---:|
| 生成范围 | 340 × 340 米 | 480 × 480 米 |
| 平均大陆面积 | 51,509 m² | 102,688 m² |
| 平均可达地面 | 37,414 m² | 76,454 m² |
| 种子 354 可达地面 | 37,768 m² | 77,130 m² |
| 普通怪 / 精英 / 鹿神 | 170 / 10 / 1 | 340 / 20 / 1 |
| 营地 / 毒雾伏击 | 10 / 6 | 20 / 12 |
| 距出生点超过 130 米的初始怪物均数 | 17.1 | 180.3 |
| 单次地图生成平均耗时 | 1.01 秒 | 1.70 秒 |

地形总面积约为 1.99 倍，可达地面约为 2.04 倍。扩建后 12 个样本全部生成完整名单，没有回退。耗时按两轮无图形模式下的生成调用测量，只作本机参考，未计入材质预热、图形加载和存盘。

### 已通过的检查

- `alpine_generation` 的 4 档预设 × 12 个种子均可重复生成，关键路线连通，未触发备用地图。另测自定义尺寸、关闭植被和 354 树群密度。共 88,921 项检查。分块接缝和渲染采样 `alpine_chunk_test` 通过。
- 新增 `forest_scale` 的 47 项检查对照新旧面积、外围四个方向、存档中的地形与死亡记录，并强制验证备用地图。另通过 `alpine_save` 的 9 项和 `retired_roster_test` 的 88 项。覆盖损坏主档恢复、旧局补员和已击败怪物不重生。
- `forest_spawn` 实测四档各 4 个种子的刷怪点、通路、干地、组间间距和入口安全，另测 240 米紧凑地图和旧档。共 2,107,369 项检查。 `nightmare_world_test` 的 5,077 项检查包括守卫、20 个营地宝箱和 12 个伏击点。五座雕像的交互与续玩通过 `forest_statues`。
- `forest_patrol` 发现一名弓箭手被同伴堵住。改为选路时排除会穿过同伴的路线，复测 16 项通过。出生点静置 15 秒未引战。`nightmare_ai_test`、`forest_terrain`、`nightmare_boss_test` 分别通过 49、21、74 项。
- `alpine_motion` 使用扩建后的 0.9 米台阶和 5.7 米断崖，覆盖出水、跳跃、阻挡、下落和视线。补测 38 米以外的山脊后 22 项通过。`mouse_camera_test` 复核走动后复位与同位置俯角，共 29 项。图形模式 `canopy_field_test` 在同一桥面位置对照续玩视角，并选用新地图平地树丛进行遮挡和像素对照，83 项通过。
- `alpine_hike` 使用真实移动控制往返观景点，行程约 1,328 米、15,106 个物理步。该路线测试关闭敌人攻击。`nightmare_test` 通过 57 项。`forest_play` 通过 32 项，覆盖入口接敌、阵亡重开、读档恢复、鹿神四阶段和传送至二层，测试缩短赶路及练级。
- 图形模式下另用测试角色定位到距出生点 214.3 米的岩石巨人营地。地面碰撞、营地加载、地图揭雾与返回出生点后远处怪物休眠通过。该项使用临时定位脚本。[外围营地实机图](../../Docs/Screenshots/OpenCitadel-forest-outer-camp.png)使用游戏内旋转镜头拍摄。

复查时在项目目录运行 `godot --headless --audio-driver Dummy --fixed-fps 60 -s tests/forest_scale.gd`。其他用例替换脚本名，检查实际遮挡像素时去掉 `--headless`。本次未在 Android 或 Windows 上实测，未重打平台包。

## 血泣神庭外环

2026-12-24 使用 Godot 4.8、Apple M2 和临时存档验证。触控布局在 Mac 上模拟。地图与行走测试使用无怪模式，另以战斗模式验证换层、掉落和存档。

- 对照扩建前后 100 个相同种子的地图，每张连通旱地面积都翻倍。均值从 8,940.48 平方米增至 17,880.96 平方米，种子 354 从 8,470 增至 16,940。没有触发备用地图。
- `crimson_generation` 通过 18,703 项检查，`crimson_secret_routes` 通过 27,578 项检查。另一组 100 个种子的 `crimson_population` 核对 4,200 个常驻出生点和钟楼出口，逐图验证 35 组普通怪、6 组精英和 1 位首领。
- `crimson_walk` 用角色控制器走访旧庭、渡口、钟楼和外环，经过 21 个弯道后回到出发点。全程 1,437 米，17,565 个物理步，外环保持旱路。图形模式 `crimson_preview` 通过 79 项检查，含全图探索和触控预览。
- `crimson_expansion` 在临时目录里读取扩建前留存的第四层试玩档副本，126 项检查通过。核对受伤怪物、击杀、宝箱、已探索区块和重复读档。可用环境变量 `CRIMSON_OLD_COURT` 指向未扩建、首领尚存的试玩档副本目录。
- `crimson_transition` 通过 122 项检查，`crimson_moves` 通过 468 项检查。核对正式换层、结算、21 组外环敌人的独立击杀与掉落，以及存档恢复。战斗和换层测试中使用脚本安排进度。

[扩建后全图](../../Docs/Screenshots/OpenCitadel-floor4-expansion-preview-map-visible-desktop.png) · [触控全图](../../Docs/Screenshots/OpenCitadel-floor4-expansion-preview-map-visible-touch.png) · [外环花海](../../Docs/Screenshots/OpenCitadel-floor4-expansion-preview-road-12.png)

## 赤焰熔都第二次美术升级

2026-12-24 在 Apple M2、macOS、Godot 4.8 兼容渲染器上完成。测试主场景使用临时存档和测试种子，不读写玩家进度。逻辑回放按固定 60 Hz 运行。截图使用 1280 × 720，触控与低画质在 Mac 上模拟。

[16 组升级前后对比](../../Docs/Screenshots/ember-v2/对比.html) · [实机录像](../../Docs/Screenshots/ember-v2/赤焰熔都-实机演示.mp4) · [横扫](../../Docs/Screenshots/ember-v2/after/swing.png) · [飞羽](../../Docs/Screenshots/ember-v2/after/fan.png) · [安全圈](../../Docs/Screenshots/ember-v2/after/safe.png)

### 预警与命中

- [ember_ranges.gd](tests/ember_ranges.gd) 在已加载的战斗场景内将施法者与玩家定位到平坦圆台。先读取预警提交的中心、方向、尺寸和类别，再触发招式，用角色实际生命值判断是否命中。每个样本重置生命、受击保护和位移。130 个点位采样及其余断言合计 275 项通过。分支几何与生命值分别检查，未逐像素检查全部怪物动画。
- 熔河跃击以目标为中心。计入原有容差后，矩形长 3.84 米、宽 2.68 米。抽查两端、侧边和角落内外 0.02 米。凤翼横扫检查 160° 夹角、1 米内圈、3.96 米外沿及背面。另查锁链回旋、锻锤与裂缝叠加、双侧喷火之间的空隙、焚尽天地两个半径 1.56 米的安全区。
- 验证赤羽飞刃五条独立弹道、出界终止、命中消失、烈焰俯冲的两侧与起点、火圈缺口、牢笼缺口、地面印记、残火、锁链与低位火焰。场内临时加一面真实静态墙，验证预警网格和飞弹终点受阻、墙后不扣血。移除墙后在相同站位重新命中。
- 首轮飞羽终点测试误把命中即消失的弹体当作未命中弹体，分开验证后通过。加测俯冲起点后缘时复现了第一帧漏判，改用相邻位置的扫掠胶囊后通过。范围颜色表示可能命中的几何区域，触发时间、角色脚下中心、高差、无敌帧、跳跃和实体遮挡仍参与判定。墙角的遮挡裁切最细到 0.125 米，复杂边沿还可能出现小幅视觉误差。

### 实机画面与系统回归

| 脚本 | 本次结果 |
| --- | --- |
| ember_vista | 26 项通过。16 个机位，包含低画质触控布局。复测锤击周期交界、暂停恢复、炉心阶段、战后冷却和网格提交。 |
| ember_foundry_reel | 431 帧，30 帧每秒，14.37 秒，H.264 无声。位置、招式和首领阶段由脚本设置，动画与攻击由游戏实时逻辑驱动。 |
| ember_generation / ember_population | 100 个地形种子共 1,302 项通过，最少可走 9,664 格。另测 100 个布点种子、2,500 个战斗实体。 |
| ember_walk / ember_city / ember_routes | 纯地图走行 839 米、10,151 步，未触发游泳，65 项通过。城建、碰撞与吊桥存读档 79 项，带怪路线 16 项通过。 |
| ember_encounters / ember_edges | 76 段动作流程。常规和复生分支各通过 75、76 项。连击、7 米冲锋、12 处火迹及双生子两个击杀次序各通过 19、18 项。 |
| ember_duel / ember_melee | 三阶段自动对战和断羽 37 项通过。默认剑命中 25/25 个实体，近战共 83 项通过。 |
| ember_fight_view / ember_preview / ember_transition | 图鉴与战斗界面 15 项，试玩 62 项，跨层 78 项通过。 |
| ember_loot_field / ember_effects_test / ember_loot_test / ember_gear_input_test | 22 件物品实地掉落 173 项，效果 86 项，掉落表 3,566 项，输入 37 项通过。 |
| ui_style_test / combat_test | 界面规范 55 项与基础战斗 27 项通过。 |
| ember_pack | 以 Windows Desktop、Android 两个导出预设生成临时 PCK。分别在本机空目录运行，检查 32 个模型、180 个动画片段、25 条角色记录、22 个图标、5 个装备挂载及第三层启动和续读。 |
| 本地对比页 | Chrome 离线切换 16 个机位，检查 32 个 PNG 分辨率、前后单图、左右对比及拖动输入。 |

第一版测试退出时尚有场景引用，已在测试结束释放并等待清理。最初的机械网格提交顺序和锤击周期浮点边界问题已修复。最终截图、录像和上述游戏测试没有脚本或着色器错误。种子脚本显式传入 100，走行脚本延长到足够覆盖 10,151 步，未采用提前退出或样本数为零的结果。

### 渲染开销与限制

同机位单帧采样来自 Godot 的渲染提交数与图元计数，数值依次为升级前和升级后。

| 机位 | 绘制调用 | 图元 |
| --- | --- | --- |
| 入口 | 227 → 227 | 76,650 → 93,222 |
| 锻造厂 | 239 → 239 | 78,017 → 82,757 |
| 吊运区 | 275 → 275 | 81,679 → 95,355 |
| 商店 | 273 → 274 | 75,990 → 102,328 |
| 五道飞羽 | 216 → 216 | 64,541 → 65,953 |
| 触控低画质 | 227 → 226 | 63,905 → 63,769 |

录制与固定步回放不用于测帧率。未验证 Windows 原生运行、Android 安装与 Mate60 Pro 实际帧率。后续优先实测商店与运输区的远景几何、火迹叠加和首次群体施法耗时，再决定是否下调远景链环和齿轮的面数。

### 复测命令

在仓库根目录运行，按本机安装路径设置 Godot。

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
for t in ember_ranges ember_encounters ember_edges ember_duel ember_melee ember_city ember_routes ember_transition ember_walk
do
  "$GODOT" --headless --path outputs/OpenCitadel --audio-driver Dummy --fixed-fps 60 -s "tests/$t.gd" -- --check || break
done
"$GODOT" --headless --path outputs/OpenCitadel --audio-driver Dummy --fixed-fps 60 -s tests/ember_generation.gd -- 100
AZURE_SHOTS="$(mktemp -d)" "$GODOT" --path outputs/OpenCitadel --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -s tests/ember_vista.gd
```

## 2026-12-24 · 血泣神庭正式换层与结算

在 macOS、Apple M2、Godot 4.8 兼容渲染器上运行，固定 60 Hz。测试通过临时目录驱动游戏主场景，未使用玩家正式存档。脚本为测试角色准备装备，跳过赶路并加速击败首领。换层、存读档和结算走游戏逻辑。图中用时与击杀数来自自动化用例。横屏触控使用模拟输入，未在移动设备上实测。

| 检查 | 通过结果 | 验证内容 |
| --- | --- | --- |
| `crimson_transition.gd` 图形模式 | 133 项 | 从第一层连续进入第四层，按 E 选门、触控返回、写入失败重试、绛离第二阶段读档、击杀后续玩、重复离场只记一次 |
| 更新前的第三层存档副本 | 85 项 | 烬翎已败、传送门已开，继续本局并进入神庭，保留角色、技能点与背包 |
| `--from-foundry` 独立存档 | 86 项 | 从第三层试玩进入第四层，读档仍经同一入口，不生成前两层的战绩 |
| `--seed=3987` | 122 项 | 钟楼首选出口旁地形不合适，选择备用位置后正常交互与结算 |
| `crimson_population.gd` | 100 个种子 | 2,100 个出生点，100 处出口各自的九格净空、地势、积水和连通性 |
| `ember_transition.gd` 与 `ember_encounters.gd` | 78、75 项 | 供火尾羽、涅槃、击杀记账、三层至四层进度继承 |
| `crimson_combat.gd` 与 `crimson_preview.gd` | 365、72 项 | 21 种怪物、78 个招式、独立试玩的战后探索及无怪巡览 |
| `ui_style_test.gd` | 55 项 | 现有界面规范与热区 |

**桌面实机预览**　[传送门确认](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-gate-desktop.png) · [取消返回](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-return-desktop.png) · [抵达石庭](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-arrival-desktop.png) · [击败绛离](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-cleared-desktop.png) · [离开确认](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-exit-desktop.png) · [第四层结算](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-result-desktop.png)

**横屏实机预览**　[传送门与赐福](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-choice-touch.png) · [进入神庭](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-gate-touch.png) · [模拟写盘失败](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-retry-touch.png) · [抵达石庭](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-arrival-touch.png) · [离开确认](../../Docs/Screenshots/OpenCitadel-floor4-campaign-preview-exit-touch.png)

在本工程目录执行 `godot --headless --fixed-fps 60 --path . -s tests/crimson_transition.gd`。追加 `-- --from-foundry` 验证独立熔都入口。复核更新前存档时，把 `CRIMSON_LEGACY` 指向含有 `profile.sav` 与 `run.sav` 的烬翎战后测试目录，脚本只复制这两个文件到临时目录。运行图形模式时去掉 `--headless`，将 `CRIMSON_SHOTS` 指向已有的截图目录。

## 2026-12-24 · 赤焰熔都掉落与八件传说装备 v001

Godot 4.8，macOS Apple M2，兼容渲染器，临时存档。模拟固定 60 Hz，图形验证 1280 × 720。Blender 5.3.1 后台导出。两个桌面启动器的 GameProject 均指向本工程，正式冒险与独立试玩分开存档。以下计数属于各脚本，有重复覆盖，分开列示。

| 脚本或检查 | 结果 | 覆盖 |
| --- | --- | --- |
| `ember_loot_test` | 3,566 项通过 | 22 件物品，百分位、双生子去重、第五组保底前后存读档、首胜与后续胜利、死亡重开、整组出售、堆叠满格、强化、详情 |
| `ember_effects_test` | 86 项通过 | 八种效果、时间窗、吸收和减伤、冷却、穿墙拦截、同目标次数上限、飞行途中恢复、供火尾羽豁免及 10 个熔岩边缘样点 |
| `ember_gear_input_test` | 37 项专项通过，含结束检查共 38 项 | 真实攻击控制器，蓄力第 71 帧未满和第 72 帧满蓄，四连击与跳起风火轮，剑脊明灭，翻滚闪避接主动技及普攻 |
| `ember_loot_field` | 限时断羽 173 项、复生 174 项、图形模式 189 项均通过 | 正式流程两次过门，拾取、换装、图鉴和存读档。桌面及模拟横屏背包共同检查 22 个物品标识，战士和预览检查 5 个挂点模型 |
| `ember_duel` | 37 项通过 | 以移动、普攻和技能打过烬翎三个阶段，不直接改写首领伤害。断完三羽时剩余约 5.55 秒，获胜后仅掉一把三词条白焰剑 |
| 第三层已有流程 | 通过 | `ember_transition` 43、`ember_preview` 62、`ember_encounters` 75、`ember_edges` 19、`ember_melee` 83，默认剑命中 25/25 |
| 战斗和界面回归 | 通过 | `hero_hurt_test` 63、`roll_combat_test` 16、`warrior_v3_test` 44、`gold_warrior_test` 49、`combat_test` 27、`bag_test` 51、`bag_slots_test` 43、`ui_style_test` 55。战士技能、商人、森林和矿渊装备输入脚本均到达结束检查 |
| 第二层回归 | 通过 | `abyss_loot_test` 18,175、`cave_gear_effects_test` 51 |
| 资产回读 | 通过 | 5 个单件 .blend 各含一件，合集 5 件。5 个 GLB 经 Blender 和隔离 Godot 工程回读，分别为 400、330、384、298、288 个三角面，单材质。图标与模型总览可以从源文件重建，22 个 PNG、5 个 GLB 与正式工程逐字节相同 |
| `ember_pack` | 两项导出配置通过 | Windows Desktop 和 Android 分别导出 PCK，各自在空目录启动与恢复，22 个 20 × 20 图标、5 个模型、着色器、32 个原有怪物和道具资源、180 个动画、25 个战斗单位可读 |

**测试方式与边界**　掉落场景用固定百分位、移动到测试点及致命伤复现指定分支，在正式拾取和穿戴流程中收集 6 种普通怪战利品、7 件精英装备和烬翎剑。另 8 种互斥的战利品通过测试掉落补齐，以检查全部图标和背包，实际概率由百分位测试及下表覆盖。首领战另用自动输入独立验证。演示录像固定目标和位置、提高目标生命并限制其行动，用于观察三把剑的连招与效果。录像 444 帧，30 帧/秒，14.8 秒，无音轨。无 Windows 机器、华为 Mate60 Pro 或其他 Android 实机测试，本次只验证两个平台的资源包，未发布新 EXE 或 APK。

### 经济对照

`ember_economy` 固定种子 1～1,024，噩梦模式，空背包，已学一招，按顺序结算 16 只普通怪与 7 组精英。基线使用原通用判定，同一种子下抽取词条会改变后续随机序列。表中为每局均值。未计首领、宝箱、购买、实际行走或前两层带入资源。

| 指标 | 通用掉落 | 新掉落 |
| --- | ---: | ---: |
| 直接金币 | 686.056 | 685.190 |
| 药水与秘籍 | 4.912 / 1.131 | 4.937 / 1.117 |
| 全部装备 | 9.530 | 1.290 |
| 其中精英装备 | 5.595 | 1.290 |
| 普通怪物品售价合计 | 293.032 | 88.525 |
| 所有掉落物可售价值合计 | 712.671 | 452.998 |
| 拾取后可用格数 | 4.512 | 5.960 |
| 未装入背包的物品数 | 0.085 | 0.009 |
| 卖掉已拾取的装备与战利品后可强化初始武器次数 | 3.271 | 3.001 |

新方案 1,024 局全部至少出一件精英专属。背包平均多余出 1.45 格，初始武器可强化次数平均减少 0.27 次。掉率和战利品售价采用确认稿。装备基础属性、攻距、出售价格、飞剑速度与白焰自动启用方式见[参数和说明](../../Docs/Monsters/赤焰熔都/掉落与装备.md)。建议下一轮带入前两层真实背包，比较保留专属装备时的铁匠和商店购买力。

[图标](../../Docs/Monsters/赤焰熔都/图标总览.png) · [模型](../../Docs/Monsters/赤焰熔都/换装模型.png) · [桌面](../../Docs/Screenshots/ember-item-inventory.png) · [模拟触控](../../Docs/Screenshots/ember-item-inventory-touch.png) · [图鉴](../../Docs/Screenshots/ember-item-book-touch.png) · [录像](../../Docs/Screenshots/ember-items.mp4)

### 复测命令

在 `outputs/OpenCitadel` 下执行，输出中应无脚本异常或失败项。

```sh
godot --headless --path . --import
for test in ember_loot_test ember_effects_test ember_gear_input_test ember_loot_field ember_duel ember_economy ui_style_test; do
  godot --headless --audio-driver Dummy --path . --fixed-fps 60 -s "tests/$test.gd" -- --check || break
done
godot --headless --audio-driver Dummy --path . --fixed-fps 60 -s tests/ember_loot_field.gd -- --rebirth
AZURE_SHOTS="$PWD/../../Docs/Screenshots" godot --audio-driver Dummy --resolution 1280x720 --path . --fixed-fps 60 -s tests/ember_loot_field.gd -- --check
```

## 2026-12-24 · 第四层血泣神庭怪物 v002

macOS Apple M2，Godot 4.8，物理时钟 60 Hz，临时试玩存档。[完整记录与实机截图](../../Docs/Monsters/第四层-血泣神庭-建模与接入-v002.md)

| 检查 | 结果 |
| --- | --- |
| 资产 | 21 个角色，162 段动作，6,147 帧回读。06 号停用。 |
| 招式 | `crimson_moves.gd` 检查 78 招和 109 个攻击或辅助范围，381 项通过。 |
| 交互 | `crimson_sword.gd` 10 项通过。实际挥剑命中空衣、真身、双使、根瘤和白瓷倒影。 |
| 画面和存档 | 桌面 `crimson_combat.gd`、`crimson_rites.gd`、`crimson_tactics.gd` 分别通过 381、118、82 项。覆盖倒影、契约、转阶段、永世同眠的中途续玩。 |
| 地形 | `crimson_routes.gd` 读取种子 354、527、700 的实际碰撞和水位，354 项通过。另查 100 个种子的 2,100 个刷新位置。 |

低画质触控采用桌面横屏模拟。正式跨层、移动设备压力测试和整层人工平衡验收未覆盖。

## 2026-12-24 · 赤焰熔都七区与熔炉之心正式接入

Godot 4.8，macOS Apple M2，固定 60 Hz。测试使用临时存档。战斗版与无怪入口分别按原路径验证了首次启动和再进入。

| 检查 | 结果 |
| --- | --- |
| `ember_generation.gd` 和 `ember_population.gd` | 两组各 100 个种子。生成检查 1,302 项通过，1 次自动重试。2,500 个战斗实体均有连通落点。覆盖建筑遮挡、实体半径、双生子间距、火源、战区边缘、尾羽和通关交互点。 |
| `ember_walk.gd` 和 `ember_city.gd` | 种子 354 的无怪路径累计 839 米，65 项通过。另在战斗版核对吊桥升降、过桥、自动存档、读档、封场及战区周边 64 处角色碰撞。带截图共 85 项通过。 |
| `ember_routes.gd` 和 `ember_melee.gd` | 入口两条路线 16 项通过。真实控制器近战命中 25 个实体，包含双生子的两具身体。 |
| `ember_duel.gd`、`ember_encounters.gd`、`ember_edges.gd` | 实战跨三个阶段击败烬翎，击碎三根尾羽。单独验证超时复生、双生子两种倒下顺序、伤害与结算。 |
| `ember_transition.gd` 和旧档 | 换层与回滚 43 项通过。另以接入前的工程生成野外、化卵、通关、无怪四份临时旧档。迁移后再存读共 63 项通过。旧地面变为熔岩时能在岸边落地。 |
| 界面与回归 | `ember_fight_view.gd` 24 项、`ember_preview.gd` 62 项、`ui_style_test.gd` 55 项、`forest_combat.gd` 345 项、`azure_transition.gd` 56 项、`abyss_duel.gd` 19 项通过。桌面与模拟触控截图为 1280 × 720。 |
| 打包 | 按 Windows Desktop 和 Android 预设导出临时资源包，用本机 Godot 加载 32 个模型、180 段动作、25 条角色数据并验证启动和续档。未在 Windows 或 Android 设备实测。 |

## 2026-12-24 · 第三层赤焰熔都战斗 v001

在 macOS Apple M2 上使用 Godot 4.8 和 Blender 5.3.1。脚本创建临时档案，战斗按 60 Hz 固定步推进。图形检查使用兼容渲染器和 1280 × 720 窗口。实机指本机 Godot，触控为在 Mac 上模拟横屏输入。

| 检查 | 实测结果 |
| --- | --- |
| Blender 与独立 Godot 回导 | 25 具带骨骼模型的 180 段动作共 6,825 个采样帧。归一权重、法线、蒙皮、挂点、动作名、根漂移检查通过。另有 5 件刚性道具和两件运行时继承挂件。[模型明细](../../Docs/Monsters/第三层-赤焰熔都-建模与接入-v001.md) |
| `ember_population.gd` | 100 个种子，2,500 个敌人位置均在出生地连通区域内。逐图检查入口和三个安全据点净距、传送门、天使、三根尾羽及各自四侧 0.68 米处。初测一侧靠火盆，调整坐标后复测通过。为格点检查，未逐个种子人工走完。 |
| `ember_routes.gd` | 16 项通过。从种子 354 的初始圆台发送真实按键事件，无传送。W + D 移动 1.75 秒引来三头犬。S 直走会落入熔岩，分别在步行第 43、46、50 帧按 K 起跳，三次均无伤落地，约第 3 秒触发火驹，确认开始攻击。 |
| `ember_melee.gd` | 83 项通过。跳过地点间赶路，战士在可站立位置使用控制器攻击，默认剑命中 25/25 个目标。 |
| `ember_encounters.gd` | 常规 75 项、超时复生 76 项均通过。逐段取样 76 个主动招式槽位，双生子分体计入，另测致命伤后蛋态、尾羽去重、读档与 30% 生命复生。使用脚本摆位、选择招式和注入伤害来覆盖分支。 |
| `ember_edges.gd` | 默认击杀次序 19 项、刃弟先倒 18 项通过。覆盖双生子双向换装和合击锁链清除，盾牌正面格挡，流血致命、蓄力直击、技能多段、余震去重与倒计时同帧。连噬三次出手相对前摇结束约 0、0.433、0.850 秒。火驹行进 7 米，生成 12 个蹄火段，翻滚穿过未扣血，蹄火到期清除。 |
| `ember_duel.gd` | 35 项通过。种子 354，准备 6 级战士、基础防具、初始剑、旋风斩和药水，跳过前两层战斗与赶路。进入熔炉之心后由控制器移动、出剑和使用技能，未直接修改首领血量。三个阶段均触发，断羽时剩 7.77 秒，击杀计数增加一次。 |
| `ember_transition.gd` | 43 项通过。预设前两层首领死亡，走真实传送门交互。验证角色、背包和进度继承，目标生成或写盘失败回滚，退出重建后半损尾羽、倒计时及胜利出口恢复。重复请求只产生一条结算记录。 |
| `ember_fight_view.gd` | 24 项通过，含图鉴文字字形、桌面与触控切换、三头犬与火驹索敌、双生子挂件、首领阶段和断羽界面。查看[桌面图鉴](../../Docs/Screenshots/OpenCitadel-ember-bestiary-desktop.png)、[横屏图鉴](../../Docs/Screenshots/OpenCitadel-ember-bestiary-touch.png)、[触控尾羽](../../Docs/Screenshots/OpenCitadel-ember-egg-touch.png)。 |
| 相关回归 | `forest_combat` 345 项、`azure_transition` 56 项、`abyss_duel` 19 项、`ui_style_test` 55 项、原无怪版 `ember_preview` 62 项均通过。 |
| `ember_pack.gd` | 使用 Windows Desktop、Android 两种预设分别导出临时 PCK。分别从独立目录用本机引擎读取 25 条角色数据、32 个模型、180 段动作，启动主场景进入独立战斗试玩，保存并重新实例化场景后继续成功。未导出新 EXE 或 APK。 |

[Godot 实机演示](../../Docs/Screenshots/OpenCitadel-ember-encounters.mp4) 为 18.67 秒的无声 H.264，560 帧，30 fps。脚本在真实战斗地图切换地点，控制双生子倒下顺序和首领转阶段。录像与打完整场的自动战斗分开，录像帧率不衡量设备性能。

### 重测

在 outputs/OpenCitadel 内执行。附加参数分别覆盖复生及双生子第二种击杀顺序。最后一条需要图形会话。

~~~bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
for test in ember_population ember_routes ember_melee ember_duel ember_transition ember_encounters ember_edges ember_preview forest_combat azure_transition abyss_duel ui_style_test
do
  "$GODOT" --headless --audio-driver Dummy --path . --fixed-fps 60 -s "tests/$test.gd" -- --check || break
done
"$GODOT" --headless --audio-driver Dummy --path . --fixed-fps 60 -s tests/ember_encounters.gd -- --rebirth
"$GODOT" --headless --audio-driver Dummy --path . --fixed-fps 60 -s tests/ember_edges.gd -- --blade-first
"$GODOT" --audio-driver Dummy --path . --fixed-fps 60 --resolution 1280x720 -s tests/ember_fight_view.gd
~~~

未逐一验收原案全部 73 项的数值和反制窗口，未进行全程手动平衡性测试、真实 Windows 和 Android 设备帧率或热稳定性测试。本轮覆盖 v001 模型接入及核心战斗流程。较早的纯地图测试记录继续保留。

## 第二层 · 六区遭遇、秘洞和奥瑞斯

Godot 4.8，macOS Apple M2，独立临时存档。以下为 `cave_version=3` 的复核结果。先前版本的记录保留在后文。

| 测试 | 本轮结果 |
| --- | --- |
| `azure_districts.gd -- 100` | 100 张地图均有两处秘洞，正式战场整平后均可抵达。六区代表怪物距对应地标均在 20 米内，矿车按轨道中点计算。含矿场坡道，共 1,700 项通过。 |
| `azure_population.gd -- 100` | 100 张新图和 4 次迁移，共 8,773 个出生位。173,276 项通过，连通性检查未发现超限干地台阶。种子 174229 和 609774 另用战士在矿场木架与轨道间直走往返。 |
| `azure_hollows.gd` | 两处秘洞进出、破门、长按开箱、三种环境物件、存读档和上下水共 37 项通过。另用带怪存档开启两只宝箱，读档保留领取记录。爆裂紫晶命中剑尖范围外的噬矿鼠，减 24 点生命，角色无伤。 |
| `azure_generation.gd`、`azure_regions.gd -- 100` | 各 100 张图，分别通过 40,025 和 2,600 项。生成样本未重试。 |
| `azure_ledge_test.gd`、`azure_walk.gd`、`azure_channel.gd` | 90,287 项台阶和岩壁检查通过。种子 354 实走 527 米。另测 10 个种子的两条地下河支流，共 20 次上岸。 |
| `abyss_melee.gd`、`abyss_duel.gd` | 普攻命中全部 22 种怪物。跳过点位间的赶路，用 6 级战士经过全部三个阶段，击败奥瑞斯，确认晶簇退场和传送门。独立实战包在二层结算，联动工程带着原局号和战绩进入第三层。 |
| 预览与兼容性 | 在临时用户目录分别保存、退出并重新打开 `--river-v2` 和 `--hollows`，各自保留地图版本、局号和位置。旧版战斗档迁移 36 项通过。 |

联动工程的 `azure_progression.gd` 通过 820 项，另在图形模式复核[桌面](../../Docs/Screenshots/OpenCitadel-floor2-portal-check-desktop.png)与[模拟横屏触控](../../Docs/Screenshots/OpenCitadel-floor2-portal-check-touch.png)传送门，含取消、读档、超距离拒绝、换层与防止重复触发。公共样式测试 55 项通过。

渲染实录使用 1280 × 720，按 60 Hz 推进游戏，30 帧每秒采样。使用模拟输入，分段跳转至各测试区域。未在实体手机上验证。

## 第二层 · 地下河、六区与岩壁

Godot 4.8，macOS Apple M2，临时存档。桌面以 1600 × 900 截图，横屏触控在 Mac 上以 1560 × 720 模拟，未覆盖实体手机。

| 测试脚本 | 验证结果 |
| --- | --- |
| `azure_generation.gd` 与 `azure_regions.gd -- 100` | 各跑 100 个种子，分别通过 39,026 和 2,600 项。双瀑、入口水潭和深潭连通，六区地标均可抵近。 |
| `azure_river_walk.gd` | 种子 354 持续朝晶心走，805 个物理帧到达，无跳跃、停滞或下水。 |
| `azure_channel.gd` | 10 个种子逐个从两侧瀑布经汇流口和入口水潭游到深潭并上岸。种子 354 两段行程分别约 83.5 米、91.3 米，含走到瀑布的距离。 |
| `azure_ledge_test.gd` | 89,750 项通过，覆盖斜向石阶、水下交角、低顶、高墙、岩壁裁切和缺块处的外圈岩面。 |
| `azure_walk.gd` | 种子 354 共 528 米，含水中存档、上岸与各据点交互，50 项通过。 |

工程目录下运行 `godot --headless --fixed-fps 60 -s tests/azure_channel.gd -- 354 --west`，去掉 `--west` 可测另一侧瀑布。使用 `--azure-preview --seed=354` 与附加 `--river-v2` 的启动参数分别保存、退出、重进，验证旧版和新版地图、进度互相独立。

## 紫晶矿渊 · 正式遭遇与结算

Godot 4.8，Apple M2。使用临时目录和模拟横屏触控，未在实体手机上测试。下文早期的空地图用例继续用于独立预览。

- `tests/azure_population.gd -- 100` 覆盖 100 张新图和 4 份旧地图，共 9,168 个出生位，177,773 项检查通过。50 张普通配置为 71–87 只，50 张噩梦配置为 88–101 只，均含 6 只精英和 1 位首领。另抽样 160 份旧档位置，13,844 个落点未见碰撞或复位间距错误。
- `tests/abyss_melee.gd` 跳过点位间赶路，使用正式普攻逐一命中 22 种怪物。`tests/abyss_duel.gd` 跳过前往大厅的距离，以 6 级战士、铁剑、普通护具、旋风斩、绝技和药水击败奥瑞斯，覆盖 3 阶段及出口结算。
- `tests/abyss_actions.gd` 验证 46 段招式与反向矿车。`tests/abyss_streaming.gd` 验证暂停保存、预警恢复、读档免重复伤害、跨区与清怪。另测 `abyss_upgrade`、`azure_progression`、`azure_transition`、`forest_play`、`route_ui`、`azure_map_test` 与 `ui_style_test`。
- 从工程目录运行 `godot --headless --fixed-fps 60 -s tests/abyss_duel.gd`。替换脚本名可逐项复查。实机图见仓库的 `Docs/Screenshots/OpenCitadel-floor2-abyss-preview-*.png`。

## 第三层 · 赤焰熔都地图试玩

Godot 4.8，macOS Apple M2，兼容渲染器。桌面实机截图为 1600 × 900，横屏触控在 Mac 上模拟。未在 Windows 或 Android 设备上验证。当前仅验收地图，未加入敌人、首领、通关结算或正式跨层入口。

| 测试入口 | 验证结果 |
| --- | --- |
| `tests/ember_generation.gd` | 100 个种子共 1,302 项通过，无重试。连通可行走面积有 96 个不同取值，最小为 10,159 个一米格。检查各据点、旱路连通和生成模式。 |
| `tests/ember_walk.gd` | 种子 354，共 65 项通过。以角色移动输入行进 583 米，计 7,114 个物理帧，未进入游泳状态。验证封门碰撞、桥、阶坡、往返跳河、落熔岩扣 12 点生命与回位、宝箱和据点交互、抵达熔炉之心。 |
| `tests/ember_preview.gd` | 62 项通过。检查独立进度、无刷怪、地图与图例、键盘和模拟触控、地标提示、存档恢复和重新开始。另用临时测试局逐区定位到干燥岸边验证迷雾可揭开至 100%，不计入 583 米路线。 |
| `tests/ember_capture.gd` | 已检查封印厅、石道、熔炉之心、桌面与触控界面、初始迷雾和全图。实机截图取自临时局，未写入玩家进度。 |
| `azure_map_test.gd`、`azure_transition.gd`、`crimson_preview.gd` | 分别通过 56、55、72 项。 |
| `ui_style_test.gd`、`run_test.gd`、`interface_test.gd`、`title_hud_test.gd`、`movement_test.gd`、`route_ui.gd` | 依次通过 55、189、94、191、52 项和 1,359 个物理帧的路线回放。 |

桌面「赤焰熔都试玩」通过签名校验。实际启动参数为 `--ember-preview --seed=354`，已在 `user://ember_preview/seed_354` 生成 `profile.sav` 和 `run.sav`。对比启动前后的正式存档文件列表，大小及修改时间未变。

[封印厅](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-arrival.png) · [石道](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-promenade.png) · [熔炉之心](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-summit.png) · [桌面](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-hud-desktop.png) · [模拟触摸](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-hud-touch.png) · [初始迷雾](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-map-desktop.png) · [测试全图](../../Docs/Screenshots/OpenCitadel-floor3-ember-preview-overview.png)

## 第四层 · 血泣神庭地图试玩

### 外围风貌和交互据点

在 macOS 和 Godot 4.8 兼容渲染器复测。下方旧版报告记录了本次布景前的地图。

- `crimson_generation.gd` 在 100 张地图上通过 16,403 项检查。按可见树木、门柱、石灯和据点设施的实际碰撞半径计算，最少 9,502 个一米格相连。逐处检查地面支撑、三个正面接近点、旧档位置恢复。地图存储的原始地形和据点不重排。
- `crimson_walk.gd` 用角色控制器行走 695 米、8,480 个物理帧，61 项通过。`crimson_preview.gd` 72 项通过。
- `crimson_sites.gd -- --check` 无头 81 项，带画面 98 项。镜头在各据点间直接切换，核验铁匠动作、角色交互、三次独立开箱、奖励防重复、读档和模拟旧位置与新摆件重叠时的恢复。横屏触控在 Mac 上模拟，未测实体手机。

### 初版石庭和血河

月下血河材质精修后，用种子 354 重新检查了石庭、石桥、深潭、钟楼和枫林的 1920 × 1080 画面。行走测试 61 项和图形预览测试 79 项均通过。另用种子 23 在运行中切换低、中、高三档画质，核对贴图与飞沫开关。中间版本的截图程序退出时曾提示资源尚未释放，最终版截图和两组回归测试均未复现。

Godot 4.8，macOS Apple M2。种子 354，使用独立临时存档。主线未新增跨层入口。桌面启动器已构建并通过签名和工程路径检查。桌面测试使用兼容渲染器，横屏触控由 Mac 模拟。未在移动设备或 Windows 上测试。

| 测试入口 | 结果 |
| --- | --- |
| `crimson_generation.gd` | 100 种子共 5,179 项通过，100 种外围地形。复算每个种子并检查共享边界、旱路连通、桥面、地标与水位。最小连通旱地为 9,557 个一米格。 |
| `crimson_walk.gd` | 61 项通过。由角色控制器从出生点连续移动 681 米，8,303 个物理帧。过桥、穿门、落水、上岸、抵达钟楼和所有据点，开箱、进店、保存均通过。 |
| `crimson_preview.gd` | 无头 72 项、带画面 79 项。含楼层与种子隔离、地图输入、迷雾、地标抵达、存档恢复及重开确认。完整地图截图在测试局中逐区定位揭雾。 |
| `azure_generation.gd`、`azure_walk.gd`、`azure_transition.gd`、`azure_map_test.gd` | 晶窟 100 种子 38,644 项，实走 524 米 50 项，换层 55 项，地图 56 项，全部通过。 |
| `ui_style_test.gd`、`run_test.gd`、`interface_test.gd`、`title_hud_test.gd`、`movement_test.gd`、`route_ui.gd` | 依次为 55、189、94、191、52 项和 1,359 个物理帧，均通过。 |

从工程目录运行 `godot --headless --fixed-fps 60 -s tests/crimson_walk.gd`，可替换为表中其他测试名。设置环境变量 `CRIMSON_SHOTS` 指向已有目录，移除 `--headless`，使用 `crimson_capture.gd` 留存无界面场景图，或使用 `crimson_preview.gd` 留存带界面的实机预览。

[石庭](../../Docs/Screenshots/OpenCitadel-floor4-crimson-bloodlight-detailed-preview-arrival.png) · [石桥](../../Docs/Screenshots/OpenCitadel-floor4-crimson-bloodlight-detailed-preview-bridge.png) · [桌面](../../Docs/Screenshots/OpenCitadel-floor4-crimson-bloodlight-detailed-preview-hud-desktop.png) · [触控](../../Docs/Screenshots/OpenCitadel-floor4-crimson-bloodlight-detailed-preview-hud-touch.png) · [入口迷雾](../../Docs/Screenshots/OpenCitadel-floor4-crimson-preview-map-desktop.png) · [完整地图](../../Docs/Screenshots/OpenCitadel-floor4-crimson-preview-map-visible-desktop.png)

## 月色林地启动与探索界面 · 2026-12-24

Godot 4.8，macOS Apple M2。正式主场景使用独立测试存档。图形窗口桌面 1280 × 720、横屏模拟触控 1560 × 720。4∶3 另在隔离工程查看了标题排版。正式存档和晶窟试玩存档的 44 个文件在测试前后逐一比对，内容一致。

| 检查 | 通过情况 |
| --- | --- |
| `title_hud_test.gd` | 无窗口 191 项，桌面绘制 195 项，模拟触控绘制 201 项。启动图资源和主菜单一致，空存档不可继续，战绩、手册、设置、转身、取消覆盖、保存返首页和继续可用。森林和晶窟的旧头像区域均不命中任何按钮。红蓝球、属性、技能和地图可开关。 |
| `ui_style_test.gd`、`interface_test.gd`、`forest_ui_test.gd` | 55、94、1329 项通过。 |
| `skillbar_test.gd`、`skill_board_test.gd`、`attribute_tree_test.gd` | 208、366、2492 项通过。 |
| `azure_map_test.gd`、`movement_test.gd` | 56、52 项通过。 |

从工程目录运行 `godot --headless --fixed-fps 60 -s tests/title_hud_test.gd`。图形复测时移除 `--headless`，加 `--resolution 1560x720`，在脚本名后附加 `-- --touch` 即可模拟横屏。可用 `TITLE_SHOTS` 指向已存在的截图目录。图形检查使用静音测试驱动。未在 Windows 或安卓真机复测，本轮未导出新安装包。

[无存档](../../Docs/Screenshots/OpenCitadel-moonlit-title-new-desktop.png) · [继续游戏](../../Docs/Screenshots/OpenCitadel-moonlit-title-continue-desktop.png) · [横屏主菜单](../../Docs/Screenshots/OpenCitadel-moonlit-title-continue-touch.png)

[森林桌面](../../Docs/Screenshots/OpenCitadel-moonlit-forest-hud-desktop.png) · [森林触控](../../Docs/Screenshots/OpenCitadel-moonlit-forest-hud-touch.png) · [晶窟桌面](../../Docs/Screenshots/OpenCitadel-moonlit-cavern-hud-desktop.png) · [晶窟触控](../../Docs/Screenshots/OpenCitadel-moonlit-cavern-hud-touch.png)

## 武功大师 · 环形剑阵 · 2026-12-24

[桌面实机](../../Docs/Screenshots/master_accepted_desktop.png) · [横屏模拟触控](../../Docs/Screenshots/master_accepted_touch.png) · [幽蓝晶窟](../../Docs/Screenshots/master_accepted_azure.png)

macOS、Godot 4.8，使用正式主场景和隔离测试存档。演示沿用战士招式的出剑顺序，动作主体时长为实战的 1.3 倍，缩短跳跃和位移。独立镜头使用当前楼层的场景和玩家装备。原角色、交互位置、镜头和战斗计时在查看期间保持不变。

| 检查 | 通过情况 |
| --- | --- |
| `master_lesson_test.gd` | 1,243 项。覆盖桌面和触控输入、15 招切换、重播、打断、热区、取消、多指、扣费、防连点、分支升级、位置存档和还原场景。 |
| `ui_style_test.gd`、`warrior_ui_test.gd`、`warrior_master_model_test.gd` | 55、184、30 项。覆盖公共样式、实际入口、技能槽、原地问候与操作结束后的授招动作。 |
| `warrior_master_test.gd`、`skill_board_test.gd`、`skill_progress_test.gd` | 172、366、465 项。保留森林出生点检查，晶窟按远端据点和当前无第三层入口的规则校验。 |
| `interface_test.gd`、`azure_transition.gd`、`azure_walk.gd` | 固定 60 帧分别通过 94、55、50 项，覆盖道具操作、换层和实际步行至大师。 |

从仓库根目录执行 `godot --headless --fixed-fps 60 --path outputs/OpenCitadel -s tests/master_lesson_test.gd`。其余测试替换脚本名。图形检查使用 1280 × 720 桌面和 1560 × 720 模拟触控，未在实体手机验证。

## 幽蓝晶窟 · 2026-12-24

macOS Apple M2，Godot 4.8，独立临时存档。固定 60 Hz 运行主场景测试。测试数据仅覆盖这版无怪地图。耗时为本机实测，未验证 Windows、Android 或整场帧率。

| 复测脚本 | 结果 |
|---|---|
| `azure_generation.gd` | 100 个不同地形，38,644 项断言全部通过。没有重试或回退。1,179,844 次边界采样和 4,059,926 个面检查。1,188 个深水区域有可上岸干地，1,000 处瀑布贴合岩壁和地面。每张图都有到晶心和所有据点的干路，最少 13,076 个连通干地格，最小宝箱间距 84.58 米。生成中位数约 120 毫秒。 |
| `azure_walk.gd` | 种子 354，50 项通过。真实角色控制器按模拟摇杆输入行进约 524 米，6,458 个移动物理帧，其中 125 帧在水中。穿过深潭、上岸、到达三箱和晶心、开启一箱、打开并退出三个据点，未生成怪物或因跌落失血。 |
| `azure_transition.gd` | Mac 图形与无头各 55 项。验证传送取消、距离复核、写入失败、角色继承、换层备份、续玩、死亡与预览隔离。 |
| `azure_map_test.gd` | 图形 63 项，无头 56 项。测试脚本按图块定位触发实际揭雾记录，覆盖全图、导航、首次入场、触屏点击与返回。100% 地图截图来自此项测试。 |
| 关联回归 | 首层主场景 32 项（含鹿神战与传送门），路线 1,359 物理帧，游泳 2,127 项，水体集成 98 项，移动 52 项，单局 189 项，界面样式 55 项通过。 |

通过签名校验后，使用桌面「幽蓝晶窟试玩」启动并读取独立存档，确认地下二层、种子 354、战士、375 个地块、0 个敌人。启动前后 41 份正式存档文件的 SHA-256 校验值一致。

复现方法为在工程目录运行 `/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 --script tests/azure_walk.gd`，将脚本名换为表内其他项即可复测。窗口地图测试移除 `--headless` 并指定已建目录 `AZURE_SHOTS` 保存图像。

[入口](../../Docs/Screenshots/OpenCitadel-floor2-azure-arrival.png) · [实际 HUD](../../Docs/Screenshots/OpenCitadel-floor2-azure-desktop.png) · [晶心](../../Docs/Screenshots/OpenCitadel-floor2-azure-heart.png) · [触控全图](../../Docs/Screenshots/OpenCitadel-floor2-azure-map-touch.png)

## 八项属性成长树 · 2026-12-24

macOS Apple M2，Godot 4.8，固定 60 Hz，独立测试存档。截图均来自正式主场景。测试用经验值触发升级，格子按真实投入数绘制。

| 测试 | 结果与范围 |
|---|---|
| attribute_growth_data_test.gd | 108 项通过。八项加值、移速拒绝且不扣点、旧局迁移、献祭、跨层、装备移速及新局清零。对照改动前后的同种子抽取，6 件装备词条一致。 |
| attribute_tree_test.gd | 无窗口 2492 项、图形 2504 项通过。检查 114 格位置和八个有效目标、误按与连按、按住预览、取消、多指、跨多级、读档待选、只读页和超出路线长度后继续投入。 |
| 屏幕与操作 | 1280×720 桌面及模拟触控，1024×768、1728×800 模拟横屏。10 级投入 8 点、余 1 点。68 级投入 66 点、余 1 点。确认最后一点分配后恢复战斗。 |
| 关联回归 | 图形界面 94 项、样式 55 项、单局 189 项、装备 116 项、背包 43 项、移动 52 项、主场景 30 项、技能成长盘 366 项和技能进度 465 项通过。 |
| 存档保护 | 运行前后校验本机 41 个原有存档文件的 SHA-256，一致。未在 Windows 或华为手机真机上运行。 |

[10 级桌面](../../Docs/Screenshots/OpenCitadel-attribute-tree-desktop-level10.png) · [键盘聚焦](../../Docs/Screenshots/OpenCitadel-attribute-tree-desktop.png) · [属性入口](../../Docs/Screenshots/OpenCitadel-attribute-tree-desktop-stats.png) · [横屏触控](../../Docs/Screenshots/OpenCitadel-attribute-tree-touch.png) · [按住预览](../../Docs/Screenshots/OpenCitadel-attribute-tree-touch-preview.png)

0.5.3（14）导出后，在 Mac 上用 Godot 载入 Windows 内嵌资源包和 Android APK 的资源。无窗口和窗口模式下，桌面分别通过 117、118 项，模拟横屏触控分别通过 118、119 项。首轮测试在恢复存档后直接寻找亮格，实际游戏先打开暂停页。修正测试，先检查暂停页并返回，再确认攻击从 12 升到 15、移速保持 5。两端复测均通过。Android 为 arm64-v8a，16 KiB 对齐、v2/v3 签名和上版证书一致性检查通过。详见[包内测试记录](../OpenCitadelBuild/属性成长树-0.5.3/测试记录/)。

复测时进入 outputs/OpenCitadel，依次执行 `godot --headless --fixed-fps 60 --script tests/attribute_growth_data_test.gd` 和 `godot --resolution 1280x720 --fixed-fps 60 --script tests/attribute_tree_test.gd`。环境变量 TREE_SHOTS 可指定一个已创建的截图目录。

## 战士招式进阶与精通表现 · 2026-12-24

macOS，Apple M2，Godot 4.8 GL Compatibility。正式场景、独立测试存档、固定训练目标。查看[旋风斩三路对照](../../Docs/Screenshots/OpenCitadel-spin-mastery-comparison.png)和[完整战斗镜头](../../Docs/Screenshots/OpenCitadel-wind-ascent-game.png)。

- `growth_ink_test.gd` 用正式输入路径依次施放 15 招 × 3 条路线 × 2 个等级。在林地和木桥拍摄。标准与精简特效两轮各通过 503 项，新增分支绘制批次记录的顶点峰值分别为 6690 和 4314，仅统计新批次。逐招核对出招快照、命中提示、两阶绘制差异、回收与暂停。两轮均在 Mac 上运行，未测手机硬件。
- `growth_pose_test.gd` 通过 200 项，检查现有骨架的姿势、双手握柄、武器离地、连段、蓄力和关键命中姿势。`growth_combat.gd` 在 30、60、120 Hz 下各通过 381 项。持续场与残影测试 `growth_fields.gd` 通过 97 项，`skill_synergy_test.gd` 通过 28 项，含破盾、失血引爆、实际吸血、满血与必暴反馈。
- 画面复查可在工程目录运行以下命令。用 `ART_LOW=1` 测试精简特效，`ART_HUD=1` 同时保留带界面截图。设置 `ART_ROUTES="0102 0103"` 可只拍龙卷风暴的二级和三级。编号依次为两位技能号、零起始路线号和等级。

```sh
mkdir -p /tmp/duskkeep-art
ART_SHOTS=/tmp/duskkeep-art ART_HZ=30 godot --path . --audio-driver Dummy --disable-render-loop --fixed-fps 30 -s tests/growth_ink_test.gd
godot --headless --path . --fixed-fps 60 -s tests/growth_pose_test.gd
```

## 战士技能加点与秘籍

2026-12-24，macOS，Godot 4.8。使用独立测试存档。[升级规则与路线表](../../Docs/SKILL_GROWTH.md) · [加点页](../../Docs/Screenshots/OpenCitadel-skill-board-desktop.png) · [横屏触控](../../Docs/Screenshots/OpenCitadel-skill-board-touch.png)

- `skill_progress_test.gd` 通过 465 项，覆盖等级发点、两种升级方式、满级限制、旧档补选与读档。
- `skill_board_test.gd` 无窗口通过 366 项，有窗口通过 376 项。检查页面操作、路线预览、购买秘籍和横屏布局。在 Mac 上模拟触控，未在手机上测试。
- `growth_combat.gd` 在 30、60、120 Hz 下分别通过 381 项，覆盖 15 招的 45 条路线。
- `growth_fields.gd` 通过 97 项，`skill_synergy_test.gd` 通过 28 项，覆盖持续效果、残影、暴击、破盾和流血引爆。

## 幽暗森林 · 林地与野外石柱

2026-12-24，macOS Apple M2，Godot 4.8，GL Compatibility。使用独立测试存档。[林间空地](../../Docs/Screenshots/OpenCitadel-forest-clearing.webp) · [木桥浅滩](../../Docs/Screenshots/OpenCitadel-forest-ford.webp)

| 检查 | 结果 |
| --- | --- |
| 地图生成 | `alpine_generation.gd` 覆盖四套预设各 12 个种子。48 张地图均无独立石柱或残留占位，重复生成结果一致。 |
| 旧局与新局 | 用更新前的工程保存种子 1436887809。新局和读档都将原来的 112 处石柱清零，逐处检查无柱体碰撞盒或寻路阻挡。570 棵树、181 个敌人出生点、14 个宝箱的位置均与原图一致。再次保存并载入，地图与新局一致。 |
| 实景 | 同种子、同机位、固定 60 Hz，7 张 1600 × 900 无界面截图与确认版预览逐字节一致。 |
| 遮挡与交互 | `prop_visibility.gd` 窗口与无头各 189 项通过。覆盖旧图迁移、树干碰撞、空地射线、密室裂墙与揭雾。战斗、寻路、刷怪和旧局升级回归通过。 |
| 地形与画质 | `alpine_mesh_test.gd` 272 项通过，含无编号地块。地块接缝、水系、过河、存档与窗口环境测试通过。 |
| 连续行走 | `environment_performance.gd` 种子 354，三档各过桥 96 个物理帧、涉水 127 帧。高档 1600 × 900 平均 70.82 帧/秒，95% 的帧耗时不超过 17.24 毫秒，最长一帧 142.18 毫秒。中档和低档平均 73.05、74.50 帧/秒。 |

## 0.5.2 · 高树和默认视角

2026-12-23，Godot 4.8，macOS Apple M2，GL Compatibility。除真实性能采样外，主场景通过独立测试存档和固定帧率复现。桌面启动器从旧版主菜单正常退出后重开，确认「继续游戏」可用。未进入玩家的正式对局。原有 41 个存档文件的 SHA-256 全部保持不变。

[原始记录](../OpenCitadelBuild/测试记录/0.5.2/) · [画面对比散列](../OpenCitadelBuild/测试记录/0.5.2/compare.txt) · [湖岸实拍](../../Docs/Screenshots/OpenCitadel-canopy-hud.jpg) · [木桥实拍](../../Docs/Screenshots/OpenCitadel-canopy-bridge.jpg)

| 检查 | 结果 |
| --- | --- |
| 预览复现 | 种子 23 湖岸、112403 林坡、354 密林和木桥，分别比较第 154、184 帧。正式版由游戏自行设置视角，使用预览的行走路线，1920 × 1080 高画质。8 张不带界面的 PNG 与预览逐字节一致。 |
| 主场景 canopy_field_test | 无头 76 项、窗口 83 项通过。核验投影、焦距、转向与复位、移动方向、地形跟随、切回菜单、读档、水面镜像、树根和碰撞。取前景树干中心 7 × 7 像素做对照，切换树后角色显隐不改变树干，临时移走树的测试批次后能看到角色。 |
| 环境和输入 | 图形模式树木 44 项、环境集成 139 项、水面 15 项、鼠标镜头 29 项、模拟触屏 35 项通过。水面垂直测量使用正交测试相机，37,050 个样本最大误差 0.833 毫米以内。正式倒影用透视相机单独验证。 |
| 地形和存档 | 山地动作 22 项、存读档 9 项、游泳 2,127 项通过。河岸路线含 96 帧过桥、127 帧涉水。登山测试在私人测试局隔离敌人，保留地形、障碍物和陷阱，14,966 帧走完 1,316.28 米并返回起点，最高海拔 39.91 米。 |
| 战斗和移动 | 森林实战、移动、跑姿、武器掉落、战士技能及多帧率连招共 740 项通过。另跑 route_ui 1,359 帧，无失败。 |
| 安装包 | Windows x86-64 PE32+，Android arm64-v8a 0.5.2 版本号 13，包名 com.duskkeep.vigil.openland。APK 压缩、16 KiB 对齐、v2/v3 签名及前版证书匹配均通过。Mac 上分别加载 EXE 内嵌资源和 APK 解出的资源，每包无头 15 项、图形 17 项通过。种子 354 实测 62 株树高约 9.89 至 18.40 米，镜像视场与主镜头一致。未在 Windows 和 Mate60 Pro 原生环境运行。 |

### 测试修正

旧版也能复现重击前冲干扰下崖测试。改为松键、等收招、确认恢复再开始独立下落，实测落差 5.1 米。镜头检查改为沿玩家到相机的真实视线取样 120 次。登山测试把最长 77 米的直线路段拆为不超过 35 米的输入目标，保留原转折点、每段限时、终点精度和高度断言。测试方向按镜头坐标换算。触屏套件原来把装备槽位当成模型编号，现已更正并在窗口模式复测。无窗口环境无法验证播放和冻结画面，仅采用图形模式触屏结果。

### 河岸性能

Mac 窗口 1280 × 720，种子 354，实际行走，关闭固定帧率。每档各走一次，计入过桥和涉水。以下为单次采样，不能据此推断手机或 Windows 帧率。

| 画质 | 3D 分辨率 | 平均 FPS | P95 帧时 | 最长帧 | 超过 33.34 毫秒 |
| --- | --- | --- | --- | --- | --- |
| 高 | 1280 × 720，2× MSAA | 73.19 | 15.26 ms | 125.51 ms | 5 / 1015 |
| 中 | 960 × 540 | 73.71 | 15.44 ms | 52.82 ms | 3 / 1021 |
| 低 | 640 × 360 | 73.21 | 15.37 ms | 77.92 ms | 5 / 1017 |

仍有偶发长帧。下一步应在目标设备记录分块加载和着色器编译耗时，区分首次进入与重复经过同一区域的表现。树干允许自然遮挡角色，桌面可用右键旋转或中键复位。

## 战士重击与瞬斩 · 0.5.1

Godot 4.8，macOS Apple M2，Blender 5.3.1。使用独立测试目录与正式主场景。为观察落点，测试在出生圆阵摆放可受击的哥布林，另有完整鹿神战。截图使用固定时间步长。[正式关卡八帧实拍](../../Docs/Screenshots/OpenCitadel-strikes.jpg) · [版本日志](../OpenCitadelBuild/测试记录/0.5.1/)

| 项目 | 通过情况 | 实测结果 |
| --- | --- | --- |
| strike_field_test | 30 Hz 89/89，60 Hz 99/99 | 满蓄松手后第 7、12、14 步或第 13、23、27 步命中，含首次命中停顿。倍率依次为 1.40、0.40、0.40，怒气只结算一次。未满蓄一次命中，翻滚可取消。 |
| 正式窗口 1280×720 | 最终复测 106/106 | 骨骼、剑光、三次震波、人物残影与消散。落剑预输入保留两次余震。Dummy 音频驱动核对四段 WAV 的播放和聚能音停止，未进行扬声器听感评价。 |
| 突刺与恢复 | 包含于前两组 | 60 Hz 下在约 0.083、0.117 秒刺中前后两敌。身体前进约 0.37、1.30 米时，剑尖已到 2.57、4.30 米。每个目标一次，穿敌遇墙停。回身连刺、第三次拒绝、逐层充能、空中使用、触屏长按接技均通过。首击后续玩只补剩余余震，已结算的旧重击不重打，瞬斩恢复方向、命中、魔法和冷却。 |
| strike_quality_test | 窗口 56/56 | 高低画质交替四轮，血嗜红光、常态金光、泛光开关、残影峰值 2 或 3 个及回收。计费在出手时测量，避免把被动回魔算进消耗。 |
| 其他战斗与界面 | 全部通过 | 同步最新输入衔接后，warrior_arts_test 两种频率各 191 项，warrior_links_test 分别 71 项和 73 项，warrior_skill_impacts_test 各 36 项，战技界面 184 项，拜师 169 项，移动端界面 35 项，V3 动作 44 项，原特效 1173 项，受击反馈 8 项，战斗 27 项，翻滚 16 项，武器掉落 34 项，游泳 2129 项，战士挂点 49 项，控制效果 45 项，挑飞 25 项。 |
| 四阶段鹿神与传送门 | 60 Hz 30/30 | 接入前对照通过。初测脚本绕圈时偏转 61.33°，超出新版半角 57.5°，落剑打空，后续阵亡。改为在松键时向首领瞄准，避险优先。未改变怪物、角色数值、准备预算、蓄力时长或断言。复测胜局 42.90 秒，剩余 79.73 HP，完成传送结算。 |
| Blender 与 Godot | 244 次相交检查通过 | 默认铁剑与身体网格无交叉，排除握剑手与前臂。重新生成的 pose.json 与确认版一致，12 段动画共 16,104 个关键帧，逐项对比无差异。正式 Combat.res 与预览原件校验值一致。 |
| 打包 | 两份资源测试通过 | Windows x86-64 单文件和 Android arm64 APK。用 Mac Godot 分别加载导出的游戏资源，查到四段动画和四个音效。对同一护甲目标实扣约 10.566、3.019、3.019。瞬斩命中一次，移动 5 米并剩一层。两个导出包另测落剑预输入，首击后隔 17 帧接出瞬斩，保留两次余震，追加伤害约 7.547。APK 版本码 12，沿用原测试签名，v2、v3 签名及 16 KB 对齐已检查。 |

窗口初测曾被外部输入干扰，现只在独立测试窗口屏蔽外部事件，正式游戏照常接收键盘与手柄。界面测试退出前等待混音器释放 WAV，复测无退出资源错误。实测前后核对了已有的 41 个存档文件，SHA-256 均未改变。

**验证范围**　30 Hz 和 60 Hz 为物理步进频率。未在 Windows 或 Mate60 Pro 真机安装，不能据此推断设备持续帧率、首放延迟或温升。建议在真机上分别记录首次聚能、两次连刺和群怪中施放的帧时间与声音。

在本工程目录复测，可把 godot 替换为本机引擎路径。

```sh
for hz in 30 60; do
  ART_HZ=$hz godot --headless --fixed-fps "$hz" --script tests/strike_field_test.gd
  ART_HZ=$hz godot --headless --fixed-fps "$hz" --script tests/warrior_arts_test.gd
done
mkdir -p /tmp/duskkeep-strikes
ART_SHOTS=/tmp/duskkeep-strikes godot --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --script tests/strike_field_test.gd
godot --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --script tests/strike_quality_test.gd
godot --headless --fixed-fps 60 --script tests/forest_play.gd
```

## 战士预输入与连招 · 2026-12-23

在桌面试玩版使用的 Godot 4.8 主工程和独立存档运行。物理步长和测试脚本的 ART_HZ 保持相同。

- 桥面按键对照中，J 按住四帧再松开。60 Hz 首次命中从按下后 12 帧缩至 8 帧。瞬时轻点四连的命中仍为 9、27、46、66 帧，95 帧收招。
- 起手普攻约 46% 按 U，双重横斩 0.70 秒按 I，旋风斩约 0.63 秒按 O，空中连斩 1.30 秒按 P。30、60、120 Hz 均打完四招，两名陪练合计命中分别为 2、5、10、3 次，消耗 45 魔法。桥面录像使用测试学费和延后行动的哥布林。另跑原有鹿神四阶段战斗 30 项，全部通过。
- warrior_links_test.gd 三档通过 71、73、77 项。warrior_arts_test.gd 在 30、60 Hz 验证提前按重力一击会等到第十刀，不再把第九刀后立即切招视为成功。warrior_skill_impacts_test.gd 两档各通过 36 项。strike_field_test.gd 两档分别通过 89 和 99 项。
- 桌面渲染窗口中，mobile_test.gd 通过 35 项，warrior_ui_test.gd 通过 184 项。未做手机真机测试。

```sh
for hz in 30 60 120; do
  ART_HZ=$hz godot --headless --fixed-fps "$hz" --script tests/warrior_links_test.gd
done
for hz in 30 60; do
  ART_HZ=$hz godot --headless --fixed-fps "$hz" --script tests/warrior_skill_impacts_test.gd
  ART_HZ=$hz godot --headless --fixed-fps "$hz" --script tests/warrior_arts_test.gd
done
```

## 武功大师模型接入 · 2026-12-23

在正式工程的 Godot 4.8 桌面窗口使用独立存档复查。默认视角、近景和地图均可找到大师。

- [出生圆阵旁的武功大师](../../Docs/Screenshots/OpenCitadel-warrior-mentor.png)带有 17 根骨骼，三段动作在 Blender 回读 207 帧。Godot 检查了 8 个蒙皮部件、玉杖挂点和根节点位置。
- `godot --headless --fixed-fps 60 --script tests/warrior_master_model_test.gd` 通过 30 项。覆盖靠近见礼、学习后传功、空闲待机、低分辨率名牌、暂停和拾取提示。
- 主场景键鼠与读档测试通过 67 项。新局技能栏为空，测试时另给 105 金，学旋风斩后剩 50 金。接入前的测试存档保留大师坐标、技能和金币，仍可按 E 拜师。
- 另跑 `tests/routes.gd` 两条路线，共 3802 帧，0 失败。其中支线通过开箱获得金币，花 80 金学裂地斩，读档后成功施放。首领阶段由路线脚本注入伤害。
- 桌面渲染窗口下的 `tests/mobile_test.gd` 通过 35 项。未在手机真机测试。手动旋转镜头时近景树木可能遮住人物，按鼠标中键可复位。

## 战士技能 0.5.0 · 2026-12-23

在 Apple M2、Godot 4.8 stable 上运行正式原野主场景。测试使用独立存档目录。以下计数为各脚本通过的断言数，存在交叉覆盖。

| 项目 | 测试和结果 |
| --- | --- |
| 15 招与狂刃风暴 | `warrior_arts_test.gd` 在 30 Hz、60 Hz 各通过 192 项。逐个按键施放，核对命中、耗魔、收招、墙体和断点恢复。连斩 10 击，普通风暴及血嗜风暴各 12 击。相同伤害条件下，风暴减伤前后实扣 21 和 4。 |
| 连携 | 双重横斩、旋风斩、空中连斩、重力一击在联动中的命中数依次为 2、5、9、1，共消耗 45 魔法。三叠斩连续命中两个完美窗口时合计 1240% 基础伤害。 |
| 学习、升级与恢复 | `warrior_master_test.gd` 169 项、`run_test.gd` 188 项、`upgrade_forest_test.gd` 14 项、`interface_test.gd` 91 项、`pickup_test.gd` 40 项。覆盖余额、四槽限制、同名技能书、旧招映射和保存恢复。另用当前旧局副本连续恢复两次，该局已学 0 招，背包、金币、等级、位置一致。测试前后原存档目录内 41 份文件的 SHA-256 校验一致。 |
| 键鼠与触屏 | `warrior_ui_test.gd` 无窗口 184 项，1280 × 720 渲染窗口 190 项。验证 15 招预览、学习、第四槽 P、属性 C、触屏和三叠斩提示。`mobile_test.gd` 使用本机渲染窗口通过 35 项。 |
| 怪物与地形 | `warrior_cc_test.gd` 45 项，`warrior_cc_terrain.gd` 10 项。覆盖浮空、倒地、首领抗性及地形碰撞。游泳 2129 项、水域实景 98 项。 |
| 原有战斗 | V3 普攻 44 项，金发战士 49 项，移动 52 项，武器掉落 34 项。脱手时剑招受限，拾回后可用。 |
| 冒险路线 | `routes.gd` 两条路线合计 3841 帧，`route_ui.gd` 1433 步，均为 0 失败。路线脚本会注入首领致死伤害，仅检查流程。种子 43439 通过宝箱获得金币后向大师花 80 金学裂地斩并读档。 |
| 鹿神实战 | `forest_play.gd` 种子 354，30 项通过。自动操作主场景完成两局，一局阵亡，另一局用初始铁剑、旋风斩、狂刃风暴与药水，约 43.48 秒战斗模拟时间内打过四阶段鹿神并完成传送结算。 |

### 复测与发布边界

在工程目录执行以下命令。窗口测试需要图形环境。固定步长用于比较打击时序，不能据此推断手机帧率。

```sh
ART_HZ=30 godot --headless --fixed-fps 30 --script tests/warrior_arts_test.gd
ART_HZ=60 godot --headless --fixed-fps 60 --script tests/warrior_arts_test.gd
godot --headless --script tests/warrior_master_test.gd
godot --resolution 1280x720 --script tests/warrior_ui_test.gd
godot --headless --fixed-fps 60 --script tests/forest_play.gd
```

- Windows x86-64 单文件和 Android arm64 已导出。从两份交付包分别取用其正式游戏资源，在本机由 Godot 加载，进入主场景学习四招，第四槽连斩均命中 10 次，大招均命中 12 次。
- Android 包为 `com.duskkeep.vigil.openland`，版本号 11，最低 API 24，目标 API 36。使用与上版原野相同的本地测试证书，已验证 v2/v3 签名和 16 KB 对齐。仅供测试。
- 尚未在 Windows 原生系统或华为 Mate60 Pro 上运行。待验证安装与覆盖升级、原生启动、多指操作、群怪及鹿神战的持续帧率和温升。

## 幽暗森林 · 攻击提速和幽林末怒 · 2026-12-23

在 Apple M2、macOS、Godot 4.8 下使用隔离测试存档。物理步长为 1/60 秒。每种敌人各测 60 秒，每帧复原玩家的位置与生命，只统计主动伤害招式的起手次数。复用同一场地、距离和敌人阶段。第二击、延迟波和鹿影不重复计数。

| 敌人 | 测试距离 | 调整前 | 调整后 |
|---|---:|---:|---:|
| 哥布林战士 | 1.5 米 | 47 | 57 |
| 哥布林弓箭手 | 6 米 | 33 | 38 |
| 剧毒蘑菇怪 | 2 米 | 32 | 43 |
| 幽暗狼人 | 4 米 | 45 | 53 |
| 岩石巨人 | 2.5 米 | 31 | 38 |
| 鹿神第一阶段 | 2.5 米 | 19 | 21 |
| 鹿神第三阶段 | 4 米 | 23 | 25 |
| 入口教学哥布林 | 1.5 米 | 47 | 47 |

五种非教学野怪合计 188 次增至 229 次，增幅 21.8%。已释放攻击的实际预警时间与招式定义误差不超过一帧。实战还会受到追击、硬直和同伴出招间隔的影响。

- 22 个脚本回归通过，覆盖怪物协作、精英狂暴、旧档升级、随机布怪、地形、战士动作、背包、经济、界面和结算。四种地形各测四个种子，另测紧凑地图补怪。两条路线分别验证直达与绕行宝箱，路线测试进入祭场后直接结算鹿神致死伤害。
- 主场景实战使用种子 354，新战士基础生命 70、基础攻击 6。一级铁剑直挑战败。四级铁剑沿用旧备战配置时在第二阶段阵亡。改用六级铁剑、五件普通护具、旋风斩、大招和两瓶药水，保留四重祝福，完成战中读档、四阶段击杀与传送结算。使用快速备战，跳过练级和赶路。该结果不能推算真人首通率。
- 另在图形模式定点触发第四阶段，核对[三向鹿影](../../Docs/Screenshots/OpenCitadel-fury.png)与[根浪安全圈](../../Docs/Screenshots/OpenCitadel-fury-wave.png)。未在 Windows、Android 真机复测，未更新平台安装包。

## 战士四连击 v009 正式接入 · 2026-12-21

macOS、Apple M2、Godot 4.8，正式 OpenCitadel 工程。沿用测试专用的临时存档。新旧运行资源已备份，测试前后主存档及其备份内容相同。

| 测试 | 正式工程结果 |
| --- | --- |
| 初始铁剑与哥布林战士，种子 354，60 Hz，关闭暴击 | 第 9、27、46、66 帧命中，第 95 帧结束。四击共约 45.28 伤害，挑飞最高约 1.82 米 |
| 和确认版逐帧对照 | 198 帧的动作阶段、顿帧、伤害、离地高度、右手与剑尖轨迹、命中声、镜头偏移及受力记录一致。27 张同机位实战抽帧图逐字节一致 |
| 无窗口复测 | 14 组共 2,203 项通过。含四段打击 8 项、战斗 V3 44 项、挑飞 25 项、特效 1,351 项、跑步 24 项、基础战斗 27 项、森林战斗 343 项、翻滚 16 项、移动 52 项、二段跳 41 项、英雄受伤 63 项、受击 42 项、技能栏 142 项、森林主场景与鹿神战 25 项 |
| 图形模式下的附加验证 | 打击反馈 12 项和实战录制 3 项通过。验证四段命中声的实际选用、挥空、群怪去重、关闭震动、镜头复位、声音复用。音频驱动为 Dummy，未测扬声器 |
| 资源回建 | 重新生成的 4 个 WAV 和姿势采样相同。重新烘焙的动画库文件二进制有差异，11 段动画的轨道、时间和 14,762 个关键帧逐项相同。正式使用确认版原始 Combat.res |
| 启动 | 桌面「城堡原野试玩」正常启动，正式项目名称和路径保留。未在 Windows 和 Android 设备复测 |

新增 `tests/warrior_impacts_test.gd`，以 `--fixed-fps 60` 运行。加上 `--headless` 时仅运行无窗口可验证的部分。

## 四段普攻提速 30% · 2026-12-21

初始生锈铁剑，种子 354，固定 60 Hz，关闭暴击，哥布林战士保持原护甲，输入窗口内预存下一击。计时从点按 J 的首帧到回到待机，包含命中顿帧。

| 版本 | 命中帧 | 完成帧 | 耗时 |
| --- | --- | --- | --- |
| 原速 | 12、35、58、83 | 118 | 1.97 秒 |
| 普攻 ×1.30 | 9、27、46、66 | 95 | 1.58 秒 |

- 提速后四击总伤害约 45.28，挑飞峰值约 1.82 米，均与原速一致。与已确认预览逐帧核对了动作阶段、命中顿帧、累计伤害和离地高度。
- macOS 上的 Godot 4.8 工程副本通过 12 组共 844 项检查。覆盖战斗 V3、奔跑出剑、移动、翻滚、受伤、二段跳、浮空、基础战斗、森林战斗、受击反应、技能栏与噩梦鹿神三阶段。奔跑出剑的有效窗口按动作时长与物理频率核算，7 个有效帧全部采集，检查出剑方向、手腕姿势和剑尖离地。
- 在正式工程复测战士战斗 44 项、跑步出剑 24 项、鹿神战 25 项，合计 93 项通过。图形模式下另跑 3 项时序与命中检查，198 帧战斗记录和 11 张同机位抽帧截图均与 30% 预览一致。
- 另测缠丝护手、叠加战神降临、角色攻速达到上限的情况，均四段各命中一次。重击的蓄力与释放时长、风火轮的圈数和命中次数沿用原设定。未做 Windows 或 Android 真机复测。

## 战士战斗 V3 · 铁剑版 06 · 2026-12-21

macOS、Godot 4.8。先在单独的工程副本验证，使用隔离的测试存档。下列数值为物理步长固定在 1/60 秒的功能测试结果，不能据此推算设备帧率。

| 测试脚本或场景 | 结果 | 实测内容 |
| --- | --- | --- |
| warrior_v3_test.gd | 37/37 | 实际原野战士、初始铁剑、四连击、追击、蓄力阈值、遮挡、多目标、触摸取消、翻滚打断、倒地、存档恢复 |
| warrior_v3_lift.gd | 25/25 | 敌人抗性、天花板、墙、落地、浮空中保存和恢复 |
| warrior_v3_fx.gd | 1343/1343 | 三档特效的采样、粒子数量与生命周期，独立驱动特效模块 |
| forest_play.gd | 25/25 | 种子 354，噩梦四重祝福，一级阵亡，四级使用初始铁剑、主动技能、大招和药水经历三阶段、战中读档、击杀与传送。沿用快速备战，跳过赶路和练级 |
| 原存档只读复制到测试槽 | 5/5 | 继续旧局、初始化战斗状态、实际挥剑、保存读回、核对装备和金币 |

校准时固定哥布林战士的决策等待时间，关闭暴击，以 12 攻击对 6 护甲，四段各扣约 11.32，风火轮三圈合计约 11.32。挑飞峰值约 1.82 米。平地二段跳接攻击完成四圈。0.35 秒和蓄满后的重击各扣约 15.85、24.91。使用手动跳跃追击，没有附赠自动起跳。

可在工程根目录执行 `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/warrior_v3_test.gd`，替换末尾文件名可复测表中其余脚本。图形模式去掉 `--headless`，将环境变量 `FIELD_V3_SHOTS` 指向已建好的截图目录即可记录实机画面。旧存档复测使用本机隔离副本，未随项目分发存档。

副本的 25 组自动化回归共通过 4,922 项检查。正式目录同步后，重新运行表中四个脚本及 sprint_pose_test、movement_test，合计 1,505 项检查通过。另跑 warrior_motion_test 通过。用正式工程的 1280×720 图形窗口再跑六招，37 项全部通过，输出了四次普攻、蓄力、重击和风火轮共七张截图。复测前后逐个比较玩家原存档与备份文件的 SHA-256，内容一致。

本轮未做 Windows 和 Android 真机性能验证，也未做全程手动通关计时。

## 幽暗森林 · 月色林地 · 2026-12-21

- macOS、Godot 4.8、Apple M2、GL Compatibility，使用独立存档和正式工程。环境集成测试在图形和无头模式下均通过相同的 139 项，包括三档品质、标题复原、继续存档、倒影环境与远近水色。
- 水体游戏 98 项、水体预览 28 项、草地 88 项、树木 28 项、环境水面 13 项、水中操作 101 项、鼠标相机 28 项均通过。
- 以种子 1900813763、高画质和原预览的机位复拍。直接读取 640 × 360 的三维画面，逐像素对照中间档。6 个场景在 0 到 1 亮度范围内，最大的平均绝对差为 0.00000471 以内。复拍脚本只控制机位和角色位置，不覆盖光照或水面。查看[林地](../../Docs/Screenshots/WaterGame/moonlit-forest.png)和[河桥](../../Docs/Screenshots/WaterGame/moonlit-bridge.png)。
- Windows Desktop 与 Android 预设的临时导出包均含视图脚本与幽暗森林水体预设。本次未更新安装包，未进行 Windows 或 Android 真机测试。

## 战士后伸持剑跑步 · 2026-12-20

测试使用 macOS、Blender 5.3.1、Godot 4.8，物理时钟 60 Hz。各主场景测试使用独立存档。原始日志与录像保存在本机 `Art/animations/warrior_sprint/v001/`。

| 检查 | 本轮结果 |
| --- | --- |
| Blender 原场景与 GLB 回读 | 0 至 40 帧检查通过，右肘夹角约 179.16°，摄影棚剑与身体无交叠，重新导入后首末顶点差为 0。第 18 帧相对确认稿的关节位置最大偏差小于 0.001 毫米 |
| Godot 独立导入 | 22 骨、单蒙皮、1 材质，SwordSprint 一条动作。只向游戏添加 20 轨的动作库 |
| sprint_pose_test | 23 项通过。双击键盘与模拟摇杆、转向、武器跟随、挥剑、跳跃、翻滚和恢复。全速转向采样最大屈肘 0.84°，剑尖向下 21.03°～23.41° |
| 起停与收招 | 初版剑尖和靴底在混合过程中穿地。加入腕部修正和靴底侧缘采样后，6 项默认剑网格检查均通过。24 个初始步相、2,688 次姿势采样中，剑尖轴线末端最低约 0.049 米。移动斩击最大角误差 1.79° 以内 |
| 既有回归 | warrior_motion_test 通过。gold_warrior 49、movement 52、flip_game 41、hero_hurt 63、roll_combat 16、water_controls 101、mouse_camera 28、swimming 2141 项均零失败 |
| 主场景实拍 | 种子 354，双击 D 横穿木桥，行进 14.73 米。160 帧中跑步 108 帧，101 帧进入全速姿势。松键恢复待机。7 项检查通过。录像有原速和放大慢放，停步时前景石柱短暂挡住剑尖 |
| 导出与范围 | Windows Desktop 和 Android 资源包均包含与游戏一致的 14,566 字节 Sprint.res，未打入中间 GLB 或测试脚本。未在 Windows 或 Android 真机运行，未穷举所有坡地和装备组合 |

## 探索界面 · 2026-12-20

- Godot 4.8，macOS，1280×720，隔离存档。检查[电脑界面](../../Docs/Screenshots/OpenCitadel-hud-desktop.png)与[模拟触屏](../../Docs/Screenshots/OpenCitadel-hud-mobile.png)，确认左下角没有操作提示，桌面右上角不显示暂停键，按 Esc 能暂停和恢复，触屏暂停和摇杆可用。未在 Android 真机上复测。
- forest_ui_test 692 项、interface_test 76 项、skillbar_test 142 项、mobile_test 35 项、mouse_camera_test 28 项通过。按当前噩梦翻滚周期复测后，movement_test 52 项与 water_controls_test 101 项均通过。

## 幽暗森林 · 固定噩梦难度与提速 · 2026-12-20

- 新建、覆盖、重新开始与继续游戏均使用噩梦规则。隔离存档测试覆盖旧局迁移、战斗中暂停续玩、已击败的守卫、原地图和翻滚进度。
- 单只怪物固定站位测试，每种计时 60 秒。每帧把角色放回同一位置并恢复生命，记录攻击起手次数。双扫第二击、延迟根浪与鹿影不重复计数。对照组使用提速前的噩梦规则。

| 敌人 | 提速前 | 提速后 |
|---|---:|---:|
| 哥布林战士 | 37 | 47 |
| 哥布林弓箭手 | 28 | 33 |
| 剧毒蘑菇怪 | 22 | 32 |
| 幽暗狼人 | 32 | 45 |
| 岩石巨人 | 24 | 31 |
| 鹿神第一阶段 | 15 | 19 |
| 鹿神第三阶段 | 20 | 23 |

五种野怪合计 143 次增至 188 次，增幅约 31.5%。检查所有释放时刻，预警时间与招式定义一致，误差不超过一帧。鹿神在可用招式间轮换，避免狂暴时连续双扫挤掉根浪与荆棘。实际战斗还受走位、硬直、追击及多人协作影响。

## 幽暗森林 · 首版可选噩梦难度 · 2026-12-20

- Godot 4.8，隔离存档，固定 60 帧。运行 `tests/nightmare_world_test.gd`、`tests/nightmare_ai_test.gd`、`tests/nightmare_boss_test.gd`、`tests/nightmare_test.gd`，分别通过 2,419、33、62、59 项检查。覆盖地图可达性、敌人配合、三阶段首领战、祝福解除条件、用药与暂停续玩。种子 1 经地图生成器内建重试后通过。
- 用 1 级铁剑分别正面攻击十类普通怪，每场重置角色。平均每场失血从普通的 9.51 点升至噩梦的 20.19 点。两种模式各模拟 17,200 次普通怪击杀，药水掉落比例分别为 24.26% 和 12.16%。
- 主场景自动输入，种子 354、1012、14、1、888、43439。只击败两只教学怪、升级时选攻击，未补给便步行前往祭场。六次都抵达，均未击败鹿神。
- 另从新局步行探索、拾取掉落并在商店购买药水。种子 354 用 3 级破钟锤战士击败鹿神，首领战用时 25.7 秒，剩 4.6 点生命。种子 888 用 4 级生锈铁剑战士击败鹿神，用时 41.4 秒，剩 80.2 点生命。两次均通过传送门完成结算。两条成功路线用的清怪策略不同，结果只用于验证通关路径，尚未测量真人首通率。
- 另用预置 6 级战士跳过长途移动，验证清空四座守卫营地、解除全部祝福、击败鹿神及结算。普通模式战斗、翻滚、水域、背包、战绩和旧档继续游戏回归通过。移动端布局在桌面图形窗口通过 35 项检查。

[当前选人页](../../Docs/Screenshots/OpenCitadel-nightmare-choose.png) · [守卫地图](../../Docs/Screenshots/OpenCitadel-nightmare-map.png) · [第三阶段预警](../../Docs/Screenshots/OpenCitadel-nightmare-cross.png)（用测试脚本切换至第三阶段）

## 二段跳前空翻 · 2026-12-20

- Blender 5.3.1 重开母版和重新导入 GLB，各检查 31 帧。Godot 4.8 独立导入检查无报错。Apple M2 正式主场景在 1280×720 录制普通和拉近视角各一次完整跳跃，均已落地。
- `flip_game_test` 固定 30 和 60 帧各 41 项通过。躯干合计前转 359.54°，二次起跳上升约 1.667 米。冲刺起跳、倒立、0.55 秒尾迹三处存读档的采样关节位置误差均为 0。775 组空中剑尖采样最大角误差 3.68°。覆盖按住、三跳拒绝、触屏、水域、提前着地、地面翻滚、受击中断。
- `flip_burst_test` 无窗口 2,386 项、图形模式 2,405 项分别通过，两者包含重复检查。动态顶点峰值 900，结束后画面无残留。
- 移动 52 项、金发战士 49 项、地面翻滚 16 项、英雄受击 63 项、受击状态 42 项、水域控制 101 项、森林战斗 343 项、噩梦 59 项、移动端界面 35 项均通过。另通过 `warrior_motion_test`。
- Android、Windows Desktop 的 export-pack 均通过 ZIP 完整性检查，含 Flip.res 与两份运行时脚本，不含源美术和测试脚本。本轮未在 Windows 或手机上安装运行。详见[资产与复现步骤](source_art/warrior_flip/README.md)。

## 幽暗森林 · 普通模式从 73 只增加到 181 只 · 2026-12-20

- 通过 Godot 4.8 隔离工程，分三批检查种子 1～501。每张地图都有 180 个野外出生点和 1 位鹿神，内部重试共 7 次，无保底地图。四套预设各抽五个种子，边长 240 米、340 米的 40 张地图均能从 73 个出生点补至 181 个。
- 选取种子 354、1012、14、1、888、43439、5、8、3、112403，从出生点沿相同的 10 条可走路线前往祭场，按每秒 60 次物理更新模拟摇杆移动，不攻击、不跳跃。路程合计 1,237.2 米，按首次主动追击的怪物 ID 去重，排除首领和召唤物。每趟平均从 2.8 只增至 6.5 只，每条路均有增加，最多同时追击 2 只。模拟 73 只的旧档续玩后平均 5.9 只。三组测试都抵达祭场。
- `forest_spawn` 通过 537,545 项检查，包括主路、入口和小地图续玩。巡逻测试逐个加载全部 181 个出生点，15 种怪物都实际移动，出生点等待 15 秒未引战。`retired_roster_test` 通过 88 项检查，覆盖 49 和 73 个出生点的旧档、重复读档、已击杀怪物与通关状态。战斗、单挑、主场景结算、移动及水域回归均通过。
- macOS Apple M2，Compatibility，高画质，窗口 1280×720，初始内部画幅 640×360。普通模式下运行 `performance.gd`，出生点、技能、祭场和山顶各采集 360 帧，平均分别为 118.03、115.13、119.39、120.00 FPS。仅为桌面短时样本，尚未在 Android 真机测量。

## 幽暗森林 · 增加普通怪与自动巡逻 · 2026-12-20

- `world_test` 在种子 1～501 上验证新局 73 个出生点。7 张地图经内部重试后通过，未使用保底地图。强制回退与重复生成检查也通过。`forest_spawn` 在 4 套预设的 16 张地图上通过 93,430 项检查，包括场地可达、避水、间距和怪物种类。
- `forest_patrol` 在种子 354 上逐个加载 73 个出生点，15 种怪物都实际移动。16 项检查通过，涵盖初始位置静止 15 秒不引战、远处休眠、移动动画、转入战斗、巡逻中存读档和祭场边界。`forest_combat` 的 343 项和 `forest_duels` 的 16 场单挑通过。`forest_play` 验证了主场景史莱姆接战和三阶段鹿神战。
- `retired_roster_test` 通过 49 项检查。已击败鹿神的实际旧档副本从 49 个出生点补到 73 个，重读后保留原地形、战绩、原有敌人的位置和生命、鹿神死亡与传送门状态。原始存档及备份校验值未改变。
- macOS Apple M2、Godot 4.8、Compatibility、高画质，窗口 1280×720、初始内部画幅 640×360。`performance.gd` 对出生点、技能、祭场和山顶各采集 360 帧，场景平均帧率 119.39～120.00 FPS。附近敌人按距离激活。这是桌面短时采样，尚未在手机上验证。

## 正式工程 · 幽暗森林 · 2026-12-20

在 macOS、Apple M2、Godot 4.8 标准版验证。图形窗口 1280×720，Compatibility 渲染。自动测试使用独立存档目录。既有玩家存档的迁移测试使用文件副本。

| 范围 | 结果与验证方式 |
| --- | --- |
| 布局与可达性 | `plan_open` 和 `world_test` 检查种子 1～501，全部通过。7 次内部重试，无自然回退。强制回退和重复生成也通过。新局 44 普通、4 精英、1 鹿神。 |
| 遭遇与地形 | `forest_spawn` 45,414 项通过，四套预设共 16 张实际地图。`open_walk` 检查 100 个种子的 4,800 个非首领点，完成 24 条往返路线。`forest_terrain` 21 项通过，覆盖桥面冲锋、断桥拉拽、低波、树干、岩壁、干地落卵及拒绝水上落网。 |
| 技能和状态 | `forest_combat` 343 项通过。按触发条件检查 AI 选招，再逐招隔离验证启动、预警、冷却、伤害、辅助和回收。覆盖林毒、黏网、鸦印、护盾、破卵、打断、翻滚、阶段切换、无伤奖励和重复结算。毒伤、鸦印、孵化前后和鹿影折返中途均做了存读档。 |
| 单挑 | `forest_duels` 16 场通过。一级战士、生锈铁剑、普通移动、普攻和单跳，在平地分别打赢 15 种敌人，并从更远处再打一次鹿神，触发全部六招和返回鹿影。两次首领战模拟用时约 36 和 39 秒。 |
| 主场景实战 | `forest_play` 在图形窗口以固定 30 和 60 帧步进各通过 18 项。种子 354，实际输入从出生点走向史莱姆并击杀，跳过中间赶路移到祭场内。首领起手时暂停、存档、重建主场景并继续。只用初始武器和移动跳跃打完三阶段、目击 6 招、分配升级点、走到传送门、拾取并互动结算。两次都没有注入首领伤害。[鹿影折返](../../Docs/Screenshots/OpenCitadel-forest-return.png) · [双列荆棘](../../Docs/Screenshots/OpenCitadel-forest-thorns.png) |
| 关卡流程 | `routes` 3,637 个物理步，`route_ui` 923 步，均通过。覆盖从起点到祭场的实走、奖励支线、死亡重开、通关与战绩。这两项路线测试和 `open_walk` 在进场后注入致命伤害，专门验证流程。 |
| 模型与特效 | `forest_art_test -- --dense` 以每秒 30 和 60 次分别采样三档画质，34,452 帧、25,393 项通过，单个效果最大 9,120 顶点。另检查实景预警、衔接、鹿影、血条和地面。修正了祭场地块边缘黑线与双角闪避误报。 |
| 操作与音频 | `forest_ui_test` 684 项、`skillbar_test` 142 项、`interface_test` 76 项、图形窗口 `mobile_test` 35 项通过。音频用 PCM 和模拟设备检查 38 个起手、幼蛛近咬和 3 声鹿铃。界面回归中有 1 次地图重试后通过。 |
| 旧档与回归 | 旧 v7 存档副本从空名单补到 49 个敌人。对照检查地图地块、位置、等级、生命、经验、击杀、金币和背包，重存再读仍有 49 个敌人。直接续玩参数能进入暂停页。单局 158 项、旧名单清理 24 项、基础战斗 27 项、翻滚 16 项、受击 42 项、移动 45 项、寻路 16 项、游泳 2,141 项、山地存档 9 项、背包和拾取 113 项通过。 |
| 导出资源 | `--export-pack` 使用 Windows Desktop 与 Android 预设分别生成 ZIP，各 269 项，核对了 15 个 GLB 导入记录和战斗、特效及出生脚本。 |

已复测的早期失败包括旧测试仍假设出口常开、隔离场地的安全区覆盖施法点、低波采样早于到达、掉落物优先拦截 E、图形测试退出时音频释放不完整。修正测试的先决条件及退出等待，保留正式拾取优先级。控制台复查无脚本错误。

固定步进只验证时序。未测量 Mate60 Pro 的实际帧率，未在 Windows 和 Android 设备运行，未更新旧 EXE 或 APK。音效尚未用扬声器试听。真人全图时长、密集遮挡和连续遭遇难度仍需试玩。极端拥挤的历史地图可能缺少部分普通或精英点，迁移保留原地形并确保鹿神可用。

### 复测

在 `outputs/OpenCitadel` 下执行，`godot` 指向 Godot 4.8。设置 `FOREST_SHOTS` 为可写目录可保存图形实战截图。

```sh
godot --headless --import
for test in forest_spawn forest_terrain forest_combat forest_duels forest_ui_test forest_play
do
  godot --headless --fixed-fps 60 -s "tests/$test.gd" || exit 1
done
godot --headless --fixed-fps 60 -s tests/forest_art_test.gd -- --dense
godot --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s tests/forest_play.gd
godot --fixed-fps 30 --resolution 1280x720 --audio-driver Dummy -s tests/forest_play.gd
```

以下记录对应较早的工作区。

## 工作区 · 移除旧怪物 · 2026-12-20

在 macOS、Apple M2、Godot 4.8 标准版验证。使用隔离存档和工程副本，另在原工程用独立用户目录检查启动与专项测试。以下结果仅针对源码工作区。

- 新增 tests/retired_roster_test.gd，24 项通过。用清理前的工程生成已封锁的 v7 实际存档，在新工程读档和重存，30 项通过。原有 49 个刷怪点及 49 条敌人记录清空，敌方箭与法球失效，英雄裂地斩正常消散。保留背包、拾取、击杀、金币、经验、地图和随机状态。
- tests/world_test.gd 的 501 个种子均无刷怪点且有传送门，强制回退与重复生成通过。对照清理前的 6 个种子，地形、水位和宝箱位置一致。新局中部分装饰、容器及地刺位置会因释放怪物占位而变化。
- 初始装备和宝箱支线共 3640 个物理步通过。Compatibility 窗口中通过主界面实走 918 步，传送门可自愿使用，结算为 0 击杀且未发放首领奖励。100 次存档读写一致。
- 英雄角色与动作、技能、受击、翻滚、行走、游泳、水中控制、背包、拾取、环境和界面回归通过。移动界面在桌面窗口检查了 35 项。仅在桌面运行，未验证真机。
- Windows 导出包和 Android 资源包各 189 个文件，83 条导入和重映射引用均可解析，无旧怪物资源、脚本或专属音轨。未启动 Windows 客户端或安装 Android 包。

下文记录的是清理前各版本的历史测试。

## 0.4.0 · 阶梯山地 · 2026-12-20

验证环境为 Apple M2、macOS、Godot 4.8.stable.official.6b1d9928d、OpenGL Compatibility。正式工程位于 `outputs/OpenCitadel`。本机 [原始证据](../Alpine/Evidence/) 和 [分类图册](../Alpine/index.html) 与程序同批交付，独立源码 ZIP 内不含大图、密钥和存档。脚本使用独立用户目录。Android 测试使用项目专用虚拟设备。

### 地图与资源

`alpine_generation.gd` 用 1、2、3、5、8、14、354、888、1012、8871、43412、112403 共 12 个种子分别生成四套预设，逐份重建比较完整布局、怪物、物品、植被和水域。另测关闭补植和草、放大地图、修改分块、网格和跨阶限制。4,009 项断言全部通过。该批 48 张地图都未触发重试。正式新局以外，调试场景还会一次组装整图。

| 预设 | 12 种子生成均值与范围，ms | 地表高差范围，m | 354 最低至最高，m | 354 整图地表三角形 | 354 调试场景组装，ms |
|---|---|---|---|---:|---:|
| 01 平缓草原 | 209.63，206.33～213.97 | 4.20～5.40 | −1.50 至 2.70 | 27,194 | 207.02 |
| 02 森林丘陵 | 221.20，215.38～231.07 | 19.20～23.10 | −1.50 至 18.90 | 63,108 | 255.44 |
| 03 高山峡谷 | 261.32，245.78～319.77 | 84.60～88.80 | −1.50 至 84.60 | 83,356 | 272.00 |
| 04 综合自然地形 | 241.83，233.93～264.26 | 63.60～67.50 | −1.50 至 63.30 | 73,554 | 263.98 |

高差计入河床，不计无碰撞深渊背景。三角形只统计加入 `terrain_surface` 组的地表网格，不含水面、植被、道具、角色和界面。种子 354 默认图 402 个地块，199 个离散地面标高，最大相邻地面落差 22.20 米。可走的山路到 39.90 米观景点，最高峰为 63.30 米。测试没有要求每座绝壁均能攀登。鸟瞰调试视图整图驻留，截图帧显示 1,689 个 Draw Calls、约 264 MiB Godot 静态内存。

### 正式游戏性能

`tests/performance.gd` 使用主场景，种子 354、高画质、窗口 1280×720，内部 3D 画面 640×360，60 Hz 物理。每场预热 45 个实际绘制帧后取 360 个绘制间隔，计时未锁定模拟帧率。群怪为 12 名高生命压力测试敌人，大招和技能循环触发。Boss 设置在末阶段。山顶用观景点坐标。设置耗时从调用新局到返回，包含布局与附近块创建，不含启动引擎、导入和首次绘制。内存为 Godot MEMORY_STATIC 采样峰值，未计全进程 RSS 或 GPU 专用内存。

| 场景 | 设置 ms | 平均 FPS | P95 / P99 ms | 最长 ms | 超过 33.34 ms | 峰值 Draw Calls | 峰值静态内存 MiB |
|---|---:|---:|---:|---:|---:|---:|---:|
| 出生地 | 282.76 | 120.01 | 12.30 / 12.57 | 12.99 | 0 | 196 | 78.8 |
| 群怪 | 301.88 | 118.95 | 13.11 / 13.41 | 36.20 | 1 | 298 | 80.5 |
| Boss | 291.55 | 119.95 | 13.63 / 14.02 | 14.16 | 0 | 161 | 82.1 |
| 观景点 | 299.77 | 119.28 | 12.84 / 13.31 | 21.37 | 0 | 201 | 85.0 |

另用 `environment_performance.gd` 实际过桥、涉水、跳岸、爬坡并回到营地。高、中、低画质分别完成 1,666 / 1,668 / 1,668 帧，平均 120.00 / 120.00 / 119.97 FPS，P95 为 13.56 / 13.73 / 13.88 ms，峰值绘制调用 211 / 205 / 202。每次桥面 96 帧，涉水 127 帧。各档均无超过 33.34 ms 的帧。以上结果只适用于该主机的短时采样。

满背包存读测试使用种子 20261219、405 地块、49 怪物、143 物件、20 格背包，预热 5 次后测 24 次。固定地形快照缓存前后存档从 1,149,320 字节降到 344,628 字节。平均写入 14.363 → 4.493 ms，读取 6.310 → 4.576 ms，每次重新读取的整个记录相等。新局第一次压缩成本未单独计入这一组平均值。压力场景最大帧时间受系统调度等因素影响，未将全部变化归因于存档优化。

### 逐项验收

| 项 | 实测方法和结果 |
|---|---|
| 1 启动 | 正式项目导入、主场景实跑、桌面窗口和 Android 模拟器冷启动成功。Windows 导出的内嵌包在独立目录载入，能生成 v7，保存并恢复同一地图，开发场景未包含在包中。 |
| 2 生成 | `world_test.gd -- --walk` 完成 1～501 全部地图，发生 7 次候选重试，0 次实际兜底。另注入 4 次失败验证备用生成可用。包含验证的 501 图合计 139.575 秒。 |
| 3 重现 | 48 张地图逐份重建一致。相同参数不同种子有不同地形。修改草和补植密度不再影响地面、水位和出生点。 |
| 4 阶梯 | `alpine_mesh_test` 合并地表和竖面方向等 269 项通过。真实碰撞可测不同水平平台和垂直边。 |
| 5 落差 | 默认样本 64.80 米，约为 1.68 米胶囊高度的 38.6 倍。四预设 48 图中最大实测 88.80 米。 |
| 6 移动与跳跃 | `movement_test` 45 项通过。正式场景走、跑、翻滚和跳跃可用。0.90 与 1.20 米两级通过主动跳跃落上，单跳升高约 1.666 米。 |
| 7 禁止破坏 | 攻击前后布局哈希一致，地表使用静态形状，没有地块掉落接口。破坏木箱和裂墙仍按原玩法生效。 |
| 8 禁止放置 | 检查输入映射、物品交互和地形 API，无挖掘或放置动作。正式导出排除调试场景。 |
| 9 山体阻挡 | 从 10.2 米低面向 21 米上沿持续移动并跳跃，角色停在墙外，未越过竖面。 |
| 10 连续台阶 | `alpine_hike` 主场景关停敌方伤害来源，仅用摇杆从出生点登至 39.9 米再返回，8,611 个物理帧，累计三维移动约 761 米。101、354、14、1 各 28 次遗迹通行、6 次跳台往返分段均通过。 |
| 11 下落 | 从 21 米落至 10.20 米，最低垂直速度 −20.33 m/s，着地误差小于 0.01 米。另验原有掉出地图回撤和 12 点扣血。 |
| 12 寻路 | 守卫从 −0.60 米追到 1.45 米并击中玩家，跨块绕树仅两次寻路。测试开始定位玩家，怪物按原出生点激活。验证回程、无路退避及多怪搜索上限。 |
| 13 攻击 | 寻路与遮挡 18 项、战斗 37 项、翻滚战斗 18 项通过，含隔崖近战、冲刺撞墙、投射物碰山和原有特殊攻击。 |
| 14 镜头 | 登山往返单个物理帧最大目标高度变化约 0.0403 米。两次跳跃的镜头最大抬升约 0.83 / 1.13 米。峰顶与观景点验证镜头在地形上方，前景物体 61 项通过。 |
| 15 植被 | 12 图检查 1,727 棵补植山松。树木 36 项、草叶 170 项、环境窗口集成 48 项通过。三档切换未改变物理形状。 |
| 16 水域 | 12 种子独立水域扫描，覆盖率 11.64%，最短连通跨度 96 米。水面专项 15 项通过。木桥两侧、河床、湖岸和不同区域水位均有验证。 |
| 17 块边界 | `alpine_chunk_test` 3 个种子 × 4 预设，1,490,407 项检查，含 1,080,240 个边界值。可见矩形从 586,984 合并到 370,808。采样跨块水深和地面未发现裂缝。 |
| 18 可达性 | 独立 1 米网格检查 100 个种子，354 个服务点和每张图的全部验证目标均可到达。排除 Boss、封闭密室和跳台后，含绝壁和峰顶的步行可达率 79.32%，非山地为 99.83%。旧版平地全图 95% 的判定改用于非山地，并继续输出全地表实测值。实走三种子、24 次八向往返和 4 个方向的隐藏区。 |
| 19 主流程 | 初始铁剑直达、先强化再挑战、死亡重开、存读、技能、献祭、三阶段 Boss 与传送门均通过。两条战斗路线 12,787 帧，主场景界面路线 3,308 帧。成长与存档 156 项含 21 项跨层夹具，未开发第二层内容。两份旧 v6 样本在 Boss 前摇和空中出剑时跨版本继续，状态一致并通关。压缩存档另测 9 项，含临时文件、主文件截断和独立备份。 |
| 20 输入与界面 | 桌面键盘实玩脚本完成击杀和打开地图，移动图形回归 36 项、界面 74 项、背包 47 项、格位 41 项、拾取 25 项通过。模拟器可触控移动、查看地图、存档回菜单、继续新局。 |
| 21 Android | `com.duskkeep.vigil.openland` 0.4.0 (10)，arm64-v8a，Release 模板、本机测试证书，zipalign 16 KiB 与 APK v2/v3 签名核验通过。Android 15 ARM64 模拟器覆盖安装、冷启动、旧局继续、新局和重读测试通过。 |

### 复测中处理的问题与限制

- 种子 55 的墙外一排原先被当作通路，现计入墙体和立柱占地。桥侧露地、断桥谷底露空、局部洼坑无出口、旧版直行测试撞崖、相机覆盖独立预览变焦已修复。通过了重测。早期移动测试误用无渲染模式，音频与帧提交断言失败，改用实际图形窗口后 36 项通过。
- 游戏截图由主场景或独立地形场景在 Godot 内直接保存。02、09、10 为主场景，01、03、04、05、06、07、08 为可飞行开发镜头。06 用预设 03，07 用预设 02，其余编号使用默认预设。动作截图在每段开始时定位角色，不代表从起点徒步的录像。登顶往返另用不传送的物理测试验证。
- 群怪中有一帧 36.20 ms。地图规划目前同步执行，精细地块和远景代理按需创建后保留至退出本局。下一步应在真机用帧时间跟踪区分首次着色器编译、分块构建、存盘和怪物攻击峰值，再决定是否分帧装配或限制缓存量。
- Android 15 模拟器使用 SwiftShader，日志有着色器缓存失效后重新编译警告，正常进入游戏。未验证华为 Mate60 Pro 真机帧率、温度、内存与续航。未在 Windows 物理机启动 EXE。没有长时间连续运行或遍历全部参数组合。不能据此承诺移动端稳定 30 或 60 帧。
- 本机复测入口为 [地形说明](TERRAIN.md)。原始日志位于 `../Alpine/Evidence/`，截图与录像可离线查看。以下命令从工程目录执行，使用 Godot 4.8 标准版。

```sh
godot --headless --import
godot --headless -s tests/alpine_generation.gd
godot --headless --fixed-fps 60 -s tests/world_test.gd -- --walk
godot --headless --fixed-fps 60 -s tests/open_walk.gd -- --survey
godot --headless --fixed-fps 60 -s tests/alpine_chunk_test.gd -- 354 112403 8871
for test in alpine_motion alpine_hike alpine_mesh_test alpine_save river_walk trail_nav_test open_secrets routes route_ui run_test
do
    godot --headless --fixed-fps 60 -s "tests/$test.gd"
done
godot --resolution 1280x720 --audio-driver Dummy -s tests/mobile_test.gd
godot --resolution 1280x720 --audio-driver Dummy -s tests/performance.gd -- --quality=2
godot --resolution 1280x720 --audio-driver Dummy -s tests/environment_performance.gd
```

## 0.3.6 · 山坡与前景遮挡 · 2026-12-20

Godot 4.8，macOS Apple M2。所有存档测试都使用独立目录。证据位于 `../Ridges/Evidence/`。原野录屏使用固定物理步长，导出为 1280×720、30 fps 的无声视频，不用于判断硬件帧率。

| 复测项 | 结果 |
|---|---|
| 地形与水域 | 同样的 501 个种子，按每张图普通干地最高与最低采样点之差统计。平均高差由 4.39 米提升到 5.92 米，最小 5.05 米，最大 7.16 米。各图水域面积与上版相同。连续水体跨度至少 87 米，单轴每米最大升降 0.50 米。 |
| 前景 | 修改前树冠、柱子和墙体触发 8 项失败。修改后 `prop_visibility.gd` 49 项全通过，包含进入背后、离开、高物体碰撞、破墙与揭雾。另在真实窗口为三类物体各采样三个角度。正常摇杆绕树时有 67 个物理帧位于树后，物体始终显示。 |
| 坡面与道路 | 100 张地图每 2 米取样，605088 个有效采样点全部可达，设施检查 354 项通过。种子 1、14、354 共 24 次往返，47763 个走图物理帧，9321 个开启战斗的物理帧。三次均能零击杀进入守门人战区，完成三阶段并从传送门结算。 |
| 连续移动 | 种子 354 从出生点过桥、涉水、登坡并返回，脚底与地表的高度差在 0.10 米内，最低 −1.21 米、最高 3.00 米。四张物理地图各走通 28 条路线并跳跃 6 次。 |
| 存档 | 10 份 v4 和 13 份 v5 均能升级、保存和再读。13 份 v5 与同种子新局逐块核对，地块、外圈数据与可玩水深均匹配。空中保存后相对离地高度不变，树旁、桥上、浅水和陡坡落点正常。 |
| 其它回归 | 移动、翻滚战斗、技能与战斗、拾取、背包、格位、主界面、触控、四向隐藏区、战士动作、怪物模型、对象池与流程测试均通过。 |
| 平台 | Windows x86-64 版通过 172 个资源哈希、80 条映射与内嵌包加载。Android ARM64 版 v0.3.6，版本号 9，通过对齐、签名和 Android 15 模拟器覆盖安装、继续游戏及地图操作。模拟器首次启动时着色器缓存失效并触发重编译。未实测 Windows 和 Mate60 Pro。 |

初次增加高差时，陡坡上的胶囊底部偏离地表约 10.2 厘米，部分路线耗时超出原检查值。限制坡度并启用恒定坡速后，原有移动和往返检查通过。增测每米升幅时发现部分桥角可达 0.586 米，修正桥角的高度限制后再次扫描全部 501 个种子，无超限。

## 0.3.5 · 河谷原野 · 2026-12-20

环境为 macOS、Apple M2、Godot 4.8、Compatibility。证据在本机 `../RiverField/Evidence/`。物理输入测试使用固定 60 Hz，帧时间另用正常渲染测量。所有迁移、测试和截图均使用独立存档。

| 范围 | 实测结果 |
|---|---|
| 地形与水文 | `watershed_test.gd` 的种子 1 至 501 全通过。水域分布有 501 种，总水域占采样面积的 9.85%。每图最大连通水域跨度至少 87 米，普通干地最大与最小高程差至少 3.78 米。每个种子的初始视野都有水，接缝、水深、初始敌人和对象避水、寻路及存取数据检查通过。 |
| 生成与碰撞 | `world_test.gd` 的 501 个种子无重试、无回退，四个强制异常布局走回退成功。四局各走 28 条路径、跳 6 次。 |
| 原野连通性 | `open_walk.gd` 对种子 1 至 100 每隔 2 米采样。排除战区、未打开的隐藏区、独立跳台和障碍范围后，605089 个合格采样点均从出生地可达，设施检查 354 项通过。 |
| 角色实走 | 种子 1、14、354 从出生地沿八方向各走 16 米并折返，共 24 次，另走通商店、铁匠、可用的互动区和守门人入口。三个种子均以初始武器、零击杀直达战区，打完三阶段并通过传送门结算。地形隔离路测 47532 个物理帧，开启战斗的直达测试 9308 帧。 |
| 过河实走 | `river_walk.gd` 对种子 354 发送连续摇杆输入，正常运行物理、战斗和相机。桥面中心通过 96 帧，水下超过 0.18 米的路程共 134 帧。角色高度从 −1.21 米到 2.30 米，脚底与地面差不超过 0.10 米，返回出生点并打开地图。实走视频为 1280×720、30 fps、无声。另存的 `field-*-map.png` 是用测试数据全部揭雾的示意图。 |
| 原野旧档 | 从提交 `3a7b358` 的原野工程创建 10 份 v4 存档，升级到 v5、再保存与继续，8491 项验证均通过。含角色与安全落点、迷雾、装备、击杀、投射物、隐藏墙和水中及桥面拾取，见 `v4-restore.log`。 |
| 其他回归 | 移动 45、战斗 37、翻滚战斗 18、拾取 25、背包 47 与格位 41、界面 74、移动端窗口 36、金发战士 49、怪物模型 113、对象池 135、流程 156 项通过。另有四向隐藏区、角色动作、主程序通关和路线测试通过。 |
| Windows | x86-64 EXE 的内嵌资源 160 项哈希和 75 条映射通过。用本机 Godot 加载内嵌主包 12 帧。未在 Windows 实机启动。 |
| Android | ARM64 APK 版本号 8，包名 `com.duskkeep.vigil.openland`。通过对齐与 v2、v3 签名校验。在 Android 15 ARM64 软件渲染模拟器上覆盖安装、冷启动、继续旧原野进度和打开大地图，河流、湖泊、木桥和迷雾可见。启动时有一次着色器缓存失效并重新编译的警告。 |

### 本机渲染抽样

以 1280×720 窗口、640×360 内部像素渲染，运行 `tests/performance.gd`。窗口被覆盖时主动请求绘制。每组取 360 个完成渲染的帧，未使用固定帧速或无窗口模式。

| 场景 | 平均帧时间 | 95 分位 | 最长帧 | 超过 33.34 毫秒 |
|---|---:|---:|---:|---:|
| 出生点 | 6.89 ms | 9.75 ms | 11.57 ms | 0 |
| 加入 12 个敌人 | 6.90 ms | 13.64 ms | 19.14 ms | 0 |
| 守门人 | 6.90 ms | 9.96 ms | 12.31 ms | 0 |

这些短时样本用于确认本机绘制情况。帧率受设备、窗口状态和屏幕刷新限制影响，尚未验证华为 Mate60 Pro 的持续帧率、发热或首次着色器编译时间。应在真机上复测冷启动、沿岸奔跑、群战和守门人战。

### 回归中修正的问题

- 出生点边缘的上坡会改变翻滚距离。扩大中心平地后，原有移动检查全部通过。
- 平地测试的固定时间上限与跌落高度不适用于长坡和河床。改用实际坡面距离和地面高度，同时检查水平路径没有绕行。
- 旧档中新增的树与残墙可能挡住角色，浅水掉落物可能被移走。生成时保护恢复位置并保留原掉落点，按水位抬高可视模型，重测通过。
- 种子 14 直达测试中火药蘑菇自爆产生一次击杀。仅在零击杀测试中绕开蘑菇警戒区，保留战斗机制与原断言。

## 原野怪物 · 2026-12-19

Godot 4.8 通过 113 项外观、135 项对象池检查。种子 1012 的窗口路线识别到版本 4 连续原野和 23 根骨骼的守门人，完成三阶段战斗和传送门结算。替换前建档、替换后继续游戏共 63 项通过。详见[原野实拍、装备和性能记录](../../Docs/Monsters/README.md)。

新包在本机 `../KayKit/OpenCitadel/`。Windows x86-64 版检查了内嵌包的 152 项文件、72 条资源映射及 Godot 无窗口加载。Android ARM64 版通过签名和对齐校验。两包均包含 16 份 GLB 的导入资源和 KayKit 许可。未在 Windows 实机或 Android 真机测试。

## 单工程验证 · 2026-12-19

移除旧工程后，在独立目录复制原野工程并排除 `.godot` 缓存。Godot 4.8 重新导入、无窗口启动、拾取 25 项、背包交互 47 项、界面 74 项全部通过。主程序路线运行 3055 个物理步，通过守门人与传送门结算。桌面启动器签名有效，重新构建只生成「城堡原野试玩」，均指向 `outputs/OpenCitadel`。原野 189 个非文档文件的哈希与整理前一致。本次没有重新导出或改动原野安装包。

## 0.3.4 · 2026-12-19 · 直接拾取与背包

Godot 4.8，macOS / Apple M2。自动化使用独立测试存档。日志和界面截图在本机 `../Inventory/Evidence/OpenCitadel-*`。桌面示例用测试数据填充装备与技能，APK 截图来自模拟器继续的冒险。

| 测试 | 结果 | 范围 |
| --- | --- | --- |
| pickup_test.gd | 25 项通过 | E、改键、触屏、长按、多掉落优先级、攻击连续性、拾取距离、即时存档、满包 |
| bag_slots_test.gd | 41 项通过 | 格位读写、交换、药水、购买入包、穿卸装备、满包保护、整理 |
| bag_test.gd | 47 项通过 | 键鼠与模拟触屏事件，经真实 HUD 测试拖动、错槽、取消、换装、学习、快捷饮用、丢弃再拾取、暂停与关闭。无窗口与图形窗口均通过，计数一次 |
| interface_test.gd | 74 项通过 | 商店、铁匠、技能学习、替换保护、读档与重开 |
| mobile_test.gd | 36 项通过 | 图形窗口模拟移动端 HUD、分辨率切换、暂停与恢复 |
| 其他回归 | 全部通过 | 角色和存档 156 项、战斗 37 项、移动 45 项、战士装备 49 项、翻滚战斗 18 项 |
| routes.gd / route_ui.gd | 0 失败 | 随机路线 11910 步，主程序路线 3055 步，含守门人与传送门 |

首轮测试发现消耗第一格会使其他未分配格号的物品前移。修正拾取、购买、地面换装的入包路径后，原失败用例通过。一次地牢版窗口测试未收到绘制回调，导致暂停渲染与入场计时断言失败。单独重测通过，并为被遮挡的测试窗口补充绘制回调。随后两版各连续两次通过窗口测试，游戏运行时渲染逻辑未改。

- Android 15 ARM64 模拟器，1280 × 720，安装 0.3.4（版本码 7，本机测试签名）。实测继续进度、打开背包、选择武器、查看详情、关闭。首次启动日志报告着色器缓存重编译。未在 Mate60 Pro 上测帧率。
- Windows x86-64 检查 PE 与内嵌包、资源引用及 Godot 无窗口加载。未在 Windows 实机运行。
- 可在项目目录执行 `godot --headless --fixed-fps 60 -s tests/bag_test.gd`。同样参数可运行拾取和格位测试。验证移动端渲染时执行 `godot --fixed-fps 60 -s tests/mobile_test.gd`。

## 0.3.3 · 随机地图开局

Godot 4.8，Apple M2。记录在 `../Random/Evidence/OpenCitadel-*`，旧版测试数字仅反映当时版本。

- 桌面图形窗口验证选人页只提供「进入随机原野」「返回」「转身查看」。点原试炼所在位置回到主菜单。点随机入口可进入新地图。
- 1 至 501 共 501 个种子全部通过连通性和怪物覆盖校验，无重试或回退。数字 101 和其他种子一样执行普通生成。4 张实景完成 112 段行走与 24 次跳跃。
- 真实移动、战斗和掉落路线采用普通种子 1012 和 43412。通过死亡重开、直达、强化、读档、三阶段守门人和传送门结算。routes.gd 共 11910 步，route_ui.gd 主程序共 3055 步。
- 角色与存档 156 项、战斗 37 项、界面 74 项、移动 45 项、翻滚 18 项、骨骼与装备 49 项均通过。
- 用修改前的 0.3.2 在独立目录创建普通局和旧试炼存档。0.3.3 均可恢复原布局、角色、装备、物件、战斗和随机序列，继续游玩、重存、取消覆盖及确认重开均通过。
- Android 15 ARM64 模拟器通过覆盖安装、选人、返回、覆盖提示和继续游戏。启动日志有着色器缓存重编译警告。Windows x86-64 已验证 PE、内嵌资源摘要及 Godot 无窗口加载。未在 Windows 和 Mate60 Pro 实机验证。

## 0.3.2 · 奔跑与翻滚验证

Godot 4.8，macOS Apple M2。测试使用独立目录。每个版本均通过下列检查。数据和截图在交付目录的 `Roll/Evidence`，文件按版本名称区分。

| 项目 | 结果 |
|---|---|
| movement_test.gd | 45 项通过。无窗口与真实图形窗口各跑一轮。覆盖四个方向、斜向限速、超时、按键重复、改键冲突和持久化、触点、暂停读档、空中限制、薄墙、翻滚打断普攻、大招与坠落。12 帧内步行 1.00 米，跑步 1.60 米。 |
| roll_combat_test.gd | 18 项通过。60 Hz 第 4 至 20 帧可躲箭，第 3 和 21 帧受伤。地刺、守门人横扫、连击次段、击退、无伤记录与纯伤害均符合预期。 |
| 原有回归 | 战士骨骼与装备 49 项，英雄与存档 156 项，战斗 37 项，界面 73 项，移动端显示与分辨率 36 项均通过。战斗路线、完整界面路线、世界地形行走与跳跃测试通过。 |
| Android | 0.3.2，versionCode 5，ARM64，Release 模板，本地测试签名。签名、16 KiB 对齐均通过。Android 15 ARM64 模拟器覆盖安装、继续旧档、摇杆连推和翻滚通过。SwiftShader 启动时报告着色器缓存需重编译，随后进入游戏。未验证 Mate60 Pro 真机手感与持续帧率。 |
| Windows | 验证 x86-64 PE、内嵌 PCK 内容摘要与资源引用，在本机 Godot 通过 --main-pack 无窗口启动检查。未在 Windows 上原生运行。 |

复测可在项目根目录执行

```sh
godot --headless --import
godot --headless --fixed-fps 60 -s tests/movement_test.gd
godot --headless --fixed-fps 60 -s tests/roll_combat_test.gd
godot --fixed-fps 60 --resolution 1280x720 -s tests/movement_test.gd
```

原野版另通过 24 条放射路线往返、4 个方向的隐藏区检查。

2026-12-19，Godot 4.8.stable.official.6b1d9928d，Apple M2。证据在同级目录 ../OpenFieldPreview/Checks，截图和视频在 ../OpenFieldPreview。以下统计只适用于原野副本。

| 检查 | 实测结果 | 复现入口 |
|---|---|---|
| 随机生成 | 种子 1～501 中跳过短试炼 101，500 张通过连通、必要设施、坡度和跳跃距离校验。重试和保底触发均为 0。平均每张约 402 个地块、717 条相邻连接，包含 Boss 共 49 名敌人 | tests/plan_open.gd |
| 地形与保底 | 501 张地图覆盖检查、注入失败后的固定保底图和种子复现通过。种子 1、14、354、101 实际走过 54 段地形，跳台往返 24 次单跳，失败 0 | tests/world_test.gd -- --walk |
| 地面独立采样 | 种子 1～100，按照地面实际形状和障碍净空每隔 2 米采样，避开战区内部、密室和跳台。603,148 个有效点全部可达，556,772 个点至少三个方向能直行 4 米。354 个设施接近点通过。这是离散采样，不代表逐点物理实走 | tests/open_walk.gd |
| 角色碰撞与存档 | 1、14、354 各自从出生点朝八个方向直行 16 米再返回，共 24 趟。通过坡道、台阶、木桥、商店、铁匠、当地生成的祭坛和奖励、存档与战区封锁。地形单测关闭敌人 AI，46,460 个物理帧，失败 0 | tests/open_walk.gd |
| 完整战斗路线 | 以上三个种子各开新局，使用真实战斗和模拟输入，零普通击杀直达 Boss，用初始铁剑打完三个阶段。获胜后离开再返回传送门结算，9,250 帧，失败 0。这是直奔首领路线，不代表完整探索耗时 | tests/open_walk.gd |
| 隐藏区 | 1、3、5、10 四个种子分别覆盖四种墙面朝向。跨地形抵达、墙前受阻、挥剑破墙、阅读、取宝、读档与返回均通过 | tests/open_secrets.gd |
| 回归 | 角色、道具、经济、持久化等 156 项，战斗 37 项，界面 73 项，带图形窗口的移动模式 36 项通过。试炼 101 输入路线通过 | tests/run_test.gd、combat_test.gd、interface_test.gd、mobile_test.gd、route_ui.gd |
| macOS 实画 | 独立启动器本机签名校验通过，已实际启动到前台。种子 354 由游戏键盘处理器驱动，连续穿行、转向、击杀泥团怪、登高并打开地图。视频为游戏固定步长录制，1280×720，约 17 秒。截图脚本的地貌全图为测试揭开，正常开局有战争迷雾 | tests/open_trip.gd、open_gallery.gd |
| Windows | Release x86-64，检查 PE 结构、内嵌包 95 项资源哈希和 44 条重映射，全部通过。用 macOS Godot 加载内嵌包运行 12 帧，无引擎报错。未在 Windows 原生系统运行 | tests/check_windows.py |
| Android | Release 模板，ARM64，调试证书，v2/v3 与 16 KB 对齐验证通过。新建 Android 15 API 35 模拟器，SwiftShader 完成安装、开局、触屏移动、小地图和全图、暂停、强停、重启和续玩。种子 262422960 读档前后均显示 15%、距 Boss 86 米，同一角色位置与宝箱标记。见「安卓地图.png」和「安卓读档地图.png」 | Checks/softcheck.log、reload.log |

## 复测过程和局限

- 首次无图形窗口运行移动端测试，有五项依赖显示和音频的检查未通过。改用带渲染的窗口并等待物理帧后，36 项全部通过。固定步长测试退出时音频尚未释放，在测试脚本中增加实际等待时间后，截图和移动模式复测不再出现资源泄漏提示。
- Android 模拟器使用宿主 GPU 时，等待约 35 秒仍显示 Godot 标志，未确认根因。切换同一虚拟设备为 SwiftShader 后通过上述功能测试。记录到着色器缓存不可用而重编译的警告，第一次恢复游戏曾等待约 11 秒。模拟器速度与固定步长录像均不能用来验证手机实际帧率。华为 Mate60 Pro 真机 60 FPS、Windows 实机、真人全探索 10～15 分钟仍需验证。
- 原版旧平衡脚本按逐个房间移动，不能直接评估自由探索版本。本次未用其结果作为新地图耗时依据。正式工程下 358 个文件在开发前后逐一比对 SHA-256，完全一致。macOS 两个应用数据目录分离。

## 金发战士接入 · 2026-12-19

Godot 4.8 上 tests/gold_warrior_test.gd 在无窗口及渲染窗口模式各通过 49 项。实测剑和斧的攻击窗口、握点跟随、朝向、跑跳、暂停、换装、变身、存读档与碰撞。生命周期、战斗、界面和通关脚本均复测通过。测试方法、前后对照、帧时间和平台限制见 ../GoldWarrior/测试报告.md。
