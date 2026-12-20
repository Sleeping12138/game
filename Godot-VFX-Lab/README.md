# DuskKeep · 幽暗森林特效工坊

Git 仓库包含两个可交互的预览场景、资源和制作脚本。下列离线图册的图片与视频、安装包和本机验证记录需在本地生成。

## 第一层怪物技能 · 15 种怪物，38 招

[双击启动预览](幽暗森林技能预览.command) · [逐招图册](previews/forest/index.html) · [完整实录](previews/forest/ForestSkills.mp4) · [38 招总览](previews/forest/all.png) · [独立场景](scenes/ForestSkills.tscn) · [操作与制作](docs/FOREST_SKILLS.md) · [验证结果](docs/FOREST_TESTS.md) · [独立源码包](build/ForestSkills-source.zip)

## 第一期 · 基础特效

独立 Godot 4.8 预览工程。打开 [图册](previews/index.html)、[40 秒合集](previews/VFX_Reel.mp4)、[总览](previews/VFX_Overview.png) 或 [验收与选型](docs/DELIVERY.md)。所有视觉演示均使用实验室内资源。

```bash
cd "$(git rev-parse --show-toplevel)/Godot-VFX-Lab"
G="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
"$G" --headless --path "$PWD" --import
"$G" --path "$PWD"
```

编辑器打开此目录的 project.godot，F5 运行主场景。1–9 和 0 选效果，A/B/C 切换方案，空格暂停，Q 切画质，E 换场景，F 恢复正式游戏距离。Tab 隐藏和恢复控制台。

[制作指南](docs/VFX_WORKFLOW.md) · [实拍质检](docs/REVIEW.md) · [性能](docs/PERFORMANCE.md) · [Android](docs/ANDROID.md) · [文件清单](docs/FILES.md) · [第三方来源](docs/THIRD_PARTY_NOTICES.md)

正式游戏接入需另外确认。
