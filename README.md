# 城堡原野试玩 · DuskKeep

## 0.5.2 · 幽暗森林高树与新视角

双击桌面「城堡原野试玩」，进入幽暗森林即可看到新视角。继续游戏也生效。按住鼠标右键拖动可绕开前景，滚轮缩放，中键恢复默认构图。

[湖岸实拍](Docs/Screenshots/OpenCitadel-canopy-hud.jpg) · [木桥实拍](Docs/Screenshots/OpenCitadel-canopy-bridge.jpg) · [操作说明](outputs/OpenCitadel/README.md) · [验收记录](outputs/OpenCitadel/TEST_REPORT.md)

## 0.5.1 · 战士重击与瞬斩

双击桌面「城堡原野试玩」进入原野。J 蓄满 1.5 秒，朝敌人松手。学会瞬斩后，在剑落地时按对应技能键，余震结束就能穿敌直刺。还有一层充能时，可按住反方向再次施放。

[八帧实拍](Docs/Screenshots/OpenCitadel-strikes.jpg) · [电脑与触屏操作](outputs/OpenCitadel/README.md) · [Windows 和 Android 构建目录](outputs/OpenCitadelBuild/) · [测试报告](outputs/OpenCitadel/TEST_REPORT.md)

[OpenCitadel](outputs/OpenCitadel/project.godot) 是本项目唯一的开发、测试与打包工程。游戏采用 Godot 4.8 和 GDScript，幽暗森林已接入 15 种普通怪物、6 种精英和四阶段首领幽林鹿神·莫尔加斯。图鉴收录 56 招，含[原有 38 招](Docs/Monsters/第一层-幽暗森林-怪物技能设计.md)和[新增七种怪物的 18 招](Docs/Monsters/幽暗森林-新增七种怪物.md)。

[战士 15 招、拜师与狂刃风暴](outputs/OpenCitadel/README.md) · [旧版怪物图鉴存档](Docs/Monsters/README.md) · [开发进度](outputs/OpenCitadel/DEVELOPMENT_PROGRESS.md) · [测试记录](outputs/OpenCitadel/TEST_REPORT.md)

## 幽暗森林 · 当前工作区

[正式游戏水体实录 · 16.8 秒](Docs/Screenshots/WaterGame/water-in-game.mp4) · [木桥截图](Docs/Screenshots/WaterGame/river.png) · [画质、存档兼容与测试](outputs/OpenCitadel/systems/water/GAME_INTEGRATION.md)

从主菜单选择「继续游戏」即可保留原野旧局。按 Esc 查看「怪物图鉴」，按 M 找到红色鹿角标记。击败鹿神后，青色菱形指向传送门。近处有战利品时，E 优先拾取，再按 E 与传送门互动。

![第三阶段的鹿影沿银白蹄印折返](Docs/Screenshots/OpenCitadel-forest-return.png)

## 0.4.0 阶梯山地

![默认地形的山路、河谷和木桥](Docs/Screenshots/OpenCitadel-alpine.png)

新局默认采用综合自然地形。角色可步行上盘山路、跳上石阶或从高处落回谷底。旧局继续使用原地图，选择新的冒险会替换当前进度。想在保留进度的同时看全图，可运行[独立地形场景](outputs/OpenCitadel/scenes/tests/terrain_lab.tscn)。[四套预设、调参和快捷键](outputs/OpenCitadel/TERRAIN.md) · [本次文件清单](outputs/OpenCitadel/TERRAIN_FILES.md)

出生点旁可以过桥，也可以从浅水中走到对岸。陆地有草坡、河谷和分层岸坎。角色走到树木、柱子和高墙背后时，物体会自然遮住角色。按 M 查看沿途发现的河湖和木桥。[种子 354 全图预览](Docs/Screenshots/OpenCitadel-alpine-overview.png)在地形测试场景拍摄，正式游玩随探索揭开迷雾。

## 运行

这台 Mac 可直接双击桌面的「城堡原野试玩」。也可用 Godot 4.8 标准版导入 `outputs/OpenCitadel/project.godot`，首次资源导入完成后按 F5，或在仓库根目录运行以下命令。

```sh
godot --headless --path outputs/OpenCitadel --import
godot --path outputs/OpenCitadel
```

WASD 移动，连按两次同一方向键并按住可奔跑。J 攻击，K 跳跃（空中再按一次可二段跳），L 翻滚，U、I、O、P 施放战技，C 查看属性，满怒按空格施放狂刃风暴，E 直接拾取最近一件物品或互动，Tab 打开背包，Esc 暂停。Android 横屏使用摇杆和触屏按钮。

