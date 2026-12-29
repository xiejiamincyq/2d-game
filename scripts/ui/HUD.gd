extends Control
class_name GameHUD

signal pause_requested
signal bgm_volume_changed(value: float)
signal bgm_mute_changed(muted: bool)

const Pixel = preload("res://scripts/ui/PixelUI.gd")
const DEFAULT_GRID_TOP_MARGIN := 12

var grid_margin: MarginContainer
var grid: GridContainer
var health_bar: ProgressBar
var health_value_label: Label
var shield_value_label: Label
var coin_value_label: Label
var wave_label: Label
var level_label: Label
var stats_label: Label
var combo_panel: PanelContainer
var combo_label: Label
var overdrive_panel: PanelContainer
var overdrive_label: Label
var overdrive_bar: ProgressBar
var pause_button: Button
var bgm_toggle_button: Button
var bgm_volume_slider: HSlider
var toast_overlay: PanelContainer
var toast_label: Label
var toast_tween: Tween
var collection_panel: PanelContainer
var collection_label: Label
var collection_bar: ProgressBar
var bottom_status_stack: VBoxContainer
var layout_viewport_size := Vector2(1280, 720)
var _last_kills := -1
var _last_elapsed_second := -1
var _charge_style_initialized := false
var _last_charge_active := false
var _last_charge_percent := -1
var _grid_layout_pending := false
var overdrive_detail: Label
var charge_gain: Label
var _gain_time := 0.0
var _burst_gain := 0.0
var _last_overdrive_tenth := -1
var _chapter_layout := false
var _obstruction_clock := 0.0
var _stats_fade_remaining := 0.0
var _stage_fade_remaining := 0.0
var _faded_cards: Array[Control] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()

