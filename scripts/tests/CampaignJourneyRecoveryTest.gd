extends SceneTree
## Isolated real journal files. A preview is read-only and never grants a write lease.
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")
const Session = preload("res://scripts/systems/CampaignSession.gd")
class FailedPublish extends Journal:
	# Simulate only failure of the final rename, after the originals were moved.
	var interrupt := true

	func _move_verified(source: String, destination: String, digest: String) -> bool:
		if interrupt and destination == save_path and (source.ends_with("restore.part") or source == save_path + ".tmp"):
			interrupt = false
			return false
		return super._move_verified(source, destination, digest)

var checks := 0
var failures := 0
var directory := ""
var packed := FileAccess.file_exists("res://scripts/systems/CampaignJourneyStore.gd.remap")
var pack_path := OS.get_environment("VERIFY_JOURNEY_PCK") if packed else ""

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignJourneyRecoveryTest " + message)

func _initialize() -> void:
	# Godot consumes --main-pack before exposing command-line arguments. The
	# external test launcher supplies that same absolute PCK path to children.
	if packed and (not pack_path.is_absolute_path() or not FileAccess.file_exists(pack_path)):
		check(false, "set VERIFY_JOURNEY_PCK to the absolute --main-pack path")
		quit(1)
		return
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_child(arguments)
		return
	if not Session.new("user://recovery_api_check").has_method("get_recovery_options"):
		check(false, "no preflight or explicit recovery API")
		quit(1)
		return
	directory = "user://campaign_recovery_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(not DirAccess.dir_exists_absolute(directory) and DirAccess.make_dir_absolute(directory) == OK, "isolated directory")
	if failures:
		quit(1)
		return
	for broken in [false, true]:
		_backup_with_receipt(broken)
	_healthy_primary()
	_conflicts()
	_refresh()
	_failed_publish()
	_failed_rotation()
	_bounds_and_unknown_lock()
	_legacy_preview()
	_writer_lease()
	_cleanup()
	if not failures:
		print("TEST PASS: CampaignJourneyRecoveryTest %d" % checks)
	quit(1 if failures else 0)

func _write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "writable synthetic fixture")
	if file != null:
		file.store_string(content)
		file.close()

func _state(coins: int, pending := false) -> String:
	var journey := Journey.new()
	check(journey.restore_state({"version": 1, "cleared_stage": 7, "coins": coins, "inherited_counts": {"damage": 2}}), "valid loop two fixture")
	if pending:
		check(journey.begin_pending_clear(2, 2, coins, {"damage": 3, "orbital_storm": 1}), "fixture receipt")
	return JSON.stringify(journey.to_state())

func _hashes(path: String) -> Dictionary:
	var result := {}
	for suffix in ["", ".bak", ".tmp"]:
		var file_path: String = path + suffix
		if FileAccess.file_exists(file_path):
			result[suffix] = FileAccess.get_sha256(file_path)
	return result

func _archive_matches(path: String, expected: Dictionary) -> bool:
	for folder in DirAccess.get_directories_at(directory):
		if not folder.begins_with(path.get_file() + ".recovery-"):
			continue
		var names := {"": "primary.json", ".bak": "backup.json", ".tmp": "temporary.json"}
		var matches_all := true
		for suffix in expected:
			var file := directory.path_join(folder).path_join(names[suffix])
			matches_all = matches_all and FileAccess.file_exists(file) and FileAccess.get_sha256(file) == expected[suffix]
		if matches_all:
			return true
	return false

