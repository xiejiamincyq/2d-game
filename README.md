# 废土清剿协议

Godot 4.7 / Windows / 原生二维骨骼纸偶肉鸽。当前玩法是 **六关为一轮的无尽旅程**。

## 当前版本

本轮在 `codex/game-usability-20261030` 优化战斗 HUD、六关提示与状态刷新，基于 `5分钟超载` 的 `31b5a2f`。请从本工作区导入 `project.godot`，不要用仓库根目录的旧 `master` 代替本版本。

- [本轮方案与执行清单](tasks/usability-optimization-20261030.md)
- [本轮结果、候选与验证边界](docs/usability-optimization-20261030.md)
- [当前玩法与操作](docs/campaign-gameplay-guide-v1.md)
- [当前发行验收清单](docs/release/current-readiness.md)

基线六关已经完成自动验收：418 套 Godot、39 套 Python、完整十二段两轮输入链及同包检查，见 [10 月 15 日终审](docs/campaign-endless-final-audit-v1.md)。这些是基线历史成绩；本轮改动与新候选的检查单独记录，不把它们当成本轮重新运行。

## 玩法

六个区域各有随机障碍布局、敌群和独立首领。每关经历两段遭遇、整备、补给或风险路线，再迎战首领；火力、机动、工程三种构筑可发展为本局进化。

金币与已选择的普通能力通过旅程保存跨关保留；每轮每关首通可继承一项本局获得的普通能力一级，终极技能不继承，重玩不重复领取。第六关后返回帐篷，继续进入下一轮第一关。

支持在帐篷继续旅程、重玩已解锁章节；不保存原地图的战斗中途状态。不再提供旧波次兼容入口，旧快照文件保留。

## 运行与操作

- 源码：Godot 4.7 stable 导入本目录 `project.godot`，按 F5 运行正式 `scenes/Main.tscn`。
- 本机试玩：使用本轮结果页列出的成对 EXE/PCK；不需要编辑器。旧候选保留，不能混配 PCK。二进制不随 Git 克隆分发。
- WASD 移动，鼠标瞄准，左键持续射击，右键向准星冲刺。
- 空格或 Esc 暂停/继续；HUD 中可调整音乐或静音。
- 整备时选择卡牌并确认完成；通关选择继承，之后进入下一关或返回帐篷。

## 开发验证

需要 Windows PowerShell 5.1 或 PowerShell 7、Godot 4.7，以及 Python 3.10+ / Pillow。

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1
powershell -ExecutionPolicy Bypass -File scripts/tests/prepush.ps1
```

分组、真实渲染与隔离存档说明见 [测试文档](docs/testing.md)。回归结果、同包机制、发布 EXE 启动、真人试玩和帧率证据各自独立，不相互代签。

## 历史记录

[优化前 README 原文](docs/history/README-before-usability-20261030.md)保留 F12、A5、v13、旧波次等阶段说明；其中的“当前”、候选路径和未完成项仅指当时版本。归档仅调整相对链接，保留当时正文。

[无尽升级过程](docs/campaign-endless-upgrade-progress-v1.md)与[旧任务清单](tasks/campaign-endless-upgrade-todo-v1.md)继续保留。当前候选仍需真人完整体验与最低目标硬件验收，未公开发布。
