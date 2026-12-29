extends Control
class_name SettlementScreen

signal offer_selected(offer: Dictionary)
signal close_requested

const Paper = preload("res://scripts/ui/CampaignMenuTheme.gd")
const FAMILY_ORDER: Array[String] = ["ballistics", "mobility", "automation"]

var panel: PanelContainer
var title_label: Label
var wave_label: Label
var coin_label: Label
var hint_label: Label
var family_labels: Dictionary = {}
var offer_buttons: Array[Button] = []
var close_button: Button
var current_state: Dictionary = {}
var current_offers: Array[Dictionary] = []
var chapter_scroll: ScrollContainer
var next_hint: Label
var _cards: HBoxContainer
var _receipt_style: StyleBoxFlat
var _sold_style: StyleBoxFlat

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var shade := ColorRect.new()
	shade.color = Color("130929b3")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(928, 508)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	title_label = Label.new()
	title_label.text = "遭遇战利品 / 构筑升级"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	box.add_child(title_label)

	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 36)
	wave_label = Label.new()
	wave_label.add_theme_font_size_override("font_size", 18)
	coin_label = Label.new()
	coin_label.add_theme_font_size_override("font_size", 18)
	coin_label.add_theme_color_override("font_color", Color("ffd140"))
	status_row.add_child(wave_label)
	status_row.add_child(coin_label)
	box.add_child(status_row)

	hint_label = Label.new()
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_color_override("font_color", Color("2cebdd"))
	box.add_child(hint_label)

	var family_row := HBoxContainer.new()
	_cards = family_row
	family_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	family_row.add_theme_constant_override("separation", 10)
	box.add_child(family_row)
	for family_id in FAMILY_ORDER:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 6)
		family_row.add_child(column)
		var family_label := Label.new()
		family_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		family_label.add_theme_font_size_override("font_size", 18)
		family_label.add_theme_color_override("font_color", _family_color(family_id))
		column.add_child(family_label)
		family_labels[family_id] = family_label
		for _slot in range(2):
			var button := Button.new()
			button.custom_minimum_size = Vector2(260, 122)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.focus_mode = Control.FOCUS_ALL
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.pressed.connect(_on_offer_pressed.bind(offer_buttons.size()))
			column.add_child(button)
			offer_buttons.append(button)

	close_button = Button.new()
	close_button.text = "完成整备并继续探索"
	close_button.custom_minimum_size = Vector2(240, 46)
	close_button.focus_mode = Control.FOCUS_ALL
	close_button.pressed.connect(func() -> void: close_requested.emit())
	box.add_child(close_button)

func set_state(state: Dictionary) -> void:
	current_state = state.duplicate(true)
	if panel != null and is_visible_in_tree():
		_refresh()
		if not state.get("closed", false):
			# A number key can claim the free pick while Space is held on
			# another card. Clear that press before a same-frame release can buy it.
			if chapter_scroll != null:
				_focus_first_available()
			else:
				call_deferred("_focus_first_available")

func enable_chapter_scroll_layout() -> void:
	if chapter_scroll != null:
		return
	# Only long cards scroll. Cost guidance, the next enemy and the action
	# remain readable together even in the smallest supported viewport.
	var content := panel.get_child(0) as VBoxContainer
	content.add_theme_constant_override("separation", 6)
	# Keep the place, stage and currency on a single line. Reserve the
	# recovered height for the lower row of cards on a 960 x 540 display.
	var heading := wave_label.get_parent() as HBoxContainer
	title_label.reparent(heading, false)
	heading.move_child(title_label, 0)
	heading.add_theme_constant_override("separation", 22)
	wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var slot := _cards.get_index()
	chapter_scroll = ScrollContainer.new()
	chapter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chapter_scroll.follow_focus = true
	chapter_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_child(chapter_scroll)
	content.move_child(chapter_scroll, slot)
	_cards.reparent(chapter_scroll, false)
	_cards.size_flags_vertical = SIZE_EXPAND_FILL
	for family_label in family_labels.values():
		family_label.add_theme_font_size_override("font_size", 16)
	next_hint = Label.new()
	next_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_hint.add_theme_font_size_override("font_size", 16)
	next_hint.add_theme_color_override("font_color", Color("ffeaa8"))
	next_hint.hide()
	content.add_child(next_hint)
	content.move_child(next_hint, close_button.get_index())
	title_label.add_theme_font_size_override("font_size", 23)
	wave_label.add_theme_font_size_override("font_size", 16)
	coin_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt_style = Paper.box(Color("27214c"), Color("19ebda"), 2, 8)
	_sold_style = Paper.box(Color("271a37"), Color("8a74a0"), 2, 8)
	var backgrounds := [Color("402037"), Color("182d44"), Color("39204f")]
	for i in offer_buttons.size():
		var button := offer_buttons[i]
		var family := FAMILY_ORDER[i / 2]
		var base := Paper.box(backgrounds[i / 2], _family_color(family), 2, 8)
		button.add_theme_stylebox_override("normal", base)
		button.add_theme_font_size_override("font_size", 16)
		button.custom_minimum_size.y = 104
		button.size_flags_vertical = SIZE_EXPAND_FILL
	apply_viewport_size(get_viewport().get_visible_rect().size)

