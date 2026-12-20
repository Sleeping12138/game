"""Build Markdown from completed independent benchmark runs."""
from pathlib import Path
import json
d=Path(__file__).resolve().parents[1]/'docs'
parts=['''# 预览实验室并发实测

2026-12-20 · macOS 26.5.2 · Apple M2 · Godot 4.8 官方标准版 · 1280×720 · 关闭 VSync 和 FPS 上限。单独进程，林地和相机固定。每次只测一个渲染器，按 0、1、10、30、50 个并发暴击特效顺序执行两轮。播放的是 04B1 的六层 Maneki 特效，不含战斗 AI、角色或 UI。每组以 0.35 s 重播，预热 0.7 s 后连续测 3.5 s。测量细节见 [测试方法](BENCH.md)。

每行两轮均有独立的创建与预热阶段。首帧从开始创建算至引擎提交，含创建时间。第 1 轮 1 个实例最接近该进程第一次接触这份特效，此后已有缓存。帧率是预热后引擎提交吞吐，不等于显示器刷新率或完整游戏帧率。帧时、P95、最长均为毫秒，内存和显存取采样结束时引擎估算的 MiB，不代表全系统或物理 GPU 分配。统一内存架构下不相加。

Compatibility 与 Mobile 保持正常窗口绘制。Forward+ 初试因窗口停止绘制超时，重试出现 35.6 秒的异常间隔，已排除这两轮受干扰的记录，原始日志见 [超时](evidence/timeout-forward.log) 和 [中断](evidence/interrupted-forward.log)。完整复测中窗口不可绘制时使用 RenderingServer.force_draw(false, delta)，累计触发约 6100 次，后台节奏接近 145 Hz。其数据单列，仅支持该运行条件下的稳定性检查，不用作后端性能排名。''']
for method,title in [('gl_compatibility','Compatibility · OpenGL 4.1 Metal'),('mobile','Mobile · Metal 4.0'),('forward_plus','Forward+ · Metal 4.0 · 后台强制绘制')]:
 f=d/'evidence'/('bench_'+method+'.log')
 records=[json.loads(l.split(' ',1)[1]) for l in f.read_text().splitlines() if l.startswith('BENCH_BATCH ')]
 assert len(records)==10 and all(r['released']['nodes']==17 and not r['released']['orphans'] for r in records)
 parts.append(f"""## {title}

[原始测量](evidence/{f.name})

|轮|数|创建|首帧|FPS|均帧时|P95|最长|绘制调用均值 / 峰值|静态内存|显存|节点数 / 回收后|
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|""")
 for r in records:
  a=r['active']
  line=f"""|{r['round']}|{r['count']}|{r['create_ms']:.2f}|{r['first_ms']:.2f}|{r['fps']:.1f}|{r['mean_ms']:.2f}|{r['p95_ms']:.2f}|{r['max_ms']:.2f}|{r['draw_mean']:.1f} / {r['draw_max']}|{a['static_mib']:.2f}|{a['video_mib']:.2f}|{a['nodes']} / {r['released']['nodes']}|"""
  parts.append(line)
  if r['round']==2 or r['count']==1:print(method,line)
 parts.append('')
parts.append('''## 解读

- 三组测试在每档释放后都回到 17 个节点，孤立节点为零。两个循环没有观察到节点累积。着色器和引擎缓存会留驻，尚不能证明长时无泄漏。
- 首次使用有卡顿。独立查看器在启动遮罩下调用 Maneki 的 warm_up，为当前默认档的八个 B 方案预编译。首次改档、切换新方案、原生粒子和自定义几何仍可能触发额外编译。基准脚本刻意保留首次使用成本。
- 50 个同时命中时，峰值达到 310 次绘制。建议移动端先用低档，优先显示威胁边界和主命中形状，限制同点重复火星、远处烟团与多余的环形装饰。需要在游戏负载与实际分辨率下重新评估对象池、过度绘制和峰值预算。
- 未接 Android 真机。设备温控、掉帧、显存上限、首次启动、屏幕安全区、触控及 30/60 FPS 目标都待测。iOS 未构建或实测。''')
(d/'PERFORMANCE.md').write_text('\n'.join(parts)+'\n')
