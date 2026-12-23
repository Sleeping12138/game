# 战士蓄力与瞬斩 · Blender v001

[动作工程](../../../../Art/animations/warrior_strike/v001/Lab.blend)与 [GLB](../../../../Art/animations/warrior_strike/v001/Lab.glb) 使用原战士的 22 根骨骼。Blender 动作编辑器中选 Charge、ChargeLoop、Heavy 或 Spear 查看 0～60 帧。右手握点为 Weapon.R，剑尖沿其局部 +Y。蓄力时右手收至肩外，满蓄剑光总长约 4.51 米。重击主摆约 195°，约在第 23 帧砸下。瞬斩转肩出剑，副手向后平衡。实体剑仍由游戏装备决定。地面位移、剑光、判定与伤害均由 Godot 驱动。

## 复核与重建

源码包保留了原始战士、默认剑的顶点数据、所需的 KayKit 动作和许可证。进入 outputs/OpenCitadel 后执行下列命令。需要 Blender 5.3、Godot 4.8。用临时目录接收输出，保护已确认的正式资源。

```sh
export GAME_ROOT="$PWD"
export ARM_DIR="$(mktemp -d)"
B=/Applications/Blender.app/Contents/MacOS/Blender
G=/Applications/Godot.app/Contents/MacOS/Godot
S="$GAME_ROOT/source_art/warrior_strike"
"$G" --headless --import
"$B" --background --factory-startup --python-exit-code 1 --python "$S/build.py"
"$G" --headless --script "$S/bake.gd"
"$G" --headless --script "$S/check_library.gd"
"$G" --headless --script "$S/check_motion.gd"
"$B" --background "$ARM_DIR/Lab.blend" --python-exit-code 1 --python "$S/inspect_blend.py" --python "$S/intersections.py"
```

build.py 调用 strike.py 并读取 sword.json。bake.gd 读取 pose.json，生成 Combat.res。重建时 Godot 的内部资源标识可能不同，应核对每段动作的轨道、关键帧时间和值。正式版直接使用确认过的原始 Combat.res。几何检测只检查默认剑与人物身体，排除持剑手掌和前臂。脚本 make_strikes.py 可在装有 NumPy 的 Python 下重新合成 forge、cleave、quake、pierce 四个 WAV，会覆盖项目内同名音效。