电脑端按住鼠标右键拖动，左右旋转视角，上下调整俯角。滚轮缩放，按中键复位。WASD 始终按当前画面方向移动。

## 背包

[幽暗森林掉落表与 11 件装备试穿](Docs/Monsters/幽暗森林/换装/README.md) · [新背包实拍](Docs/Monsters/幽暗森林/换装/inventory.png)

靠近掉落物按一次 E 即可收入背包。物品栏共 20 格，穿戴中的装备单独放置。拖到空格可换位，拖到角色或对应装备位可穿戴。右键快速使用物品。手机端点选物品后可点操作按钮，也可直接拖动。

| 角色和装备 | 同部位对比 |
| --- | --- |
| ![背包示例](Docs/Screenshots/OpenCitadel-bag.png) | ![装备对比](Docs/Screenshots/OpenCitadel-compare.png) |

截图使用独立测试存档展示不同物品。新局背包为空，初始武器在装备位。

## 开发

在 `outputs/OpenCitadel/` 中开发和测试。`scenes/`、`scripts/`、`data/` 和 `assets/` 分别保存场景、代码、玩法数据和运行资源。工程包含金发战士、装备、贴图、字体、音频和许可说明。

完成资源导入后，可在工程目录运行回归测试。

```sh
cd outputs/OpenCitadel
godot --headless --fixed-fps 60 -s tests/monster_rig_test.gd
godot --headless --fixed-fps 60 -s tests/pickup_test.gd
godot --headless --fixed-fps 60 -s tests/bag_slots_test.gd
godot --headless --fixed-fps 60 -s tests/bag_test.gd
godot --headless --fixed-fps 60 -s tests/interface_test.gd
godot --headless --fixed-fps 60 -s tests/movement_test.gd
godot --headless --fixed-fps 60 -s tests/mouse_camera_test.gd
godot --headless --fixed-fps 60 -s tests/routes.gd
```

## 项目资料

- [当前设计文档](Docs/GAME_DESIGN.md) · [地图与系统架构](outputs/OpenCitadel/ARCHITECTURE.md)
- [Launchers](Launchers/) 保存 macOS 启动器的源码、图标和配置。将 Godot 安装在 `/Applications/Godot.app` 后，从仓库根目录运行 `bash Launchers/build.sh`。默认输出到 `Launchers/build/`。移动工程后需要重新构建。
- macOS 原野存档位于 `~/Library/Application Support/Godot/app_userdata/暮堡换岗 · 原野试玩/citadel/`。保留应用标识和目录名可以继续使用现有进度。

## 本机开发目录

以下内容单独保存在开发机上，克隆仓库后可以直接运行原野工程。

- `Docs/Original/GAME_DESIGN.md` 保存调整前的设计稿。
- `Art/GoldWarrior/` 保存金发战士的 Blender 文件、建模脚本、贴图和导出模型。替换角色时，把确认好的运行资源放进原野工程的 `assets/warrior/`。
- `Art/References/` 和 `Art/MonsterGallery/` 保存参考图与怪物图鉴。美术工作区和 Blender 实验目录通过 `Art/` 下的链接指向 `outputs/` 中的原目录。
- `outputs/Alpine/` 存放 0.4.0 Windows x86-64、Android ARM64、源码、截图、录像和测试日志。
- `outputs/Ridges/OpenCitadel/` 存放 0.3.6 安装包和源码快照。实走录像和测试记录位于 `outputs/Ridges/`。
- `outputs/RiverField/OpenCitadel/` 存放 0.3.5 河谷原野的 Windows、Android 与源码包。同级的 `Evidence/` 和 `河谷实走.mp4` 保存测试记录和实走录像。
- `outputs/KayKit/OpenCitadel/` 存放已替换怪物的 Windows、Android 和源码包。`Art/monsters/kaykit_skeletons/v001/` 保留下载包、可编辑模型和原野实测录像。
- `outputs/Inventory/OpenCitadel/` 保留替换前的 0.3.4 版 Windows、Android 和源码包。
- `outputs/Random/` 存放 0.3.3 安装包、源码快照和测试证据。`outputs/Roll/`、`outputs/GoldWarrior/` 和 `outputs/OpenFieldPreview/` 保存较早的交付版本。
- `work/` 存放构建工具、测试签名、模拟器数据和历史快照。旧工程目录和桌面 `GoldWarrior` 为符号链接，通过旧路径编辑文件也会更改本项目中的内容。
