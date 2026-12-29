# 测试与验收

先按 [B1-Journey.2 基线与交付说明](journey-b1.md) 对照工作树、正式入口和窗口版本。执行 `pwsh -NoProfile -File scripts/tests/check_journey_baseline.ps1` 可检查本地集成历史、六章入口及回归注册。历史脚本的通过记录仅对各自构建有效。

| B1 旅程检查 | 应当覆盖的实际行为 |
| --- | --- |
| `JourneyOverdriveTest` | 六个正式章节里十二种小怪、分裂子体和首领的实际扣血，含溢伤、衰减窗口与 HUD |
| `JourneyBossTacticsTest`、`B1BossPresentationTest` | 进攻距离、移位、阶段外观、招式前摇、血条和方向提示 |
| `B1WorldArtTest`、`B1ShopPresentationTest` | 六区地形、压板与破坏状态，六格卡牌焦点、价格和结算 |
| `ChapterRewardRetryTest`、`CampaignFieldGuideTest` | 三路选择、工坊实际进化、失败重试不重复授奖、能力图与键鼠操作 |
| `VerifyEndlessPackedResources` | 从已挂载的成品读取目录，拒绝临时参考图、测试和其他工程目录混入 |
| `VerifyJourneyScreens`、`VerifyCombatReadability` | 同包 GPU 截图，核对各尺寸、图像哈希、旅程页面、战斗和入账反馈 |

B1 六章旅程新增 `B1PlayerFeedbackTest`、`B1EnemyMotionTest`、`BossTelegraphTest`，覆盖射击和护盾、掉血的动画与音频，十二种区域敌人的动作，首领预警的地形和边界检测。通过 `scripts/art/RenderBossFairnessWarnings.gd` 检查六章预警画面。导出验收使用 `scripts/tests/verify_endless_package.ps1`，确认主入口和自动攻击来自同一个资源包。

## 旅程版新增检查

12 月新增的最近目标自动攻击、整备稀疏卡池、连续继承、存档恢复、首领退出时序、主菜单按键、整备焦点、战斗提示、地形接触和受击反馈都已注册到严格套件。具体适用范围与分组见[旅程改进说明](journey-20261213.md)。

以下三种检查使用不同的运行条件。请先在 Godot 4.7 stable 导入当前工程，并且为每个新批次选一个未使用过的名称。扩展脚本使用 PowerShell 7。

- 构筑对照用 `python -B scripts/tests/measure_campaign_builds.py --batch builds_01 --jobs 3 --timeout 480`。结果在 `build/diagnostics/campaign-builds/builds_01/`。先加 `--dry-run` 可查看矩阵。原生输入模拟下的正常阵亡计入结果，非法坐标、报告问题、进程错误、超时或来源变更会令批次失败。
- 同包验证用 `pwsh -NoProfile -File scripts/tests/verify_endless_package.ps1 -CandidateId journey-01`。成品在 `build/playtest/journey-01/`，报告与截图在 `build/diagnostics/campaign-goal/journey-01*`。需要对应 Windows 导出模板和实际图形设备。外部脚本使用 `--main-pack` 加载成品 PCK，单独验证 EXE 启动。
- 两轮输入链命令见下文。若需避免测试窗口遮挡，可仅在当前测试进程设置 `$env:WASTELAND_OFFSCREEN='1'`。实时时钟测试可选 `$env:WASTELAND_PROFILE_QUIET='1'`，只将作者工具进程的主音频总线静音，保留实际驱动、播放节点和采样记录。在报告中核对 `master_output_muted`，这种测量不能证明人耳听感。

## 标准命令

2026-10-30 可读性优化新增 `HUDUsabilityTest`：真实章节主题下三尺寸的卡片高度、长数值自适应/恢复、健康与护盾布局、整秒/击杀即时刷新、超载切换及六关介绍。可传一个全新 `res://build/diagnostics/...` 路径，在非 headless 引擎中保存同状态截图；组件画面不替代真实六关同包战斗验证。`scripts/art/MeasureHUDRefresh.gd` 接收全新报告路径，仅测孤立 HUD 重复更新成本，不是整局 FPS。

