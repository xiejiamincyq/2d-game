extends SceneTree
## Drive the actual tent with disposable files, including a pending boss receipt.

const Main = preload("res://scripts/Main.gd")
const Session = preload("res://scripts/systems/CampaignSession.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")
const Support = preload("TestSupport.gd")
var failures := 0
var assertions := 0
var folder := "user://recovery_menu_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignRecoveryMenuTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _open(path: String) -> Node:
	var game := Main.new()
	game.audio_enabled = false
	game.campaign_store_path = path
	root.add_child(game)
	return game

func _close(game: Node) -> void:
	Support.stop_audio(game.audio)
	game.free()

func _run() -> void:
	if DirAccess.make_dir_absolute(folder) != OK:
		check(false, "fresh private test directory")
		quit(1)
		return
	var path := folder.path_join("campaign.json")
	var journey := path + ".journey"
	var game = _open(path)
	check(game.ui.start_screen.start_button.text.begins_with("开始旅程") and not FileAccess.file_exists(journey), "fresh label, no write")
	_close(game)
	var session := Session.new(path)
	check(session.load() and session.record_defeat(1, 1, 72, {"damage": 1}), "pending fixture")
	check(session.claim_pending("damage"), "backup is pending")
	_write(journey, "damaged")
	var original := Journal.file_hashes(journey)
	game = _open(path)
	var menu = game.ui.start_screen
	check(not game.campaign_storage_ok and menu.start_button.disabled and menu.recovery_button.visible, "blocked entry")
	menu.recovery_requested.emit("backup")
	check(Journal.file_hashes(journey) == original, "hidden recovery cannot commit")
	menu.recovery_button.pressed.emit()
	var recovery = menu.recovery
	check(menu.page == menu.Page.RECOVERY and menu.back_button.has_focus(), "Back is the default")
	check(recovery.preview.text.contains("第 1 轮第 1 关") and recovery.preview.text.contains("72 金币") and recovery.preview.text.contains("待领取") and recovery.preview.text.contains("UTC"), "actual backup progress and date")
	check(recovery.confirm.text.contains("恢复备份") and not recovery.confirm.disabled, "explicit opt-in")
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for extent in [Vector2(960, 540), Vector2(1280, 720), Vector2(1920, 1080)]:
		menu.size = extent
		menu.apply_viewport_size(extent)
		await process_frame
		await process_frame
		for control in menu.get_active_controls():
			check(Rect2(Vector2.ZERO, extent).encloses(control.get_global_rect()), "recovery bounds " + control.name)
			if control is Button:
				check(control.size.y >= 44 and control.focus_mode == Control.FOCUS_ALL, "keyboard and pointer target")
	menu.back_button.pressed.emit()
	recovery.confirm.pressed.emit()
	check(not game.restarting and Journal.file_hashes(journey) == original and DirAccess.get_directories_at(folder).is_empty(), "cancel is read-only")
	menu.recovery_button.pressed.emit()
	_write(journey, "changed by another process")
	var changed := Journal.file_hashes(journey)
	recovery.confirm.pressed.emit()
	check(not game.campaign_storage_ok and menu.page == menu.Page.RECOVERY and not recovery.confirm.visible, "stale choice requires a new preview")
	check(changed == Journal.file_hashes(journey) and not game.restarting, "stale confirmation wrote nothing")
	recovery.recheck.pressed.emit()
	check(menu.back_button.has_focus() and recovery.confirm.visible and not recovery.confirm.disabled, "recheck refreshes opt-in")
	recovery.confirm.pressed.emit()
	check(game.campaign_storage_ok and menu.page == menu.Page.COVER and menu.start_button.text.contains("领取"), "resume receipt without auto-launch")
	check(game.campaign_session.has_pending_clear() and not game.restarting and FileAccess.get_sha256(journey) == original.backup, "actual pending backup restored")
	recovery.confirm.pressed.emit()
	var archives := DirAccess.get_directories_at(folder)
	check(archives.size() == 1 and archives[0].contains(".recovery-"), "exactly one archive")
	if archives.size() == 1:
		var archived := folder.path_join(archives[0])
		check(FileAccess.get_sha256(archived.path_join("primary.json")) == changed.primary and FileAccess.get_sha256(archived.path_join("backup.json")) == changed.backup, "both original files preserved")
	check(game.campaign_session.claim_pending("damage"), "redeem once")
	_close(game)
	_write(journey + ".tmp", "untrusted bytes")
	var stale := Journal.file_hashes(journey)
	game = _open(path)
	menu = game.ui.start_screen
	menu.recovery_button.pressed.emit()
	check(menu.recovery.confirm.text.contains("保留主档") and not game.campaign_storage_ok, "unknown temp stops launch before combat")
	menu.recovery.confirm.pressed.emit()
	check(game.campaign_storage_ok and menu.start_button.text.contains("继续旅程") and menu.start_button.text.contains("第2关"), "keep committed progress")
	check(FileAccess.get_sha256(journey) == stale.primary and not FileAccess.file_exists(journey + ".tmp"), "untrusted temp not promoted")
	var kept := false
	for name in DirAccess.get_directories_at(folder):
		var temp := folder.path_join(name).path_join("temporary.json")
		if FileAccess.file_exists(temp) and FileAccess.get_sha256(temp) == stale.temporary:
			kept = true
	check(kept and not game.campaign_session.claim_pending("damage"), "archived temp and no duplicate claim")
	_close(game)
	_write(journey + ".tmp", '{"version":44}')
	var future := Journal.file_hashes(journey)
	game = _open(path)
	menu = game.ui.start_screen
	menu.recovery_button.pressed.emit()
	check(not menu.recovery.confirm.visible and menu.recovery.reason.text.contains("版本"), "unknown version has no destructive choice")
	menu.recovery.recheck.pressed.emit()
	check(not game.campaign_storage_ok and Journal.file_hashes(journey) == future, "reload preserves unsupported files")
	check(DirAccess.remove_absolute(journey + ".tmp") == OK, "remove only test blocker")
	menu.recovery.recheck.pressed.emit()
	check(game.campaign_storage_ok and menu.page == menu.Page.COVER and menu.start_button.has_focus(), "safe recheck after external repair")
	_close(game)
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("campaign.json.journey.recovery-"):
			continue
		var archive := folder.path_join(name)
		for member in ["primary.json", "backup.json", "temporary.json"]:
			var saved := archive.path_join(member)
			if FileAccess.file_exists(saved):
				check(DirAccess.remove_absolute(saved) == OK, "remove owned archived fixture")
		check(DirAccess.remove_absolute(archive) == OK, "remove empty test archive")
	for suffix in ["", ".bak"]:
		check(DirAccess.remove_absolute(journey + suffix) == OK, "remove owned synthetic journey")
	check(DirAccess.remove_absolute(folder) == OK, "owned fixtures cleaned")
	await process_frame
	if failures == 0:
		print("TEST PASS: CampaignRecoveryMenuTest %d" % assertions)
	quit(1 if failures else 0)
