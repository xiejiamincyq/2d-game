extends SceneTree
## Controlled combat. Uses the real kill, damage, pause, HUD and encounter paths.

const Nursery = preload("res://scenes/campaign/nursery_chapter.tscn")
const Plate = preload("res://scripts/world/ReusableStepTrap.gd")
const Support = preload("TestSupport.gd")
var failures := 0
var assertions := 0
var view: SubViewport

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterCombatFeedbackTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _fixture() -> Node:
	var chapter := Nursery.instantiate()
	chapter.campaign_store_path = "user://status_feedback_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	chapter.audio_enabled = false
	chapter.run_seed = 521
	view.add_child(chapter)
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	chapter.ui.proceed_button.pressed.emit()
	check(not paused and chapter.director.state == chapter.director.State.COMBAT, "actual chapter combat")
	chapter.set_process(false)
	chapter.player.set_physics_process(false)
	chapter.director.set_process(false)
	return chapter

func _settle() -> void:
	for frame in 4:
		await process_frame

func _dispose(chapter: Node) -> void:
	check(not FileAccess.file_exists(chapter.campaign_store_path + ".journey"), "no surprise storage changes")
	paused = false
	Support.stop_audio(chapter.audio)
	chapter.free()
	await process_frame

func _kills_and_hud() -> void:
	var chapter := _fixture()
	var ui: CanvasLayer = chapter.ui
	var director: Node = chapter.director
	var hud: Control = ui.hud
	for step in 80:
		director._process(0.2)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	var actors: Array = director.get_active_enemies().duplicate()
	if actors.size() != 18:
		check(false, "actual first encounter roster")
		await _dispose(chapter)
		return
	for actor in actors:
		actor.set_physics_process(false)
	await _settle()
	check(not ui.bgm_volume_slider.is_visible_in_tree() and ui.bgm_toggle_button.is_visible_in_tree() and ui.pause_button.is_visible_in_tree(), "only mute and pause in combat")
	check(hud.grid.size.y <= 65 and hud.grid.columns == 4, "normal HUD height %s" % hud.grid.size)
	var protected_area: Control = hud.grid.get_child(0)
	var status: Control = hud.grid.get_child(1)
	var position: Vector2 = actors[0].global_position
	actors[0].global_position = view.canvas_transform.affine_inverse() * status.get_global_rect().get_center()
	hud.update_threats(1, [actors[0]], chapter.projectiles, chapter.player)
	check(status.modulate.a < 0.4 and protected_area.modulate.a == 1 and hud.grid.get_child(3).modulate.a == 1, "incoming threat fades only non-critical stats")
	actors[0].global_position = position
	hud.update_threats(1, [], chapter.projectiles, chapter.player)
	check(status.modulate.a == 1, "stats restore after threat leaves")
	var shot := Projectile.new()
	shot.target_group = &"enemies"
	chapter.projectiles.add_child(shot)
	shot.global_position = view.canvas_transform.affine_inverse() * status.get_global_rect().get_center()
	hud.update_threats(1, [], chapter.projectiles, chapter.player)
	check(status.modulate.a == 1, "friendly projectiles never hide progression")
	shot.target_group = &"player"
	hud.update_threats(1, [], chapter.projectiles, chapter.player)
	check(status.modulate.a < 0.4, "hostile projectile reveals its position")
	shot.free()
	# Seed 521 has at least fourteen pursuers. Verify the weighted boundary
	# on real deaths without depending on the randomized portal order.
	actors.sort_custom(func(a: Node, b: Node) -> bool: return a.kind < b.kind)
	for i in 14:
		actors[i].take_damage(1e9, &"fixture")
	check(chapter.kills == 14 and chapter.overdrive_charge == 98 and not chapter.overdrive_active, "14 pursuers give exactly 98")
	actors[14].take_damage(1e9, &"fixture")
	check(chapter.kills == 15 and chapter.combo == 15 and chapter.overdrive_active and chapter.player.overdrive_active, "natural threshold on real deaths")
	await _settle()
	check(hud.combo_label.text == "连杀 x15" and hud.overdrive_detail.text.contains("2.9s") and hud.overdrive_detail.text.contains("无敌") and hud.overdrive_detail.is_visible_in_tree(), "fifteen-kill message cannot overwrite boost")
	check(not hud.combo_panel.get_global_rect().intersects(hud.overdrive_panel.get_global_rect()) and hud.combo_panel.get_global_rect().position.y > view.size.y * 0.7, "readable bottom row")
	chapter._process(0.5)
	check(is_equal_approx(chapter.overdrive_charge, 83.0) and hud.overdrive_detail.text.contains("2.4s"), "timer follows real combat clock")
	for i in range(15, actors.size()):
		actors[i].take_damage(1e9, &"fixture")
	await _settle()
	director._process(0.0)
	check(director.state == director.State.COLLECT, "collection exists")
	for i in 29:
		director._process(0.1)
		chapter._process(0.1)
	check(hud.collection_label.text.contains("超载计时暂停") and hud.collection_panel.visible, "collection explains preserved time")
	check(chapter.overdrive_active and is_equal_approx(chapter.overdrive_charge, 83.0) and hud.overdrive_detail.text.contains("2.4s"), "collection did not eat boost")
	director._process(0.11)
	check(paused and ui.settlement_screen.visible and not chapter.player.overdrive_active, "real pause clears live modifiers")
	ui.settlement_screen.offer_buttons[0].pressed.emit()
	ui.settlement_screen.close_button.pressed.emit()
	check(not paused and chapter.player.overdrive_active and chapter.player.is_damage_immune() and director.encounter_index == 1, "next fight restores remaining boost")
	ui.pause_button.pressed.emit()
	check(paused and ui.bgm_volume_slider.is_visible_in_tree() and ui.bgm_volume_slider.size.y >= 44, "pause exposes volume")
	ui.bgm_volume_slider.value = 27
	check(is_equal_approx(chapter.audio.bgm_volume_linear, 0.27) and ui.volume_caption.text.contains("27%"), "pause volume reaches actual audio")
	check(ui.get_node(ui.bgm_volume_slider.focus_next) == ui.pause_mute_button, "pause Tab reaches mute after volume")
	ui.pause_mute_button.pressed.emit()
	check(chapter.audio.bgm_muted and ui.bgm_toggle_button.button_pressed and ui.volume_caption.text.contains("静音"), "mute is shared between pause, HUD and actual audio")
	ui.bgm_volume_slider.value = 35
	check(chapter.audio.bgm_muted and is_equal_approx(chapter.audio.bgm_volume_linear, 0.35), "adjusting a muted slider does not unmute")
	ui.pause_mute_button.pressed.emit()
	check(not chapter.audio.bgm_muted and not ui.bgm_toggle_button.button_pressed and ui.volume_caption.text.contains("35%") and not ui.volume_caption.text.contains("静音"), "restored music keeps adjusted level")
	chapter._process(20.0)
	check(chapter.overdrive_charge == 83 and not chapter.player.overdrive_active, "manual pause freezes clock")
	ui.resume_button.pressed.emit()
	check(chapter.player.overdrive_active and not ui.bgm_volume_slider.is_visible_in_tree(), "resume restores combat layout")
	chapter._process(2.5)
	check(not chapter.overdrive_active and not chapter.player.overdrive_active and not hud.overdrive_detail.visible and not chapter.player.is_damage_immune(), "timer expiry removes immunity and hint")
	await _dispose(chapter)

