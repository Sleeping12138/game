# 金发战士 · 受击动作 v001

在 OpenCitadel 目录运行 `godot --fixed-fps 60 -s tests/hero_hurt_test.gd -- --close` 可用近景观看石台受击、起身反击、落水恢复和桥上倒下。去掉 `-- --close` 可看常规镜头与界面。测试使用独立的临时存档，自动触发伤害和输入，结束后还会检查空中和水中致死情形。

## 节奏与调节

| 动作 | Blender 帧，30 帧/秒 | 游戏中用途 |
|---|---|---|
| HitLight | 0–9 | 首击短促后仰，0.30 秒 |
| HitHeavy | 0–12 | 第二击扭身、闭眼，0.40 秒 |
| Stagger | 0–5 | 第三击失衡，前 0.16 秒 |
| Knockdown | 0–9 | 仰倒 0.30 秒，落地后保持末帧 0.80 秒 |
| StandUp | 0–15 | 左手撑地、收腿、起身，0.50 秒 |
| Death | 0–24 | 致死时倒下，停在末帧。击杀结果立即保存，1.07 秒后显示结算面板 |

- `data/hit_reaction.gd` 的 WINDOW 是判定最近三次战斗扣血的窗口（含 2 秒边界）。零伤害、闪避、安全区不计。前两击可移动和攻击。倒地阶段从失衡开始合计 1.76 秒，停止主动移动、翻滚、挥击及施法，保留击退、重力、已发射弹道、技能消耗与冷却。暂停、顿帧不推进计时，重新载入恢复进度。
- STUMBLE_END、FALL_END、RISE_START、DOWN 定义阶段分界。PROTECTION 为恢复操作后的额外战斗免伤时间，默认 1 秒。脚边或水面的浅蓝弧线显示剩余时间。倒地及保护期间免疫战斗伤害，坠落等纯伤害按原规则处理。命中记录放在已有 combat 字典内，无记录的原有存档仍可使用。
- `scripts/hurt_motion.gd` 的 _water 在游泳或踩水姿态上叠加侧倾和下沉。非致死时自动回浮，浅滩与深水共用，桥面使用陆地动作。`scripts/environment/hit_splash.gd` 在命中、沉入、浮出时复用一个 MultiMesh，最多 26 个面片。DEFEAT_END 控制结算前的显示时长。
- 复用原战士和挂点、碰撞胶囊与装备。新动作库 Hurt.res 仅含 6 段髋部位置与骨骼旋转轨道，以及烘焙时生成的闭眼附件（192 三角面、1 份材质，随 Head 显示）。无需导入第二套角色。受击动作叠加在移动、挥击之后，首两击保留步态和持剑侧攻击轨迹。
- 独立 GLB 的静止包围盒为 1.132 × 1.799 × 0.763 米，22 根骨骼含左右武器挂点，1 个蒙皮，1 份身体材质。正面沿 Blender −Y、Godot +Z，原点在脚间。身体沿用既有 30,690 三角面，高于粗模预算，预览去掉战斧。Godot 单独挂闭眼附件和当前装备。仰倒末帧平地抽检头部最低点约 4 毫米，手约 11–15 毫米，起身第 2–4 帧左手约 5–8 毫米。陡坡、台阶边缘没有逐肢地形适配。
- 使用项目已有 Kay Lousberg 的 KayKit Character Animations Free 1.1（CC0，见 `source_art/kaykit_character_animations/License.txt`）中 Hit_A、Hit_B、Death_A 的胸、头俯仰节奏。按金发战士比例重新设计四肢、失衡、仰倒、起身与水中动作。原始身体来自本工程 Warrior_Axe_Idle.glb。独立 GLB 导出时 Blender 提示共享纹理采样器，运行时材质沿用游戏原件。

## 重建

在 OpenCitadel 目录执行，使用 Blender 5.3.1、Godot 4.8。烘焙会更新当前工程的 `assets/warrior/Hurt.res`。Blender 仅用于制作。

```sh
src="$PWD/source_art/warrior_hurt"
out="$(mktemp -d)"
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$src/build.py" -- \
    --source "$PWD/assets/warrior/Warrior_Axe_Idle.glb" \
    --motion "$PWD/source_art/kaykit_character_animations/Rig_Medium/Rig_Medium_General.glb" --out "$out"
godot --headless -s "$src/bake_hurt.gd" -- "$out/WarriorHurt.glb"
godot --fixed-fps 60 -s "$src/preview.gd" -- "$out"
godot --headless --fixed-fps 60 -s tests/hit_reaction_test.gd
HURT_SHOTS="$out" godot --fixed-fps 60 -s tests/hero_hurt_test.gd -- --close
```
