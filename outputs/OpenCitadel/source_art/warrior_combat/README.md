# 战士地面四连击 · 方案 A

正式连招使用原骨架和 Original 反馈。第一剑斜斩直接读取 `Combat.res` 的 `DiagonalL`。第二剑反斩、第三剑短刺和第四剑重劈保存在 `assets/warrior/GroundCombo.res` 中。主动技能仍可单独使用基础库的挑飞等动作。

在 OpenCitadel 目录用现有基础库重建后三剑。脚本按动作归一化进度采样，每段含首尾共 121 个关键时刻。检查输出后只替换 `assets/warrior/GroundCombo.res`。四段时长与判定窗口由 `data/warrior_v3/attack_01.tres` 至 `attack_04.tres` 定义。

```sh
export ARM_DIR="$(mktemp -d)"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script "$PWD/source_art/warrior_combat/bake_ground.gd"
```

## 基础动画库 v009

正式运行资源包括 `assets/warrior/Combat.res`、`assets/audio/blade_air.wav`（挥刃）、`deflect.wav`（护盾格挡）和 `impact1.wav` 至 `impact4.wav`（四段命中）。本机可编辑的 Blender 动作、GLB、姿势采样和动画库副本在 DuskKeep 根目录的 `Art/animations/warrior_combat/v009/`。战士继续使用原装骨架，右手以 Hand.R 和 Weapon.R 挂接当前装备。模型约高 1.80 米，22 根骨骼、2 个材质，含铁剑约 30,766 个三角面。引擎只更换动画库，角色网格沿用正式版。

在 OpenCitadel 下用独立目录重建。脚本使用现有 [KayKit 动作源](../kaykit_character_animations/README.md)、正式战士模型、初始铁剑几何采样及项目的 hit.wav。需要本机 Art 目录中的原始 KayKit 文件。输出目录独立于运行资源，方便与当前版本对照。

```sh
export ARM_DIR="$(mktemp -d)"
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python "$PWD/source_art/warrior_combat/build.py"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script "$PWD/source_art/warrior_combat/bake.gd"
python3 source_art/warrior_combat/make_impacts.py
```

声音脚本用现有 hit.wav 和本地合成生成六个单声道 WAV。重建后从 ARM_DIR 复制到 assets/audio，并保留原有导入配置。

基础库的 11 个动作中，DiagonalL 与 DiagonalR 使用加大摆幅的单手斜劈，Thrust 衔接第二剑，Launcher 将剑柄带到脑后。正式图形回归使用 `--fixed-fps 60 --audio-driver Dummy --script res://tests/warrior_impacts_test.gd`，覆盖武器轨迹、是否击中、四段独立音色、群怪去重、震动开关和回弹结束。