func _backup_with_receipt(broken: bool) -> void:
	var path := directory.path_join("broken.json" if broken else "missing.json")
	var base := path + ".journey"
	if broken:
		_write(base, "{broken")
	_write(base + ".bak", _state(91, true))
	_write(base + ".tmp", _state(999))
	var original := _hashes(base)
	var session := Session.new(path)
	check(not session.load() and session.loop_for_chapter(2) == 0, "recovered bytes alone admit play")
	check(not session.checkpoint_coins(12) and not session.claim_pending("damage"), "preview writes progress")
	var options: Array = session.get_recovery_options()
	check(options.size() == 1 and options[0].id == "backup", "missing verified backup option")
	if options.size() != 1:
		return
	var option: Dictionary = options[0]
	check(option.loop == 2 and option.chapter == 2 and option.pending and option.coins == 91, "preview mismatches pending backup")
	check(option.modified_unix == FileAccess.get_modified_time(base + ".bak"), "wrong source timestamp")
	option.id = "temporary"
	check(not session.confirm_recovery("temporary") and not session.confirm_recovery("primary"), "forged recovery id")
	check(_hashes(base) == original and not _archive_matches(base, original), "inspection or invalid confirmation touches files")
	check(session.confirm_recovery("backup"), "explicit backup recovery failed")
	check(session.has_pending_clear() and session.loop_for_chapter(2) == 2 and session.loop_for_chapter(1) == 0, "pending clear gate lost")
	check(not session.confirm_recovery("backup"), "repeat confirmation accepted")
	check(FileAccess.get_sha256(base) == original[".bak"] and not FileAccess.file_exists(base + ".tmp"), "temporary promoted or left active")
	check(_archive_matches(base, original), "not all original backup case bytes archived")
	var fresh := Session.new(path)
	check(fresh.load() and fresh.has_pending_clear() and fresh.journey.get_build().coins == 91, "restart loses pending restore")
	check(not fresh.claim_pending("orbital_storm") and fresh.claim_pending("damage"), "claim not restricted to valid normal cards")
	check(not session.claim_pending("damage") and not fresh.claim_pending("damage"), "stale writer or repeat claim accepted")
	var final := Session.new(path)
	check(final.load() and final.journey.get_entry() == {"loop": 2, "chapter": 3}, "restored frontier advanced incorrectly")
	check(final.journey.get_build() == {"coins": 91, "inherited_counts": {"damage": 3}}, "duplicated or lost carry")
	check(_archive_matches(base, original), "normal rotation overwrote archived backups")

func _healthy_primary() -> void:
	for mode in ["bad_backup", "temporary", "both"]:
		var path := directory.path_join(mode + ".json")
		var base := path + ".journey"
		_write(base, _state(14))
		if mode != "temporary":
			_write(base + ".bak", "not valid")
		if mode != "bad_backup":
			_write(base + ".tmp", "orphan")
		var original := _hashes(base)
		var session = Session.new(path)
		check(not session.load() and _hashes(base) == original, "blocked save path only noticed after playing")
		var options: Array = session.get_recovery_options()
		check(options.size() == 1 and options[0].id == "primary" and options[0].coins == 14 and not options[0].pending, "no trusted primary option")
		check(not session.confirm_recovery("backup") and session.confirm_recovery("primary"), "wrong primary recovery authority")
		check(_archive_matches(base, original) and _hashes(base) == {"": original[""]}, "bad backup/temp not safely archived")
		check(session.checkpoint_coins(3) and Session.new(path).load(), "recovery did not restore ability to save")

func _conflicts() -> void:
	for mode in ["future_primary", "future_backup", "future_tmp", "corrupt", "orphan", "ahead", "lost_receipt"]:
		var path := directory.path_join(mode + ".json")
		var base := path + ".journey"
		var future := '{"version":2}'
		match mode:
			"future_primary":
				_write(base, future)
				_write(base + ".bak", _state(8))
			"future_backup", "future_tmp":
				_write(base, _state(10))
				_write(base + (".bak" if mode == "future_backup" else ".tmp"), future)
			"corrupt":
				_write(base, "{")
				_write(base + ".bak", "}")
			"orphan":
				_write(base + ".tmp", _state(12))
			"ahead":
				_write(base, JSON.stringify(Journey.new().to_state()))
				_write(base + ".bak", _state(37))
			"lost_receipt":
				_write(base, _state(17))
				_write(base + ".bak", _state(17, true))
		var original := _hashes(base)
		var session = Session.new(path)
		check(not session.load() and session.get_recovery_options().is_empty() and not session.failure_message.is_empty(), "unsafe candidate offered: " + mode)
		check(not session.confirm_recovery("primary") and not session.confirm_recovery("backup") and not session.checkpoint_coins(5), "untrusted state authorized writes")
		check(_hashes(base) == original, "unsafe files changed: " + mode)
	for suffix in ["", ".bak", ".tmp", "legacy"]:
		var path := directory.path_join("changed" + suffix + ".json")
		var base := path + ".journey"
		_write(base, "{broken")
		_write(base + ".bak", _state(8))
		_write(base + ".tmp", "orphan")
		var session = Session.new(path)
		check(not session.load() and session.get_recovery_options().size() == 1, "recovery race fixture")
		_write(path if suffix == "legacy" else base + suffix, '{"version":1,"cleared_chapters":[1]}' if suffix == "legacy" else "changed")
		var modified := _hashes(base)
		check(not session.confirm_recovery("backup") and _hashes(base) == modified, "confirmation ignored on-disk changes: " + suffix)