从项目根目录运行完整测试（Godot 玩法/美术套件 + Python 管线套件）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1
```

按分组运行（日常迭代更快）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1 -Group gameplay  # 仅玩法 Godot 套件
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1 -Group art       # 美术 Godot + Python 套件
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1 -Group python    # 仅 Python 套件
```

受限环境无 Python 时可加 `-SkipPython` 跳过 Python 套件；推送前检查不应跳过。

## 当前无尽旅程的正常输入链

`run_campaign_chain.ps1`是旧Progress六关诊断，不适用于当前Journey，无权充作无尽两轮成绩。当前工具只操作移动、冲刺和界面。主武器用游戏本身的自动攻击逻辑，按发射信号核对最近目标、首领受瞄准次数和手动开火输入。每段启动新进程，只接续已验收的上一实际存档。禁止拷贝测试构造的通关标志。

```powershell
pwsh -NoProfile -File scripts/tests/run_endless_campaign.ps1 -EvidenceId fresh_endless_run -ProfileMode all -StopAfterStage 1
# 首段通过并且来源不变后，接续而非重做首段：
pwsh -NoProfile -File scripts/tests/run_endless_campaign.ps1 -EvidenceId fresh_endless_run -ProfileMode all -StartStage 2
```

ID必须全新，旧输出一律拒绝覆盖。只有12段实际通过、父报告/文件/退出收据/来源全部复核后才输出完整两轮PASS；较短运行只标PARTIAL。`all`用真实时钟、实际音频驱动采样各关；默认`second`仅实测第二轮、首轮固定步长加速。固定步长成绩不能解释为FPS，GUI引擎输入不等于真人/OS输入。详见[采样契约](performance/campaign-endless-profile-contract-v1.md)。

来源银行包含作者验证脚本；先准备完工具与正式文案再冻结长链，过程中不要改相关源文件。完成通关链仍需完整回归、实际同源EXE/PCK、当前画面/存档及性能数据审查，不因一段PARTIAL或合成报告测试通过就交付。

运行单个 Godot 套件：

```powershell
godot --headless --audio-driver Dummy --path . --script res://scripts/tests/DamageTest.gd --quit-after 120
```

运行单个 Python 套件：

```powershell
python scripts/tests/test_validate_manifest.py
```

如果 `godot` 不在 PATH 中，可将 `GODOT_BIN` 设置为 Godot 4.7 console 可执行文件的绝对路径。严格运行器也会自动查找 WinGet 安装的 Godot 4.7。Python 套件需要 Python 3.10+ 与 Pillow；解释器默认查找 `python`，其次 `py -3`，可用 `PYTHON_BIN` 覆盖。

## 套件职责

AB敌怪特效新增：`EnemyHitFeedbackTest`用七种真实敌怪和Boss验证受击边缘、局部尺寸/时长/节流、拒绝伤害、移动附着、过期停用及暂停；`EnemyAttackFeedbackTest`验证四方向斩痕/扑击几何、锁定警告域、阶段/取消清理以及敌方短尾迹和玩家弹丸隔离。两套接入严格门；原生受控动画与打包内测试仍单独验证，详见[AB运行审查](art/enemy-feedback-ab-runtime-review-v1.md)。

本轮战斗反馈新增：`EnemyDamageMultiplierTest`以真实敌方发射体验证全部三倍基础伤害并检查友方负控；`ThunderMatrixIntervalTest`观察实际电弧波节点和读档后的间隔；`ScrapperAttackTest`覆盖预警、锁向、一次伤害、位移域和实体墙碰撞；`AimReticleOutlineTest`验证准心状态/中心/黑色要求；`GameplayDescriptionsTest`检查现行文案、存档展示刷新、交易事实与真实回血。均接入标准严格门。原生像素/连续Input与实际PCK仍是分列门，不由headless状态测试代签。

Godot子进程以实际退出码和engine日志的一次pass计数核对，同时异步捕获stdout/stderr；三路任一路出现错误/对象或资源泄漏均拒绝通过。`AudioLifecycleTest`覆盖实际音频对象回收，`MainCloseTest`覆盖关闭/重开竞争；`test_audio_exit_timeout.py`隔离运行预期超时退出1的负夹具，不放宽正常错误门。源码合同检查`test_runner_audio_exit_gate.py`不是runner端到端负测试。