func set_preview(text: String) -> void:
	if next_hint == null:
		return
	next_hint.text = text
	next_hint.visible = not text.is_empty()

func show_screen() -> void:
	if chapter_scroll != null:
		chapter_scroll.scroll_vertical = 0
	visible = true
	_refresh()
	_focus_first_available()

func hide_screen() -> void:
	visible = false

func apply_viewport_size(viewport_size: Vector2) -> void:
	panel.custom_minimum_size = Vector2(
		minf(928.0, viewport_size.x - 32.0),
		minf(626.0 if chapter_scroll != null else 508.0, viewport_size.y - 32.0)
	)

func get_required_size() -> Vector2:
	return panel.get_combined_minimum_size() + Vector2(32, 32)

func _refresh() -> void:
	var wave := int(current_state.get("wave", 0))
	var coins := int(current_state.get("coins", 0))
	var reward_claimed := bool(current_state.get("reward_claimed", false))
	wave_label.text = "第 %d 次遭遇战利品" % wave
	coin_label.text = "金币 %d" % coins
	hint_label.text = "先免费领取一张获胜奖励" if not reward_claimed else "可继续购买，完成整备后继续探索"
	close_button.disabled = not bool(current_state.get("can_close", false))

	current_offers.clear()
	var family_entries: Variant = current_state.get("families", [])
	var entries: Array = family_entries if family_entries is Array else []
	var lowest_price := 0
	for family_id in FAMILY_ORDER:
		var entry := _find_family(entries, family_id)
		var levels: Dictionary = current_state.get("family_levels", {})
		var label: Label = family_labels[family_id]
		var level := int(levels.get(family_id, 1))
		var family_name := String(entry.get("label", _family_label(family_id)))
		label.text = "%s  Lv.%d" % [family_name, level]
		if chapter_scroll != null:
			var hint := String(entry.get("evolution_hint", ""))
			label.text = "%s %d级" % [family_name, level]
			if not hint.is_empty():
				label.text += "  ·  " + hint
		var offers_value: Variant = entry.get("offers", [])
		# The number keys and the three independent columns share fixed slots.
		# Missing offers are empty UI slots, never entries in the transaction.
		for slot in 2:
			var index := current_offers.size()
			var offer: Dictionary = {}
			if offers_value is Array and slot < offers_value.size() and offers_value[slot] is Dictionary:
				offer = offers_value[slot]
			current_offers.append(offer)
			if offer.is_empty():
				var button := offer_buttons[index]
				button.disabled = true
				if _sold_style != null:
					button.add_theme_stylebox_override("disabled", _sold_style)
				button.text = "%d. 暂无更多卡牌\n%s" % [index + 1, String(entry.get("empty_slot_reason", ""))]
				button.tooltip_text = button.text
				continue
			_show_offer(index, offer, coins, reward_claimed)
			var cost := int(offer.get("cost", 0))
			if cost > 0 and not offer.get("sold", false) and not offer.get("capped", false):
				lowest_price = cost if lowest_price == 0 else mini(cost, lowest_price)
	if wave == 1 and current_state.get("stage_kind") == "encounter" and lowest_price > coins:
		coin_label.text += " · 可直接完成整备，金币会保留" if reward_claimed else " · 本次免费选一张，金币留到下次"
	if chapter_scroll != null:
		_link_chapter_focus()

