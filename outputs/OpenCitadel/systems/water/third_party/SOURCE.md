# 水体移植来源

Water by MadManBroz — https://madmanbroz.com

[godot-pixel-beach-water](https://github.com/madmanbros/godot-pixel-beach-water) 固定到 [91b0d837064668bcf92aeef60eb42fb257dea6c4](https://github.com/madmanbros/godot-pixel-beach-water/tree/91b0d837064668bcf92aeef60eb42fb257dea6c4)。本次用 Git 克隆到工程外的临时目录，对照实际源码移植。Copyright (c) 2026 MadManBroz。[MIT LICENSE 原文](LICENSE) 与[打包副本](../../../third_party/licenses/pixel-beach-water.txt) 逐字节相同，现有 Windows / Android 预设会收录后者。

## 代码对应关系

上游路径均相对以上提交。本地路径相对 `res://systems/water/`。

| 上游 | 本地 | 沿用的实现 | 本地适配 |
|---|---|---|---|
| `sim.gd` 的 COMMON、FLUX_SHADER、DEPTH_SHADER、setup、_wire、tick | `water_simulation.gd`、`shaders/sim_common.gdshaderinc`、`shaders/sim_flux.gdshader`、`shaders/sim_depth.gdshader` | 视口按场景树顺序更新，四向非负出流，较高河床限制管深，水面坡度加速，底摩擦，总出流受存量限制，进出通量差更新水深，速度反推、回溯双线性泡沫平流、指数消散、上升速度起沫 | 单个可移动 16 m 窗口，两个子步，每步通量和水深各一遍。RGBA8 中 RG 两字节编码相对水位，B 为泡沫，另用四通道平方根编码通量。固定地形约束，贴边吸收，隔离不同水位，增加冲击和瀑布源 |
| `shaders.gd` 的 HELPERS、WATER 和 `sim.gd` 的 swell | `shaders/water.gdshader` | h21/vn、指数吸收、分段调色、邻域高度差法线、波峰波谷、Fresnel、闪点、镜面矩阵和行抖动、亮度分层、蕾丝噪声与三档泡沫阈值、涉水环、交叉波列的包络 | 地块顶点保存静水位和深度，岸距和落差限制位移。双时相流动、角色事件环、世界坐标取样、森林色板、廉价远景与竖向瀑布。沿用本工程已署名的云影 include |
| `main.gd` 的 _make_reflection、_update_reflection | `water_reflection.gd` | 正交镜像相机、透明视口、分层剔除与投影矩阵 | 全水域共享一个限频镜面，按每个面的静水位重新投影。仅反射岸壁露出水面的部分，用简化剪影防止水底挡住倒影 |
| `main.gd` 的 _grid_mesh、_make_water 和 `beach.gd` 的 height_at | `water_geometry.gd` | 网格索引、竖向连接面和格心双线性采样思路 | 以 v7 原野地块和共用边界数据代替环绕海滩，按湿格裁网，按水系计算流向，跨块高侧独占落差面。岩石用接触圆近似 |
| `simtest.gd` | `res://tests/water_simulation_test.gd` | 真实 GPU 帧后读回，检查静水稳定性、传播与衰减 | 按新编码解码，增加窗口迁移、上下游隔离、泡沫平移、极端参数等检查 |

上游 README 指出 Godot 4.4 以上、曾在 4.5 测试。上游和本工程的 project.godot 在桌面与移动端都指定 GL Compatibility。本机 4.8 无需改用计算着色器。上游 main.tscn 只是挂载 main.gd 的入口，其 192² 海滩、每秒 240 个物理子步、沙床与基岩变形、读回角色水深的流程未直接接入。水面流动有耗散与限幅，不能用于精确水量预算或玩法判定。

仅阅读 README.md、project.godot、main.tscn 中的说明和配置，未引入示例场景、图像、角色、相机输入、UI、鱼、倒水、海浪边界、泥沙、地貌编辑或破坏。独立预览使用本工程的原水体作为 F1 对照，原署名见 [THIRD_PARTY_NOTICES.md](../../../THIRD_PARTY_NOTICES.md)。
