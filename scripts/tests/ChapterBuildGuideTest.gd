extends SceneTree
## Real chapter menus, keyboard and pointer dispatch. Spawn timing and enemy
## deaths are controlled. Only the isolated synthetic journal is ever loaded.
const Nursery = preload("res://scenes/campaign/nursery_chapter.tscn")
const Support = preload("TestSupport.gd")
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")
const Guide = preload("res://scripts/ui/CampaignFieldGuide.gd")

var view: SubViewport
var chapter: Node
var ui: Node
var director: Node
var guide: Guide
var checks := 0
var failures := 0
var exits := 0
var returns := 0
var claims := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterBuildGuideTest " + message)
	return ok

func frames() -> void:
	for tick in 4:
		await process_frame

func click(button: Button) -> void:
	if not check(button.is_visible_in_tree() and not button.disabled and Rect2(Vector2.ZERO, view.size).encloses(button.get_global_rect()), "reachable " + button.text):
		return
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	view.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		view.push_input(event, true)
	await frames()

func keyboard(code: Key, down: bool, repeated := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = repeated
	view.push_input(event, true)

func key(code: Key) -> void:
	keyboard(code, true)
	await process_frame
	keyboard(code, false)
	await frames()

func clear_combat() -> void:
	check(director.state == director.State.COMBAT and not paused, "combat started")
	for step in 150:
		director._process(0.25)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	check(not director.get_active_enemies().is_empty(), "actual actors present")
	for actor in director.get_active_enemies().duplicate():
		actor.take_damage(1.0e9, &"controlled_fixture")
	await frames()
	director._process(0)
	director._process(3.1)
	await frames()
	check(director.state == director.State.REWARD and paused and not ui.build_button.is_visible_in_tree(), "regular shop intact")

func verify_layout() -> void:
	var area := Rect2(Vector2.ZERO, view.size)
	var panel := guide.get_global_rect()
	check(area.encloses(panel), "guide inside viewport %s" % view.size)
	for label: Label in [guide.heading, guide.details, guide.rule, guide.summary]:
		check(panel.encloses(label.get_global_rect()) and label.get_visible_line_count() == label.get_line_count(), "unclipped " + label.text)
	var active := guide.focus_targets()
	active.append(ui.build_back)
	for control in active:
		check(panel.encloses(control.get_global_rect()) and control.size.y >= 44, "reachable " + control.name)
		check(control.get_node(control.focus_next) in active and control.get_node(control.focus_previous) in active, "focus stays inside the guide")

func back_key(code: Key) -> void:
	var previous := returns
	keyboard(code, true)
	await process_frame
	keyboard(code, true, true)
	await process_frame
	keyboard(code, false)
	await frames()
	check(not guide.visible and ui.build_button.has_focus() and ui.flow_panel.is_visible_in_tree(), "guide returns focus to its launcher")
	check(paused and chapter.manually_paused and exits == 0 and returns == previous and not ui.confirm_panel.visible, "no leave or resume through held key")

func second_encounter(earned: Dictionary) -> void:
	await click(ui.hud.pause_button)
	check(ui.resume_button.has_focus() and ui.build_button.is_visible_in_tree(), "pause defaults to resume")
	check(ui.flow_description.text.contains("回车操作选中项") and ui.flow_description.text.contains("空格或 Esc 继续"), "pause shortcuts distinguish activation and resume")
	check(ui.flow_description.text.contains("自动攻击最近的敌人") and ui.flow_description.text.contains("WASD") and ui.flow_description.text.contains("右键向移动方向") and ui.flow_description.text.contains("脚下白条"), "directional dash and cooldown reminder")
	check(Rect2(Vector2.ZERO, view.size).encloses(ui.flow_panel.get_global_rect()), "pause fits at 960")
	var before: Dictionary = chapter.growth.get_snapshot_state()
	var offers := claims
	await click(ui.build_button)
	guide = ui.build_guide
	check(ui.build_back.has_focus() and not ui.flow_panel.visible and guide.family == "ballistics", "open at strongest family")
	check(guide.tabs[0].text.contains("流派 2 级") and guide.tabs[2].text.contains("流派 1 级"), "paid offer does not raise family level")
	var toolbar := guide.toolbar.get_global_rect()
	check(guide.selection.id == earned.id and guide.heading.text.contains("2/") and guide.rule.text.contains("继承 1 级") and guide.rule.text.contains("本关新增 1 级"), "earned and inherited rank on the same card")
	verify_layout()
	await click(guide.tabs[1])
	check(guide.summary.text.contains("静滞地刺") and guide.summary.text.contains("3 级"), "missing mobility core and level")
	await click(guide.cards[6])
	check(guide.toolbar.get_global_rect() == toolbar, "stationary toolbar on mobility")
	verify_layout()
	await key(KEY_TAB)
	check(ui.build_back.has_focus(), "Tab wraps after last visible card")
	for step in 3:
		await key(KEY_RIGHT)
	await key(KEY_ENTER)
	check(guide.family == "automation" and guide.selection.id == "drone" and guide.rule.text.contains("继承 0 级") and guide.rule.text.contains("本关新增 1 级"), "keyboard switch shows actual paid drone")
	check(guide.summary.text.contains("电弧启动器") and not guide.summary.text.contains("无人机部署"), "only the missing module is requested")
	await click(guide.cards[8])
	check(guide.toolbar.get_global_rect() == toolbar, "stationary toolbar on engineering")
	check(guide.rule.text.contains("无人机部署（已有）") and guide.rule.text.contains("电弧启动器"), "dual requirements and one already present")
	for extent in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(960, 540)]:
		view.size = extent
		await frames()
		verify_layout()
	await back_key(KEY_SPACE)
	await key(KEY_ENTER)
	check(guide.visible and ui.build_back.has_focus(), "keyboard reopens guide")
	await back_key(KEY_ESCAPE)
	await click(ui.build_button)
	await click(ui.build_back)
	check(ui.build_button.has_focus() and paused and claims == offers and chapter.growth.get_snapshot_state() == before, "pointer back leaves entire growth and shop unchanged")
	await click(ui.resume_button)
	check(not paused and not ui.flow_root.visible and not guide.visible, "explicit resume restores combat")

