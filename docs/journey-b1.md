# B1 六章版的开发与交付

## 首次获取项目

GitHub 默认分支为 `codex/b1-journey`，普通克隆会直接检出六章版。在准备存放项目的父目录运行以下命令，目标文件夹需尚未创建。

```powershell
$ssh = 'core.sshCommand=C:/Windows/System32/OpenSSH/ssh.exe -o BatchMode=yes -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o ConnectTimeout=15'
git -c $ssh clone git@github.com:xiejiamincyq/2d-game.git Wasteland-B1
git -C Wasteland-B1 status -sb
git -C Wasteland-B1 symbolic-ref --short refs/remotes/origin/HEAD
```

当前分支应为 `codex/b1-journey`，最后一条命令应输出 `origin/codex/b1-journey`。

### 已有克隆

更改 GitHub 默认分支不会切换已有工作树的当前分支。若本地 `origin/HEAD` 仍指向旧版，在项目根目录使用上面的 `$ssh` 设置更新远端跟踪引用。以下命令保留本地分支和未提交的改动。

```powershell
git -c $ssh fetch --no-tags origin refs/heads/codex/b1-journey:refs/remotes/origin/codex/b1-journey
git -c $ssh remote set-head origin --auto
git status -sb
git worktree list
```

在 `codex/b1-journey` 所在的工作树中核对 `git rev-parse HEAD` 和 `git rev-parse origin/codex/b1-journey`。两者不同时，先检查各自尚未合入的提交。`master` 保留旧波次版的历史。

## 如何辨认当前版本

- 开发基线是 `origin/codex/b1-journey` 的最新提交。先核对工作树、分支和远端提交，再从这条线开始改。不要把正在运行的进程、导出时间或构建目录名当作版本号。
- 当前窗口标题与主菜单显示 **六章无尽旅程 / B1-Journey.2**。进帐篷看「六区档案」可查本区两种敌人的充能。「继承手册」打开工程页，应能看到无人机和电弧两条线汇入雷网矩阵。第二次整备后可选补给、校准工坊或风险战。
- 本机固定入口为 `build/windows/B1-Journey/WastelandProtocol.exe`。同目录必须有同批次的 `WastelandProtocol.pck`。兼容入口 `build/windows/B1/` 和两个压缩包由同一个安装脚本更新。导出预设的临时路径、`build/playtest` 里的候选与 `archive` 里的备份仅供验证和回查。
- 已打开的进程不会自动加载替换后的资源包。先正常退出旧游戏，再从固定入口启动。保留个人的旅程进度。使用隔离目录时不要把空测试档当成旧档丢失。

## 上次为什么漏了超载修改

| 历史位置 | 实际内容 |
| --- | --- |
| `master` 的 `9fe6b8d` | 旧波次玩法，尚未加入分类型充能 |
| `codex/overdrive-charge` 的 `21c8849` | 在旧 `Main.gd` 按敌人类型和实际首领伤害充能 |
| `codex/b1-pixel-art` 的 `6bcb472` | 包含 `21c8849` 和 B1 美术，启动后仍进入旧波次玩法 |
| `codex/journey-20261213` 的 `c455542` | 六章旅程、自动攻击和跨关继承的历史来源 |
| `codex/b1-journey` 的 `ed40267` | B1 与六关玩法合并。战斗搬到 `ChapterRun.gd`，仍然每杀固定加 9，首领伤害信号只驱动反馈 |
| `B1-Journey.2` | 将规则接回六章实际敌人和首领，增加专门的源码和同包检查 |

跨分支迁移时，先比较实际调用链。旧分支里同名的 `Main.gd` 同时承担战斗职责，整文件覆盖会丢失六章启动流程。把行为移到正式入口，保留一项能在旧实现上失败、在当前导出包中通过的测试。历史波次专用测试仍可运行，单独通过不能证明旅程生效。

## 旧版哪些地方值得保留

首领战应当能看出谁要出手、哪一块危险、还有多久能走开。六区保留各自的体形、武器和攻击范围。每次换阶段，藤冠、炉膛、钳甲、菌伞、钟角或棱镜会改变轮廓。藤冠守卫靠近后挥鞭，距离不够时改用种雨。炉心督工冲撞后退开，藏孢书记出页刃和布菌封时沿不同方向绕行。蓄力时锁定出手位置，两招之间的移动保留避墙与回到镜头内的规则。