自然整局长测是额外验收，不由标准短套件自动代替。命令、预注册策略、隔离存档与已执行三种子结果见[自然整局验证](natural-run-validation-v1.md)。`NaturalRunPolicyTest`与Python记录检查器已纳入标准运行器；headless通过不代表连续画面或人工手感通过。

### 玩法套件（Godot）

| 套件 | 职责 |
| --- | --- |
| `BalanceTest` | 伤害来源、战斗反馈与基础数值边界 |
| `EconomyBuildTest` | 192 局固定种子经济、购买力、路线成型、进化与 Boss TTK 代理样本 |
| `CombatEventTest` | 统一伤害与击杀事件（命中方向、死亡判定）契约 |
| `CombatFeedbackTest` | 有边界的战斗反馈：VFX、相机冲击与受限 hit-stop 生命周期 |
| `DamageTest` | 护盾/生命原子受击、0.35 秒无敌窗口和拒绝命中不续期 |
| `ProjectilePickupTest` | 真实物理碰撞击杀、金币/护盾掉落与拾取物单次结算 |
| `RateTest` | 30/60/120Hz 下十秒持续射击的帧率一致性 |
| `DashTest` | 165 像素冲刺距离和跨帧扫掠伤害 |
| `StealthTerrainTest` | 30/60/120 Hz 独立进程、等时长真实输入；隐身地形碰撞、滑墙、接触/墙角与恢复边界 |
| `StealthRecoveryTest` | 30/60/120 Hz；5秒安全保持、2秒上下退离、移除阻挡、封口开门、第二实体和真实暂停 |
| `StealthRecoverySideEffectTest` | 30/60/120 Hz；只读恢复提案触及、实际接受位置未触及的Area负例，以及真实拾取/伤害阳性 |
| `StealthRecoveryQueryTest` | 30/60/120 Hz；六种启用/禁用形状场景，真实零位移恢复查询的13项状态不变前提 |
| `StealthRecoveryAccountingTest` | 30/60/120 Hz；独立R/U位移分账、四槽上限、每段地形/实体几何及恢复退出检查 |
| `MovementTest` | 移动响应、敌人速度分层与相机跟随参数 |
| `ArenaMapTest` | 障碍竞技场布局、描述符与版本化种子稳定性 |
| `ArenaRuntimeTest` | 竞技场运行时障碍导航、遮挡与回收 |
| `WaveTest` | 帧率无关刷怪和世界边界内安全出生点样本 |
| `PortalTest` | 多传送门预警、持续涌兵、边界与出生分散 |
| `Phase5CombatTest` | 五阶段压力、4:30–5:30 节奏预算、新远程敌人与最终首领 |
| `BossTest` | 最终 Boss 基础行为、阶段与入场演出 |
| `BossHealthBarTest` | Boss 血条精确数值与显示契约 |
| `BossTentacleTest` | Boss 触手攻击（`TentacleAttack`）行为 |
| `BossPatternTest` | Boss 弹幕模式（瞄准扇射等）边界 |
| `BossDirectorTest` | Boss 攻击导演调度与隐身交互 |
| `SnapshotTest` | 版本化原子快照、损坏/未知版本拒绝、成长与玩家状态重建 |
| `ContinueTest` | 继续入口、稳定边界恢复、胜负/新游戏清档和运行时状态隔离 |
| `OverdriveTest` | 旧波次的连杀充能、无敌窗口和伤害倍率。六章实际充能另验 `JourneyOverdriveTest` |
| `Phase19Test` | 叠层灼烧、惯性弹道与从天而降入场 |
| `Phase20Test` | 敌速分层、隐身碰撞恢复与工程输出 |
| `Phase21Test` | 无人机射线转向、Boss 弹幕中断与移动冲刺 |
| `EnemyBehaviorTest` | 敌人追击层次、攻击前摇与状态恢复回归 |
| `UpgradeTest` | 多级排队、事务令牌、伪造/重复选择和升级上限 |
| `StateTest` | Main 状态机、合法转换和唯一暂停所有权 |
| `GateFailureTest` | 波次启动失败的安全结算与失败门故障处理 |
| `UITest` | 四种分辨率、模态遮罩、焦点回收和 Toast Tween 生命周期 |
| `SettlementUITest` | 波次结算、商店与结果操作 UI |
| `PerformanceTest` | 250 敌人、五门生成、无人机索敌、Boss 弹幕/VFX 回收和固定音频 voice |
| `SmokeTest` | START → WAVE_INTRO → PLAYING → SETTLEMENT → PAUSED → RESULT 生命周期 |

