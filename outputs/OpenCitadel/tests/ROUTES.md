# 随机地图通关回归

在工程根目录使用 Godot 4.8 执行以下命令。测试使用独立存档、真实角色移动和场景交互。固定种子只用于复现测试，正常开局仍随机取种子。

```sh
godot --headless --fixed-fps 60 -s tests/routes.gd
godot --headless --fixed-fps 60 -s tests/route_ui.gd
godot --headless --fixed-fps 60 -s tests/interface_test.gd
godot --headless --fixed-fps 60 -s tests/open_walk.gd -- --direct 354
```

- 直达种子 1012。先调用 Run.hurt 注入致死伤害，验证结算后不能续玩，重开后使用初始装备徒步到达传送门，检查零击杀、无锁定和主动结算。
- 支线种子 43430。通过宝箱学习裂地斩，读档后施放技能，在祭坛获得轻羽并验证二段跳，随后走到传送门结算。
- 主界面路线复核传送门使用、确认和结算。地形测试还会检查到达传送门后存读档、原路退出与通行。