商店沿用旧版按流派分栏、比较同类卡片的方式。卡片同时显示等级、效果、价格与金币差额。结算把本关的击杀、用时、余额、六区进度与下一关能带走的一级能力放在一起。点击预览后再确认，避免把本局效果当成永久成长。

关卡路线与能力前置需要分别表达。关卡中两场遭遇后分为补给、工坊和高风险加赛，分别解决续航、差一级进化和多拿资源三个需求。三条路线都会在首领前整备汇合。继承手册里只有真正的前置关系才连线。工坊的预览与发牌使用同一套计算，能分别测试等级不够、缺少模块、多系同时达标三种情况。详见[六区玩法和数值](campaign-gameplay-guide-v1.md)。

## 代码入口

| 功能 | 正式入口与验证 |
| --- | --- |
| 帐篷、选区与继续 | `scenes/Main.tscn` → `scripts/Main.gd` → `ChapterSceneRegistry.gd`。从帐篷进入真实章节，检查窗口版本与菜单版本 |
| 战斗和超载 | `scripts/campaign/ChapterRun.gd` 消费击杀与实际扣血信号，`scripts/systems/JourneyOverdrive.gd` 与六区档案共用分值。`JourneyOverdriveTest` 覆盖实际章节敌人、首领入场、溢伤、连击、分裂子体和 HUD |
| 路线和整备 | `ChapterEncounterDirector.gd` 负责路线和奖励事务。`UpgradeSystem.gd` 同时计算工坊预告和最终进化牌。`ChapterRewardRetryTest` 验证重试不会重复加币、回血或专精 |
| 界面 | `scripts/ui/ChapterRunUI.gd`、`JourneyRouteMap.gd`、`CampaignFieldGuide.gd`、`JourneyBuildTree.gd`、`SettlementScreen.gd`、`B1ShopCard.gd` 与 `B1ShopIcons.gd`。商店、手册与继承复用卡牌像素图 |
| 首领 | `scripts/actors/*Boss.gd` 负责走位，`scripts/components/*AttackDirector.gd` 负责招式，`scripts/effects/B1BossSkin.gd` 和 `B1BossCrests.gd` 负责外观。切换阶段、取消招式、遮挡和闪避需分别验证 |
| 场景与角色 | `scripts/world/B1Deck.gd`、`B1FloorMaterials.gd` 与各区地形、道具根据实际地图绘制。`B1RegionalSprites.gd` 与 `B1EnemySkin.gd` 驱动像素角色。旧原生骨骼仍承担动作时钟和挂点 |
| 存档 | `CampaignSession.gd`、`CampaignJourney.gd` 与 `CampaignJourneyStore.gd`。不迁移、不删除用户进度。测试使用隔离路径 |

## 从当前源文件生成可玩的 Windows 版本

在项目根目录运行。要求 Godot 4.7 stable、匹配的 Windows x86_64 导出模板、PowerShell 7.2+。每批使用新候选名，历史证据目录不覆盖。

```powershell
git status -sb
git worktree list
git log -1 --oneline --decorate
pwsh -NoProfile -File scripts/tests/check_journey_baseline.ps1
$env:GODOT_BIN = (Get-Command godot_console.exe).Source
& $env:GODOT_BIN --headless --path . --import
pwsh -NoProfile -File scripts/tests/prepush.ps1
```

先检查每个进程结果，再继续。基线检查使用本地已有的 `origin/codex/b1-journey` 跟踪引用，联网开发时先更新或核对该引用。没有 Git 历史时只能验证入口和资源。标准回归和同包测试负责核对实际行为。

```powershell
$id = 'journey' + (Get-Date -Format yyyyMMddHHmmss)
pwsh -NoProfile -File scripts/tests/verify_endless_package.ps1 -CandidateId $id
```

确认退出码为 0，检查 `build/diagnostics/campaign-goal/<id>/package-report.json` 和相邻的 GPU 画面。确认效果后安装本地试玩包，再从两个启动目录和两个 ZIP 内部重新读取文件并核验。

```powershell
pwsh -NoProfile -File scripts/tests/install_verified_journey.ps1 -CandidateId $id
pwsh -NoProfile -File scripts/tests/install_verified_journey.ps1 -CandidateId $id -VerifyInstalled
```

