# 战士四连击 v009

正式运行资源为 `assets/warrior/Combat.res` 和 `assets/audio/impact1.wav` 至 `impact4.wav`。本机可编辑的 Blender 动作、GLB、姿势采样和动画库副本在 DuskKeep 根目录的 `Art/animations/warrior_combat/v009/`。战士继续使用原装骨架，右手以 Hand.R 和 Weapon.R 挂接当前装备。模型约高 1.80 米，22 根骨骼、2 个材质，含铁剑约 30,766 个三角面。引擎只更换动画库，角色网格沿用正式版。

在 OpenCitadel 下用独立目录重建。脚本使用现有 [KayKit 动作源](../kaykit_character_animations/README.md)、正式战士模型、初始铁剑几何采样及项目的 hit.wav。需要本机 Art 目录中的原始 KayKit 文件。输出目录独立于运行资源，方便与当前版本对照。

```sh
export ARM_DIR="$(mktemp -d)"
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python "$PWD/source_art/warrior_combat/build.py"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script "$PWD/source_art/warrior_combat/bake.gd"
python3 source_art/warrior_combat/make_impacts.py
```

11 个动作中，DiagonalL 与 DiagonalR 使用加大摆幅的单手斜劈，Thrust 衔接第二剑，Launcher 将剑柄带到脑后。正式图形回归使用 `--fixed-fps 60 --audio-driver Dummy --script res://tests/warrior_impacts_test.gd`，覆盖武器轨迹、是否击中、四段独立音色、群怪去重、震动开关和回弹结束。
