extends "NurseryChapterTest.gd"
## Controlled real Boss death, save failure, Back and restoration; not human victory.
const Session = preload("res://scripts/systems/CampaignSession.gd")

func check(ok: bool,message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignPendingRewardRecoveryTest "+message)

func _run() -> void:
	var owned := "user://pending_recovery_%d.json" % OS.get_process_id()
	check(not FileAccess.file_exists(owned+".journey"),"unique isolated checkpoint")
	var chapter := _fixture(load("res://scenes/campaign/nursery_chapter.tscn"),owned)
	for frame in 360:
		if not chapter.player.is_entrance_active(): break
		await process_frame
	await _battle(chapter)
	await _battle(chapter)
	chapter.ui.supply_button.pressed.emit()
	check(Support.claim_chapter_finale(chapter),"actual finale reward")
	var boss: Node = chapter.director.get_active_boss()
	for frame in 360:
		if boss.entrance_resolved: break
		await process_frame
	check(DirAccess.make_dir_absolute(owned+".journey.tmp")==OK,"owned save failure blocker")
	check(boss.take_damage(1e9,&"test"),"real accepted Boss death")
	await process_frame
	await process_frame
	check(chapter._clear_received and not chapter._receipt_saved,"receipt save genuinely failed")
	chapter.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(not chapter.leaving and chapter.ui.retry_save_button.has_focus() and chapter._pending_exit.quit_app, "OS close silently discarded the failed Boss receipt")
	check(chapter.ui.flow_description.text.contains("通关记录") and chapter.ui.discard_button.is_visible_in_tree(), "uncommitted clear warning")
	check(DirAccess.remove_absolute(owned+".journey.tmp")==OK,"owned empty blocker cleanup")
	# Back after a transient failure must retry the victory receipt, not merely coins.
	chapter.ui.return_button.pressed.emit()
	await process_frame
	await process_frame
	var tent = current_scene
	var fresh := Session.new(owned)
	check(fresh.load() and fresh.has_pending_clear(),"Back discarded accepted unsaved Boss reward")
	check(tent.get_script().resource_path=="res://scripts/Main.gd","actual Back did not return tent")
	if not fresh.has_pending_clear():
		await _dispose(tent)
		check(Support.cleanup_journey_fixture(owned),"owned failed fixture cleanup")
		quit(1)
		return
	tent.ui.start_requested.emit()
	await process_frame
	await process_frame
	var recovered = current_scene
	check(recovered!=tent and recovered._resuming_reward and recovered.player==null and recovered.director==null,"recovery invents a fresh Boss combat")
	check(recovered.ui.carry_selector.visible and recovered.ui.next_button.disabled,"pending restored navigation bypass")
	var card: Dictionary = recovered.ui.carry_selector.get_item_metadata(1)
	var receipt_hash := FileAccess.get_sha256(owned + ".journey")
	recovered.ui.carry_selector.select(1)
	recovered.ui.carry_selector.item_selected.emit(1)
	check(recovered.ui.confirm_button.is_visible_in_tree() and recovered.session.has_pending_clear(), "restored preview bypassed confirmation")
	recovered.ui.cancel_button.pressed.emit()
	check(recovered.ui.carry_selector.has_focus() and FileAccess.get_sha256(owned + ".journey") == receipt_hash, "cancel altered the pending receipt")
	recovered.ui.carry_selector.select(1)
	recovered.ui.carry_selector.item_selected.emit(1)
	check(DirAccess.make_dir_absolute(owned + ".journey.tmp") == OK, "controlled claim failure blocker")
	recovered.ui.confirm_button.pressed.emit()
	check(not recovered.clear_saved and recovered.ui.retry_save_button.has_focus(), "failed inheritance requires visible retry")
	check(recovered.session.has_pending_clear() and FileAccess.get_sha256(owned + ".journey") == receipt_hash, "failed confirmation lost the receipt")
	check(DirAccess.remove_absolute(owned + ".journey.tmp") == OK, "claim blocker cleanup")
	recovered.ui.retry_save_button.pressed.emit()
	recovered.ui.confirm_button.pressed.emit()
	check(recovered.clear_saved and not recovered.session.has_pending_clear(),"restored real UI choice cannot commit")
	check(recovered.ui.flow_description.text.contains(String(card.label).trim_suffix(" · 继承一级")) and recovered.ui.next_button.has_focus(), "saved reward identity or next action missing")
	check(recovered.session.journey.get_build().inherited_counts=={card.id:1},"restoration grants wrong ability count")
	recovered.ui.next_button.pressed.emit()
	await process_frame
	await process_frame
	var second = current_scene
	check(second._chapter_number()==2 and second.growth.upgrade_counts=={card.id:1},"restored next chapter loses inherited reward")
	await _dispose(second)
	check(Support.cleanup_journey_fixture(owned),"owned journal cleanup")
	# A pending second rank must preview the saved rank, not the higher temporary build.
	var ranked_path := "user://pending_rank_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var ranked := Session.new(ranked_path)
	check(ranked.load() and ranked.record_defeat(1, 1, 15, {"damage": 1}) and ranked.claim_pending("damage"), "owned rank fixture")
	check(ranked.record_defeat(1, 2, 30, {"damage": 4}), "owned second receipt")
	var resumed := _fixture(load("res://scenes/campaign/foundry_chapter.tscn"), ranked_path)
	resumed.ui.carry_selector.select(1)
	resumed.ui.carry_selector.item_selected.emit(1)
	check(resumed.ui.confirm_description.text.contains("1 → 2") and resumed.session.has_pending_clear(), "preview used temporary rank instead of the saved rank")
	resumed.ui.confirm_button.pressed.emit()
	check(resumed.session.journey.get_build().inherited_counts == {"damage": 2}, "preview and committed rank differ")
	await _dispose(resumed)
	check(Support.cleanup_journey_fixture(ranked_path), "owned rank journal cleanup")
	if not failures: print("TEST PASS: CampaignPendingRewardRecoveryTest %d"%assertions)
	quit(1 if failures else 0)
