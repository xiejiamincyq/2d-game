extends "res://scripts/ui/GameUI.gd"
## Shared chapter UI. Only a confirmed selection may spend a carry reward.

signal proceed_requested
signal route_requested(route: StringName)
signal return_requested
signal resume_requested
signal retry_save_requested
signal retry_reward_requested
signal discard_and_quit_requested
signal replay_requested
signal next_chapter_requested
signal carry_choice_requested(card_id: String)

const PaperTheme = preload("res://scripts/ui/CampaignMenuTheme.gd")
const FieldGuide = preload("res://scripts/ui/CampaignFieldGuide.gd")
enum Decision { NONE, CARRY, CAMP, DISCARD }
var flow_root: Control
var flow_panel: PanelContainer
var flow_title: Label
var flow_description: Label
var proceed_button: Button
var details_button: Button
var _overview := ""
var _details := ""
var _reading_details := false
var supply_button: Button
var risk_button: Button
var resume_button: Button
var volume_row: HBoxContainer
var volume_caption: Label
var pause_mute_button: Button
var build_button: Button
var build_guide: FieldGuide
var build_back: Button
var _build_back_key := KEY_NONE
var retry_save_button: Button
var retry_reward_button: Button
var discard_button: Button
var replay_button: Button
var return_button: Button
var next_button: Button
var carry_selector: OptionButton
var carry_hint: Label
var risk_name := "根巢"
var confirm_panel: PanelContainer
var confirm_title: Label
var confirm_description: Label
var confirm_button: Button
var cancel_button: Button
var _decision := Decision.NONE
var _preview_id := ""
var _confirm_exit := false
var _accept_key := KEY_NONE

func _ready() -> void:
	super._ready()
	root.theme = PaperTheme.create()
	settlement_screen.enable_chapter_scroll_layout()
	hide_start_screen()
	flow_root = Control.new()
	flow_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(flow_root)
	var shade := ColorRect.new()
	shade.color = Color("140729a8")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flow_root.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	flow_root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	flow_panel = PanelContainer.new()
	flow_panel.custom_minimum_size.x = 680
	center.add_child(flow_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	flow_panel.add_child(column)
	flow_title = Label.new()
	flow_title.add_theme_font_size_override("font_size", 28)
	column.add_child(flow_title)
	flow_description = Label.new()
	flow_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flow_description.custom_minimum_size = Vector2(600, 100)
	column.add_child(flow_description)
	carry_selector = OptionButton.new()
	carry_selector.custom_minimum_size.y = 46
	carry_selector.clip_text = true
	column.add_child(carry_selector)
	carry_hint = Label.new()
	carry_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(carry_hint)
	carry_selector.item_selected.connect(_select_carry)
	next_button = _action(column, "进入下一关", func() -> void:
		if next_button.visible and not next_button.disabled:
			next_chapter_requested.emit()
	)
	proceed_button = _action(column, "进入遭遇", func() -> void: proceed_requested.emit())
	details_button = _action(column, "查看区域详情", _toggle_details)
	details_button.hide()
	supply_button = _action(column, "保守补给：12金币 · 恢复最多20生命", func() -> void: route_requested.emit(&"supply"))
	risk_button = _action(column, "高风险%s：额外战斗 · 免费构筑 · 完成后35金币" % risk_name, func() -> void: route_requested.emit(&"risk"))
	resume_button = _action(column, "继续战斗", func() -> void: resume_requested.emit())
	volume_row = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 14)
	column.add_child(volume_row)
	volume_caption = Label.new()
	volume_caption.custom_minimum_size.x = 165
	volume_row.add_child(volume_caption)
	hud.enable_chapter_layout(volume_row)
	pause_mute_button = _action(volume_row, "静音", func() -> void:
		_forward_bgm_mute(not bgm_toggle_button.button_pressed)
	)
	pause_mute_button.custom_minimum_size.x = 100
	bgm_volume_changed.connect(func(_value: float) -> void: _refresh_volume())
	bgm_mute_changed.connect(func(_muted: bool) -> void: _refresh_volume())
	volume_row.hide()
	build_button = _action(column, "本关构筑", _open_build)
	build_button.hide()
	retry_save_button = _action(column, "重试保存通关", func() -> void: retry_save_requested.emit())
	retry_reward_button = _action(column, "重试整备", func() -> void: retry_reward_requested.emit())
	replay_button = _action(column, "重新探索（新地图种子）", func() -> void: replay_requested.emit())
	return_button = _action(column, "← 返回帐篷", _request_return)
	discard_button = _action(column, "不保存并退出游戏…", _request_discard)
	discard_button.hide()
	_build_confirmation(center)
	set_process_input(false)
	apply_viewport_size(get_viewport().get_visible_rect().size)