### 美术套件（Godot）

| 套件 | 职责 |
| --- | --- |
| `EnemyDasherArtTest` | Dasher A/B 图集与运行时表现契约 |
| `EnemyStaticArtTest` | 静态敌人精灵运行时契约 |
| `EnemyReadabilityTest` | 七类敌人连续命中的35%受击提亮、80ms边界、伤害事件与死亡回收；节点Alpha非像素透明度证据 |
| `CollectionCaptureTest` | 首窗口采样策略9断言＋真实HUD Range步长/归零4断言；信号/flush全链另看原生收集证据 |
| `ProjectileLandingVisualTest` | 投射物落点视觉表现 |
| `ChibiRuntimeArtTest` | chibi 运行时美术资产契约 |
| `PlayerOcclusionOutlineTest` | 玩家被遮挡时的轮廓提示契约 |

### Python 管线套件

`test_collection_capture.py`覆盖完整窗口、数值/UI/状态、帧号与间隔、矩形/路径、隐藏尾及真实0.01进度步长的12项测试。自然62原图与原失败检查、独立offline-v2修订范围见[收集实测](collection-natural-review-v1.md)，不把单元测试当自然画面或人工手感验收。

| 套件 | 职责 |
| --- | --- |
| `test_acquire_hunyuan3d_2mv` | Hunyuan3D-2MV 模型获取工具 |
| `test_art_stress_performance_report` | 美术压力性能报告工具 |
| `test_build_dasher_runtime_lod_candidates` | Dasher 运行时 LOD 候选合成 |
| `test_build_player_action_preview` | 动作预览合成工具 |
| `test_build_player_action_slice` | 动作切片合成工具 |
| `test_build_player_cardinal_previews` | 基方向预览合成工具 |
| `test_build_player_grip_pose_preview` | 握持姿势预览合成工具 |
| `test_build_player_sample` | 玩家样例合成工具 |
| `test_dasher_action_assets` | Dasher 动作资产契约 |
| `test_generate_player_turnaround_model_mv` | 多视图转面生成脚本 |
| `test_pack_environment_atlas` | 环境图集无损打包工具 |
| `test_prepare_chibi_assets` | chibi 资产清洗/切分/校验工具 |
| `test_prepare_static_enemy_sprite` | 静态敌人精灵制备与校验工具 |
| `test_project_status_docs` | 项目状态文档一致性 |
| `test_release_pack_policy` | 发布包内容策略（制作资源禁入） |
| `test_remove_connected_light_background` | 连通亮部去背景工具 |
| `test_remove_player_modeling_backgrounds` | 建模图去背景工具 |
| `test_repack_animation_sheet` | 动画表重打包工具 |
| `test_split_player_modeling_sheet` | 建模图切分工具 |
| `test_split_player_weapon_sheet` | 武器图切分工具 |
| `test_uid_policy` | UID 唯一性与源文件配对策略 |
| `test_validate_asset_registry` | 资产注册表校验器 |
| `test_validate_manifest` | 资产清单校验器 |
| `validate_art_pipeline_skill` | 美术管线技能结构与行为契约 |

## 严格失败条件

`StealthTerrainTest`、`StealthRecoveryTest`、`StealthRecoverySideEffectTest` 各自的三个进程同时设置 `--fixed-fps N` 和 `-- --physics-hz=N`（N 为30/60/120）。每一步必须恰有一次物理采样；12000帧只是上限，不能代替正常退出、唯一通过标记及错误检查。例如：

```powershell
godot_console --headless --audio-driver Dummy --path . --fixed-fps 60 --script res://scripts/tests/StealthTerrainTest.gd --quit-after 12000 -- --physics-hz=60
```

两套夹具都在根节点 ready 后才创建并冻结真实玩家；恢复测试另检查碰撞层、disabled、真实敌体命中与实际玩家物理回调。`StealthRecoveryBudgetProbe.gd` 只是外凸角逐步取证，不是回归套件；其 `COMPLETE` 标记不代表位移预算验收，不能代替 `TEST PASS`。

