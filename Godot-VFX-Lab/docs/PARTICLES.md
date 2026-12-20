# Godot 原生粒子制作记录

## 工具边界与核验

[shirulot / codex-skill · godot-particles](https://github.com/shirulot/codex-skill/tree/b69de221062b2d747a51b2acb7b324b428382d1f/godot-particles) 固定在 `b69de221062b2d747a51b2acb7b324b428382d1f`。该版本未发现覆盖此目录的许可证，仓库元数据也未标明授权。仅保留在本机工作区的 `.agents/skills/godot-particles/`，用该目录内的 `.gitignore` 排除跟踪。不要将上游文件、示例或本地修订打入发行包、提交仓库或转交给他人。若计划复制上游代码进入商业项目，先取得作者明确授权。实验室的脚本和着色器均独立编写，无此 Skill 也可直接运行。

只拉取所需目录。下列命令用于空白工作区，不能覆盖现有安装。运行后得到上游原始示例，需按下一节核查及修正。

```bash
python3 -B "${CODEX_HOME:-$HOME/.codex}/skills/.system/skill-installer/scripts/install-skill-from-github.py" \
  --repo shirulot/codex-skill --ref b69de221062b2d747a51b2acb7b324b428382d1f \
  --path godot-particles --dest "$PWD/.agents/skills" --method git
```

本机已对比原始文件，解析 YAML 的 name 和 description 并检查本地相对链接。通过手工读取 SKILL.md 和参考脚本执行发射器、粒子材质、对象复用与预算控制流程。新启动的 Codex CLI 通过 skills/list 确认该 Skill 已在项目范围启用，见[发现记录](evidence/discovery.txt)。当前会话通过直接读取本地 Skill 执行，若旧会话的可用列表没有更新，请重启 Codex 后选择 `$godot-particles`。Skill 没有必须同时安装的其他 Skill、外部纹理或运行库。

## 本机兼容修订

Godot 4.8 原始样例检查发现枚举不存在、错误注释、无效着色器内置量、缺失资源路径。本机修改如下。

- `custom_particle_logic.gdshader` 与 `dynamic_userdata_modulation.gd` 改用合法注释、独立材质、显式 wind_speed 参数及基于索引的初相。保留只读的 USERDATA 输入。
- `sub_emitter_impact.gdshader` 修正注释和不存在的反射速度，使用碰撞法线计算反射。碰撞、吸引器及子发射器示例需要额外场景配置，Compatibility 不依赖这些功能。
- `massive_swarm_multimesh.gd` 使用 MultiMesh.INTERP_QUALITY_FAST。`particle_lod_manager.gd` 仅在 Forward+ 启用范围渐隐。
- `particle_burst_emitter.gd` 用 restart 和 finished 管理单次播放。`vfx_shader_manager.gd` 改为相对路径加载同目录着色器，去掉包内缺少的资源依赖。
- SKILL.md 修正子发射模式所属材质、启动与回收、渐变、可选引用和需手工赋值的资源，修正 start 阶段的位置重启条件与类型标注。

核验环境为 macOS Apple M2，Godot 4.8.stable.official.6b1d9928d。隔离测试工程中，10 个 GDScript、2 个着色器及 SKILL.md 的 14 段 GDScript、1 段着色器经必要上下文包装后在 Compatibility、Mobile、Forward+ 下均加载或编译通过。着色器挂在 GPUParticles3D 上运行。随后用临时场景分别挂载脚本、补上必要节点与材质，三个后端均完成两次独立爆发、单次节点自动释放及 20 个实例的对象池借出与归还。Mobile 和 Forward+ 另检查了吸引器、碰撞高度场及子发射器的参数配置，Compatibility 跳过这几项。没有验证子粒子实际撞击的画面或每个示例的完整游戏行为。另用原生特效测试场景实测 02、07、09 的多帧画面。Mac 上的 Mobile 渲染器不能代表 Android 真机性能。

核查参考 [粒子着色器](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/particle_shader.html)、[GPUParticles3D](https://docs.godotengine.org/en/stable/classes/class_gpuparticles3d.html)、[ParticleProcessMaterial](https://docs.godotengine.org/en/stable/classes/class_particleprocessmaterial.html)、[MultiMesh](https://docs.godotengine.org/en/stable/classes/class_multimesh.html)、[GeometryInstance3D](https://docs.godotengine.org/en/stable/classes/class_geometryinstance3d.html)。

## 实验室原生效果

`scripts/native_fx.gd` 在入树后调用一次 `setup(id, quality, variant, tint)`，重播调用 `restart()`，每帧调用 `sample(t, dt, envelope)`。quality 和 variant 分别以 0、1、2 表示低中高和 A、B、C。t 为效果局部秒数，02 以落地为零点。envelope 控制显隐，循环层可持续传入递增时间。调速与暂停由预览场景统一控制引擎时间。三个效果使用独立色板，tint 是共用接口的保留入参。

|效果|低 / 中 / 高粒子上限|调节入口|
|---|---|---|
|02 落地碎石和尘幕|B 的 CPU 颗粒 14 / 24 / 34，GPU 扬尘 10 / 14 / 20|_ballistics 控制发射角、重力、石块数、速度、材质和淡出。A 使用 B 一半的石块，C 使用 B 的 1.5 倍。Maneki 产生主冲击波。|
|07 毒蘑菇孢子|51 / 93 / 144|setup 中调整菌尘与绿色烟团数量、颜色。危险边界由 SPORE_RADIUS 和 native_boundary.gdshader 表达，默认 2.05 米，不能随画质缩小。|
|09 幽暗森林环境|61 / 103 / 152|setup 中调整青绿萤火、浮尘、落叶、近地雾四层预算。_leaf 定义折面叶片。|

`shaders/native_motion.gdshader` 控制分层运动和寿命，`native_mote.gdshader` 控制光点、薄雾和叶面形状。07、09 没有 Maneki 运行依赖。三类原生层均关闭投影，不采样屏幕或深度，不需要动态光、物理碰撞及子发射器。低端设备先缩小烟团覆盖面积，再减少装饰粒子，保留危险区尺寸与主提示时刻。修改运动范围后同步复核剔除包围盒、暂停和重复播放。