func exercise() -> void:
	await click(ui.proceed_button)
	await key(KEY_ESCAPE)
	await click(ui.build_button)
	guide = ui.build_guide
	var toolbar := guide.toolbar.get_global_rect()
	await click(guide.tabs[2])
	check(guide.summary.text.contains("无人机部署") and guide.summary.text.contains("电弧启动器"), "both missing cores before the first encounter reward")
	check(guide.toolbar.get_global_rect() == toolbar, "no toolbar jump with both missing module names")
	verify_layout()
	await back_key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await clear_combat()
	var screen: Control = ui.settlement_screen
	var earned: Dictionary = screen.current_offers[0]
	check(screen.family_labels.mobility.text.contains("静滞地刺") and screen.family_labels.automation.text.contains("无人机部署") and screen.family_labels.automation.text.contains("电弧启动器"), "shop names missing evolution modules before spending")
	check(screen.family_labels.ballistics.text.contains("3级") and not screen.family_labels.ballistics.text.contains("就绪"), "first choice cannot promise an evolution")
	for label in screen.family_labels.values():
		check(screen.chapter_scroll.get_global_rect().encloses(label.get_global_rect()), "all evolution conditions fit")
	await key(KEY_ENTER)
	check(screen.current_offers[4].id == "drone", "real drone offered")
	await click(screen.offer_buttons[4])
	check(not screen.family_labels.automation.text.contains("无人机部署") and screen.family_labels.automation.text.contains("电弧启动器"), "paid unlock removes just one missing prerequisite")
	check(screen.family_labels.automation.text.contains("1级") and screen.hint_label.text.contains("无人机部署"), "purchase receipt keeps current family level")
	await click(screen.close_button)
	await second_encounter(earned)
	await clear_combat()
	await key(KEY_ENTER)
	check(screen.family_labels.ballistics.text.contains("进化就绪"), "two aligned choices qualify before route selection")
	await key(KEY_ENTER)
	await click(ui.risk_button)
	await key(KEY_ESCAPE)
	await click(ui.build_button)
	check(guide.summary.text.contains("条件已满足") and guide.tabs[0].text.contains("流派 3 级"), "fresh snapshot before boss prep")
	await back_key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await clear_combat()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(screen.current_offers[0].id == "orbital_storm", "real evolution available")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(director.state == director.State.BOSS and chapter.growth.acquired_evolution_id == "orbital_storm", "entered boss with real evolution")
	await key(KEY_SPACE)
	check(ui.resume_button.has_focus(), "new pause still defaults to resume")
	for step in 3:
		await key(KEY_TAB)
	check(ui.build_button.has_focus(), "build reachable after audio controls")
	await key(KEY_ENTER)
	check(guide.heading.text.contains("已进化") and guide.selection.id == "orbital_storm" and guide.summary.text.contains("已进化「榴弹协议」"), "completed evolution displayed")
	check(guide.rule.text.contains("流派 3 级") and not guide.rule.text.contains("没有前置要求"), "even a module-free evolution has a level requirement")
	verify_layout()
	await click(guide.tabs[2])
	check(guide.summary.text.contains("已进化「榴弹协议」") and not guide.summary.text.contains("还需"), "never promise second evolution")
	await back_key(KEY_SPACE)