`tmp/.gdignore` 与 `build/.gdignore` 让本地参考图和历史成品留在项目资源扫描之外。导出预设另行排除这两个目录，成品测试会枚举实际挂载的 PCK 根目录，发现额外目录立即失败。请保留两个标记文件。

安装器会复算源码和资源字节、候选 EXE/PCK、外部测试记录以及 ZIP 内两个文件的 SHA-256。若源码在导出后变化，重新生成新候选。旧的两个程序目录中的同名 EXE、PCK 和两份 ZIP 存入 `build/windows/archive/before-<id>-…`。安装操作只更新本机六个交付文件。完整两轮输入链、真人试玩与性能测量另见[测试说明](testing.md)。

## 这次交付核对了什么

以下结果对应 2026 年 12 月 30 日的本机试玩包 `b1global04`。本机候选报告与每关存档位于 `build/diagnostics/campaign-goal/`。本机可打开 `build/windows/B1-Journey/previews/index.html`，按区域查首领招式，或在「路线构筑」切换预告和实际发牌。`WastelandProtocol-B1-Guide.zip` 是独立的离线图鉴，需完整解压。两个游戏 ZIP 内只含运行需要的 EXE 和 PCK。成品与自动生成的测试记录不进入源码仓库。

| 核对范围 | 本次结果 |
| --- | --- |
| Windows 试玩包 | 两个启动目录与两个游戏 ZIP 对应同一份 4,881,900 字节的 PCK。两个 EXE 入口与从 ZIP 解压的独立副本各运行 180 帧，均正常退出 |
| 正式战斗 | 挂载成品资源的 60 组检查，共 18,731 个断言与 302 张 GPU 截图。菜单、窗口、六章地图、敌人与首领、商店、岔路和继承均取自该 PCK |
| 小怪充能 | 挂载成品包，从新档及后五区的上关实存档副本进入六场遭遇。自动武器发射 1,442 发，逐笔检查 106 次击杀。80 次按类型完整入账，5 次充满触发超载，21 次在超载期间没有重复充能。`previews/overdrive/README.md` 列出 12 种地区敌人和分裂子体各自首次完整入账的画面与能量变化 |
| 首领充能 | 从第一关直接进入首领战，角色靠近后自动命中 48 发。实际扣血 480，能量条为 24，连续命中的入账提示为「首领 +24」。六个首领的最后一击、溢伤、无敌和重复结算另由 `JourneyOverdriveTest` 核对 |
| 首领形态与出手 | 从同一 PCK 加载六位首领，按实际扣血切换 18 个形态。另逐招触发，核对发光部件和出手时刻。18 个受控片段都能在示例站位下靠移动避开，未使用冲刺。预览里有逐招分章的半速录像，另加按键与原速计时说明 |
| 两轮连续输入 | `B1GlobalRoute04_s1` 至 `_s12` 均从当前源码运行。第一轮走补给，第二轮走高风险。12 段分别从独立进程正常退出并接续上段存档。自动瞄准最近目标 18,492 发，其中 8,344 发瞄准首领，手动开火 0 发。最后回到第三轮第一区，余额 130，已继承伤害 5 级、射速 4 级、弹速 2 级、穿透 1 级 |
| 校准工坊 | 另从同一 PCK 四次开新档，各自通关、选继承并重载。火力用攻城弹头和动能撞角，领到榴弹协议，继承攻城弹头 1 级，余额 136。工程有无人机和电弧，领到雷网矩阵，花 50 金币加购并继承超频弹芯，余额 96。机动有地刺，领到顶级刺客，前后取得两次线圈加速器，最终只继承 1 级，余额 99。最后一局缺电弧，工程达到 3 级时预告和商店都没有进化牌，余额 94 |
| 干净副本 | 从 Git 暂存的文件独立导入和导出，60 组同包检查再次通过，共 18,688 个断言与 302 张 GPU 截图。两次导出各 709 个条目，238 个编译脚本和美术资源相同。场景内部节点编号与缓存记录顺序会变化，不能用另一次导出的包替换已验收文件 |
| 离线图鉴 | 在 Chrome 里核对 79 张图和 18 招的起止位置，从 320 到 1440 像素选取八种宽度，检查切换、按键、放大、字幕和播放。另解压图鉴 ZIP 复查，无外部网络请求 |
| 回归 | 完整提交前检查通过，450 组 Godot 测试共 401,673 个断言，40 组 Python 测试共 303 项。另一次独立的 Windows 导出检查确认 PCK 和 EXE 各运行主场景 120 帧。 |