func _refresh() -> void:
	var path := directory.path_join("refresh.json")
	var base := path + ".journey"
	_write(base + ".bak", _state(52, true))
	var session := Session.new(path)
	check(not session.load() and session.get_recovery_options()[0].id == "backup", "initial backup preview")
	# Another game instance has already recovered and claimed the reward.
	var other := Session.new(path)
	check(not other.load() and other.confirm_recovery("backup") and other.claim_pending("damage"), "second instance committed recovery")
	var current := _hashes(base)
	check(not session.confirm_recovery("backup") and not session.failure_message.is_empty(), "outdated preview replayed")
	check(_hashes(base) == current and session.loop_for_chapter(3) == 0, "stale session altered the new journal")
	check(session.load() and session.get_recovery_options().is_empty() and session.failure_message.is_empty(), "recheck did not clear outdated preview")
	check(not session.has_pending_clear() and not session.claim_pending("damage"), "recheck reissues reward")
	_write(base + ".tmp", _state(600))
	check(not session.load() and session.loop_for_chapter(3) == 0 and not session.checkpoint_coins(24), "old ready state leaks through failed reload")
	var options := session.get_recovery_options()
	check(options.size() == 1 and options[0].id == "primary" and not options[0].pending and options[0].coins == 52, "backup rollback offered over committed carry")
	var before := _hashes(base)
	check(not session.confirm_recovery("backup") and session.confirm_recovery("primary"), "unable to protect active primary")
	check(_archive_matches(base, before) and _hashes(base) == current and session.journey.get_build().inherited_counts == {"damage": 3}, "primary recovery changed valid backup or lost rank")
	check(DirAccess.make_dir_absolute(base + ".tmp") == OK, "synthetic directory blocker")
	check(not session.load() and session.get_recovery_options().is_empty() and not session.failure_message.is_empty(), "unreadable temp treated as empty")
	check(DirAccess.remove_absolute(base + ".tmp") == OK and session.load(), "recheck blocked despite obstruction removed")

func _failed_publish() -> void:
	var base := directory.path_join("interrupted.json.journey")
	_write(base, "broken")
	_write(base + ".bak", _state(17, true))
	_write(base + ".tmp", _state(39))
	var original := _hashes(base)
	var store := FailedPublish.new(base)
	var journey := Journey.new()
	check(store.load_journey(journey) == Journal.LoadResult.RECOVERED and not store.save_journey(journey), "recovery preview is writable")
	check(not store.confirm_recovery("backup") and not store.interrupt, "did not reach failed publication")
	check(_hashes(base) == original and not DirAccess.dir_exists_absolute(base + ".lock"), "failed publication loses original files or leaves writer lock")
	check(store.confirm_recovery("backup") and _archive_matches(base, original), "failed recovery cannot retry")
	check(not store.save_journey(journey) and store.load_journey(journey) == Journal.LoadResult.LOADED, "recovery must reload a fresh baseline")
	check(not journey.get_pending_clear().is_empty() and journey.get_build().coins == 17, "retry promoted uncommitted progress")

