# 金发战士 · 水中动作 v001

在河流和山间湖泊中直接移动。想快速查看，可用 Godot 4.8 打开 `scenes/tests/environment/environment.tscn`，按 F6 运行。初始位置在桥边，按两次 R 到水中，Z 拉近，WASD 游动，松开踩水。独立场景不写冒险存档。要试水中攻击，进入正式原野后走进木桥旁的浅滩，按 J。

## 动作与接入

| Blender 动作 | 帧区间（30 帧/秒） | 用途 |
|---|---|---|
| Wade | 0–20 | 原有涉水动作，保留在资源库中，游戏不再调用 |
| Tread | 0–48 | 原地踩水，屈膝，双手向外拨水 |
| Swim | 0–28 | 俯身交替划臂、打腿，水中保持正常划水频率 |
| Emerge | 0–10 | 上岸时单次撑起，恢复持械 |

- 直接在项目内 `assets/warrior/Warrior_Axe_Idle.glb` 的骨架上制作。原地动作没有根位移。复用 22 根骨骼，包括 Weapon.R 和 Weapon.L。游戏只加载 `assets/warrior/Swim.res`，包含髋部位置及 19 条旋转轨道，沿用身体、材质、装备与武器挂点。无新增外部素材。
- 独立 GLB 预览移除战斧网格，身体 30,690 三角面、1 份材质、1 个蒙皮，验收包围盒约 1.13 × 1.80 × 0.76 米。朝向为 Blender −Y、导入后 +Z，沿用游戏已有的朝向修正。游戏内角色面数不变。
- `scripts/swim_motion.gd` 按脚下的局部静水位切换游姿。只要脚底低于水面就游泳，浅滩也会触发。桥面高于水位，保持行走。波浪只影响视觉起伏，波谷低于河床时以脚底高度为下限。读档按实际位置重新判定，忽略旧版 swim_deep 标记。MODEL_WATERLINE 调节身体相对水面的位置，值越大身体越低。
- `scripts/knight.gd` 在原有角色动作之后混合水中姿态。游泳时可以挥击。水中禁用跳跃、双击加速与翻滚，入水时清除奔跑手势并结束翻滚位移和闪避，游向低岸时通过胶囊体碰撞检查后自动上岸。桥面与岸上可二段跳。游泳时隐藏手持武器，保留装备。超深湖泊挥击时只抬高角色外观。胶囊、伤害、基础移速和地图不变。
- `scripts/environment/swim_wake.gd` 在左右手入水时交替生成水花。尾迹、水环和水滴共用一个 MultiMesh，最多 19 个小面片。可调 TRAIL_LIFE、HIT_LIFE。

## 重建与验证

在 OpenCitadel 工程目录运行。需要 Blender 5.3 和 Godot 4.8。先选一个空目录输出，烘焙会更新本工程的 Swim.res。运行游戏无需安装 Blender。

```sh
src="$PWD/source_art/warrior_swim"
out="$(mktemp -d)"
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$src/build.py" -- --source "$PWD/assets/warrior/Warrior_Axe_Idle.glb" --out "$out"
godot --headless --import
godot --headless -s "$src/bake_swim.gd" -- "$out/WarriorSwim.glb"
godot --audio-driver Dummy --fixed-fps 60 -s "$src/preview.gd" -- "$out"
godot --headless --fixed-fps 60 -s tests/swimming_test.gd
godot --audio-driver Dummy --fixed-fps 60 -s tests/swim_wake_test.gd
SWIM_SHOTS="$out" godot --audio-driver Dummy --fixed-fps 60 -s tests/swimming_test.gd -- --close
```

过河回归使用默认山地预设 4 和种子 354，最后在测试进程里切到预设 1 的深湖。测试存档使用独立目录。移除 --close 可保留游戏界面和默认镜头。