func _last_hit() -> void:
	var chapter := _fixture()
	var target: Node2D = chapter.player
	target.shield = 4
	target.health.current_health = 6
	var plate := Plate.new()
	chapter.map.add_child(plate)
	plate.position = target.position
	plate.target_player = target
	plate.set_active(true)
	plate._physics_process(0)
	plate._physics_process(plate.WARNING_SECONDS)
	var ui: CanvasLayer = chapter.ui
	check(chapter.director.state == chapter.director.State.FAILED and paused and ui.flow_root.visible, "real pressure plate death")
	check(ui.flow_description.text.contains("压板") and ui.flow_description.text.contains("橙圈") and ui.flow_description.text.contains("护盾抵消 4") and ui.flow_description.text.contains("实际扣血 6"), "actionable source, actual shield/health and dodge cue")
	check(ui.flow_description.text.contains("金币") and ui.flow_description.text.contains("继承") and ui.replay_button.has_focus(), "death keeps checkpoint explanation and retry")
	await _settle()
	check(Rect2(Vector2.ZERO, view.size).encloses(ui.flow_panel.get_global_rect()), "death panel in view")
	await _dispose(chapter)

func _run() -> void:
	for extent in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		view = SubViewport.new()
		view.size = extent
		view.world_2d = World2D.new()
		root.add_child(view)
		await _kills_and_hud()
		await _last_hit()
		view.free()
		await process_frame
	if failures == 0:
		print("TEST PASS: ChapterCombatFeedbackTest %d" % assertions)
	quit(1 if failures else 0)