func _build_hud() -> void:
	grid_margin = MarginContainer.new()
	grid_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid_margin.add_theme_constant_override("margin_left", 14)
	grid_margin.add_theme_constant_override("margin_top", DEFAULT_GRID_TOP_MARGIN)
	grid_margin.add_theme_constant_override("margin_right", 14)
	grid_margin.add_theme_constant_override("margin_bottom", 12)
	grid_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid_margin)

	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid_margin.add_child(grid)
	grid.minimum_size_changed.connect(_queue_grid_layout)

	var health_box := _make_card()
	var health_row := HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 8)
	health_value_label = _make_label("100 / 100")
	health_bar = _make_bar(Pixel.RED)
	shield_value_label = _make_label("护盾 0 / 60")
	health_row.add_child(Pixel.icon("heart", Pixel.RED, 2))
	health_row.add_child(health_value_label)
	health_row.add_child(Pixel.icon("shield", Pixel.CYAN, 2))
	health_row.add_child(shield_value_label)
	health_box.add_child(health_row)
	health_box.add_child(health_bar)
	health_box.alignment = BoxContainer.ALIGNMENT_CENTER
	grid.add_child(health_box.get_parent())

	var progression_box := _make_card()
	level_label = _make_title("火力:1  机动:1  工程:1")
	coin_value_label = _make_label("金币 0")
	progression_box.add_child(level_label)
	var wallet := HBoxContainer.new()
	wallet.add_child(Pixel.icon("coin", Pixel.GOLD, 2))
	coin_value_label.add_theme_color_override("font_color", Pixel.GOLD)
	wallet.add_child(coin_value_label)
	progression_box.add_child(wallet)
	progression_box.alignment = BoxContainer.ALIGNMENT_CENTER
	grid.add_child(progression_box.get_parent())

	var wave_box := _make_card()
	wave_label = _make_title("遭遇 -- / --")
	stats_label = _make_label("击杀 0    用时 00:00")
	wave_box.add_child(wave_label)
	wave_box.add_child(stats_label)
	wave_box.alignment = BoxContainer.ALIGNMENT_CENTER
	grid.add_child(wave_box.get_parent())

	var controls_box := _make_card()
	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 8)
	bgm_toggle_button = Button.new()
	bgm_toggle_button.text = "音乐"
	bgm_toggle_button.toggle_mode = true
	bgm_toggle_button.custom_minimum_size = Vector2(60, 44)
	bgm_toggle_button.tooltip_text = "静音 / 恢复音乐"
	bgm_toggle_button.toggled.connect(func(muted: bool) -> void: bgm_mute_changed.emit(muted))
	audio_row.add_child(bgm_toggle_button)
	bgm_volume_slider = HSlider.new()
	bgm_volume_slider.min_value = 0.0
	bgm_volume_slider.max_value = 100.0
	bgm_volume_slider.value = 65.0
	bgm_volume_slider.custom_minimum_size = Vector2(100, 16)
	bgm_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_volume_slider.tooltip_text = "音乐音量"
	bgm_volume_slider.value_changed.connect(func(value: float) -> void: bgm_volume_changed.emit(value / 100.0))
	pause_button = Button.new()
	pause_button.text = "暂停"
	pause_button.tooltip_text = "空格 / Esc 暂停或继续"
	pause_button.custom_minimum_size = Vector2(100, 44)
	pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_button.focus_mode = Control.FOCUS_ALL
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	audio_row.add_child(pause_button)
	controls_box.add_child(audio_row)
	controls_box.add_child(bgm_volume_slider)
	grid.add_child(controls_box.get_parent())

	combo_panel = PanelContainer.new()
	combo_panel.visible = false
	combo_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_panel.position = Vector2(-80, 130)
	combo_panel.custom_minimum_size = Vector2(160, 44)
	combo_label = _make_title("连杀 x2")
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_panel.add_child(combo_label)
	add_child(combo_panel)
	overdrive_panel = PanelContainer.new()
	overdrive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overdrive_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	overdrive_panel.position = Vector2(-155, -62)
	overdrive_panel.custom_minimum_size = Vector2(310, 44)
	var overdrive_style := StyleBoxFlat.new()
	overdrive_style.bg_color = Color("180829")
	overdrive_style.border_color = Pixel.LILAC
	overdrive_style.set_border_width_all(3)
	overdrive_style.set_corner_radius_all(0)
	overdrive_style.set_content_margin_all(8)
	overdrive_panel.add_theme_stylebox_override("panel", overdrive_style)
	var overdrive_row := HBoxContainer.new()
	overdrive_row.add_theme_constant_override("separation", 10)
	overdrive_label = _make_label("超载 0%")
	overdrive_label.custom_minimum_size.x = 76.0
	overdrive_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overdrive_label.add_theme_color_override("font_color", Color("fff2cd"))
	overdrive_row.add_child(Pixel.icon("bolt", Pixel.PINK, 2))
	overdrive_row.add_child(overdrive_label)
	overdrive_bar = _make_bar(Color("35b8ac"))
	overdrive_bar.max_value = 100.0
	overdrive_bar.value = 0.0
	overdrive_bar.custom_minimum_size = Vector2(196, 10)
	overdrive_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overdrive_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overdrive_row.add_child(overdrive_bar)
	overdrive_panel.add_child(overdrive_row)
	add_child(overdrive_panel)

	collection_panel = PanelContainer.new()
	collection_panel.visible = false
	collection_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collection_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	collection_panel.position = Vector2(-190, -118)
	collection_panel.custom_minimum_size = Vector2(380, 58)
	var collection_box := VBoxContainer.new()
	collection_box.add_theme_constant_override("separation", 5)
	collection_label = _make_title("倒计时：5.0s")
	collection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	collection_bar = _make_bar(Color("35b8ac"))
	collection_bar.custom_minimum_size = Vector2(350, 8)
	collection_box.add_child(collection_label)
	collection_box.add_child(collection_bar)
	collection_panel.add_child(collection_box)
	add_child(collection_panel)

	toast_overlay = PanelContainer.new()
	toast_overlay.visible = false
	toast_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_overlay.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_overlay.position = Vector2(-170, 82)
	toast_overlay.custom_minimum_size = Vector2(340, 52)
	toast_label = _make_title("")
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_overlay.add_child(toast_label)
	add_child(toast_overlay)
	_build_bottom_status_layout()

