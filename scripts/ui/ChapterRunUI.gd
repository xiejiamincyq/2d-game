extends "res://scripts/ui/GameUI.gd"
## Shared chapter UI. Only a confirmed selection may spend a carry reward.

signal proceed_requested
signal route_requested(route: StringName)
signal calibration_requested(family: String)
signal return_requested
signal resume_requested
signal retry_save_requested
signal retry_reward_requested
signal discard_and_quit_requested
signal replay_requested
signal next_chapter_requested
signal carry_choice_requested(card_id: String)

const Trail = preload("res://scripts/ui/JourneyRouteMap.gd")
const IconSheet = preload("res://scripts/ui/B1ShopIcons.gd")
const PixelArt = preload("res://scripts/ui/PixelUI.gd")
const PaperTheme = preload("res://scripts/ui/CampaignMenuTheme.gd")
const FieldGuide = preload("res://scripts/ui/CampaignFieldGuide.gd")
enum Decision { NONE, CARRY, CAMP, DISCARD }
var flow_root: Control
var flow_panel: PanelContainer
var flow_title: Label
var _recap: Label
var _insignia: TextureRect
var flow_description: Label
var proceed_button: Button
var details_button: Button
var _overview := ""
var _details := ""
var _reading_details := false
var trail: Trail
var workshop_button: Button
var _route_title := ""
var _route_forecast: Dictionary = {}
var _risk_info := ""
var _stage: StringName = &""
var _confirm_icon: TextureRect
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
	shade.color = Color("140729cd")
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
	flow_panel.add_theme_stylebox_override("panel", PixelArt.frame(PixelArt.LILAC, PixelArt.INK, 14))
	flow_panel.texture_filter = Control.TEXTURE_FILTER_NEAREST
	flow_panel.custom_minimum_size.x = 680
	center.add_child(flow_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	flow_panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	column.add_child(heading)
	_insignia = TextureRect.new()
	_insignia.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	heading.add_child(_insignia)
	flow_title = Label.new()
	flow_title.add_theme_font_size_override("font_size", 26)
	heading.add_child(flow_title)
	_recap = Label.new()
	_recap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_recap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recap.add_theme_color_override("font_color", PixelArt.CYAN)
	_recap.add_theme_font_size_override("font_size", 16)
	heading.add_child(_recap)
	trail = Trail.new()
	column.add_child(trail)
	trail.inspected.connect(_on_route_inspected)
	supply_button = trail.nodes[0]
	workshop_button = trail.nodes[1]
	risk_button = trail.nodes[2]
	supply_button.text = "补给站    /    12 金币，恢复最多 20 生命"
	workshop_button.text = "校准工坊    /    定向专精"
	risk_button.text = "立即进入%s    /    额外一战" % risk_name
	supply_button.pressed.connect(func() -> void: route_requested.emit(&"supply"))
	workshop_button.pressed.connect(_workshop.bind(true))
	risk_button.pressed.connect(func() -> void: route_requested.emit(&"risk"))
	for i in trail.family_nodes.size():
		trail.family_nodes[i].pressed.connect(_calibrate.bind(i))
	flow_description = Label.new()
	flow_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flow_description.custom_minimum_size = Vector2(600, 100)
	column.add_child(flow_description)
	carry_selector = OptionButton.new()
	carry_selector.custom_minimum_size.y = 46
	carry_selector.clip_text = true
	carry_selector.add_theme_stylebox_override("normal", PixelArt.frame(PixelArt.CYAN, Color("1b354d"), 11))
	carry_selector.get_popup().add_theme_stylebox_override("panel", PixelArt.frame(PixelArt.CYAN, PixelArt.INK, 12))
	carry_selector.get_popup().add_theme_font_size_override("font_size", 18)
	carry_selector.get_popup().add_theme_constant_override("v_separation", 10)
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
	confirm_panel.add_theme_stylebox_override("panel", PixelArt.frame(PixelArt.PINK, PixelArt.INK, 15))
	confirm_panel.hide()
	center.add_child(confirm_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	confirm_panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	column.add_child(heading)
	_confirm_icon = TextureRect.new()
	_confirm_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_confirm_icon.custom_minimum_size = Vector2(48, 48)
	_confirm_icon.texture_filter = Control.TEXTURE_FILTER_NEAREST
	heading.add_child(_confirm_icon)
	confirm_title = Label.new()
	confirm_title.add_theme_font_size_override("font_size", 26)
	heading.add_child(confirm_title)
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
	_stage = stage
	_recap.hide()
	var icon: String = {
		&"intro":"seed", &"route":"bolt", &"cleared":"trophy", &"failed":"skull",
		&"boss":"skull", &"pause":"pause", &"reward":"trophy",
	}.get(stage, "shield")
	_insignia.texture = PixelArt.glyph(icon, Color("ff7388") if stage == &"failed" else PixelArt.GOLD)
	_route_forecast = {}
	flow_title.text = title
	flow_title.add_theme_color_override("font_color", PixelArt.GOLD if stage != &"failed" else Color("ff8b94"))
	flow_description.text = description
	flow_description.custom_minimum_size.y = 56 if stage == &"route" else 0
	flow_description.add_theme_font_size_override("font_size", 17)
	trail.set_stage(stage == &"route")
	trail.visible = stage in [&"intro", &"route", &"boss", &"pause", &"failed"]
	workshop_button.disabled = true
	return_button.text = "← 返回帐篷"
	apply_viewport_size(get_viewport().get_visible_rect().size)
	next_button.hide()
	carry_selector.hide()
	carry_hint.hide()
	return_button.disabled = false
	replay_button.disabled = false
	details_button.hide()
	proceed_button.visible = stage in [&"intro", &"boss"]
	proceed_button.disabled = false
	proceed_button.text = "进入遭遇" if stage == &"intro" else "迎战首领"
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

func offer_routes(vitals: String, heal: int, forecast: Dictionary) -> void:
	_route_title = flow_title.text + "      " + vitals
	flow_title.text = _route_title
	_risk_info = flow_description.text
	_route_forecast = forecast
	workshop_button.disabled = false
	supply_button.text = "补给站     /     直达整备\n+12 金币    ·    " + ("生命已满" if heal <= 0 else "恢复 %d 生命" % heal)
	workshop_button.text = "校准工坊     /     选择流派  ›\n专精 +1 级    ·    本系伤害 +5%"
	risk_button.text = "立即进入%s     /     高风险\n额外一战    ·    免费选一张    ·    +35 金币" % risk_name
	for i in trail.family_nodes.size():
		var option: Dictionary = forecast.options[i]
		var result := _evolution_text(option.evolution)
		trail.family_nodes[i].text = "%s专精     %d → %d 级\n%s" % [option.label, option.level, option.level + 1, result]
	_focus_flow()
	_on_route_inspected(0)

func _evolution_text(candidate: String) -> String:
	return "整备时无进化牌" if candidate.is_empty() else "整备可选「%s」" % candidate

func _on_route_inspected(index: int) -> void:
	if _stage != &"route" or _route_forecast.is_empty():
		return
	if trail.calibrating:
		var option: Dictionary = _route_forecast.options[index]
		var missing := String(option.gate)
		var tip := "该流派还" + missing + "。" if missing.begins_with("缺") else "同级时按火力、机动、工程顺序选进化牌。"
		flow_description.text = "直接进入首领前整备。本关专精 +1 级，无额外卡牌或金币。\n" + tip
	elif index == 0:
		flow_description.text = "补给后进入首领前整备。%s。" % _evolution_text(_route_forecast.current)
	elif index == 1:
		flow_description.text = "查看三个流派的升级结果，再选一项。确认前可返回岔路。\n流派达到 3 级并备齐核心，首领前才有机会进化。"
	else:
		flow_description.text = _risk_info

func _workshop(open: bool) -> void:
	if _stage != &"route" or _route_forecast.is_empty() or not flow_panel.is_visible_in_tree():
		return
	trail.set_stage(true, open)
	flow_title.text = "校准工坊    /    选择一项免费专精" if open else _route_title
	return_button.text = "← 返回路线选择" if open else "← 返回帐篷"
	set_process_input(open)
	_focus_flow()
	if not open:
		workshop_button.grab_focus()
	_on_route_inspected(trail.highlighted)

func _calibrate(index: int) -> void:
	if trail.calibrating and trail.family_nodes[index].is_visible_in_tree() and not _route_forecast.is_empty():
		calibration_requested.emit(_route_forecast.options[index].id)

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
	build_guide.board.link_arrows()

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
	trail.visible = not _reading_details
	flow_description.text = _details if _reading_details else _overview
	details_button.text = "返回行动要点" if _reading_details else "查看区域详情 · 种子与机关"

func _focus_flow() -> void:
	var active: Array[Control] = []
	var actions := [carry_selector, next_button, proceed_button, details_button, supply_button, workshop_button, risk_button]
	actions.append_array(trail.family_nodes)
	actions.append_array([resume_button, retry_save_button, retry_reward_button, replay_button, return_button, discard_button])
	for button in actions:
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
	trail.show_result(chapter)
	var pending := not reward_already_claimed and not choices.is_empty()
	next_button.visible = chapter >= 1 and chapter < 6
	next_button.disabled = pending
	replay_button.text = "重玩本关卡"
	replay_button.disabled = pending
	return_button.disabled = pending
	carry_selector.visible = pending
	carry_hint.visible = pending
	carry_selector.clear()
	carry_selector.add_icon_item(PixelArt.glyph("seed", PixelArt.LIME, 2), "选择能力，预览继承效果    /    可选 %d 项" % choices.size())
	carry_selector.set_item_metadata(0, {})
	for card in choices:
		var preview := card.duplicate(true)
		preview.inherited_rank = int(inherited_counts.get(card.id, 0))
		preview.short_label = String(card.label).trim_suffix(" · 继承一级")
		carry_selector.add_item("%s    %d → %d 级" % [preview.short_label, preview.inherited_rank, preview.inherited_rank + 1])
		carry_selector.set_item_metadata(carry_selector.item_count - 1, preview)
		carry_selector.set_item_icon(carry_selector.item_count - 1, IconSheet.icon(card.id))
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

func present_stats(kills: int, elapsed: float) -> void:
	_recap.text = "击杀 %d    ·    用时 %02d:%02d" % [kills, int(elapsed) / 60, int(elapsed) % 60]
	_recap.show()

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
	if trail.calibrating:
		_workshop(false)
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
	_confirm_icon.texture = IconSheet.icon(_preview_id) if kind == Decision.CARRY else PixelArt.glyph("seed", PixelArt.CYAN, 5)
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
	# Presenting the saved result resets the panel mid-signal. Keep this
	# confirmation independent of subsequent changes to its preview.
	var confirmed_id := _preview_id
	_decision = Decision.NONE
	confirm_button.disabled = true
	cancel_button.disabled = true
	if decision == Decision.CARRY:
		carry_choice_requested.emit(confirmed_id)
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
		settlement_screen.hint_label.text = "免费选 1 张，流派升 1 级。流派达到 3 级且核心齐备，首领前可进化。"

func apply_viewport_size(extent: Vector2) -> void:
	super.apply_viewport_size(extent)
	if build_guide != null:
		build_guide.custom_minimum_size.x = minf(980, extent.x - 48)
	if flow_panel != null:
		var desired := 920 if _stage == &"route" else (844 if _stage == &"cleared" else 780)
		flow_panel.custom_minimum_size.x = minf(desired, extent.x - 48)
		flow_description.custom_minimum_size.x = minf(600, extent.x - 80)
		confirm_panel.custom_minimum_size.x = flow_panel.custom_minimum_size.x

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if trail.calibrating and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_workshop(false)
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