func _refresh_volume() -> void:
	pause_mute_button.text = "开启音乐" if bgm_toggle_button.button_pressed else "静音"
	var muted := " · 静音" if bgm_toggle_button.button_pressed else ""
	volume_caption.text = "音乐 %d%%%s" % [roundi(bgm_volume_slider.value), muted]

func _build_confirmation(center: CenterContainer) -> void:
	# A separate page keeps the original stage, choice and navigation intact.
	confirm_panel = PanelContainer.new()
	confirm_panel.hide()
	center.add_child(confirm_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	confirm_panel.add_child(column)
	confirm_title = Label.new()
	confirm_title.add_theme_font_size_override("font_size", 26)
	column.add_child(confirm_title)
	confirm_description = Label.new()
	confirm_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(confirm_description)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	column.add_child(actions)
	cancel_button = _action(actions, "取消", _cancel_decision)
	confirm_button = _action(actions, "确认", _commit_decision)
	for button in [cancel_button, confirm_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _action(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func present(title: String, description: String, stage: StringName, has_progress := false) -> void:
	hide_settlement()
	hide_manual_pause()
	hide_result()
	_reset_decision()
	_confirm_exit = has_progress or stage in [&"pause", &"route", &"boss", &"reward_error", &"reward_conflict"]
	flow_root.show()
	flow_title.text = title
	flow_description.text = description
	flow_description.custom_minimum_size.y = 100
	next_button.hide()
	carry_selector.hide()
	carry_hint.hide()
	return_button.disabled = false
	replay_button.disabled = false
	details_button.hide()
	proceed_button.visible = stage in [&"intro", &"boss"]
	proceed_button.disabled = false
	proceed_button.text = "进入遭遇" if stage == &"intro" else "迎战首领"
	supply_button.visible = stage == &"route"
	risk_button.visible = stage == &"route"
	resume_button.visible = stage == &"pause"
	build_button.hide()
	volume_row.visible = resume_button.visible
	pause_mute_button.visible = resume_button.visible
	if volume_row.visible:
		_refresh_volume()
	retry_save_button.visible = stage == &"save_error"
	retry_reward_button.visible = stage == &"reward_error"
	retry_save_button.text = "重试保存通关"
	discard_button.hide()
	replay_button.visible = stage in [&"cleared", &"failed"]
	_focus_flow()

func offer_region_details(text: String) -> void:
	_overview = flow_description.text
	_details = text
	_reading_details = false
	details_button.text = "查看区域详情 · 种子与机关"
	details_button.show()
	_focus_flow()

func offer_run_build(inherited: Dictionary, counts: Dictionary, levels: Dictionary, evolution: String, boss_started: bool) -> void:
	if not resume_button.is_visible_in_tree():
		return
	if build_guide == null:
		build_guide = FieldGuide.new()
		build_guide.hide()
		flow_panel.get_parent().add_child(build_guide)
		build_guide.custom_minimum_size.x = minf(980, get_viewport().get_visible_rect().size.x - 48)
		build_back = _action(build_guide.toolbar, "← 返回暂停", _close_build)
		build_back.custom_minimum_size.x = 148
		build_guide.toolbar.move_child(build_back, 0)
		build_guide.controls_changed.connect(_link_build_focus)
	build_guide.set_run_build(inherited, counts, levels, evolution, boss_started)
	build_button.show()
	_focus_flow()

func _link_build_focus() -> void:
	var active: Array[Control] = [build_back]
	active.append_array(build_guide.focus_targets())
	_link_focus(active)

func _open_build() -> void:
	if not build_button.is_visible_in_tree():
		return
	flow_panel.hide()
	build_guide.show()
	build_back.grab_focus()
	set_process_input(true)

func _close_build() -> void:
	build_guide.hide()
	flow_panel.show()
	build_button.grab_focus()
	set_process_input(_build_back_key != KEY_NONE)

func _toggle_details() -> void:
	if not details_button.is_visible_in_tree():
		return
	_reading_details = not _reading_details
	flow_description.text = _details if _reading_details else _overview
	details_button.text = "返回行动要点" if _reading_details else "查看区域详情 · 种子与机关"

func _focus_flow() -> void:
	var active: Array[Control] = []
	for button in [carry_selector, next_button, proceed_button, details_button, supply_button, risk_button, resume_button, retry_save_button, retry_reward_button, replay_button, return_button, discard_button]:
		if button.visible and not button.disabled:
			active.append(button)
			if button == resume_button:
				active.append(bgm_volume_slider)
				active.append(pause_mute_button)
				if build_button.visible:
					active.append(build_button)
	_link_focus(active)
	if not active.is_empty():
		active.front().grab_focus()

func _link_focus(active: Array[Control]) -> void:
	for index in active.size():
		var button := active[index]
		var next := active[(index + 1) % active.size()].get_path()
		var previous := active[(index - 1) % active.size()].get_path()
		button.focus_next = next
		button.focus_previous = previous
		button.focus_neighbor_bottom = next
		button.focus_neighbor_top = previous
		if button is Button:
			button.focus_neighbor_right = next
			button.focus_neighbor_left = previous

func present_chapter_clear(chapter: int, choices: Array[Dictionary], balance: int, reward_already_claimed: bool, inherited_counts: Dictionary = {}) -> void:
	present("第%d关通关" % chapter, "金币 %d · 选择一项普通能力继承 1 级。终极进化仅本关有效。" % balance, &"cleared")
	flow_description.custom_minimum_size.y = 0
	var pending := not reward_already_claimed and not choices.is_empty()
	next_button.visible = chapter >= 1 and chapter < 6
	next_button.disabled = pending
	replay_button.text = "重玩本关卡"
	replay_button.disabled = pending
	return_button.disabled = pending
	carry_selector.visible = pending
	carry_hint.visible = pending
	carry_selector.clear()
	carry_selector.add_item("选择能力，预览继承效果")
	carry_selector.set_item_metadata(0, {})
	for card in choices:
		var preview := card.duplicate(true)
		preview.inherited_rank = int(inherited_counts.get(card.id, 0))
		preview.short_label = String(card.label).trim_suffix(" · 继承一级")
		carry_selector.add_item("%s    %d → %d 级" % [preview.short_label, preview.inherited_rank, preview.inherited_rank + 1])
		carry_selector.set_item_metadata(carry_selector.item_count - 1, preview)
	carry_hint.text = "每轮每关仅领取一次。先继承核心模块，后续才能继承其附属能力。"
	if reward_already_claimed:
		flow_description.text = "金币 %d · 本轮本关继承奖励已领取，重玩不会重复叠加。" % balance
	elif not pending:
		flow_description.text = "金币 %d · 没有可继承的普通能力，可继续旅程。" % balance
	if chapter == 6:
		flow_description.text += "\n回帐篷后继续进入下一轮第1关。重玩仍在当前轮第6关。"
	_focus_flow()
	if chapter == 6 and not pending:
		return_button.grab_focus()

func _select_carry(index: int) -> void:
	if not carry_selector.is_visible_in_tree() or index <= 0 or index >= carry_selector.item_count:
		return
	var card: Dictionary = carry_selector.get_item_metadata(index)
	_preview_id = String(card.id)
	confirm_title.text = "继承「%s」" % card.short_label
	confirm_description.text = "继承等级    %d → %d\n%s\n\n本轮本关只能继承一次，确认后无法更换。" % [
		card.inherited_rank, card.inherited_rank + 1, card.description,
	]
	var prerequisite := String(card.get("prerequisite_label", ""))
	if not prerequisite.is_empty():
		confirm_description.text += "\n已继承所需的前置能力「%s」。" % prerequisite
	cancel_button.text = "重新选择"
	confirm_button.text = "确认继承"
	_open_decision(Decision.CARRY)

func offer_exit_retry(quit_app: bool, missing_receipt: bool) -> void:
	retry_save_button.text = "重试保存并退出游戏" if quit_app else "重试保存并离开"
	if missing_receipt:
		flow_description.text += "\n首领已击败，通关记录还没有保存。"
	discard_button.show()
	_focus_flow()

func _request_discard() -> void:
	if not discard_button.is_visible_in_tree():
		return
	confirm_title.text = "放弃未保存进度并退出？"
	confirm_description.text = "本次未能保存的金币变动和通关奖励将丢失。已写入存档的进度不受影响。\n可以返回并重试保存。"
	cancel_button.text = "返回重试"
	confirm_button.text = "放弃并退出游戏"
	_open_decision(Decision.DISCARD)

func _request_return() -> void:
	if not return_button.is_visible_in_tree() or return_button.disabled:
		return
	if not _confirm_exit:
		return_requested.emit()
		return
	confirm_title.text = "结束本次探索？"
	confirm_description.text = "金币和已继承的能力会保留。\n本关进度和临时构筑会重置，再次进入本关时将从头开始。"
	cancel_button.text = "留在本关"
	confirm_button.text = "结束探索并返回帐篷"
	_open_decision(Decision.CAMP)

func _open_decision(kind: Decision) -> void:
	_decision = kind
	_accept_key = KEY_NONE
	set_process_input(true)
	flow_panel.hide()
	confirm_panel.show()
	cancel_button.disabled = false
	confirm_button.disabled = false
	_link_focus([cancel_button, confirm_button])
	cancel_button.grab_focus()

func _reset_decision() -> void:
	if build_guide != null:
		build_guide.hide()
	_build_back_key = KEY_NONE
	_decision = Decision.NONE
	_preview_id = ""
	set_process_input(false)
	confirm_panel.hide()
	flow_panel.show()

func _cancel_decision() -> void:
	if _decision == Decision.NONE:
		return
	if _decision == Decision.CARRY:
		carry_selector.select(0)
	_reset_decision()
	_focus_flow()

func _commit_decision() -> void:
	if not confirm_panel.is_visible_in_tree() or _decision == Decision.NONE:
		return
	# The receiver can synchronously swap panels, retry a save, or leave.
	var decision := _decision
	_decision = Decision.NONE
	confirm_button.disabled = true
	cancel_button.disabled = true
	if decision == Decision.CARRY:
		carry_choice_requested.emit(_preview_id)
	elif decision == Decision.DISCARD:
		discard_and_quit_requested.emit()
	else:
		return_requested.emit()

func hide_flow() -> void:
	flow_root.hide()
	hide_settlement()

func set_encounter_reward(state: Dictionary, encounter_name: String, preview := "", last_upgrade := "", opening := false) -> void:
	set_settlement_state(state)
	if opening:
		show_settlement()
	if not settlement_screen.visible:
		return
	var finale: bool = state.get("stage_kind", "") == "boss_prep"
	settlement_screen.title_label.text = "首领前整备" if finale else "构筑升级"
	settlement_screen.wave_label.text = "已完成 %d 场遭遇" % int(state.get("wave", 0)) if finale else encounter_name
	settlement_screen.set_preview(preview)
	var stage := int(state.get("wave", 0))
	if finale:
		settlement_screen.close_button.text = "完成整备并迎战首领"
	elif stage == 1:
		settlement_screen.close_button.text = "完成整备并进入第二场"
	elif stage == 2:
		settlement_screen.close_button.text = "完成整备并选择路线"
	else:
		settlement_screen.close_button.text = "领取 35 金币并进入首领前整备"
	if state.get("reward_claimed", false):
		var receipt := "已获得「%s」   /   " % last_upgrade if not last_upgrade.is_empty() else ""
		var follow := "可追加购买，完成后迎战首领。本关最多一项进化。" if finale else "可追加购买。购买不提升流派等级，余款带到下次。"
		if not settlement_screen.offer_buttons.any(func(card: Button) -> bool: return not card.disabled):
			follow = "已无可购卡牌，完成整备即可迎战首领。" if finale else "已无可购卡牌，完成整备后余款会保留。"
		settlement_screen.hint_label.text = receipt + follow
	elif finale:
		settlement_screen.hint_label.text = "最后一次免费选择。进入整备前流派达3级且所需模块齐备，才会出现进化牌。"
	else:
		settlement_screen.hint_label.text = "免费选 1 张，流派升 1 级。同系选两次并备齐核心，首领前有机会进化。"

func apply_viewport_size(extent: Vector2) -> void:
	super.apply_viewport_size(extent)
	if build_guide != null:
		build_guide.custom_minimum_size.x = minf(980, extent.x - 48)
	if flow_panel != null:
		flow_panel.custom_minimum_size.x = minf(680, extent.x - 48)
		flow_description.custom_minimum_size.x = minf(600, extent.x - 80)
		confirm_panel.custom_minimum_size.x = flow_panel.custom_minimum_size.x

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	# Swallow the release too, after focus has returned to the pause button.
	if event.keycode == _build_back_key and _build_back_key != KEY_NONE:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			_build_back_key = KEY_NONE
			set_process_input(confirm_panel.visible or build_guide.visible)
		return
	if build_guide != null and build_guide.is_visible_in_tree():
		if event.keycode in [KEY_SPACE, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				_build_back_key = event.keycode
				_close_build()
		return
	if not confirm_panel.is_visible_in_tree():
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_cancel_decision()
		return
	# The popup may hand us the Enter release that opened this page.
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if event.echo or (not event.pressed and event.keycode != _accept_key):
			get_viewport().set_input_as_handled()
			return
		_accept_key = event.keycode if event.pressed else KEY_NONE
	if not cancel_button.has_focus() and not confirm_button.has_focus() and not cancel_button.disabled:
		cancel_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if confirm_panel.is_visible_in_tree() or (build_guide != null and build_guide.is_visible_in_tree()):
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or (event.keycode == KEY_SPACE and flow_root.visible and resume_button.visible)):
		pause_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if flow_root.visible:
		return
	super._unhandled_input(event)