func _failed_rotation() -> void:
	var path := directory.path_join("rotation.json")
	var base := path + ".journey"
	var original := Session.new(path)
	check(original.load() and original.checkpoint_coins(11) and original.checkpoint_coins(22), "rotation setup")
	var saved := Journal.file_hashes(base)
	if OS.get_name() == "Windows":
		# Another instance can inspect the primary without taking a writer lease.
		var reader := FileAccess.open(base, FileAccess.READ)
		check(reader != null, "hold read handle")
		if reader == null: return
		_run_child("rotate")
		reader.close()
		var denied := Journal.file_hashes(base)
		check(denied.primary == saved.primary and denied.backup == saved.backup and denied.temporary != "-", "read denial lost committed copies")
		check(not original.checkpoint_coins(99), "stale writer overwrote interrupted child's draft")
		var restart := Session.new(path)
		check(not restart.load() and restart.confirm_recovery("primary"), "recover interrupted rotation")
		check(restart.journey.get_build().coins == 22 and Journal.file_hashes(base) == saved, "committed balance or prior backup changed")
	var store := FailedPublish.new(base)
	var candidate := Journey.new()
	check(store.load_journey(candidate) == Journal.LoadResult.LOADED and candidate.checkpoint_coins(44), "normal save setup")
	check(not store.save_journey(candidate) and not store.interrupt, "ordinary final publication failure not exercised")
	var failed := Journal.file_hashes(base)
	check(failed.primary == saved.primary and failed.backup == saved.backup, "final publication failure lost committed copies")
	check(store.save_journey(candidate), "normal publication retry")
	var committed := Journal.file_hashes(base)
	check(committed.backup == saved.primary and committed.temporary == "-" and committed.primary == failed.temporary, "successful retry did not rotate exactly once")
	var leftover := false
	for name in DirAccess.get_files_at(directory):
		if name.begins_with(base.get_file() + ".previous-"):
			leftover = true
	check(not leftover, "rotation left a displaced backup")

func _bounds_and_unknown_lock() -> void:
	var path := directory.path_join("limits.json")
	var base := path + ".journey"
	var session := Session.new(path)
	_write(base, _state(2))
	_write(base + ".bak", "")
	_write(base + ".tmp", "x".repeat(Journal.MAX_BYTES + 1))
	var before := _hashes(base)
	check(not session.load() and session.confirm_recovery("primary"), "empty backup and slightly oversized temporary cannot be isolated")
	check(_archive_matches(base, before), "empty or oversized file not preserved")
	_write(base + ".tmp", "x".repeat(Journal.MAX_INSPECTION_BYTES + 1))
	before = _hashes(base)
	check(not session.load() and session.get_recovery_options().is_empty() and not session.confirm_recovery("primary"), "unbounded file offered for synchronous copying")
	check(_hashes(base) == before and DirAccess.remove_absolute(base + ".tmp") == OK, "oversize file was altered")
	check(session.load(), "recheck after clearing oversized fixture")
	var lock := base + ".lock"
	check(DirAccess.make_dir_absolute(lock) == OK, "unknown lock fixture")
	check(not session.checkpoint_coins(50) and not session.load() and session.get_recovery_options().is_empty(), "unknown lock silently taken over")
	check(DirAccess.dir_exists_absolute(lock) and session.failure_message.contains(".lock"), "no actionable unknown-lock guidance")
	var marker := lock.path_join("writer-123456789abcdef0")
	_write(marker, "external")
	check(not session.load() and not session.confirm_recovery("primary") and FileAccess.get_file_as_string(marker) == "external", "unknown lock marker removed")
	check(DirAccess.remove_absolute(marker) == OK and DirAccess.remove_absolute(lock) == OK and session.load(), "recheck after clearing unknown lock")

func _legacy_preview() -> void:
	var path := directory.path_join("legacy.json")
	var base := path + ".journey"
	_write(path, '{"version":1,"cleared_chapters":[1,2]}')
	var legacy_sha := FileAccess.get_sha256(path)
	var journey := Journey.new()
	check(journey.begin_pending_clear(1, 1, 17, {"damage": 1}), "pending migration fixture")
	_write(base + ".bak", JSON.stringify(journey.to_state()))
	var session := Session.new(path)
	check(not session.load() and session.get_recovery_options().is_empty(), "legacy migration would bypass unclaimed receipt")
	_write(base + ".bak", JSON.stringify(Journey.new().to_state()))
	check(not session.load() and session.get_recovery_options().size() == 1, "legacy migration preview missing")
	check(session.get_recovery_options()[0].chapter == 3 and session.confirm_recovery("backup"), "preview omits effective legacy unlocks")
	check(session.journey.get_entry().chapter == 3 and FileAccess.get_sha256(path) == legacy_sha, "recovery changed old unlocks or differed from preview")