func enable_chapter_layout(volume_parent: Container) -> void:
	if _chapter_layout:
		return
	_chapter_layout = true
	bgm_volume_slider.reparent(volume_parent, false)
	bgm_volume_slider.custom_minimum_size = Vector2(200, 44)
	bgm_volume_slider.focus_mode = Control.FOCUS_ALL
	pause_button.custom_minimum_size.x = 68
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_label.add_theme_font_size_override("font_size", 15)
	level_label.add_theme_font_size_override("font_size", 15)
	var widths := [238, 184, 286, 160]
	for index in widths.size():
		var card: PanelContainer = grid.get_child(index)
		card.custom_minimum_size = Vector2(widths[index], 54)
		var style := card.get_theme_stylebox("panel") as StyleBoxFlat
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		style.shadow_size = 2
		card.get_child(0).add_theme_constant_override("separation", 1)
	_faded_cards = [grid.get_child(1), grid.get_child(2)]
	for label in [coin_value_label, wave_label, level_label, stats_label]:
		label.add_theme_color_override("font_outline_color", Pixel.DARK)
		label.add_theme_constant_override("outline_size", 4)
	# The combo no longer competes with the Boss bar and incoming enemies.
	var chips := HBoxContainer.new()
	chips.name = "ChargeAndCombo"
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_status_stack.add_child(chips)
	overdrive_panel.reparent(chips, false)
	combo_panel.reparent(chips, false)
	combo_panel.custom_minimum_size = Vector2(116, 44)
	var combo_style := overdrive_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	combo_panel.add_theme_stylebox_override("panel", combo_style)
	overdrive_detail = _make_label("")
	overdrive_detail.name = "OverdriveTimer"
	charge_gain = _make_label("")
	charge_gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	charge_gain.add_theme_color_override("font_color", Pixel.CREAM)
	charge_gain.add_theme_color_override("font_outline_color", Pixel.DARK)
	charge_gain.add_theme_constant_override("outline_size", 5)
	charge_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	charge_gain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overdrive_bar.add_child(charge_gain)
	charge_gain.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	charge_gain.offset_left = -128
	charge_gain.offset_right = -5
	charge_gain.offset_top = -14
	charge_gain.offset_bottom = 14
	charge_gain.hide()
	overdrive_detail.add_theme_color_override("font_color", Color("ffb372"))
	overdrive_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overdrive_detail.hide()
	overdrive_bar.get_parent().add_child(overdrive_detail)
	_refresh_grid_columns()

func update_threats(delta: float, enemies: Array, projectiles: Node, player: Node2D) -> void:
	# Actor anchors sit below heads and health ticks. Include their visible
	# height and motion between samples. Health and pause stay solid.
	if not _chapter_layout:
		return
	_obstruction_clock -= delta
	_stats_fade_remaining -= delta
	_stage_fade_remaining -= delta
	if _obstruction_clock > 0:
		return
	_obstruction_clock = 1.0 / 24.0
	var world_to_hud := get_viewport().get_canvas_transform()
	var stats_rect := _faded_cards[0].get_global_rect()
	var stage_rect := _faded_cards[1].get_global_rect()
	var stats_area := stats_rect.grow_individual(36, 28, 36, 86)
	var stage_area := stage_rect.grow_individual(36, 28, 36, 86)
	var player_at := world_to_hud * player.global_position
	var stats_busy := stats_area.has_point(player_at)
	var stage_busy := stage_area.has_point(player_at)
	for actor in enemies:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion():
			continue
		var at: Vector2 = world_to_hud * actor.global_position
		stats_busy = stats_busy or stats_area.has_point(at)
		stage_busy = stage_busy or stage_area.has_point(at)
		if stats_busy and stage_busy:
			break
	if not stats_busy or not stage_busy:
		stats_area = stats_rect.grow(30)
		stage_area = stage_rect.grow(30)
		for projectile in projectiles.get_children():
			if not projectile is Node2D or projectile.is_queued_for_deletion():
				continue
			if projectile is Projectile:
				if projectile.target_group != &"player":
					continue
			elif projectile.get("target_player") == null and not projectile.is_in_group(&"enemies"):
				continue
			var at: Vector2 = world_to_hud * projectile.global_position
			stats_busy = stats_busy or stats_area.has_point(at)
			stage_busy = stage_busy or stage_area.has_point(at)
			if stats_busy and stage_busy:
				break
	if stats_busy:
		_stats_fade_remaining = 0.12
	if stage_busy:
		_stage_fade_remaining = 0.12
	_fade_threat_panel(_faded_cards[0], _stats_fade_remaining > 0)
	_fade_threat_panel(_faded_cards[1], _stage_fade_remaining > 0)