### 本机帧时间

另一组 `B1LiveProfile04_s1` 至 `_s12` 按[采样约定](performance/campaign-endless-profile-contract-v1.md)在 Windows、RTX 5060 Laptop GPU、Vulkan、WASAPI 环境下运行。使用真实时钟，游戏输出静音，保留全部有效慢帧。全程自动射击 18,110 发，其中 8,261 发瞄准首领。第十二段后回到第三轮第一区，余额 114。

| 取样范围 | 帧间隔数 | P95 | P99 | 最长 | 超过 33.33 毫秒 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 所有战斗与首领窗口 | 23,647 | 19.986 ms | 21.534 ms | 65.825 ms | 2 |
| 同一窗口至少 12 名敌人连续 5 秒以上 | 1,336 | 19.977 ms | 21.632 ms | 22.311 ms | 0 |

敌人峰值 37，弹丸峰值 392，两个峰值出现在不同时间。第 1、3、7 段共出现 4 个合格的连续密集窗口，最长 6.421 秒。从首次达到人数条件的采样点算起，不计其前一段间隔。未采到相同密度的关卡不能据此推断。这里测量的是引擎绘制完成回调的间隔，系统实际呈现帧与最低配置表现仍需另测。

第三关第二场遭遇中有一次 65.825 毫秒的间隔，第四关首领战有一次 33.766 毫秒的间隔。用独立空档复走前四关的补给路线（`B1FrameReplay04_s1` 至 `_s4`），10,002 个间隔中最长 22.396 毫秒，未再次出现超过 33.33 毫秒的间隔。复测是新的对局，无法据此判定前一次尖峰的原因。

游戏运行检查使用自动输入或受控场景和隔离存档。`B1GlobalRoute04` 使用固定 60 Hz 模拟，适用于验证旅程衔接。受控招式图与动作慢放用于观察攻击时序，真人难度和最低配置仍待验收。

### 复现过的风险

- 旧版的燃烧标记逻辑在六章中由命中反馈统一处理。`ChapterBurnFlashTest` 和 `VerifyBurnFlashPixels` 对实际角色和像素做了检查。分类型充能此前未迁移，现已补入章节战斗。另在隔离目录保留新菜单，单独换回 `ed40267` 的战斗脚本，基线检查能够拦截。旧版入口、两份旧工程配置和遗漏同包测试的导出脚本也分别被拦截。
- 首份候选混入临时参考图，加入导出排除和包目录检查后重新导出。第二份候选在完整回归中暴露主菜单边框覆盖共用主题的问题，恢复公共边框后重新导出，在 960、1280、1920 三种宽度下核对边框和版本。
- 通关后首个监听器保存成功并清空选择，后续监听器收到的能力名却为空。新增多监听器测试先复现该问题，再改为发送确认时保存的能力名，重新导出并在成品中复核。旧报告不替代当前候选的检查。
- 另用隔离副本验证新增源码会阻止安装，第二个启动目录的 PCK 被占用时会回滚六个文件，解除占用后可重试。更新 README 时漏掉旧版的六关验收结论，`test_project_status_docs` 一度失败。补回历史记录后，原有 4 项文档测试均通过。

### 交付文件

| 文件 | SHA-256 |
| --- | --- |
| `WastelandProtocol.exe` | `62adff710f467a71abcbb539c1f09334b5074e543d02c6664b171af202322d8b` |
| `WastelandProtocol.pck` | `6b16d216f39c086f77e06d1e0980962fb2713668aed3ebddd0171ada9218896f` |
| `WastelandProtocol-B1-Journey.zip` 和 `WastelandProtocol-B1.zip` | `06a7fbee539f13d80d545e9e31a35653ad1d41c3ac0edf79d2098dbc4a086b9a` |
| `WastelandProtocol-B1-Guide.zip` | `38c1fc6d347726d3fdbf5d16f7fd6e7543830fef5ab2d4b386ed75066eda4a37` |
