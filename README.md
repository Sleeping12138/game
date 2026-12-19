# 暮堡换岗 · DuskKeep

Godot 4.8 与 GDScript 开发的单机 3D 地牢冒险原型。0.3.3 版包含随机生成的第一层地图、角色成长、装备、技能和守门人战斗。两个版本各自保存进度与键位。

| 版本 | 工程入口 | 操作与构建 | 测试报告 |
| --- | --- | --- | --- |
| 城堡原野试玩 · 连续地图 | [OpenCitadel](outputs/OpenCitadel/project.godot) | [说明](outputs/OpenCitadel/README.md) | [测试](outputs/OpenCitadel/TEST_REPORT.md) |
| 暮堡换岗 · 地牢 | [Citadel](outputs/Citadel/project.godot) | [说明](outputs/Citadel/README.md) | [测试](outputs/Citadel/TEST_REPORT.md) |

| 城堡原野 | 废弃地下城堡 |
| --- | --- |
| ![原野](Docs/Screenshots/OpenCitadel-entry.png) | ![地牢](Docs/Screenshots/Citadel-entry.png) |

## 运行

用 Godot 4.8 标准版导入所选工程的 `project.godot`，首次资源导入完成后按 F5。也可在仓库根目录执行以下命令。要运行地牢版，将路径改为 `outputs/Citadel`。

```sh
godot --headless --path outputs/OpenCitadel --import
godot --path outputs/OpenCitadel
```

WASD 移动，连按两次同一方向键并按住可奔跑。J 攻击，K 跳跃，L 翻滚，空格施放大招，E 互动，Esc 暂停。Android 横屏使用摇杆和触屏按钮。

## 开发

两个工程内的 `scenes/`、`scripts/`、`data/` 和 `assets/` 分别保存场景、代码、玩法数据和运行资源。改动其中一个工程不会自动同步到另一个。新冒险仅提供随机开局。各工程已包含金发战士模型、贴图、字体、音频和许可说明。

在所选工程目录完成导入后可运行回归测试。

```sh
godot --headless --fixed-fps 60 -s tests/interface_test.gd
godot --headless --fixed-fps 60 -s tests/movement_test.gd
godot --headless --fixed-fps 60 -s tests/routes.gd
```

## 项目资料

- [当前设计文档](outputs/Citadel/GAME_DESIGN.md) · [原野版架构](outputs/OpenCitadel/ARCHITECTURE.md) · [地牢版架构](outputs/Citadel/ARCHITECTURE.md)
- [Launchers](Launchers/) 保存两个 macOS 启动器的源码、图标和配置。将 Godot 安装在 `/Applications/Godot.app`，在仓库根目录运行 `bash Launchers/build.sh`。默认输出到 `Launchers/build/`，移动工程后需要在新位置重新构建。
- macOS 存档位于 `~/Library/Application Support/Godot/app_userdata/` 下的 `暮堡换岗/citadel/` 和 `暮堡换岗 · 原野试玩/citadel/`。备份游戏进度时单独保留这两个文件夹。

## 本机开发目录

以下内容单独保存在开发机上，克隆仓库后可以直接运行两个游戏工程。

- `Docs/Original/GAME_DESIGN.md` 保存调整前的设计稿。
- `Art/GoldWarrior/` 保存金发战士的 Blender 文件、建模脚本、贴图和导出模型。替换角色时，把确认好的运行资源放进对应工程的 `assets/warrior/`。
- `Art/References/` 和 `Art/MonsterGallery/` 保存参考图与怪物图鉴。美术工作区和 Blender 实验目录通过 `Art/` 下的链接指向 `outputs/` 中的原目录。
- `outputs/Random/` 存放 0.3.3 安装包、源码快照和测试证据。`outputs/Roll/`、`outputs/GoldWarrior/` 和 `outputs/OpenFieldPreview/` 保存较早的交付版本。
- `work/` 存放构建工具、测试签名、模拟器数据和历史快照。旧工程目录和桌面 `GoldWarrior` 为符号链接，通过旧路径编辑文件也会更改本项目中的内容。
