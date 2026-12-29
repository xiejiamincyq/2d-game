extends SceneTree
## Real keyboard/mouse dispatch through the chapter UI. No campaign files.
const Interface = preload("res://scripts/ui/ChapterRunUI.gd")
var view: SubViewport
var ui: Node
var returns := 0
var pauses := 0
var choices: Array[String] = []
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterDecisionTest " + label)

func key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	view.push_input(event, true)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = center
	view.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		view.push_input(event, true)

func settle() -> void:
	for frame in 3:
		await process_frame

func check_prompt() -> void:
	check(ui.confirm_panel.is_visible_in_tree() and not ui.flow_panel.is_visible_in_tree(), "only the confirmation may be active")
	check(ui.cancel_button.has_focus(), "confirmation defaults to cancel")
	var area := Rect2(Vector2(8, 8), Vector2(view.size) - Vector2(16, 16))
	for item: Control in [ui.confirm_panel, ui.confirm_title, ui.confirm_description, ui.confirm_button, ui.cancel_button]:
		check(item.is_visible_in_tree() and area.encloses(item.get_global_rect()), "clipped confirmation at " + str(view.size))
	check(not ui.cancel_button.get_global_rect().intersects(ui.confirm_button.get_global_rect()), "confirmation buttons overlap")
	for code in [KEY_TAB, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_TAB]:
		var before := view.gui_get_focus_owner()
		tap(code)
		check(view.gui_get_focus_owner() in [ui.cancel_button, ui.confirm_button] and before != view.gui_get_focus_owner(), "focus escaped or stuck on " + OS.get_keycode_string(code))
	check(returns == 0 and choices.is_empty() and pauses == 0, "preview or navigation changed gameplay")

func check_back() -> void:
	for entry in [[&"intro", ui.proceed_button], [&"route", ui.supply_button], [&"boss", ui.proceed_button], [&"pause", ui.resume_button]]:
		ui.present("测试关卡", "保留这条说明", entry[0], entry[0] == &"intro")
		await settle()
		check(entry[1].has_focus(), "unsafe initial focus " + str(entry[0]))
		click(ui.return_button)
		await settle()
		check_prompt()
		tap(KEY_ESCAPE)
		check(not ui.confirm_panel.visible and ui.flow_panel.visible and ui.flow_description.text == "保留这条说明", "Esc did not restore previous flow")
		check(entry[1].has_focus() and returns == 0 and pauses == 0, "cancel must not return to tent or resume combat")
	ui.return_button.grab_focus()
	tap(KEY_ENTER)
	await settle()
	check(ui.cancel_button.has_focus(), "Enter on return must not reach the confirmation")
	tap(KEY_SPACE)
	check(ui.resume_button.has_focus() and pauses == 0 and returns == 0, "Space on cancel leaked to pause")

func check_preview() -> void:
	var skills: Array[Dictionary] = [
		{"id": "damage", "label": "超频弹芯", "description": "子弹伤害 +14%"},
		{"id": "mine", "label": "静滞地刺", "description": "首次解锁，可持续破坏地形；后续伤害 +16%、持续时间 +0.6s、半径 +2"},
	]
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		view.size = size
		ui.apply_viewport_size(Vector2(size))
		ui.present_chapter_clear(6, skills, 9000000000, false, {"mine": 3})
		await settle()
		check(ui.carry_selector.has_focus(), "pending choice is not the starting focus")
		check(Rect2(Vector2.ZERO, Vector2(size)).encloses(ui.flow_panel.get_global_rect()), "pending choices outside " + str(size))
		ui.carry_selector.select(2)
		ui.carry_selector.item_selected.emit(2)
		await settle()
		check_prompt()
		check(ui.confirm_description.text.contains("3 → 4") and ui.confirm_description.text.contains(skills[1].description), "preview lacks exact change or effect")
		ui.confirm_button.grab_focus()
		key(KEY_ENTER, true, true)
		key(KEY_ENTER, false)
		check(choices.is_empty() and ui.confirm_panel.visible, "popup Enter echo or key-up accepted the reward")
		click(ui.cancel_button)
		check(ui.carry_selector.has_focus() and ui.carry_selector.selected == 0 and choices.is_empty(), "cancel did not allow reselection")
		check(ui.replay_button.disabled and ui.return_button.disabled, "cancel bypassed pending reward")
	ui.carry_selector.select(1)
	ui.carry_selector.item_selected.emit(1)
	await settle()
	check(ui.confirm_description.text.contains("0 → 1"), "new ability preview lacks level one")
	tap(KEY_TAB)
	tap(KEY_ENTER)
	ui.confirm_button.pressed.emit()
	check(choices == ["damage"], "duplicate or wrong confirmed reward")
	ui.present_chapter_clear(1, skills, 37, true)
	check(ui.next_button.has_focus(), "saved clear does not default to next")
	ui.present_chapter_clear(6, skills, 37, true)
	check(ui.return_button.has_focus() and not ui.next_button.visible, "sixth clear should lead to the tent")

func run() -> void:
	view = SubViewport.new()
	view.size = Vector2i(960, 540)
	root.add_child(view)
	view.notify_mouse_entered()
	ui = Interface.new()
	view.add_child(ui)
	ui.present("首次遭遇", "", &"intro")
	await settle()
	check(ui.proceed_button.has_focus(), "first encounter defaults to leaving")
	check(ui.get("confirm_panel") != null, "no preview/exit confirmation")
	if not failures:
		ui.return_requested.connect(func() -> void: returns += 1)
		ui.pause_requested.connect(func() -> void: pauses += 1)
		ui.carry_choice_requested.connect(func(id: String) -> void: choices.append(id))
		await check_back()
		await check_preview()
		ui.present("首领区域", "", &"boss")
		ui.return_button.grab_focus()
		tap(KEY_ENTER)
		await settle()
		click(ui.confirm_button)
		ui.confirm_button.pressed.emit()
		check(returns == 1 and pauses == 0, "return confirmation did not send exactly one request")
	view.free()
	await process_frame
	if not failures:
		print("TEST PASS: ChapterDecisionTest %d" % checks)
	quit(1 if failures else 0)
