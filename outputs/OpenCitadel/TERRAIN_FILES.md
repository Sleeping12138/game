# 阶梯山地文件变动

基准为开始开发前的本地原野工程，包含当时尚未提交的更改。以下路径相对于 OpenCitadel。忽略引擎缓存、系统文件和导出凭据，原文件无删除。

## 新增文件

- `TERRAIN.md`
- `TERRAIN_FILES.md`
- `data/terrain/preset_01.tres`
- `data/terrain/preset_02.tres`
- `data/terrain/preset_03.tres`
- `data/terrain/preset_04.tres`
- `scenes/tests/terrain_lab.tscn`
- `scripts/terrain_lab/field.gd`
- `scripts/terrain_lab/field.gd.uid`
- `scripts/terrain_lab/instruments.gd`
- `scripts/terrain_lab/instruments.gd.uid`
- `scripts/terrain_lab/lab.gd`
- `scripts/terrain_lab/lab.gd.uid`
- `scripts/terrain_lab/overlays.gd`
- `scripts/terrain_lab/overlays.gd.uid`
- `scripts/world/highlands.gd`
- `scripts/world/highlands.gd.uid`
- `scripts/world/stepper.gd`
- `scripts/world/stepper.gd.uid`
- `scripts/world/terrain_settings.gd`
- `scripts/world/terrain_settings.gd.uid`
- `scripts/world/trail_nav.gd`
- `scripts/world/trail_nav.gd.uid`
- `shaders/environment/relief_window.gdshaderinc`
- `shaders/environment/relief_window.gdshaderinc.uid`
- `tests/alpine_chunk_test.gd`
- `tests/alpine_chunk_test.gd.uid`
- `tests/alpine_generation.gd`
- `tests/alpine_generation.gd.uid`
- `tests/alpine_hike.gd`
- `tests/alpine_hike.gd.uid`
- `tests/alpine_mesh_test.gd`
- `tests/alpine_mesh_test.gd.uid`
- `tests/alpine_motion.gd`
- `tests/alpine_motion.gd.uid`
- `tests/alpine_path.gd`
- `tests/alpine_path.gd.uid`
- `tests/alpine_save.gd`
- `tests/alpine_save.gd.uid`
- `tests/terrain_gallery.gd`
- `tests/terrain_gallery.gd.uid`
- `tests/trail_nav_test.gd`
- `tests/trail_nav_test.gd.uid`

## 修改文件

- `ARCHITECTURE.md`
- `CHANGELOG.md`
- `DEVELOPMENT_PROGRESS.md`
- `README.md`
- `TEST_REPORT.md`
- `assets/font/Vigil.ttf`
- `export_presets.cfg`
- `project.godot`
- `scenes/tests/environment/environment.gd`
- `scripts/combat/combat.gd`
- `scripts/environment/grass.gd`
- `scripts/environment/tree_instance.gd`
- `scripts/environment/trees.gd`
- `scripts/knight.gd`
- `scripts/main.gd`
- `scripts/run/store.gd`
- `scripts/ui/canvas.gd`
- `scripts/view.gd`
- `scripts/world/field_paint.gd`
- `scripts/world/layout.gd`
- `scripts/world/open_land.gd`
- `scripts/world/soil.gdshader`
- `scripts/world/terraces.gd`
- `scripts/world/water_mesh.gd`
- `scripts/world/watershed.gd`
- `scripts/world/world.gd`
- `shaders/environment/grass.gdshader`
- `shaders/environment/water.gdshader`
- `tests/open_secrets.gd`
- `tests/open_walk.gd`
- `tests/performance.gd`
- `tests/river_walk.gd`
- `tests/routes.gd`
- `tests/watershed_test.gd`

## 仓库其他文件

- 修改 `README.md`，更新当前玩法、存档说明和地形入口。
- 新增 `Docs/Screenshots/OpenCitadel-alpine.png` 与 `Docs/Screenshots/OpenCitadel-alpine-overview.png`，均取自 Godot 运行截图。
- 发布物和证据保存在 `outputs/Alpine/`，测试中间件保存在 `work/alpine/`。与项目源码分开存放。

## 回滚

开发机 `work/alpine/before/OpenCitadel/` 是原始副本。可直接将该副本复制到单独目录并用 Godot 4.8 导入验证。另有仓库 README、游戏设计文档、原工作树状态、提交号和原差异。回滚时先保留新进度和后续工作，只替换对应文件。旧版程序未验证能读取新版布局，建议隔离新旧存档。