func _fade_threat_panel(panel: Control, obstructed: bool) -> void:
	# Keep the plate at 24% while preserving the contrast of its data.
	panel.modulate.a = 0.36 if obstructed else 1.0
	panel.self_modulate.a = 2.0 / 3.0 if obstructed else 1.0

func _build_bottom_status_layout() -> void:
	bottom_status_stack = VBoxContainer.new()
	bottom_status_stack.name = "BottomStatusStack"
	bottom_status_stack.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_status_stack.offset_left = 14.0
	bottom_status_stack.offset_right = -14.0
	bottom_status_stack.offset_bottom = -18.0
	bottom_status_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_status_stack.add_theme_constant_override("separation", 8)
	add_child(bottom_status_stack)
	for panel: Control in [collection_panel, overdrive_panel]:
		panel.reparent(bottom_status_stack, false)
		panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_status_stack.minimum_size_changed.connect(_update_bottom_status_inset)
	_update_bottom_status_inset()

func _update_bottom_status_inset() -> void:
	# Font metrics can make the countdown taller than its nominal 58px minimum.
	# Keep the charge bar's original 18px bottom inset and fit the whole stack.
	bottom_status_stack.offset_top = -18.0 - bottom_status_stack.get_combined_minimum_size().y

func _make_card() -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.minimum_size_changed.connect(_queue_grid_layout)
	panel.custom_minimum_size = Vector2(210, 80)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("180829")
	style.border_color = Pixel.LILAC
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(10)
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.shadow_color = Color("110622aa")
	style.shadow_size = 4
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	return box

func _make_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("fff2cd"))
	return label

func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	return label

