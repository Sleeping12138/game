# 幽暗森林特效实验室 · 第一期交付

[总览](../previews/VFX_Overview.png) · [离线逐项播放](../previews/index.html) · [合集 40.43 秒](../previews/VFX_Reel.mp4) · [界面实拍](../previews/Lab.png) · [Android 调试包](../build/VFX-Lab-arm64-debug.apk)

十项均为独立设计的视觉候选，复用现有模型与动作的副本。阶段一止于独立预览。正式游戏未安装插件、未注册 Autoload、未变更地图、战斗、输入、渲染或角色引用。

## 环境与安装

|项目|核验|
|---|---|
|主机|macOS 26.5.2，Apple M2，arm64，10 核 GPU。未连接可用 Android 设备|
|Godot|/Applications/Godot.app/Contents/MacOS/Godot，实际输出 4.8.stable.official.6b1d9928d，标准版。工作区两份同版，未发现 C# 或独立锁版本文件|
|正式游戏|outputs/OpenCitadel，4.8，1280×720，桌面与移动端均配置 gl_compatibility。配置副本实测 opengl3，OpenGL 4.1 Metal。原工程未开启 Glow。现有玩法的战斗特效包括 ImmediateMesh 与 CPU 火星|
|实验室|独立主场景 [VFXPreview.tscn](../scenes/VFXPreview.tscn)，单独环境、Autoload、编辑器插件与导出预设。桌面默认 Compatibility，另实测 Metal 4.0 Mobile 和 Forward+。核心提示不依赖 Glow|
|Codex|0.178.0。CLI 官方市场安装 maneki-vfx@maneki-vfx，版本 0.2.0，位于 ~/.codex/plugins/cache/maneki-vfx/maneki-vfx/0.2.0|
|Maneki Skill|插件内 skills/maneki-vfx。启用名 maneki-vfx:maneki-vfx。新进程自动发现成功，本次直接读取并执行了安装、检查、验证、绘制、画廊与影片脚本|
|Maneki Addon|实验室 addons/maneki_vfx，固定 0.2.0。63 个上游示例与 48 份自编配置验证通过。单项预览器加一处 2D MSAA 兼容判断。上游要求 Godot 4.7+|
|Godot Particles|../.agents/skills/godot-particles，提交 b69de221。新进程发现成功，参考示例已做本机兼容修正，实际运行 02、07、09。未发现上游许可，示例和修订均留本地，不并入实验室或包体|

两个 Skill 均通过新 CLI 的 [skills/list](evidence/discovery.txt) 验证。当前会话按文件和脚本调用，没有验证热加载自动调度。新会话可发现，无需重装。

## 选择与未来挂点

下表是使用建议，尚未连接事件。全部通过三种桌面渲染器逐项实拍。A/B/C 用于造型，低中高是另一组独立选项。候选 B 在中档下出图。10 使用金色。点击名称播放视频，或查看静帧和分解图。

