# 随机地图通关回归

在工程根目录使用 Godot 4.8 执行以下命令。测试使用独立存档、真实角色移动和场景交互。固定种子只用于复现测试，正常开局仍随机取种子。

```sh
godot --headless --fixed-fps 60 -s tests/routes.gd
godot --headless --fixed-fps 60 -s tests/route_ui.gd
godot --headless --fixed-fps 60 -s tests/interface_test.gd
godot --headless --fixed-fps 60 -s tests/open_walk.gd -- --area
godot --headless --fixed-fps 60 -s tests/open_walk.gd -- --direct 354
```

- `--area` 在综合自然地形上用相同的 12 个种子对比 240 米和当前默认尺寸。按 1 米网格从出生点逐格检查高差和障碍，统计进入祭场前能直接到达的面积。
- 直达种子 1012。先调用 Run.hurt 注入致死伤害，验证结算后不能续玩，重开后使用初始装备徒步进入祭场，确认途中零击杀、踏入祭场时封锁。
- 支线种子 43439。用摇杆双推奔跑绕过守箱巡逻队，开启宝箱并领取金币，返回出生圆阵旁向大师支付 80 金学习裂地斩，读档后施放技能，在祭坛献祭并验证默认二段跳，随后抵达祭场。
- 路线测试在祭场内直接结算首领致死伤害，检查升级、传送门与结算流程。四阶段实战使用 tests/forest_play.gd。
- 主界面路线复核传送门使用、确认和结算。地形测试还会检查到达传送门后存读档、原路退出与通行。