func _make_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(180, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(0)
	bar.add_theme_stylebox_override("fill", fill)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("45245a")
	background.border_color = Pixel.PLUM
	background.set_border_width_all(1)
	background.set_corner_radius_all(0)
	bar.add_theme_stylebox_override("background", background)
	var ticks := Control.new()
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_child(ticks)
	ticks.draw.connect(func() -> void:
		for i in range(1, 10):
			ticks.draw_rect(Rect2(roundf(ticks.size.x * i / 10.0) - 1, 0, 3, ticks.size.y), Pixel.INK)
	)
	return bar

func apply_viewport_size(viewport_size: Vector2) -> void:
	layout_viewport_size = viewport_size
	_refresh_grid_columns()

func _queue_grid_layout() -> void:
	if _grid_layout_pending:
		return
	_grid_layout_pending = true
	_refresh_grid_columns.call_deferred()

func _refresh_grid_columns() -> void:
	_grid_layout_pending = false
	var required_width := 28.0 + 3.0 * grid.get_theme_constant("h_separation")
	for child: Control in grid.get_children():
		required_width += child.get_combined_minimum_size().x
	grid.columns = 2 if layout_viewport_size.x < maxf(900.0, required_width) else 4

func get_required_size() -> Vector2:
	var minimum := grid.get_combined_minimum_size() + Vector2(28, 24)
	return Vector2(minf(minimum.x, layout_viewport_size.x), minf(minimum.y, layout_viewport_size.y))

func set_health(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_value_label.text = "%d / %d" % [int(ceil(current)), int(maximum)]

func set_shield(value: float, maximum: float) -> void:
	shield_value_label.text = "护盾 %d / %d" % [int(ceil(value)), int(maximum)]

func set_progression_state(state: Dictionary) -> void:
	var levels: Dictionary = state.get("family_levels", {})
	coin_value_label.text = "金币 %d" % int(state.get("coins", 0))
	level_label.text = "火力:%d  机动:%d  工程:%d" % [
		int(levels.get("ballistics", 1)),
		int(levels.get("mobility", 1)),
		int(levels.get("automation", 1)),
	]

func set_wave(index: int, total: int, remaining: int) -> void:
	wave_label.text = "遭遇 %d / %d    剩余 %d" % [index, total, remaining]

func set_run_stats(kills: int, elapsed_seconds: float) -> void:
	var whole_seconds := int(elapsed_seconds)
	if kills == _last_kills and whole_seconds == _last_elapsed_second:
		return
	_last_kills = kills
	_last_elapsed_second = whole_seconds
	stats_label.text = "击杀 %d    用时 %02d:%02d" % [kills, whole_seconds / 60, whole_seconds % 60]

func set_combo(count: int) -> void:
	combo_panel.visible = count > 1
	combo_label.text = "连杀 x%d" % count
	combo_label.add_theme_color_override("font_color", Color("fff2cd"))

func clear_combo() -> void:
	combo_panel.visible = false

func set_overdrive(active: bool, remaining: float = 0.0) -> void:
	if _chapter_layout:
		var tenth := maxi(1, roundi(remaining * 10.0)) if active else -1
		if _last_overdrive_tenth != tenth:
			overdrive_detail.visible = active
			overdrive_detail.text = "%.1fs  无敌 · 全武器强化" % (tenth / 10.0) if active else ""
			_last_overdrive_tenth = tenth
		return
	if not active:
		return
	combo_panel.visible = true
	combo_label.text = "超载 %.1fs  无敌 · 全武器强化" % maxf(0.0, remaining)
	combo_label.add_theme_color_override("font_color", Color("ffd140"))

func note_charge_gain(amount: float, from_boss: bool) -> void:
	if charge_gain == null:
		return
	# Group rapid hits into one running subtotal. Mob rewards stay discrete.
	_burst_gain = _burst_gain + amount if from_boss else 0.0
	_gain_time = 0.72
	var shown := _burst_gain if from_boss else amount
	var value := str(roundi(shown)) if is_equal_approx(shown, roundf(shown)) else ("%.2f" % shown).trim_suffix("0")
	charge_gain.text = ("首领 +" if from_boss else "+") + value
	charge_gain.show()

func advance_charge_gain(delta: float) -> void:
	if _gain_time > 0.0:
		_gain_time = maxf(0.0, _gain_time - delta)
		if _gain_time == 0.0:
			_burst_gain = 0.0
			charge_gain.hide()

func set_overdrive_charge(value: float, active: bool) -> void:
	if active and _gain_time > 0.0:
		advance_charge_gain(_gain_time)
	var clamped_value := clampf(value, 0.0, 100.0)
	var percent := int(round(clamped_value))
	var state_changed := not _charge_style_initialized or active != _last_charge_active
	# Preserve continuous bar motion; only the integer caption is quantized.
	overdrive_bar.value = clamped_value
	if state_changed or percent != _last_charge_percent:
		overdrive_label.text = "超载运行" if active else "超载 %d%%" % percent
	if state_changed:
		_set_bar_fill_color(overdrive_bar, Color("f27a4b") if active else Color("35b8ac"))
		var panel_style := overdrive_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if panel_style != null:
			panel_style.border_color = Color("ffd140") if active else Pixel.LILAC
	_charge_style_initialized = true
	_last_charge_active = active
	_last_charge_percent = percent

func _set_bar_fill_color(bar: ProgressBar, color: Color) -> void:
	var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = color

func set_collection_window(remaining: float, duration: float) -> void:
	var safe_duration := maxf(duration, 0.01)
	collection_bar.max_value = safe_duration
	collection_bar.value = clampf(remaining, 0.0, safe_duration)
	if _chapter_layout:
		var benefit := "超载计时暂停" if _last_charge_active else "保留当前充能"
		collection_label.text = "拾取  %.1fs   ·   %s" % [maxf(0.0, remaining), benefit]
	else:
		collection_label.text = "倒计时：%.1fs" % maxf(0.0, remaining)
	collection_panel.visible = remaining > 0.0
	collection_panel.modulate.a = clampf(remaining / 0.35, 0.0, 1.0)

func show_toast(text: String) -> void:
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_label.text = "模块上线 // " + text
	toast_overlay.visible = true
	toast_overlay.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(1.0)
	toast_tween.tween_property(toast_overlay, "modulate:a", 0.0, 0.25)
	toast_tween.tween_callback(_finish_toast)

func _finish_toast() -> void:
	toast_overlay.visible = false
	toast_overlay.modulate.a = 1.0
