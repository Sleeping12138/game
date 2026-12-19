# 暮堡换岗 · 城堡原野试玩

**0.3.3 试玩版**　同一方向连按两次并按住可跑，L 翻滚，J 攻击，K 跳跃，空格开大。安装包在 `../Random/OpenCitadel/`，使用 `Random-OpenCitadel.exe` 或 `Random-OpenCitadel-arm64.apk`。同版本分支可直接继续上次的冒险。

这是独立的 M3 地图玩法副本。两个版本使用同一套金发战士外观，地图各自独立。两版不共享角色进度和键位。

## 试玩

- 这台 Mac 上双击上一级目录的「城堡原野试玩.app」，选择「新的冒险 → 进入随机原野」。首次解压后请将启动器与 OpenCitadel 目录放在同一级，启动器使用 /Applications/Godot.app，支持前台切回已有试玩窗口。
- 任意安装 Godot 4.8 的电脑都可直接导入 project.godot，按 F5。Windows x86-64 单文件版和 Android ARM64 试玩 APK 在上一级的 Random/OpenCitadel 目录。安卓包名为 com.duskkeep.vigil.openland，使用本地调试签名。仅供试玩。
- 新局全部使用连续原野。选择「继续游戏」可加载本版本分支的旧进度。
- 从誓言碑出发，试试穿过两处火盆、斜穿草甸，或者侧绕残墙前往树林。无需逐间清怪。按 M 后白点代表你，红菱指向守门人。探索会逐步揭开地形、商人、铁匠和奖励的位置。靠近守门人会暂时封锁战区，获胜后可以离开继续探索，主动进入传送门才会结算。

## 操作

- 在 0.28 秒内连按两次同一方向键，第二次按住即可奔跑。松开该键结束奔跑。可组合斜向。奔跑为当前移速的 1.6 倍，基础速度从 5 米/秒提高到 8 米/秒。摇杆连续同向推两次，第二次推住。
- 在地面按 L 朝移动方向翻滚，停下时按最后朝向滚。动作持续 0.54 秒，平地最多前进 3.8 米，从起手算起 0.9 秒后可再次翻滚。长按不会自动连滚。绿色的翻滚提示表示冷却已结束。
- 翻滚第 0.06 秒起至第 0.34 秒前能躲开近战、飞行物和地刺。起手、收招仍可能受伤，守门人的下一击需另外应对。不能滚穿墙壁或免除坠落伤害。翻滚能打断普通攻击，保留原来的攻击间隔。空中和冲锋中无法起滚。

| 动作 | 电脑 | 触屏 |
|---|---|---|
| 走动 | WASD，可组合斜走 | 拖左下摇杆 |
| 奔跑 | 同一方向键连按两次，第二次按住 | 摇杆同向连推两次，第二次推住 |
| 翻滚 | L，可在设置中改键 | 右侧「翻滚」键 |
| 攻击、跳跃、大招 | J、K、空格 | 右下攻击、跳跃、战神 |
| 技能、药水 | U / I / O、1 / 2 | 点击对应按钮 |
| 拾取、交谈、使用传送门 | E | 靠近时点互动按钮 |
| 地图、背包、属性 | M、Tab、P | 点小地图、背包、属性 |
| 暂停、保存 | Esc 打开暂停页 | 点暂停 |

退出时可选「保存并返回主菜单」，在同一试玩版本中点「继续游戏」。开新局前注意是否有存档覆盖提示。

## 复现与导出

在本目录执行，命令中的 godot 指向 Godot 4.8，导出需要匹配版本的模板。Android 还需配置 JDK、Android SDK 和测试签名。导出到新的本地目录，避免覆盖交付包。

```sh
godot --headless --import
godot --headless --fixed-fps 60 -s tests/open_walk.gd
godot --headless --fixed-fps 60 -s tests/open_secrets.gd
godot --fixed-fps 60 -s tests/mobile_test.gd
godot -s tests/play_seed.gd -- 354
mkdir -p ../test-build
godot --headless --export-release "Windows Desktop" ../test-build/OpenCitadel.exe
godot --headless --export-debug Android ../test-build/OpenCitadel-debug.apk
```

交付 APK 使用 Release 模板。在专用构建副本禁用自动签名后导出，执行 zipalign -f -P 16 4，使用 apksigner 和本机调试证书签名，复核签名和对齐。源码中不含密钥。Mac 启动器的源码在 ../OpenFieldPreview/Mac，安装 Xcode 命令行工具后可运行该目录的 build.sh 重新生成本地签名的启动器。

## 金发战士接入 · 2026-12-19

本工程已启用桌面 GoldWarrior 中的金发战士。主菜单展示双刃战斧，选人页和新开局仍是生锈铁剑。装备「工兵斧」后可在战斗中使用原模型自带的战斧。无需安装 Blender，键位与旧存档兼容。当时的 Windows 和 Android 包存放在 ../GoldWarrior/OpenCitadel/，此前文档所列 0.3.1 与原野初版安装包为历史交付。
