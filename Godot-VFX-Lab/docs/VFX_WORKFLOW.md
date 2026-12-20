# 幽暗森林 · 独立特效工作流

## 直接运行

```bash
cd "$(git rev-parse --show-toplevel)/Godot-VFX-Lab"
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path "$PWD"
```

新机器首次导入先执行 `"$G" --headless --path "$PWD" --import`。编辑器用 `"$G" --editor --path "$PWD"`，或从项目管理器导入这里的 project.godot。F5 运行，F6 可单独运行 scenes/VFXPreview.tscn。直接打开 [离线图册](../previews/index.html) 即可看成片。无需安装 Codex、Python 或 FFmpeg 来运行 Godot 预览。

|操作|效果|
|---|---|
|左栏、数字 1 到 9 和 0、左右箭头|选择特效，0 对应 10|
|单次、循环、空格、R、L|单次播放、持续循环、暂停或继续、重播、在单次与循环间切换|
|0.25×、0.5×、1×、2×|改变实验室全局时钟，统一影响动作和原生粒子|
|A、B、C|01、02、06 的三种设计。10 依次为冰蓝、金色、紫晶|
|E、Q|切换深灰、森林、明亮环境和低中高画质。手机启动默认低档|
|拖动、滚轮、双指缩放|旋转和缩放。F 恢复游戏正交高度 16.8，Home 回近景 4.8，俯角均为 38°|
|尺寸 − / +|按 0.1 倍调整展示尺寸，0.4 至 2.2 倍。判断技能范围请用 1.0 倍|
|Tab、隐藏|切换界面。隐藏后也可双击或双击触屏恢复|

预热期间显示遮罩。一次性效果重放有 0.25 s 观察间隔。05、07、09、10 自动循环时保持连续时钟。单次模式演示开场和关停。演示时长包含动作和回收，不能直接当作技能冷却。切换特效会立即回收旧对象，切换画质会重新播放。

## 工具与版本

