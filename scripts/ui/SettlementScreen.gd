extends Control
class_name SettlementScreen

signal offer_selected(offer: Dictionary)
signal close_requested

const Paper = preload("res://scripts/ui/CampaignMenuTheme.gd")
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const ShopCard = preload("res://scripts/ui/B1ShopCard.gd")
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
var _compact := false
var _legend: Label
var _box: VBoxContainer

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

	theme = Paper.create()
	Pixel.apply(theme)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Pixel.frame(Pixel.LILAC, Pixel.INK, 14))
	center.add_child(panel)

	_box = VBoxContainer.new()
	panel.add_child(_box)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 14)
	_box.add_child(heading)
	heading.add_child(Pixel.icon("trophy", Pixel.GOLD, 2))
	title_label = Label.new()
	title_label.text = "遭遇战利品 / 构筑升级"
	heading.add_child(title_label)
	wave_label = Label.new()
	wave_label.size_flags_horizontal = SIZE_EXPAND_FILL
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_label.add_theme_color_override("font_color", Pixel.LILAC)
	heading.add_child(wave_label)
	heading.add_child(Pixel.icon("coin", Pixel.GOLD, 2))
	coin_label = Label.new()
	coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_label.add_theme_color_override("font_color", Pixel.GOLD)
	heading.add_child(coin_label)

	var instructions := HBoxContainer.new()
	_box.add_child(instructions)
	hint_label = Label.new()
	hint_label.size_flags_horizontal = SIZE_EXPAND_FILL
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_color_override("font_color", Pixel.CYAN)
	instructions.add_child(hint_label)
	_legend = Label.new()
	_legend.text = "仅首通可继承核心或辅助 1 级"
	_legend.add_theme_color_override("font_color", Pixel.LILAC)
	_legend.hide()
	instructions.add_child(_legend)

	_cards = HBoxContainer.new()
	_cards.size_flags_vertical = SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 8)
	_box.add_child(_cards)
	for family_id in FAMILY_ORDER:
		var accent := _family_color(family_id)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 4)
		_cards.add_child(column)
		var family_label := Label.new()
		family_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		family_label.add_theme_color_override("font_color", accent)
		family_label.add_theme_stylebox_override("normal", Pixel.flat(Pixel.INK.lerp(accent, 0.18)))
		var mark := Pixel.icon(family_id, accent, 2)
		family_label.add_child(mark)
		family_label.resized.connect(_fit_family.bind(family_label))
		mark.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_MINSIZE)
		mark.offset_left += 5
		mark.offset_right += 5
		column.add_child(family_label)
		family_labels[family_id] = family_label
		for _slot in range(2):
			var button := ShopCard.new()
			button.setup(offer_buttons.size(), accent)
			button.pressed.connect(_on_offer_pressed.bind(offer_buttons.size()))
			button.body.minimum_size_changed.connect(_fit_rows)
			column.add_child(button)
			offer_buttons.append(button)

	close_button = Button.new()
	close_button.text = "完成整备并继续探索"
	close_button.icon = Pixel.glyph("mobility", Pixel.CREAM, 2)
	close_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close_button.add_theme_color_override("font_disabled_color", Pixel.LILAC)
	close_button.add_theme_stylebox_override("normal", Pixel.frame(Pixel.CYAN, Color("0f505f"), 8))
	close_button.add_theme_stylebox_override("disabled", Pixel.frame(Color("675083"), Color("2c1c42"), 8))
	close_button.focus_mode = FOCUS_ALL
	close_button.pressed.connect(func() -> void: close_requested.emit())
	_box.add_child(close_button)
	apply_viewport_size(get_viewport().get_visible_rect().size)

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
	_legend.show()
	var slot := _cards.get_index()
	chapter_scroll = ScrollContainer.new()
	chapter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chapter_scroll.follow_focus = true
	chapter_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_box.add_child(chapter_scroll)
	_box.move_child(chapter_scroll, slot)
	_cards.reparent(chapter_scroll, false)
	_cards.size_flags_horizontal = SIZE_EXPAND_FILL
	next_hint = Label.new()
	next_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_hint.add_theme_color_override("font_color", Color("ffeaa8"))
	next_hint.add_theme_constant_override("line_spacing", 1)
	next_hint.hide()
	_box.add_child(next_hint)
	_box.move_child(next_hint, close_button.get_index())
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
	_compact = viewport_size.y < 680 or viewport_size.x < 1140
	panel.custom_minimum_size = Vector2(
		minf(1120.0, viewport_size.x - 32.0), minf(658.0, viewport_size.y - 32.0)
	)
	_box.add_theme_constant_override("separation", 4 if _compact else 9)
	Pixel.heading(title_label, 23 if _compact else 29)
	for label in [wave_label, coin_label, hint_label, next_hint]:
		if label:
			label.add_theme_font_size_override("font_size", 16 if _compact else 18)
	_legend.add_theme_font_size_override("font_size", 15 if _compact else 17)
	close_button.add_theme_font_size_override("font_size", 17 if _compact else 20)
	close_button.custom_minimum_size.y = 40 if _compact else 52
	for family_label: Label in family_labels.values():
		family_label.custom_minimum_size.y = 24 if _compact else 30
		family_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_fit_family(family_label)
	for button: ShopCard in offer_buttons:
		button.set_compact(_compact)
	_fit_rows()

func _fit_family(label: Label) -> void:
	# Leave the family emblem clear when two missing prerequisites are named.
	var size_px := 15 if _compact else 18
	var space := label.size.x - 55
	var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var target := size_px - 1 if width > space else size_px
	if label.get_theme_font_size("font_size") != target:
		label.add_theme_font_size_override("font_size", target)

func _fit_rows() -> void:
	# One tall description should grow its whole row, not displace just
	# the second item of one family. Excess height goes inside the scroll.
	if offer_buttons.size() != 6:
		return
	for row in 2:
		var required := 0.0
		for index in range(row, 6, 2):
			required = maxf(required, (offer_buttons[index] as ShopCard).required_height())
		for index in range(row, 6, 2):
			offer_buttons[index].custom_minimum_size.y = required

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
				label.text += " · " + hint
		_fit_family(label)
		var offers_value: Variant = entry.get("offers", [])
		# The number keys and the three independent columns share fixed slots.
		# Missing offers are empty UI slots, never entries in the transaction.
		for slot in 2:
			var index := current_offers.size()
			var offer: Dictionary = {}
			if offers_value is Array and slot < offers_value.size() and offers_value[slot] is Dictionary:
				offer = offers_value[slot]
			current_offers.append(offer)
			var button := offer_buttons[index] as ShopCard
			button.present(offer, coins, reward_claimed, bool(current_state.get("closed", false)), String(entry.get("empty_slot_reason", "")))
			var cost := int(offer.get("cost", 0))
			if cost > 0 and not offer.get("sold", false) and not offer.get("capped", false):
				lowest_price = cost if lowest_price == 0 else mini(cost, lowest_price)
	if wave == 1 and current_state.get("stage_kind") == "encounter" and lowest_price > coins:
		coin_label.text += " · 可直接完成整备，金币会保留" if reward_claimed else " · 本次免费选一张，金币留到下次"
	if chapter_scroll != null:
		_link_chapter_focus()
	_fit_rows()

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
