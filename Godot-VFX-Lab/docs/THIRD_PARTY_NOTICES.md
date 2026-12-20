# 实验室来源与边界

|组件|来源与版本|保留内容、变更和许可|
|---|---|---|
|Maneki VFX|[francosae/maneki-vfx v0.2.0](https://github.com/francosae/maneki-vfx/releases/tag/v0.2.0) · 38e2a71403ebbf30bab5836360419b0c7c5a9a32|Copyright (c) 2026 Pluh Inc.。插件、Skill、Godot addon、目录、工具、示例与工具生成的 kit 纹理是 MIT，保留 [完整许可](../addons/maneki_vfx/LICENSE)。实验室通过公开 API 使用 addon，另写配置与动作层。仅修改 tools/preview.gd，使 Compatibility 下的官方预览器跳过不支持的 2D MSAA。运行库未改。未取官网演示人物、标识、截图或站点字体。见 [例外项](https://github.com/francosae/maneki-vfx/blob/v0.2.0/THIRD_PARTY.md) 及 [商标说明](https://github.com/francosae/maneki-vfx/blob/v0.2.0/TRADEMARKS.md)。|
|Godot Particles Skill|[shirulot/codex-skill](https://github.com/shirulot/codex-skill/tree/b69de221062b2d747a51b2acb7b324b428382d1f/godot-particles) · b69de221062b2d747a51b2acb7b324b428382d1f|该快照没有明确的再分发许可。仅在本地工作区私下阅读、修正与验证。实验室没有复制其示例代码或 Shader。发行和共享均排除 .agents/skills/godot-particles。见 [本地核验](PARTICLES.md)。|
|角色、武器、动作和怪物|项目资源副本，含 Kay Lousberg 的 KayKit 动画 1.1 和 Skeletons Free 1.1|动作与上游怪物包为 CC0，保留 assets/actors 内的许可。重定向动作和自有角色的使用限于项目已有权利。见 [资产映射](ACTORS.md)。|
|林地|项目山松副本，自编石庭与陈设，地面、风与云层代码改编自项目|Dylearn 和 riverfjs 上游代码为 MIT。原文均在 assets/stage/licenses/，提交号和修改范围见 [舞台说明](STAGE.md)。没有复制其外部图片或品牌。|
|Godot 4.8|[Godot Engine](https://godotengine.org/license/)|保留 Godot 及相关第三方声明。实验室执行器可用 Godot 自带的 Engine.get_license_text() 与 Engine.get_copyright_info() 查阅。正式分发时提供完整的引擎许可与适用组件声明。|
|制作工具|FFmpeg 8.1.2 / libx264、Python、Swift、AppKit 及本机字体|仅本机制作图版与视频，工程不附带这些二进制或系统字体。|

VFX 的几何、阶段与数值由本次实验室独立制作。01–10 与相应方案可在本机反复调整。商业发行前还须核实项目自有及历史导入美术的权利链，保留随包署名，确认拟发布平台要求。实验室调试构建不作为发行包。
