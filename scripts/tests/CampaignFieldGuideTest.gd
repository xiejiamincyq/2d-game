extends SceneTree
## Inspecting a build must not launch a run, mutate a receipt or touch disk.

const StartScreen = preload("res://scripts/ui/CampaignStartScreen.gd")
const Interface = preload("res://scripts/ui/GameUI.gd")
const Progress = preload("res://scripts/systems/CampaignProgress.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")

var assertions := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignFieldGuideTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _key(view: SubViewport, code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		view.push_input(event, true)
		await process_frame

func _check_cover_input() -> void:
	# Use the actual GameUI wrapper. The menu alone cannot catch a second
	# start request from a global shortcut while a button handles ui_accept.
	var view := SubViewport.new()
	view.size = Vector2i(960, 540)
	root.add_child(view)
	var ui := Interface.new()
	view.add_child(ui)
	var menu = ui.start_screen
	var ready: Array[int] = [1]
	menu.set_campaign(Progress.new(), ready)
	menu.set_journey({"loop": 1, "chapter": 1}, {"coins": 0, "inherited_counts": {}}, false, true)
	ui.show_start_screen()
	var actions: Array[String] = []
	ui.start_requested.connect(func() -> void: actions.append("start"))
	ui.chapter_requested.connect(func(_chapter: int) -> void: actions.append("chapter"))
	ui.quit_requested.connect(func() -> void: actions.append("quit"))
	var buttons := [menu.start_button, menu.regions_button, menu.journal_button, menu.settings_button, menu.quit_button]
	var pages := [menu.Page.COVER, menu.Page.CHAPTERS, menu.Page.JOURNAL, menu.Page.SETTINGS, menu.Page.COVER]
	await process_frame
	for code in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
		for slot in buttons.size():
			actions.clear()
			for step in slot:
				await _key(view, KEY_TAB)
			check(buttons[slot].has_focus(), "cover order " + buttons[slot].text)
			await _key(view, code)
			check(menu.page == pages[slot], "focused cover page " + buttons[slot].text)
			if slot == 0:
				check(actions == ["start"], "start exactly once " + str(code))
			elif slot == 4:
				check(actions == ["quit"], "exit never launches a chapter " + str(code))
				await _key(view, KEY_TAB)
			else:
				check(actions.is_empty() and menu.back_button.has_focus(), "browse without launching " + buttons[slot].text)
				await _key(view, KEY_ESCAPE)
			check(menu.page == menu.Page.COVER and menu.start_button.has_focus(), "safe return to cover")
	for code in [KEY_ENTER, KEY_SPACE]:
		actions.clear()
		menu.start_button.release_focus()
		await _key(view, code)
		check(actions == ["start"], "unfocused start shortcut retained")
	view.free()

func _run() -> void:
	var menu = StartScreen.new()
	root.add_child(menu)
	if not menu.has_method("set_recovery_options") or menu.get("journal_button") == null:
		check(false, "build journal and safe recovery screen are missing")
		menu.free()
		quit(1)
		return
	var requested := []
	menu.start_requested.connect(func() -> void: requested.append(0))
	menu.chapter_requested.connect(func(id: int) -> void: requested.append(id))
	var progress := Progress.new()
	var ready: Array[int] = [1]
	var build := {"coins": 0, "inherited_counts": {}}
	var entry := {"loop": 1, "chapter": 1}
	menu.set_campaign(progress, ready)
	menu.set_journey(entry, build, false, true)
	menu.show_page(menu.Page.COVER)
	check(menu.start_button.text.begins_with("开始旅程") and menu._footer.text.contains("右键") and menu._footer.text.contains("冲刺"), "first launch teaches dash")
	menu.journal_button.pressed.emit()
	check(menu.page == menu.Page.JOURNAL and menu.back_button.has_focus(), "guide opens in browsing mode")
	var guide = menu.journal
	check(guide.summary.text.contains("尚未继承"), "empty journal explains how to start")
	menu.back_button.pressed.emit()
	build = {"coins": 9000000000, "inherited_counts": {"dash_impact": 4, "drone": 2, "mine": 1}}
	var snapshot := build.duplicate(true)
	menu.set_journey(entry, build, true)
	check(menu.start_button.text.contains("领取"), "pending receipt preserved")
	var growth := Growth.new()
	for extent in [Vector2(960, 540), Vector2(1280, 720), Vector2(1920, 1080)]:
		menu.size = extent
		menu.apply_viewport_size(extent)
		menu.journal_button.pressed.emit()
		var ids := []
		for i in Growth.FAMILY_IDS.size():
			guide.tabs[i].pressed.emit()
			check(guide.family == Growth.FAMILY_IDS[i], "tab selects the correct build")
			await process_frame
			await process_frame
			var slots: Array[Rect2] = []
			for node in guide.board.focus_order():
				check(node.icon != null and guide.board.get_global_rect().encloses(node.get_global_rect()), "icon and position on build tree")
				for prior in slots:
					check(not prior.intersects(node.get_global_rect()), "build tree nodes never overlap")
				slots.append(node.get_global_rect())
			var expected_wires := 0
			for module in growth.upgrade_pool:
				if module.family == guide.family:
					for previous in Growth.prerequisites(module):
						expected_wires += 1
						check(guide.board._links.has([previous, module.id]), "wire for real requirement " + module.id)
			check(guide.board._links.size() == expected_wires, "no fictitious prerequisites")
			if guide.family == "automation":
				check(guide.cards[1].get_node(guide.cards[1].focus_neighbor_bottom) == guide.cards[8], "drone arrow reaches evolution")
				check(guide.cards[3].get_node(guide.cards[3].focus_neighbor_top) == guide.cards[8], "arc arrow reaches evolution")
			for button in guide.cards:
				if not button.visible:
					continue
				button.pressed.emit()
				var card: Dictionary = guide.selection
				ids.append(card.id)
				check(guide.details.text.contains(card.description) and guide.heading.text.contains(card.label), "live card text " + card.id)
				if card.kind == "evolution":
					check(guide.rule.text.contains("首领") and guide.rule.text.contains("不继承"), "evolution scope")
				else:
					var rank := int(build.inherited_counts.get(card.id, 0))
					check(guide.heading.text.contains("%d/%d" % [rank, card.max_rank]), "exact inherited rank " + card.id)
				if card.id == "thunder_matrix":
					check(guide.rule.text.contains("无人机部署") and guide.rule.text.contains("电弧启动器"), "two prerequisites are visible")
				if card.id == "dash_impact":
					check(guide.heading.text.contains("满级"), "capped status")
				await process_frame
				await process_frame
				check(guide.details.get_visible_line_count() == guide.details.get_line_count() and guide.rule.get_visible_line_count() == guide.rule.get_line_count(), "readable " + card.id)
				for control in menu.get_active_controls():
					check(Rect2(Vector2.ZERO, extent).encloses(control.get_global_rect()), "bounds %s %s %s" % [extent, card.id, control.name])
					if control is Button:
						check(control.size.y >= 44 and control.focus_mode == Control.FOCUS_ALL, "44 px keyboard target")
		check(ids.size() == growth.upgrade_pool.size(), "all normal cards and evolutions")
		for card in growth.upgrade_pool:
			check(ids.count(card.id) == 1, "one entry " + card.id)
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = true
		menu._unhandled_input(event)
		check(menu.page == menu.Page.COVER and menu.start_button.has_focus(), "Escape to safe cover")
	check(requested.is_empty() and build == snapshot and menu.start_button.text.contains("领取"), "browsing has no side effects")
	menu.set_campaign(progress, ready, "存档异常")
	check(menu.recovery_button.visible and not menu.journal_button.visible, "no stale build during a storage error")
	growth.free()
	menu.free()
	await process_frame
	await _check_cover_input()
	if not failures:
		print("TEST PASS: CampaignFieldGuideTest %d" % assertions)
	quit(1 if failures else 0)
