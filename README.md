# 废土清剿协议

Godot 4.7 / Windows / B1 像素动作肉鸽。当前玩法是 **六关为一轮的无尽旅程**。

## 当前版本

**B1-Journey.2** 位于 GitHub 默认分支 `codex/b1-journey`。[首次克隆](docs/journey-b1.md#首次获取项目)会直接检出六章版，已有克隆的当前分支不会自动切换。窗口标题和主菜单会显示版本。选「六区档案」可查每种敌人提供的超载能量，选「继承手册」可看三系技能树。`master`、`codex/b1-pixel-art` 和 `codex/overdrive-charge` 保留旧波次玩法。

开始修改前核对工作树与远端分支，运行 `pwsh -NoProfile -File scripts/tests/check_journey_baseline.ps1`。六章版战斗从 `scripts/campaign/ChapterRun.gd` 进入。详见[开发基线、旧版差异与本地安装](docs/journey-b1.md)。

主角射击带有枪焰、后坐和独立音效。护盾吸收与生命受损分别用青色和红色表示。各区敌人使用前摇、出手和恢复动作。首领危险区外沿表示实际范围，亮色计时线随蓄力推进，箭头表示攻击方向。

- [12 月旅程改进、验证方法与限制](docs/journey-20261213.md)
- [当前玩法与操作](docs/campaign-gameplay-guide-v1.md)
- [当前发行验收清单](docs/release/current-readiness.md)
- [10 月可读性优化记录](docs/usability-optimization-20261030.md)

本机试玩包 `b1global04` 已通过 60 组同包检查，另从空存档自动走完两轮共 12 关。请按[本次交付记录](docs/journey-b1.md#这次交付核对了什么)核对两个启动目录、压缩包及测试范围。[10 月 15 日终审](docs/campaign-endless-final-audit-v1.md)记录的基线六关已经完成自动验收，历史成绩仅对应当时的源文件和构建。

## 玩法

六区各有独立的像素场景、敌群和三阶段首领。两段必经战后选择补给、校准工坊或风险战。进入首领前整备时，流派等级和前置模块共同决定能否进化。工坊可提前查看三种选择分别会让哪张进化牌出现。

击杀小怪按类型充能。首领每实际损失 20 点生命充 1 点，最后一次命中后保留 1.5 秒再恢复自然衰减。超载期间不会重复充能。

金币与已选择的普通能力通过旅程保存跨关保留；每轮每关首通可继承一项本局获得的普通能力一级，终极技能不继承，重玩不重复领取。第六关后返回帐篷，继续进入下一轮第一关。

支持在帐篷继续旅程、重玩已解锁章节；不保存原地图的战斗中途状态。不再提供旧波次兼容入口，旧快照文件保留。

## 运行与操作

- 源码：Godot 4.7 stable 导入本目录 `project.godot`，按 F5 运行正式 `scenes/Main.tscn`。
- 本机试玩从 `build/windows/B1-Journey/WastelandProtocol.exe` 启动。使用 `WastelandProtocol-B1-Journey.zip` 时完整解压，保留同目录的同名 PCK。兼容目录 `build/windows/B1/` 由同一份候选同步。二进制不随 Git 克隆分发。
- WASD 移动，主武器自动攻击最近的敌人，无需瞄准或按住鼠标。右键沿移动方向冲刺，松开移动键时沿上次方向，初始向右。
- 战斗中按空格或 Esc 暂停。在暂停页查「本关构筑」和调节音乐。战斗 HUD 也能静音。
- 整备时点击卡牌或按数字键 1–6，首选免费，追加选择会立即扣金币。路线图可用方向键选择，工坊内按 Esc 返回岔路。通关先预览继承再确认，之后进入下一关或返回帐篷。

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
