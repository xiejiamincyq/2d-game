extends SceneTree
## Intercept only process termination. The game, storage, UI and audio drain are real.
const Support = preload("TestSupport.gd")
const Session = preload("res://scripts/systems/CampaignSession.gd")
const Nursery = preload("res://scripts/campaign/NurseryChapter.gd")

class CloseProbe extends Nursery:
	var exits: Array[int] = []
	func _finish_close(code: int) -> void:
		exits.append(code)

var assertions := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignCloseFailureTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for discard in [false, true]:
		var path := "user://close_failure_%s_%s.json" % [OS.get_process_id(), Time.get_ticks_usec()]
		var block := path + ".journey.tmp"
		var chapter := CloseProbe.new()
		chapter.campaign_store_path = path
		chapter.audio_enabled = false
		root.add_child(chapter)
		chapter.spawn_coins(chapter.player.position, 37)
		chapter.pickups.get_child(0)._try_collect()
		await process_frame
		check(chapter.growth.coins == 37, "real balance")
		chapter.ui.discard_and_quit_requested.emit()
		check(not chapter.leaving, "no discard without a write failure")
		check(DirAccess.make_dir_absolute(block) == OK, "owned empty write blocker")
		for attempt in 2:
			chapter.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			await process_frame
			check(paused and not chapter.leaving and chapter.exits.is_empty() and chapter.ui.retry_save_button.has_focus(), "close stays open for retry")
			check(chapter._pending_exit.quit_app and chapter.ui.retry_save_button.text.contains("退出游戏"), "preserve original intent")
			check(not FileAccess.file_exists(path + ".journey"), "no fabricated save")
		chapter.ui.discard_button.pressed.emit()
		check(chapter.ui.cancel_button.has_focus() and chapter.ui.confirm_description.text.contains("丢失"), "safe choice and explicit loss")
		chapter.ui.cancel_button.pressed.emit()
		check(chapter.ui.retry_save_button.has_focus() and not chapter.leaving, "cancel preserves retry")
		chapter.ui.confirm_button.pressed.emit()
		check(not chapter.leaving, "old confirmation cannot escape the modal")
		if discard:
			chapter.ui.discard_button.pressed.emit()
			chapter.ui.confirm_button.pressed.emit()
			check(DirAccess.dir_exists_absolute(block) and not FileAccess.file_exists(path + ".journey"), "explicit discard preserves original files")
			check(DirAccess.remove_absolute(block) == OK, "remove owned blocker after discard")
		else:
			check(DirAccess.remove_absolute(block) == OK, "remove owned blocker before retry")
			chapter.ui.retry_save_button.pressed.emit()
		for frame in 360:
			if not chapter.exits.is_empty():
				break
			await process_frame
		chapter.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		check(chapter.leaving and chapter.exits == [0] and chapter.audio.is_shutdown_complete(), "one clean audio-drained exit")
		var session := Session.new(path)
		check(session.load() and session.journey.get_build().coins == (0 if discard else 37) and session.journey.to_state().cleared_stage == 0, "checkpoint or explicit discard")
		paused = false
		chapter.free()
		await process_frame
		check(Support.cleanup_journey_fixture(path), "remove owned test checkpoint")
	if not failures:
		print("TEST PASS: CampaignCloseFailureTest %d" % assertions)
	quit(1 if failures else 0)