|特效与预览|工具与原创部分|建议对象、时机和限制|
|---|---|---|
|01 [战斧挥砍](../previews/01_Axe_Slash.mp4) · [图](../previews/01_Axe_Slash.png) · [分解](../previews/01_Axe_Slash_strip.png)|Maneki 亮点、火星与 ImmediateMesh 斧轨|优先 B。持斧战士 Weapon.R 和 SwordSocket，按 _swing 有效窗重定时。外弧超出物理斧刃|
|02 [战士重击](../previews/02_Heavy_Ground_Slam.mp4) · [图](../previews/02_Heavy_Ground_Slam.png) · [分解](../previews/02_Heavy_Ground_Slam_strip.png)|Maneki 扩环、原生 CPU 碎石、GPU 烟尘与动态裂纹|B，群战 A。未来重击落地帧，取真实地表点与法线。预览动作是程序化制作，尚无对应正式技能|
|03 [攻击命中](../previews/03_Hit_Impact.mp4) · [图](../previews/03_Hit_Impact.png) · [分解](../previews/03_Hit_Impact_strip.png)|Maneki 定向短火星与白芯|普通有效伤害后，使用 _hit 的方向和敌人胸前命中点。极亮背景较淡|
|04 [暴击命中](../previews/04_Critical_Hit.mp4) · [图](../previews/04_Critical_Hit.png) · [分解](../previews/04_Critical_Hit_strip.png)|Maneki 放射、斜环、碎光|_damage_enemy 确认 crit 后播放一次，跳过普通命中层。首次使用应预热|
|05 [狂暴气焰](../previews/05_Berserk_Aura.mp4) · [图](../previews/05_Berserk_Aura.png) · [分解](../previews/05_Berserk_Aura_strip.png)|Maneki 升焰、原生三维火舌与刃缘 Shader|战士 activate 成功后挂在角色根与持斧骨，由 d.ult 控制。尚未验证游泳、翻滚和受击取消|
|06 [腐化消散](../previews/06_Monster_Dissolve.mp4) · [图](../previews/06_Monster_Dissolve.png) · [分解](../previews/06_Monster_Dissolve_strip.png)|Maneki 紫雾与碎片，模型空间溶解 Shader|常规 B，群怪 A，精英可选 C。_die 在回收前只复制视觉姿态，剑盾一起溶解，不能推迟掉落|
|07 [毒菇孢子](../previews/07_Poison_Spore.mp4) · [图](../previews/07_Poison_Spore.png) · [分解](../previews/07_Poison_Spore_strip.png)|完全原生 GPUParticles3D、自定义粒子与边界 Shader|未来毒菇技能预警、释放与关闭。借用现有火药蘑菇副本，不建议给其自爆直接附加毒区|
|08 [荆棘破土](../previews/08_Corrupted_Roots.mp4) · [图](../previews/08_Corrupted_Roots.png) · [分解](../previews/08_Corrupted_Roots_strip.png)|Maneki 紫色预警、泥土与毒雾，程序化三维根刺|未来树人 Boss 的 wind 阶段。当前 0.8 s 只演示视觉。现有王城守门人前摇与此不同|
|09 [幽林微光](../previews/09_Dark_Forest_Atmosphere.mp4) · [图](../previews/09_Dark_Forest_Atmosphere.png) · [分解](../previews/09_Dark_Forest_Atmosphere_strip.png)|完全原生 GPU 萤火、悬尘、折面叶片和雾|world.gd 可见区按块启停，跟随环境画质。明亮地面微尘很淡|
|10 [稀有掉落](../previews/10_Rare_Loot_Drop.mp4) · [图](../previews/10_Rare_Loot_Drop.png) · [分解](../previews/10_Rare_Loot_Drop_strip.png)|Maneki 柱、环绕星点与地印|drop() 和 props.gd 的 loot 实体，按真实品质着色，拾取或离开时关闭。展示物暂为斧头|

- 01 [三方案图](../previews/01_ABC.png) 与 [同步视频](../previews/01_ABC.mp4) 对照短弧、暖白月刃和外侧余刃。
- 02 [三方案图](../previews/02_ABC.png) 与 [同步视频](../previews/02_ABC.mp4) 对照单环、双环分枝和延迟冲击。
- 06 [三方案图](../previews/06_ABC.png) 与 [同步视频](../previews/06_ABC.mp4) 对照自下剥离、斜向腐化和胸口二段迸裂。

## 报告与复现

- [操作、安装、调参和导出](VFX_WORKFLOW.md) · [角色和动作依据](ACTORS.md) · [场景副本](STAGE.md) · [粒子示例修正](PARTICLES.md)
- [检查与返修](REVIEW.md) · [两轮实测和风险](PERFORMANCE.md) · [Android 验证](ANDROID.md) · [来源与许可](THIRD_PARTY_NOTICES.md)
- [规则草案](AGENTS_VFX_RULES.md) · [完整文件清单](FILES.md) · [正式工程保护核对](evidence/game-integrity.txt)

实测范围限于这台 Mac。未测 Mate60 Pro、Windows、iOS，未测试受击中断等正式游戏联动。仅当用户明确选择并批准具体效果后再进行第二阶段。
