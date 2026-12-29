extends RefCounted
## Six chapters share one atomic journey journal. Old unlock data is read-only.
const Progress = preload("res://scripts/systems/CampaignProgress.gd")
const LegacyStore = preload("res://scripts/systems/CampaignProgressStore.gd")
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")
var progress := Progress.new()
var journey := Journey.new()
var failure_message := ""
var campaign_path: String
var journey_path: String
var journal: RefCounted
var _ready := false
var _recovery_options: Array[Dictionary] = []
var _legacy_files: Dictionary = {}

func _init(path := LegacyStore.DEFAULT_PATH, journal_path := "") -> void:
	campaign_path = path
	journey_path = journal_path if not journal_path.is_empty() else (Journal.DEFAULT_PATH if path == LegacyStore.DEFAULT_PATH else path + ".journey")

func load() -> bool:
	_ready = false
	journal = null
	_recovery_options.clear()
	_legacy_files = Journal.file_hashes(campaign_path)
	failure_message = ""
	var legacy := Progress.new()
	var legacy_status: int = LegacyStore.new(campaign_path).load_progress(legacy)
	if legacy_status not in [LegacyStore.LoadResult.MISSING, LegacyStore.LoadResult.LOADED]:
		failure_message = "旧章节存档异常或版本不兼容：原文件与备份保留，未开始游戏。"
		return false
	var candidate := Journey.new()
	var candidate_journal := Journal.new(journey_path)
	var status: int = candidate_journal.load_journey(candidate)
	var option := candidate_journal.recovery_source()
	if status not in [Journal.LoadResult.MISSING, Journal.LoadResult.LOADED] and option.is_empty():
		match status:
			Journal.LoadResult.UNSUPPORTED_VERSION:
				failure_message = "存档版本不兼容，请使用对应版本打开。所有原文件均已保留。"
			Journal.LoadResult.BUSY:
				failure_message = "写入锁异常。请关闭所有游戏窗口，备份存档目录后将 .lock 改名并重新检查。"
			Journal.LoadResult.CONFLICT:
				failure_message = "旅程文件正被使用或进度冲突。请关闭其他游戏窗口后重新检查。"
			Journal.LoadResult.IO_ERROR:
				failure_message = "旅程文件无法读取或过大。请检查存档目录和权限后重试。"
			_:
				failure_message = "没有可验证的主档或备份。已保留所有文件，未采用临时文件。"
		return false
	var old_stage: int = legacy.to_state().cleared_chapters.size()
	var state := candidate.to_state()
	if old_stage > int(state.cleared_stage):
		state.cleared_stage = old_stage
		if not candidate.restore_state(state):
			failure_message = "旧章节进度与待领取奖励冲突：原文件保留，请先处理存档。"
			return false
	if not option.is_empty():
		if _legacy_files.is_empty() or Journal.file_hashes(campaign_path) != _legacy_files:
			failure_message = "旧章节文件已变化或无法读取。请重新检查存档。"
			return false
		var entry := candidate.get_entry()
		option.label = "恢复备份" if option.id == "backup" else "保留主档"
		option.loop = entry.loop
		option.chapter = entry.chapter
		option.coins = candidate.get_build().coins
		option.pending = not candidate.get_pending_clear().is_empty()
		_recovery_options.append(option)
		journal = candidate_journal
		failure_message = "主档缺失或损坏，可恢复上次备份。" if option.id == "backup" else "主档有效，发现异常备份或遗留临时文件。"
		if status == Journal.LoadResult.BUSY:
			failure_message = "检测到写入标记。请关闭其他游戏窗口后再确认。"
		return false
	journey = candidate
	journal = candidate_journal
	_ready = true
	_sync_progress()
	return true

func get_recovery_options() -> Array[Dictionary]:
	return _recovery_options.duplicate(true)

func confirm_recovery(id: String) -> bool:
	if _ready or _recovery_options.is_empty() or _recovery_options[0].id != id:
		return false
	if Journal.file_hashes(campaign_path) != _legacy_files or not journal.confirm_recovery(id):
		failure_message = "存档已变化、正在使用或无法写入。原件保留，请重新检查后重试。"
		return false
	return self.load()

func has_pending_clear() -> bool:
	return _ready and not journey.get_pending_clear().is_empty()

func loop_for_chapter(chapter: int) -> int:
	if not _ready or not progress.is_unlocked(chapter):
		return 0
	var entry := journey.get_entry()
	if has_pending_clear() and chapter != int(entry.chapter):
		return 0
	return int(entry.loop) - 1 if chapter > int(entry.chapter) and int(entry.loop) > 1 else int(entry.loop)

func checkpoint_coins(balance: int) -> bool:
	var candidate := _candidate()
	return candidate != null and candidate.checkpoint_coins(balance) and _save(candidate)

func record_defeat(loop: int, chapter: int, balance: int, earned: Dictionary) -> bool:
	var candidate := _candidate()
	if candidate == null:
		return false
	var pending: Dictionary = candidate.get_pending_clear()
	if not pending.is_empty():
		return pending == {"loop": loop, "chapter": chapter, "coins": balance, "earned_counts": earned}
	var stage := (loop - 1) * 6 + chapter
	if stage <= int(candidate.to_state().cleared_stage):
		return candidate.commit_clear(loop, chapter, balance, earned, "") and _save(candidate)
	return candidate.begin_pending_clear(loop, chapter, balance, earned) and _save(candidate)

func claim_pending(choice: String) -> bool:
	var candidate := _candidate()
	return candidate != null and candidate.finalize_pending_clear(choice) and _save(candidate)

func _candidate() -> RefCounted:
	if not _ready:
		return null
	var candidate := Journey.new()
	return candidate if candidate.restore_state(journey.to_state()) else null

func _save(candidate: RefCounted) -> bool:
	if not journal.save_journey(candidate):
		failure_message = "旅程保存失败。请关闭其他游戏窗口，检查磁盘空间和写入权限后重试。"
		return false
	journey = candidate
	failure_message = ""
	_sync_progress()
	return true

func _sync_progress() -> void:
	var cleared: Array[int] = []
	for chapter in range(1, mini(6, int(journey.to_state().cleared_stage)) + 1):
		cleared.append(chapter)
	progress.restore_state({"version": Progress.VERSION, "cleared_chapters": cleared})
