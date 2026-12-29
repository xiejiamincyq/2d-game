extends SceneTree
## Real keyboard/pointer decisions with controlled lethal damage between menus.
const Nursery := preload("res://scenes/campaign/nursery_chapter.tscn")
const Support := preload("TestSupport.gd")
var assertions := 0
var failures := 0
var view: SubViewport
var _watch: Node
var _decisions: Array[String] = []

func _process(_delta: float) -> bool:
	if is_instance_valid(_watch):
		var ui: CanvasLayer = _watch.ui
		var key := ""
		if ui.flow_root.visible:
			key = ui.flow_title.text
		elif ui.settlement_screen.visible:
			key = "shop-%d" % _watch.director.reward_transaction
		if not key.is_empty() and (_decisions.is_empty() or _decisions.back() != key):
			_decisions.append(key)
	return false

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterBriefingFlowTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _settle_layout() -> void:
	await process_frame
	await process_frame
	await process_frame

func _click(button: Button) -> void:
	await _settle_layout()
	var rect := button.get_global_rect()
	check(button.is_visible_in_tree() and not button.disabled and Rect2(Vector2.ZERO, view.size).encloses(rect), "action is available " + button.text)
	var point := rect.get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	view.push_input(motion, true)
	for down in [true, false]:
		var press := InputEventMouseButton.new()
		press.position = point
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		view.push_input(press, true)
		await process_frame

func _enter() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = KEY_ENTER
		view.push_input(event, true)
		await process_frame

func _clear(chapter: Node) -> void:
	var director: Node = chapter.director
	check(not paused and director.state == director.State.COMBAT and not chapter.ui.flow_root.visible, "confirmed stage starts immediately")
	chapter.director.set_process(false)
	for step in 100:
		director._process(0.25)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	check(not director.get_active_enemies().is_empty() and director.spawn_queue.is_empty() and director.active_portals.is_empty(), "all actual actors spawned")
	for enemy in director.get_active_enemies().duplicate():
		enemy.set_physics_process(false)
		enemy.take_damage(1e9, &"controlled_fixture")
	await process_frame
	await process_frame
	director._process(0)
	director._process(3.1)
	await _settle_layout()
	check(director.state == director.State.REWARD and paused, "one real reward per encounter")

func _reward(chapter: Node, next_action: String) -> void:
	var screen: Control = chapter.ui.settlement_screen
	await _settle_layout()
	check(screen.is_visible_in_tree() and screen.close_button.disabled and screen.close_button.text.contains(next_action), "explicit next action " + next_action)
	var area := Rect2(Vector2.ZERO, view.size)
	check(area.encloses(screen.panel.get_global_rect()) and screen.panel.get_global_rect().encloses(screen.close_button.get_global_rect()), "pinned action inside physical panel")
	if screen.next_hint.visible:
		check(screen.panel.get_global_rect().encloses(screen.next_hint.get_global_rect()) and not screen.next_hint.get_global_rect().intersects(screen.close_button.get_global_rect()), "readable warning and action")
	check(screen.offer_buttons[0].has_focus(), "fresh reward has a visible free selection")
	for card in screen.offer_buttons:
		check(screen.chapter_scroll.get_global_rect().encloses(card.get_global_rect()), "seed 521 shows every offer before scrolling " + next_action + " " + card.text.get_slice("\n", 0))
	var claimed_label: String = screen.current_offers[0].label
	var original: int = chapter.growth.coins
	await _enter()
	await _settle_layout()
	check(chapter.growth.settlement_reward_claimed and chapter.growth.coins == original and screen.close_button.has_focus(), "Enter claims once and does not aim at a paid purchase")
	check(not screen.close_button.disabled and paused, "choosing a card does not start the next fight")
	check(screen.hint_label.text.contains(claimed_label) and not chapter.ui.toast_panel.visible, "selection notice stays on the shop, clear of the next fight")
	for card in screen.offer_buttons:
		check(screen.chapter_scroll.get_global_rect().encloses(card.get_global_rect()), "seed 521 shows every price at once " + next_action)
	if next_action == "迎战首领":
		check(screen.next_hint.is_visible_in_tree() and screen.next_hint.text.contains("种雨") and screen.next_hint.text.contains("0.65") and chapter.director.get_active_boss() == null, "attack cues before the explicit start")
	if next_action == "第二场":
		check(screen.next_hint.text.contains(chapter.director.encounters[1].name), "next encounter preview")
		await _enter()
	else:
		await _click(screen.close_button)

func _journey(risk: bool, extent: Vector2i) -> void:
	view = SubViewport.new()
	view.size = extent
	view.world_2d = World2D.new()
	root.add_child(view)
	view.notify_mouse_entered()
	var path := "user://briefing_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var chapter := Nursery.instantiate()
	chapter.campaign_store_path = path
	chapter.run_seed = 521
	chapter.audio_enabled = false
	_decisions.clear()
	_watch = chapter
	view.add_child(chapter)
	var ui: CanvasLayer = chapter.ui
	var director: Node = chapter.director
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	chapter.player.set_physics_process(false)
	await _settle_layout()
	check(ui.proceed_button.has_focus() and ui.flow_description.text.contains("右键") and ui.flow_description.text.contains("橙圈") and ui.flow_description.text.contains("掩体") and not ui.flow_description.text.contains("种子"), "short first briefing")
	await _click(ui.details_button)
	check(ui.flow_description.text.contains("521") and ui.flow_description.text.contains("0.5") and Rect2(Vector2.ZERO, extent).encloses(ui.flow_panel.get_global_rect()), "optional exact briefing in bounds")
	await _click(ui.details_button)
	await _click(ui.proceed_button)
	await _clear(chapter)
	await _reward(chapter, "第二场")
	check(director.encounter_index == 1 and chapter.player.spawn_input_guard_active, "no second intro or input leakage")
	await _clear(chapter)
	await _reward(chapter, "选择路线")
	check(paused and director.state == director.State.ROUTE and ui.supply_button.has_focus() and ui.risk_button.text.contains("立即进入"), "explicit route and safe focus")
	if risk:
		await _click(ui.risk_button)
		check(director.encounter_index == 2 and chapter.player.spawn_input_guard_active, "voluntary risk starts directly")
		await _clear(chapter)
		await _reward(chapter, "35 金币")
	else:
		await _click(ui.supply_button)
	check(chapter.growth.get_settlement_state().stage_kind == "boss_prep", "final shop, never a skipped reward")
	await _reward(chapter, "迎战首领")
	check(director.state == director.State.BOSS and director.get_active_boss() != null and not paused and not ui.flow_root.visible and not ui.settlement_screen.visible and chapter.player.spawn_input_guard_active, "one confirmed Boss entrance")
	check(_decisions.size() == (6 if risk else 5) and not FileAccess.file_exists(path + ".journey"), "wrong number of visible decisions or early progress: %s" % [_decisions])
	_watch = null
	paused = false
	Support.stop_audio(chapter.audio)
	view.free()
	await process_frame

func _run() -> void:
	var definitions := preload("res://scripts/campaign/ChapterRunDefinitions.gd")
	for area in range(1, 7):
		var policy: Dictionary = definitions.get_definition(area)
		check("补给后进入首领前整备" in policy.route and policy.risk_name in policy.route and "工坊" in policy.route, "all routes describe the next step in area %d" % area)
	await _journey(false, Vector2i(960, 540))
	await _journey(true, Vector2i(1280, 720))
	if not failures:
		print("TEST PASS: ChapterBriefingFlowTest %d" % assertions)
	quit(1 if failures else 0)