每个 Godot 套件必须：

- 在 120 秒内结束；
- 进程退出码为 0；
- 输出且只输出一个 `TEST PASS: <suite> <positive-count>` 标记；
- 不包含 `SCRIPT ERROR`、`ERROR:` 或 `TEST FAIL:`；
- 不包含 ObjectDB、RID 或仍在使用的 Resource 泄漏警告。

每个 Python 套件必须：

- 在 120 秒内结束且进程退出码为 0；
- 输出且只输出一条 `Ran N tests` 汇总且 `N ≥ 1`；
- 不包含 `FAILED` 行或 `Traceback`。

Python 套件的通过标记由运行器输出：`TEST SUITE PASS: <文件名> (python, N tests)`。

运行器任一条件不满足都会汇总违规并返回非零退出码，避免 Godot 脚本错误被进程码 0 掩盖。

## UI 分辨率

`UITest` 逐一应用以下逻辑视口尺寸：

- 960×540
- 1280×720
- 1920×1080
- 2560×1080

HUD、升级面板、暂停面板和结算面板必须保持在视口内；升级、暂停和结算遮罩必须拦截鼠标；关闭模态界面后焦点必须回到 HUD 暂停按钮。

## 性能基线

`PerformanceTest` 使用 250 个终局强度敌人，验证：

- WaveDirector 注册表与节点退出同步；
- Player 在生产路径使用注册表，四架无人机每帧只读取一次敌人快照；
- 五个传送门在 30/60/120 Hz 下都生成 250 个敌人并释放门队列；
- Boss 弹幕自然销毁后移出控制器追踪表，VFX 记录严格受容量限制；
- 100 次命中和 400 次 Boss 提示不会增加 AudioStreamPlayer 节点数；
- 压力夹具释放后节点数回到测试前基线；
- Projectile、CoinPickup 和 ShieldPickup 不进行逐帧静态重绘。

## 推送前检查

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/prepush.ps1
```

`prepush.ps1` 按顺序执行以下检查，任一失败即返回非零退出码：

1. `git diff --check`（含暂存区）捕获空白错误；
2. 正式脚本暂停赋值扫描，只允许 `scripts/Main.gd` 和共用 `scripts/campaign/ChapterRun.gd`；测试/作者夹具不随包发布，敌人/UI/其他章节脚本仍禁止写暂停；
3. 相对 HEAD 的变更密钥扫描，命中高置信凭证模式即失败；
4. 完整严格测试套件；纯文档改动可加 `-SkipTests` 跳过。

等价手动命令：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1
powershell -ExecutionPolicy Bypass -File scripts/tests/run_release_checks.ps1
git diff --check
rg -n 'get_tree\(\)\.paused\s*=' scripts -g '*.gd'
git status --short
```

正式暂停权只属于主菜单与共用章节控制器；`check_pause_ownership.ps1`忽略字符串/注释而不豁免其他正式模块，隔离负例由`test_pause_ownership.py`验证。精确字节资源保留CRLF，空白门用per-command `cr-at-eol`识别换行，不关闭行尾空格/空白EOF/tab前空格检查。提交不得包含密钥、`.godot` 本地状态、临时输出或无关 `.superpowers/sdd` 文件。复用已经通过且依赖未变的全量证据时可单独执行`prepush.ps1 -SkipTests`，必须明确记录复用的真实退出收据，不把SKIP计为新的全量通过。

`run_release_checks.ps1` 使用版本化的 `Windows Desktop` 预设在系统临时目录生成 PCK，再从该 PCK 启动主场景 120 帧。它不需要导出模板；生成正式独立 EXE 前仍需安装与 Godot 4.7 完全匹配的官方模板。

构建/诊断目录的 `build/.gdignore` 是版本化隔离标记，必须保留。Godot默认会把诊断CSV当翻译资源导入，错误的语言列可能使严格导入检查失败并污染导出资源；仅Git忽略build并不能阻止Godot导入。运行资源不得load/preload自该目录，诊断工具仍可用FileAccess保存/读取原始PNG和JSON。不要删除诊断数据或屏蔽警告来绕过此门。
