# 城堡原野试玩 · DuskKeep

[OpenCitadel](outputs/OpenCitadel/project.godot) 是本项目唯一的开发、测试与打包工程。游戏采用 Godot 4.8 和 GDScript，在连续随机原野上探索、成长、收集装备并挑战守门人。

[操作与打包](outputs/OpenCitadel/README.md) · [原野怪物图鉴与实拍](Docs/Monsters/README.md) · [开发进度](outputs/OpenCitadel/DEVELOPMENT_PROGRESS.md) · [测试记录](outputs/OpenCitadel/TEST_REPORT.md)

![城堡原野](Docs/Screenshots/OpenCitadel-entry.png)

## 运行

这台 Mac 可直接双击桌面的「城堡原野试玩」。也可用 Godot 4.8 标准版导入 `outputs/OpenCitadel/project.godot`，首次资源导入完成后按 F5，或在仓库根目录运行以下命令。

```sh
godot --headless --path outputs/OpenCitadel --import
godot --path outputs/OpenCitadel
```

WASD 移动，连按两次同一方向键并按住可奔跑。J 攻击，K 跳跃，L 翻滚，空格施放大招，E 直接拾取最近一件物品或互动，Tab 打开背包，Esc 暂停。Android 横屏使用摇杆和触屏按钮。

## 背包

靠近掉落物按一次 E 即可收入背包。物品栏共 20 格，穿戴中的装备单独放置。拖到空格可换位，拖到角色或对应装备位可穿戴。右键快速使用物品。手机端点选物品后可点操作按钮，也可直接拖动。

| 角色和装备 | 同部位对比 |
| --- | --- |
| ![背包示例](Docs/Screenshots/OpenCitadel-bag.png) | ![装备对比](Docs/Screenshots/OpenCitadel-compare.png) |

截图使用独立测试存档展示不同物品。新局背包为空，初始武器在装备位。

## 开发

在 `outputs/OpenCitadel/` 中开发和测试。`scenes/`、`scripts/`、`data/` 和 `assets/` 分别保存场景、代码、玩法数据和运行资源。工程包含金发战士、八种 KayKit 怪物及装备、贴图、字体、音频和许可说明。

完成资源导入后，可在工程目录运行回归测试。

```sh
cd outputs/OpenCitadel
godot --headless --fixed-fps 60 -s tests/monster_rig_test.gd
godot --headless --fixed-fps 60 -s tests/pickup_test.gd
godot --headless --fixed-fps 60 -s tests/bag_slots_test.gd
godot --headless --fixed-fps 60 -s tests/bag_test.gd
godot --headless --fixed-fps 60 -s tests/interface_test.gd
godot --headless --fixed-fps 60 -s tests/movement_test.gd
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
- `outputs/KayKit/OpenCitadel/` 存放已替换怪物的 Windows、Android 和源码包。`Art/monsters/kaykit_skeletons/v001/` 保留下载包、可编辑模型和原野实测录像。
- `outputs/Inventory/OpenCitadel/` 保留替换前的 0.3.4 版 Windows、Android 和源码包。
- `outputs/Random/` 存放 0.3.3 安装包、源码快照和测试证据。`outputs/Roll/`、`outputs/GoldWarrior/` 和 `outputs/OpenFieldPreview/` 保存较早的交付版本。
- `work/` 存放构建工具、测试签名、模拟器数据和历史快照。旧工程目录和桌面 `GoldWarrior` 为符号链接，通过旧路径编辑文件也会更改本项目中的内容。
