"""Create a separate, non-overwriting benchmark project with its own Android app ID."""
from pathlib import Path
import shutil
import sys

source = Path(__file__).resolve().parents[1]
dest = Path(sys.argv[1]).resolve()
if dest == source or source in dest.parents:
    raise SystemExit("Choose a new directory outside the game project")
dest.mkdir(parents=True, exist_ok=False)
for folder in ("scripts", "scenes", "data", "assets", "i18n"):
    shutil.copytree(source/folder, dest/folder)
(dest/"bench").mkdir()
for filename in ("android_benchmark.gd", "report_runner.gd", "benchmark_screen.gd", "android_benchmark.tscn"):
    s=(source/"tests"/filename).read_text().replace("res://tests/", "res://bench/")
    if filename.endswith(".tscn"):
        s=s.replace("android_benchmark.gd", "report_runner.gd")
    (dest/"bench"/filename).write_text(s)
project=(source/"project.godot").read_text()
project=project.replace("res://scenes/main.tscn","res://bench/android_benchmark.tscn")
project=project.replace('config/name="暮堡换岗"', 'config/name="暮堡帧率测试"')
(dest/"project.godot").write_text(project)
export=(source/"export_presets.cfg").read_text().replace("com.duskkeep.vigil","com.duskkeep.bench")
export=export.replace('package/name="暮堡换岗"','package/name="暮堡帧率测试"')
export=export.replace('DuskKeep-debug.apk','DuskKeep-Benchmark.apk').replace('../Windows/DuskKeep.exe','../Windows/DuskKeep-Benchmark.exe')
(dest/"export_presets.cfg").write_text(export)