func _link_chapter_focus() -> void:
	# Disabled buttons still accept Tab. Keep both navigation orders inside
	# the shop as claims, purchases and balance changes enable different cards.
	var down := offer_buttons.duplicate()
	down.append(close_button)
	var across := offer_buttons.slice(0, offer_buttons.size(), 2)
	across.append_array(offer_buttons.slice(1, offer_buttons.size(), 2))
	across.append(close_button)
	for button in down:
		button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
	var enabled := func(button: Button) -> bool: return not button.disabled
	down = down.filter(enabled)
	across = across.filter(enabled)
	for i in down.size():
		var after := (i + 1) % down.size()
		down[i].focus_previous = down[i].get_path_to(down[i - 1])
		down[i].focus_next = down[i].get_path_to(down[after])
		down[i].focus_neighbor_top = down[i].focus_previous
		down[i].focus_neighbor_bottom = down[i].focus_next
		across[i].focus_neighbor_left = across[i].get_path_to(across[i - 1])
		across[i].focus_neighbor_right = across[i].get_path_to(across[after])

func _show_offer(index: int, offer: Dictionary, coins: int, reward_claimed: bool) -> void:
	var button := offer_buttons[index]
	var sold := bool(offer.get("sold", false))
	var capped := bool(offer.get("capped", false))
	var specialization: bool = offer.get("kind") == "specialization"
	var cost := int(offer.get("cost", 0))
	var details := "仅本局有效" if specialization else "层数 %d · 售价 %d 金币" % [int(offer.get("rank", 0)), cost]
	var action := "免费领取"
	if sold:
		action = "已获得"
	elif capped:
		action = "已达上限"
	elif not specialization and coins < cost:
		action = "还差 %d 金币" % (cost - coins) if reward_claimed else "免费领取 · 另购还差 %d" % (cost - coins)
	elif reward_claimed:
		action = "仅限免费领取" if specialization else "购买"
	button.disabled = sold or capped or bool(current_state.get("closed", false)) or (reward_claimed and not offer.get("affordable", false))
	if chapter_scroll != null:
		var level := "仅本关" if specialization else "%d/%d 级  ·  %d 金币" % [int(offer.get("rank", 0)), int(offer.get("max_rank", 1)), cost]
		button.text = "%d. %s   %s\n%s\n%s" % [
			index + 1, String(offer.label), level, String(offer.description), action,
		]
		button.tooltip_text = button.text
		button.add_theme_stylebox_override("disabled", _receipt_style if sold else _sold_style)
		return
	button.text = "%d. %s\n%s\n%s\n[ %s ]" % [
		index + 1,
		String(offer.get("label", "未知模块")),
		String(offer.get("description", "")),
		details,
		action,
	]
	button.tooltip_text = button.text

func _find_family(entries: Array, family_id: String) -> Dictionary:
	for entry_value in entries:
		if entry_value is Dictionary and String(entry_value.get("id", "")) == family_id:
			return entry_value
	return {"id": family_id, "label": _family_label(family_id), "offers": []}

func _focus_first_available() -> void:
	if not is_visible_in_tree():
		return
	# Accepting an offer must never aim the next Enter at a paid purchase.
	if chapter_scroll != null and not close_button.disabled:
		close_button.grab_focus()
		return
	for button in offer_buttons:
		if button.visible and not button.disabled:
			button.grab_focus()
			return
	if not close_button.disabled:
		close_button.grab_focus()

func _on_offer_pressed(index: int) -> void:
	if not is_visible_in_tree() or index < 0 or index >= current_offers.size() or offer_buttons[index].disabled:
		return
	offer_selected.emit(current_offers[index].duplicate(true))

func _family_label(family_id: String) -> String:
	match family_id:
		"ballistics": return "火力"
		"mobility": return "机动"
		"automation": return "工程"
	return "通用"

func _family_color(family_id: String) -> Color:
	match family_id:
		"ballistics": return Color("ffd140")
		"mobility": return Color("2cebdd")
		"automation": return Color("ef95ff")
	return Color("fff2cd")
