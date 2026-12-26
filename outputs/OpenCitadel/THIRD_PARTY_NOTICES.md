# 原野环境的第三方声明

本次接入使用四个固定 Git 提交中的 MIT 代码、参数与建模方法。上游文件名均相对于对应仓库。游戏内的草叶、山松、木排模型与程序纹理由本项目生成。版权与许可原文放在 [third_party/licenses](third_party/licenses/) 中，两个导出预设都包含该目录的许可与署名文本。分发时保留这些文件中的版权、授权及免责条款。[随包英文署名](third_party/licenses/environment-credits.txt) 同时列明改动和排除范围。

## Dylearn 的动态草地

- 作者为 Dylearn，Copyright (c) 2026 Dylearn。[固定来源及提交 7486b9b99834d95c4287cc917971b3d74ba37d8c](https://github.com/DylearnDev/Dylearn-3D-Pixel-Art-Grass-Demo/tree/7486b9b99834d95c4287cc917971b3d74ba37d8c)，2026-01-14。[上游原始许可](third_party/licenses/Dylearn.txt) 的第 1 节适用于软件代码。
- 从 `Shaders/Grass.gdshader` 和 `Shaders/clouds.gdshaderinc` 改编双向风动、错帧、近身弯曲、调试视图和云影。改用本地生成的实心草簇、单个英雄足点与短尾迹、同一地块时钟及世界坐标噪声，移除全局角色列表和外部贴图。
- 上游美术单独标注 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 与独立素材分发限制。原署名为 “Grass assets by Dylearn”。该项是来源记录，未引入任何上游美术或截图。Waterfowl 标志、品牌和商标明确排除。未复制示例的描边、地面及通用卡通光照代码。

## riverfjs 的树木与制作流程

- 作者为 riverfjs，Copyright (c) 2026 riverfjs。[固定来源及提交 2f5241611d8ac9c47ea049581821300dcd576c54](https://github.com/riverfjs/stylized-tree/tree/2f5241611d8ac9c47ea049581821300dcd576c54)，2026-10-25。[MIT 原文与例外](third_party/licenses/stylized-tree.txt) 和 [Dylearn 的派生代码声明](third_party/licenses/tree-Dylearn.txt) 同时保留。
- 将 `blender/tree_kit.py` 和 `blender/plant_kit.py` 的冠层、法线处理以及 [SKILL.md](https://github.com/riverfjs/stylized-tree/blob/2f5241611d8ac9c47ea049581821300dcd576c54/SKILL.md) 的制作与验收步骤提炼到 [项目 Skill](../../.agents/skills/stylized-dungeon-trees/SKILL.md)，生成近远两种山松。改编 `godot/plant.gd` 的按面积撒叶方法和 `leaf_cards.gdshader` 的根部摇摆。针叶改用不透明三角形，三档光照由两个阈值独立计算。
- [上游致谢](https://github.com/riverfjs/stylized-tree/blob/2f5241611d8ac9c47ea049581821300dcd576c54/CREDITS.md) 追溯到 Dylearn 和 [atzuk4451 的 Flexible Toon Shader](https://godotshaders.com/shader/flexible-toon-shader-godot-4/)。未复制后者的光照函数。未引入 Modular Tree 插件、示例模型、原始照片、拼图或贴图。
- [参考照片清单](https://github.com/riverfjs/stylized-tree/blob/2f5241611d8ac9c47ea049581821300dcd576c54/photos/README.md) 涉及 CC0、公有领域、CC BY 和 CC BY-SA。包含 University of Texas at Austin 的 TEX LL00038242 标本衍生图 `output/canary_palm/accent.png` 在内，全部排除。该图的上游标注为 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。

## MadManBroz 的像素水体

- Water by MadManBroz，Copyright (c) 2026 MadManBroz (https://madmanbroz.com)。[固定来源及提交 91b0d837064668bcf92aeef60eb42fb257dea6c4](https://github.com/madmanbros/godot-pixel-beach-water/tree/91b0d837064668bcf92aeef60eb42fb257dea6c4) · [MIT 许可原文](third_party/licenses/pixel-beach-water.txt) · [逐文件移植记录](systems/water/third_party/SOURCE.md)。
- v7 原野使用改编后的局部 GPU 通量计算、泡沫平流、像素波面与正交反射。保留原野河床、河流流向、独立水位及角色控制。没有移植沙床变形、倒水、示例角色或场景。

## Taillight Games 的水面

- 发布方为 Taillight Games，Copyright (c) 2024 BlueHouseSkip。[固定来源及提交 e7caa575f448895215191198712d6e2cf7b992a7](https://github.com/taillight-games/godot-4-pixelated-water-shader/tree/e7caa575f448895215191198712d6e2cf7b992a7)，2026-04-02。[MIT 原文](third_party/licenses/taillight-water.txt)。
- 改编 `shaders/64-water-intense.gdshader`、`scripts/water-manager.gd` 与两层噪声参数。采用本地共享纹理、同步的卷绕相位、网格内插值和游戏时钟。岸线由地图的湿格邻接信息重建。浮力按浸没、重力、阻尼与转矩计算。未复制论坛、Reddit、GodotShaders 及问题讨论中的外部代码片段。
- [Cast Away Beach Diorama](https://skfb.ly/opDrN) 由 Neil B 制作，上游 [README](https://github.com/taillight-games/godot-4-pixelated-water-shader/blob/e7caa575f448895215191198712d6e2cf7b992a7/README.md) 标注 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。仅为上游演示署名，未引入海滩、演示图标或示例场景。

## 商业发行边界

[MIT](https://opensource.org/license/mit) 允许将上述代码修改并用于商业游戏，分发副本或实质部分时须保留对应声明。当前四个组件未使用上游 CC BY、CC BY-SA 美术，也未分发来源不清的第三方片段。如以后加入这类素材，按具体作品另行核对许可、作者、来源、修改标识与可能的相同方式共享要求。

本清单仅覆盖本次环境集成。既有 [引擎](assets/ENGINE_NOTICE.txt)、[字体](assets/font/OFL.txt) 和 [角色动画](source_art/kaykit_character_animations/README.md) 另有来源记录。全游戏的商业发行仍需按实际交付内容和目标商店要求复核。

## 战士技能特效

- [Effekseer for Godot4 1.80.5.1](addons/effekseer/LICENSE) 与 [Maneki VFX 0.2.0](addons/maneki_vfx/LICENSE) 随工程提供对应的 MIT 声明。命中反馈沿用 [Sparkle Lite](third_party/licenses/sparkle-lite.txt)。
- [SteelTrail](assets/warrior_fx/controllers/SteelTrail.gd) 根据武器姿态采样，改编自 gennai 的 EDGEFLUX Lite。对应许可见 [FreeVFX](assets/warrior_fx/licenses/FreeVFX.txt)。
- 实验室移入的特效素材附带 [Kenney Particle Pack](assets/warrior_fx/licenses/Kenney.txt)、[RPicster](assets/warrior_fx/licenses/RPicster.txt)、[REEBOO Labs](assets/warrior_fx/licenses/REEBOO.txt) 与 [Spellbook](assets/warrior_fx/licenses/Spellbook.txt) 声明。两个导出预设均保留这些文本。