- 实机 macOS 26.5.2、Apple M2、arm64、10 核 GPU。标准版 Godot 4.8.stable.official.6b1d9928d。系统应用位于上述 G，工作区 work/godot 与 work/m4/android/godot 下还有两份同版本 Godot.app。未发现 .NET 引擎、C# 工程或单独的严格版本锁。原工程声明 4.8，桌面和 mobile 均使用 gl_compatibility。Windows、Android 预设未改。无须升级。
- 正式游戏使用 1280×720，实测方式为在隔离目录中运行正式配置副本和 [探针](../tools/probe.gd)。见 [结果](evidence/runtime-before.txt)。Apple 上显示 OpenGL API 4.1 Metal，Godot 驱动名为 opengl3。实验室的 Mobile、Forward+ 则原生调用 Metal 4.0。未测 Vulkan、Windows、iOS 或手机。
- Codex CLI 0.178.0 位于 ~/.npm-global/bin/codex。市场和插件命令均先检查 --help。已安装 [Maneki v0.2.0](https://github.com/francosae/maneki-vfx/releases/tag/v0.2.0)，插件和 Skill 在用户目录，Addon 与 .pin 仅在实验室。上游 [兼容声明](https://github.com/francosae/maneki-vfx/blob/v0.2.0/docs/versioning.md) 要求 Godot 4.7+，官方渲染冒烟覆盖 Apple silicon 的 4.7.2 Forward+。本次补测范围见 [实测](PERFORMANCE.md)。一个新 Codex 进程用 skills/list 验证了两个技能的名称、路径和 enabled 状态，见 [发现记录](evidence/discovery.txt)。当前会话用直接读取和脚本执行验证，未测试会话热加载。若旧会话列表没有更新，重新启动 Codex 或打开该工作区的新会话。
- godot-particles 固定在 b69de221062b2d747a51b2acb7b324b428382d1f。位置为工作区 .agents/skills/godot-particles。上游未披露许可，已用目录内 .gitignore 排除。仅私下参考，示例修正、安装命令及验证边界见 [PARTICLES](PARTICLES.md)。

### 在空白实验室重建安装

当前机器已装好。以下用于新机器，在现有工程上不要重复安装。务必确认绝对路径。官方安装脚本会写入所选工程的插件和 Autoload。

```bash
codex plugin marketplace add francosae/maneki-vfx --ref v0.2.0 --json
codex plugin add maneki-vfx@maneki-vfx --json
LAB="$(git rev-parse --show-toplevel)/Godot-VFX-Lab"
KIT="$HOME/.codex/plugins/cache/maneki-vfx/maneki-vfx/0.2.0"
S="$KIT/skills/maneki-vfx/scripts"
export GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
cd "$LAB" && test "$(pwd -P)" = "$LAB" && grep -q "DuskKeep · VFX Lab" project.godot &&
"$S/install-addon.sh" --project "$LAB" --from "$KIT" --pin
```

本次只在 addon 的 tools/preview.gd 增加一个 Compatibility 判断，避免编辑器预览启动时的 GLES3 不支持 2D MSAA 警告。运行库未改。全新安装 0.2.0 并复用本地文档后可在实验室根目录执行 `patch -p1 < docs/preview-msaa.patch`。更新前先检查补丁是否已上游修复、插件和 Addon 是否同版。无需第二个同名 Skill。上游安装脚本与插件来源见 [安装记录](evidence/install.txt) 和 [市场记录](evidence/plugin.txt)。

## 新建或修改效果

1. 先查 [美术设计](ART_DIRECTION.md)、addons/maneki_vfx/examples、插件目录内的 SKILL.md、references/format.md、particles.md、styles.md、polish-checklist.md 和 artifacts.md。优先复用视觉与性能合适的做法，记录新增层的空间、释放时间、消散、色板和预算。
2. 战斗、技能、附魔和危险圈优先评估 Maneki。烟尘、碎石、天气、环境和物理粒子优先使用原生组件。02 是二者组合。查看或修改 [配置生成器](../tools/author.py)。运行 `python3 tools/author.py` 会重建 48 份配置，先保存手工实验，再把决定保留的改动写回生成器。新原型可先放到单独编号，不要覆盖已有文件。
3. 文件命名采用 `NNVQ.vfx.json`。NN 为编号，V 为 A/B/C，Q 为 0/1/2 低中高。例如 `02B1.vfx.json`。非三方案特效沿用 B。10 的 A/B/C 只表示品质色。07 和 09 的数量、颜色、粒径、速度和运动由 scripts/native_fx.gd 及 shaders/native_* 定义。配置入口均在下表。
4. [showcase.gd](../scripts/showcase.gd) 统一注册编号、名称、长度、相对触发时刻、峰值、原生分支和循环方式。新增编号时同步更新 preview.gd 目录、按键和元数据，tools/compose.py 的 DATA、PEAK、STRIP、REPLAY 和 gallery.py 的中文名及数量检查。若涉及导出，调整 android_debug.py 的预期数量。01 的路径、02 的裂纹、05 的火舌、08 的根系在 [geometry.gd](../scripts/geometry.gd)。
5. 添加节点后调用 setup。Maneki 用 create 加入场景树，再用 seek 跟随演示时钟。不要同时调用 play，避免双重计时。重放走 restart，切换时释放旧节点。不要修改缓存中共享的 spec。详见 [官方运行 API](https://github.com/francosae/maneki-vfx/blob/v0.2.0/docs/in-your-game.md)。
6. Shader 使用米制世界单位、局部空间挂点和手动时钟。照顾 Compatibility 的颜色空间差异，危险边界用有衬色的形状和不透明部分，避免依赖 Glow、屏幕采样、深度纹理或动态光。限制透明面积与叠层。溶解采用裁切。材质覆盖只作用于副本，胶囊、AI、碰撞和伤害完全独立。

|编号|源文件与旋钮|主要时序和限制|
|---|---|---|
|01|author.py 的 edge_flash、blade_filings，geometry._slash 的 span、reach、drift|0.20 至 0.47 s 取 Weapon.R，余刃渐弱到约 0.56 s。A 短弧，B 加亮外沿，C 增加弧长和侧刃。外沿有艺术延展|
|02|seismic_front、pressure、fault，geometry._seal，native_fx._ballistics|0.54 s 触地，余波 0.88 s。A 单环，B 双环和分枝，C 追加延迟冲击和更多飞石|
|03|ivory、filling、chips 的 direction 与 spread|0.18 s 命中，喷射方向沿演示攻击方向，时长 0.23 s|
|04|wound、talon、fracture、shards|0.18 s 命中，放射、斜环和碎屑 0.35 s|
|05|mantle、oath、blood、coil，licks 和 actor_ember|3.2 s 循环，跟随移动战士的脚下和斧刃|
|06|actor_guard 的 style、quality、erosion，rot、cinders、souls|0.16 s 起蚀，A 自下裁切，B 斜向裂纹，C 胸口分段剥离|
|07|native_fx 的 SPORE_RADIUS 与 _flow，native_boundary|2.05 m 边界，4 s 观察窗，演示使用火药蘑菇|
|08|blight、countdown、soil、venom，geometry._hook|0.8 s 内收，5/7/9 根分批破土后回缩。边界 2.05 m，纯视觉|
|09|native_fx 的四层 _flow、_leaf 及 native_motion|6 s 观察窗，循环时连续更新。风与云影另由 stage 驱动|
|10|author.py 末尾的 base 和 light，orbiters、glint、treasure|4 s 漂浮循环，蓝、金、紫三档色。演示掉落物为战斧副本|

## 验证、实拍和交付

```bash
cd "$(git rev-parse --show-toplevel)/Godot-VFX-Lab"
export GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
S="$HOME/.codex/plugins/cache/maneki-vfx/maneki-vfx/0.2.0/skills/maneki-vfx/scripts"
"$S/check.sh" --project "$PWD"
"$S/validate.sh" --project "$PWD" vfx/*.vfx.json
"$S/render.sh" vfx/04B1.vfx.json --project "$PWD" --style storybook
"$S/gallery.sh" vfx --only 04B1 --styles own,storybook --project "$PWD"
"$S/movie.sh" vfx/04B1.vfx.json --project "$PWD"
./tools/check_renderers.sh
"$GODOT_BIN" --path "$PWD" --audio-driver Dummy --fixed-fps 60 -- --audit "$PWD/previews"
"$GODOT_BIN" --path "$PWD" --resolution 560x315 --audio-driver Dummy --fixed-fps 30 -s tools/replay_check.gd
./tools/produce.sh
```

- 官方单文件预览只含 JSON 内的特效层。要看角色动作、附着、根系或原生粒子，用实验室主场景。需要显示器及 GPU。只做导入或配置验证可无头运行。
- produce.sh 使用 Godot 固定 30 Hz 输出实际 1920×1080 帧，单独补拍 01、02、06 的侧角和统一镜头总览。可设置 FRAMES 为新的绝对目录保存中间序列。macOS 自带 Swift/AppKit 用于标题和版式，FFmpeg 8.1.2 的 libx264 用于 H.264，ffprobe 和逐文件解码用于验收。单次导出会更新 previews。合辑无声，慢放使用现有帧延长显示，每个镜头均为引擎实录。
- 先看整体轮廓和遮挡，再逐帧检查起手、命中、余波、结束、留空和循环交界。看近景、游戏视野、明暗背景、横向和侧角。发现问题，记录原因与修正字段，重新验证与出图，保留可比较版本。不要只依赖校验命令。参见 [质量记录](REVIEW.md)。
- 压测单独运行，先关闭录制与其他 GPU 任务。见 [方法](BENCH.md) 和 [读数](PERFORMANCE.md)。手机优先低档，先检查主轮廓、攻击范围与命中同步，再提高粒子数。Android 独立调试包使用 `python3 tools/android_debug.py`，见 [打包说明](ANDROID.md)。每次使用新测试签名。仅内部测试。
- 未来若获准迁移，按 [挂点建议](ACTORS.md) 逐项列出所选配置、资源、Shader、脚本、许可和最小运行依赖。先留基线、隔离开关和旧效果回退。由正式动作与系统事件提供时间和锚点。不要复制实验室全局时钟、测试场景、整套 UI 或导出预设到游戏。只在用户明确确认后实施获准条目。
- 许可及本地工具限制见 [来源](THIRD_PARTY_NOTICES.md)，草案见 [AGENTS_VFX_RULES](AGENTS_VFX_RULES.md)。

## 故障排查

- 加载 GLB 报错时先导入副本。移动或复制工程必须保留 assets 内模型、纹理、动作和导入元数据，排除 .godot 缓存。检查 Godot 与扩展版本，勿从正式游戏目录启动工具。
- JSON 报找不到文件时检查相对路径与导出过滤器，目录和风格 JSON 必须入包。Addon 在实验室固定版本，更新时先对照官方变更记录。
- 初次出现停顿时记录冷帧与热帧，默认启动只预热本档 B 方案。长时间无绘制时让窗口可见再复测。强制绘制的后台结果单列。
- 激活持续效果时若出现跳变，检查是否意外重建发射器、把持续时钟每轮归零或混用真实时间。重新绑定武器要重测接触点和逆绑定变换。