func check_snapshot_modes() -> void:
	var catalog := Guide.new()
	root.add_child(catalog)
	var counts := {"drone": 1, "arc": 2}
	var levels := {"ballistics": 1, "mobility": 1, "automation": 3}
	catalog.set_run_build({}, counts, levels, "", true)
	counts.clear()
	levels.clear()
	catalog.tabs[2].pressed.emit()
	check(catalog.summary.text.contains("本关未进化") and not catalog.summary.text.contains("还需") and catalog.rule.text.contains("本关新增 1 级"), "snapshot of skipped evolution does not promise more choices")
	catalog.set_build({"mine": 2})
	check(catalog.family == "mobility" and catalog.heading.text.contains("已继承 2/5") and catalog.summary.text.contains("首次通关") and not catalog.rule.text.contains("本关新增"), "tent uses only inherited counts")
	catalog.free()

func run() -> void:
	var directory := "user://build_guide_" + Crypto.new().generate_random_bytes(16).hex_encode()
	if not check(DirAccess.make_dir_absolute(directory) == OK, "isolated profile"):
		quit(1)
		return
	var path := directory.path_join("chapter.json")
	var journey := Journey.new()
	var journal := Journal.new(path + ".journey")
	var inherited := {"damage": 1, "fire_rate": 1, "bullet_speed": 1, "pierce": 1, "gun_lines": 1, "siege_rounds": 1}
	check(journal.load_journey(journey) == Journal.LoadResult.MISSING and journey.restore_state({"version": 1, "cleared_stage": 6, "coins": 500, "inherited_counts": inherited}) and journal.save_journey(journey), "valid synthetic carry")
	var hashes := Journal.file_hashes(path + ".journey")
	view = SubViewport.new()
	view.size = Vector2i(960, 540)
	view.world_2d = World2D.new()
	root.add_child(view)
	view.notify_mouse_entered()
	chapter = Nursery.instantiate()
	chapter.campaign_store_path = path
	chapter.audio_enabled = false
	chapter.run_seed = 521
	view.add_child(chapter)
	ui = chapter.ui
	director = chapter.director
	director.set_process(false)
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	chapter.player.set_physics_process(false)
	ui.return_requested.connect(func() -> void: exits += 1)
	ui.resume_requested.connect(func() -> void: returns += 1)
	ui.pause_requested.connect(func() -> void: returns += 1)
	ui.settlement_offer_selected.connect(func(_offer: Dictionary) -> void: claims += 1)
	await frames()
	await exercise()
	check(exits == 0 and chapter.session.journey.to_state() == journey.to_state() and Journal.file_hashes(path + ".journey") == hashes and not FileAccess.file_exists(path), "no exit, journal, backup or legacy write")
	paused = false
	Support.stop_audio(chapter.audio)
	view.free()
	await process_frame
	check_snapshot_modes()
	check(DirAccess.remove_absolute(path + ".journey") == OK and DirAccess.remove_absolute(directory) == OK, "isolated journal cleaned")
	if not failures:
		print("TEST PASS: ChapterBuildGuideTest %d" % checks)
	quit(1 if failures else 0)
