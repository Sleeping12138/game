# 随机地图通关回归 · 0.3.3

在工程根目录使用 Godot 4.8 执行以下命令。测试使用独立存档，使用实际移动和战斗逻辑。测试的固定输入用于复现，正常开局会随机取种子。

```sh
godot --headless --fixed-fps 60 -s tests/routes.gd
godot --headless --fixed-fps 60 -s tests/route_ui.gd
godot --headless --fixed-fps 60 -s tests/interface_test.gd
```

- 直达种子 1012。验证不还手时的死亡、重开、零击杀进入战区、初始铁剑挑战守门人和主动结算。
- 强化种子 43412。从出生点出发，通过普通掉落换武器、学习和升级技能，存读档，献祭、二段跳，再击败守门人并折返传送门。
- 本次 routes.gd 完成 11910 步，主程序 route_ui.gd 完成 3055 步。界面测试单独核验「新的冒险 → 进入随机原野」。结果见交付目录 Random/Evidence 下 OpenCitadel 的对应日志。

更早版本的路线截图和性能日志保留为历史记录。