func _child(arguments: PackedStringArray) -> void:
	if arguments.size() != 2 or arguments[0] not in ["busy", "abandon", "rotate"]:
		quit(1)
		return
	var tokens := arguments[1].split("_")
	if tokens.size() != 4 or tokens[0] != "campaign" or tokens[1] != "recovery" or not tokens[2].is_valid_int() or not tokens[3].is_valid_int():
		quit(1)
		return
	var path := ("user://" + arguments[1]).path_join("lease.json")
	var store := Journal.new(path + ".journey")
	if arguments[0] == "rotate":
		var other := Session.new(path.get_base_dir().path_join("rotation.json"))
		check(other.load() and not other.checkpoint_coins(33), "read-locked primary should reject rotation")
	elif arguments[0] == "busy":
		var status := store.load_journey(Journey.new())
		check(status == Journal.LoadResult.BUSY and not store.confirm_recovery("primary") and store._acquire_writer() == null, "concurrent process admitted")
	else:
		check(store._acquire_writer() != null, "child did not obtain writer lease")
		# Deliberately leave the marker behind on exit as a process crash would.
	if not failures:
		print(_child_marker(arguments[0]))
	quit(1 if failures else 0)

func _child_marker(mode: String) -> String:
	return "RECOVERY CHILD PASS " + mode + (" PCK" if packed else " SOURCE")

func _run_child(mode: String) -> void:
	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--audio-driver", "Dummy",
		"--main-pack" if packed else "--path", pack_path if packed else ProjectSettings.globalize_path("res://"),
		"--script", get_script().resource_path, "--quit-after", "120",
		"--", mode, directory.get_file(),
	], output, true)
	var transcript := "\n".join(output)
	var ok := status == 0 and transcript.count(_child_marker(mode)) == 1 and not transcript.contains("ERROR") and not transcript.contains("leaked")
	check(ok, "child process %s failed with exit %d" % [mode, status])
	if ok:
		print(_child_marker(mode))

func _writer_lease() -> void:
	var path := directory.path_join("lease.json")
	var base := path + ".journey"
	_write(base, _state(17))
	var writer := Session.new(path)
	check(writer.load(), "seed healthy write session")
	_write(base + ".tmp", "unowned")
	var original := _hashes(base)
	var recovering := Session.new(path)
	check(not recovering.load() and recovering.get_recovery_options().size() == 1, "blocked preview")
	var owner := Journal.new(base)
	var live := owner._acquire_writer()
	check(live != null, "first writer lock")
	_run_child("busy")
	check(not writer.checkpoint_coins(81) and not recovering.confirm_recovery("primary"), "live lease ignored")
	check(_hashes(base) == original, "live lease did not protect files")
	owner._release_writer(live)
	_run_child("abandon")
	check(DirAccess.dir_exists_absolute(base + ".lock"), "child exit did not leave a recovery marker")
	if OS.get_name() != "Windows":
		check(not recovering.load() and recovering.get_recovery_options().is_empty() and owner._acquire_writer() == null, "non-Windows lock reclaimed without OS guarantee")
		check(owner._retire_writer(owner._writer_marker()), "owned child marker cleanup")
		check(not recovering.load() and recovering.get_recovery_options().size() == 1, "recheck after marker removed")
	else:
		check(not recovering.load() and recovering.get_recovery_options().size() == 1 and DirAccess.dir_exists_absolute(base + ".lock"), "recheck writes to disk or refuses dead writer")
	check(recovering.confirm_recovery("primary") and _archive_matches(base, original), "dead owner blocks recovery")
	check(not DirAccess.dir_exists_absolute(base + ".lock") and recovering.checkpoint_coins(26), "dead lease left a permanent lock")
	check(not writer.checkpoint_coins(81), "writer loaded before recovery can replace the new generation")

func _cleanup() -> void:
	# This directory was atomically created by this process. Never recurse into unknown paths.
	for folder in DirAccess.get_directories_at(directory):
		check(folder.contains(".journey.recovery-"), "unexpected fixture folder " + folder)
		if not folder.contains(".journey.recovery-"):
			continue
		var root_path := directory.path_join(folder)
		for file in DirAccess.get_files_at(root_path):
			check(DirAccess.remove_absolute(root_path.path_join(file)) == OK, "owned archive fixture cleanup")
		check(DirAccess.remove_absolute(root_path) == OK, "owned archive folder cleanup")
	for file in DirAccess.get_files_at(directory):
		check(DirAccess.remove_absolute(directory.path_join(file)) == OK, "owned fixture cleanup")
	check(DirAccess.remove_absolute(directory) == OK, "owned directory cleanup")
