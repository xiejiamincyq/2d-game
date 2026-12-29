extends "NurseryChapterTest.gd"
## Real settlement, accepted lethal damage, UI, disk and shutdown. Intercept
## only process termination; a separate fault case withholds the death handoff.
const Session = preload("res://scripts/systems/CampaignSession.gd")
const Nursery = preload("res://scripts/campaign/NurseryChapter.gd")

class CloseProbe extends Nursery:
	var exits: Array[int] = []
	func _finish_close(code: int) -> void:
		exits.append(code)

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignBossCloseTest " + message)

func _close_twice(chapter: CloseProbe) -> void:
	chapter.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	chapter.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func _case(mode: String) -> void:
	var path := "user://boss_close_%d_%s.json" % [OS.get_process_id(), Crypto.new().generate_random_bytes(8).hex_encode()]
	var journal := path + ".journey"
	for suffix in ["", ".bak", ".tmp"]:
		check(not FileAccess.file_exists(journal + suffix), "unique synthetic profile")
	if failures: return
	var chapter := CloseProbe.new()
	chapter.campaign_store_path = path
	chapter.run_seed = 521
	chapter.audio_enabled = false
	root.add_child(chapter)
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	await _battle(chapter)
	await _battle(chapter)
	chapter.ui.supply_button.pressed.emit()
	check(Support.claim_chapter_finale(chapter), "real finale not completed")
	var boss = chapter.director.get_active_boss()
	boss.attack_director.advance(1.4)
	boss._update_entrance_reveal()
	var expected: int = chapter.growth.coins + boss.coin_value
	var blocker := journal + ".tmp"
	match mode:
		"before_credit":
			boss.health.died.connect(func() -> void: _close_twice(chapter), CONNECT_ONE_SHOT)
		"before_clear":
			chapter.director.boss_defeated.connect(func(_boss: Node) -> void: _close_twice(chapter), CONNECT_ONE_SHOT)
		"blocked":
			check(DirAccess.make_dir_absolute(blocker) == OK, "reserve synthetic write blocker")
		"timeout":
			# Lose only the final notification. No forged HP, clear or receipt.
			var handoff: Callable = chapter.director._on_boss_tree_exiting.bind(boss)
			check(boss.tree_exiting.is_connected(handoff), "real death handoff attached")
			boss.tree_exiting.disconnect(handoff)
	check(boss.take_damage(1e9, &"test") and boss.is_queued_for_deletion(), "real lethal hit")
	check(chapter.director.boss_defeat_pending and chapter.growth.coins == expected, "kill accepted once")
	if mode not in ["before_credit", "before_clear"]:
		_close_twice(chapter)
	check(not chapter.leaving and chapter.exits.is_empty(), mode + ": left before clear")
	if mode in ["blocked", "timeout"]:
		var deadline := Time.get_ticks_msec() + 4000
		while not chapter.ui.discard_button.is_visible_in_tree() and chapter.exits.is_empty() and Time.get_ticks_msec() < deadline:
			await process_frame
		check(paused and not chapter.leaving and chapter.ui.retry_save_button.has_focus(), mode + ": no bounded retry")
		check(not FileAccess.file_exists(journal), "partial checkpoint substituted for receipt")
		chapter.ui.discard_button.pressed.emit()
		chapter.ui.cancel_button.pressed.emit()
		check(not chapter.leaving and chapter.ui.retry_save_button.has_focus(), "discard cancellation lost retry")
		if mode == "blocked":
			check(DirAccess.remove_absolute(blocker) == OK, "remove owned blocker")
			chapter.ui.retry_save_button.pressed.emit()
		else:
			check(chapter.ui.flow_description.text.contains("通关"), "timeout needs useful explanation")
			chapter.ui.discard_button.pressed.emit()
			chapter.ui.confirm_button.pressed.emit()
	for frame in 120:
		if not chapter.exits.is_empty(): break
		await process_frame
	_close_twice(chapter)
	check(chapter.leaving and chapter.exits == [0] and chapter.audio.is_shutdown_complete(), mode + ": expected one drained exit")
	var fresh := Session.new(path)
	check(fresh.load(), mode + ": profile unreadable")
	if mode == "timeout":
		check(not FileAccess.file_exists(journal) and not fresh.has_pending_clear(), "timeout invented a reward")
	else:
		check(fresh.has_pending_clear() and fresh.journey.get_build().coins == expected, mode + ": omitted receipt or wrong balance")
		var choices := fresh.journey.get_pending_choices()
		check(not choices.is_empty(), "pending choices preserved")
		if not choices.is_empty():
			var card := String(choices[0].id)
			check(fresh.claim_pending(card) and not fresh.claim_pending(card), "grant must be single-use")
			var next := Session.new(path)
			check(next.load() and next.journey.get_entry().chapter == 2 and next.journey.get_build().inherited_counts.get(card) == 1, "restart lost progress")
	await _dispose(chapter)
	check(Support.cleanup_journey_fixture(path), "owned fixture cleanup")

func _run() -> void:
	for mode in ["queued", "before_credit", "before_clear", "blocked", "timeout"]:
		await _case(mode)
		if failures: break
	if not failures:
		print("TEST PASS: CampaignBossCloseTest %d" % assertions)
	quit(1 if failures else 0)
