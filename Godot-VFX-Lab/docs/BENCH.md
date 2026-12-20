# 实时并发测试

在已导入的独立实验室根目录执行。每次只运行一个进程，保持窗口可见，结束录屏和其他 GPU 密集任务。不要使用 `--headless`、`--fixed-fps`、`--write-movie`。不同渲染器分别启动，避免修改项目设置。

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p docs/evidence
for renderer in gl_compatibility mobile forward_plus
do
  "$GODOT" --path "$PWD" --resolution 1280x720 --disable-vsync \
    --audio-driver Dummy --rendering-method "$renderer" \
    -s tools/bench.gd >"docs/evidence/bench_$renderer.log" 2>&1 || exit 1
done
```

先检查日志中的错误和实际驱动、分辨率、`vsync_mode`。0 表示请求关闭垂直同步。脚本每行输出一条带前缀的 JSON 数据。保留日志时请给不同批次使用独立文件名。

可在脚本文件名后增加参数，例如 `-- --warm=0.7 --seconds=1.75 --rounds=2 --counts=0,1,10,30,50 --effect=res://vfx/04B1.vfx.json`。双横线将这些参数与引擎选项分隔。默认预热 0.7 秒，采样 3.5 秒，循环两轮。每次采样至少覆盖数个完整周期。更换特效时注意此脚本专为 0.35 秒的 3D 瞬发配置设计。

## 负载和记录

- `BENCH_META` 记录系统、引擎、设备、渲染方式和运行参数。舞台为林地，正交高度 8 米、臂长 165 米、俯角 38°，关闭窗口内容拉伸，无演员和 UI。舞台搭建到首帧提交单独记录为 `stage_setup_and_draw_ms`。
- `BENCH_BATCH` 对应一轮中的一个并发数。0 为相同场景基准。其余使用中档暴击 04B1，沿屏幕水平和纵深排列，离地 0.88 米。每个实例以 `Maneki.create()` 创建，进树后设至 45 毫秒。预热和采样期间逐帧按单调时钟同步 `seek(t)`，每 0.35 秒重放。相同节点反复使用，不触发伤害事件。高并发时会有透明重叠。
- `create_ms` 包括创建、进树和首次设时。`first_ms` 从该批创建开始计到首个 `RenderingServer.frame_post_draw` 信号，已包含创建时间。首次非零档含本进程的首次配置读取和材质准备。后续档位与复测复用缓存。系统驱动和磁盘仍可能命中历史缓存，无法据此判定全新安装的最坏首帧。
- `frames / elapsed_s` 得到吞吐率 `fps`。`mean_ms` 为总耗时除以帧数。`p95_ms` 取相邻绘制完成信号间隔按升序排列后第 ⌈0.95N⌉ 项，`max_ms` 为最长间隔。测试无截图、无读回、无强制 GPU 等待，衡量进程的实时帧提交节奏。显示器刷新率、最终画面呈现延迟和单独 GPU 耗时需另测。
- `draw_mean`、`draw_max` 和 `primitives_mean` 均含舞台。对比同一轮 0 档可估计增量。图元统计不直接表示屏幕覆盖或透明重绘成本。
- `before`、`active`、`released` 分别记录创建前、采样结束时、释放全部特效再绘制 8 帧后的节点、孤立节点、对象、资源、引擎静态内存和渲染器显存估算。内存单位为 MiB。引擎静态内存不能覆盖全部进程常驻集，统一内存架构也不适合将两者直接相加。驱动分配策略、计数器支持、资源池保留会影响结果，0 值可能代表统计不可用。
- 最后调用 `Maneki.clear_cache()`，另等 8 帧后输出 `BENCH_CACHE_CLEARED`。比较每轮同档释放后与清缓存数据，优先排查持续增长的节点和孤立节点。两轮复测只能发现明显残留。长期稳定性仍需延长测试并用分析器确认。

本测试只代表一类短时 Maneki 效果。根系程序网格、模型溶解、原生粒子和完整战斗负载需要分别采样。Mac 上的 Mobile 渲染器仅用于兼容性与本机比较。Mate60 Pro 的帧率、功耗、温升、驱动及持续负载需要 Android 真机测试。

本次 Forward+ 在桌面不可绘制时出现长间隔。复测版在该状态下调用 RenderingServer.force_draw(false, delta)，在 forced_frames_cumulative 单独计数。原始 Compatibility、Mobile 测量使用修改前的普通绘制路径。超时阈值从 15 秒调至 60 秒。若想比较后端极限，设备保持唤醒并确认所有 forced_frames_cumulative 均为零，再比较。运行 python3 tools/bench_report.py 可从指定的三份原始日志生成本次汇总。报告中的实验条件和解释是针对这次读数写的，改变条件或重新跑分后请同步更新。
