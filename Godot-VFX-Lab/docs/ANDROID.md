# Android 独立预览包

实验室测试包放在 `build/VFX-Lab-arm64-debug.apk`。应用名为 **DuskKeep VFX Lab**，包名为 `org.duskkeep.vfxlab.preview`。仅含实验室的十种效果、演示角色和布景。适用于支持 Android APK、ARM64 和 OpenGL ES 3.0 的系统。实际安装、启动、触控、刘海与安全区、中文字体、着色器、显存、帧率和温升均待真机验证。没有向设备安装应用，也没有启动模拟器。

## 复现

在 macOS 上从实验室根目录运行。该命令只在验证成功后替换上方固定文件。不要将正式签名证书、正式应用 ID 或发布凭据填入这个测试流程。

```bash
cd "$(git rev-parse --show-toplevel)/Godot-VFX-Lab"
python3 tools/android_debug.py
shasum -a 256 build/VFX-Lab-arm64-debug.apk
```

本次使用 Godot 4.8.stable.official.6b1d9928d、Python 3.12、JDK 21.0.12、Android Build Tools 36.1.0 和已安装的 Android 调试模板。脚本默认读取工作区缓存，不联网安装依赖。其他电脑可在运行前设置这些环境变量。

| 变量 | 默认路径或含义 |
|---|---|
| GODOT | `/Applications/Godot.app/Contents/MacOS/Godot` |
| VFX_TEMPLATES | `../work/godothome/Library/Application Support/Godot/export_templates/4.8.stable`，内含 version.txt 和两套 Android 模板 |
| VFX_SDK | `../work/m4/android/sdk`，内含 platform-tools 和 build-tools |
| VFX_BUILD_TOOLS | `36.1.0` |
| JAVA_HOME | 未指定时读取 `/usr/libexec/java_home` |

`export_presets.cfg` 为未签名中间产物预设。请使用脚本完成图标生成、许可打包、校验和签名。脚本只从实验室复制工程文件及资源到临时目录，使用独立 HOME、Godot 编辑器设置和临时调试密钥。生成应用图标、单色图标及引擎许可的步骤只作用于临时副本。调试私钥随临时目录清理，每次重建都会更换签名。相同包名的旧测试包可能无法直接更新，需要先卸载旧版实验室。卸载会清除该实验室本地数据，请核对应用名称和包名。

## 验证范围

- `aapt` 核对应用标识、启动入口、调试标记与 Compatibility 渲染器。API 下限 24，目标 API 36。当前包未声明 Android uses-permission。仅含 arm64-v8a。
- `zipalign -c -P 16 4` 和 `apksigner verify --verbose` 通过，验签方案为 v2 和 v3。另核对两个动态库的 AArch64 ELF 文件头和 PT_LOAD 段，最小对齐均为 16 KiB。静态检查不能证明设备实际运行正常。
- 对照临时工程逐字节比对 48 份特效配置、2 份 Maneki 目录和架构文件、12 份风格及 7 份许可文本。排除预览图、视频、编辑器插件入口、工具、示例、备份、工作区 Skill 和签名密钥。导出的 GDScript 为编译令牌，资源与配置仍可被提取。
- 从已签名 APK 回读实际 assets，用本机 Godot 无头加载主场景，实例化十种效果、所有画质与可选方案，共 54 组并采样关键时刻。此步骤可发现缺失的 JSON、重映射和加载错误，无法替代 Android 端渲染和触控验证。
- 建议在目标手机先切换 01、02、06 的 A/B/C，检查冷启动、切换和特效首帧。再观察 07、08 的危险圈、09 的透明粒子与 10 的拾取光柱。使用低、中、高三档复测，记录系统版本、分辨率、运行时长、帧时间和温度。

## 分发边界

这是可调试的内测包，使用一次性测试签名。APK 内附 Maneki VFX 的 Pluh Inc. MIT 许可、两份 KayKit 许可、三份环境资源许可及 Godot 引擎与依赖声明。许可路径详见 [ACTORS.md](ACTORS.md)、[STAGE.md](STAGE.md)。仅本机安装的 Godot Particles Skill 的许可情况见 [PARTICLES.md](PARTICLES.md)，未将其文件或上游示例打入包。角色、模型及项目自有美术仍受原权利范围约束。公开分发前需另审素材权利、商店要求、签名保管和发布版设置。任何正式游戏接入均需另行获得明确确认。

## 当前测试包记录

以下为本次验证输出摘要。后续重建的哈希会变化。

```text
Verified using v2 scheme (APK Signature Scheme v2): true
Verified using v3 scheme (APK Signature Scheme v3): true
package: name='org.duskkeep.vfxlab.preview' versionCode='1' versionName='0.1-lab' platformBuildVersionName='16' platformBuildVersionCode='36' compileSdkVersion='36' compileSdkVersionCodename='16'
lib/arm64-v8a/libc++_shared.so 3 PT_LOAD segments, minimum alignment 16384
lib/arm64-v8a/libgodot_android.so 3 PT_LOAD segments, minimum alignment 16384
APK data verified: 48 effects, 2 catalog, 12 styles, 7 licenses/notices
APK_ASSET_SAMPLES 54
SHA256 dd251a67d3f7689deb9ae156348afb832b5a5b051adeb7f2b5e6414d01bf5622
Signer #1 certificate DN: CN=VFX Lab Local Debug, O=Android, C=US
Signer #1 certificate SHA-256 digest: 87d7f758afc450f498ab4c5b6e28672769ee1ad7cfd5d629188db255f2272db5
```
