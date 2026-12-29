extends Control
class_name BossHealthBar

const Pixel = preload("res://scripts/ui/PixelUI.gd")
const BossSkin = preload("res://scripts/effects/B1BossSkin.gd")
const MOVES := {
	&"lash":"藤鞭", &"roots":"根刺", &"seeds":"种雨",
	&"jet":"短扇喷", &"ram":"冲撞", &"vents":"热喷口",
	&"ripple":"空心环潮", &"pincer":"侧钳横扫", &"salt":"盐壳喷射",
	&"page":"页刃", &"seal":"菌封", &"brood":"孢群",
	&"bell":"钟槌", &"pendant":"双坠", &"crown":"冠钟",
	&"beam":"窄束", &"probes":"探针", &"refract":"折射",
}
const CHANGES := [
	["花冠展开", "荆棘生长"], ["双炉点火", "双肩喷焰"], ["盐晶生长", "珊瑚成甲"],
	["菌伞展开", "书签垂落"], ["双角展开", "群铃共振"], ["棱镜展开", "副眼开启"],
]
const CHAPTER_COLORS := [Pixel.LIME, Pixel.ORANGE, Pixel.CYAN, Pixel.PINK, Pixel.GOLD, Color("ff91d2")]
const BASE_WIDTH := 760.0
const BAR_HEIGHT := 34.0
const TOP_SAFE_OFFSET := 126.0
const MIN_WIDTH_RATIO := 0.72
const MAX_WIDTH_RATIO := 0.90
const BACKGROUND_COLOR := Color("180829")
const FILL_COLOR := Color("ff714f")
const MARKER_COLOR := Color("ffdfae")
const BORDER_COLOR := Color("ffdfae")

var portrait: Texture2D
var cue_label: Label
var _combat: Node
var _chapter := 0
var _accent := BORDER_COLOR
var _phase := 1
var _segments := 0
var _cue_color := Pixel.GOLD
var _trail := 1.0
var _detail: Control
var _display_name := ""
var name_label: Label
var phase_label: Label
var health_value_label: Label
var health_bar: ProgressBar
var thresholds: Array[float] = [0.70, 0.35]
var threshold_markers: Array[ColorRect] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	set_process(false)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_build()
	resized.connect(_update_threshold_markers)
	apply_viewport_size(get_viewport().get_visible_rect().size)
	visible = false

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOR)
	draw_rect(Rect2(0, 0, size.x, 2), Pixel.PLUM)
	draw_rect(Rect2(0, 0, 4, 16), _accent)
	for i in 3:
		var x := size.x - 102 + i * 10
		draw_rect(Rect2(x, 5, 7, 7), _accent if i < _phase else Pixel.TRACK)
	if cue_label.visible and size.x >= 422:
		for i in 8:
			draw_rect(Rect2(size.x - 202 + i * 9, 5, 7, 7), _cue_color if i < _segments else Pixel.TRACK)

func _draw_detail() -> void:
	# Damage lingers on the track briefly. Markers and exact HP stay on top.
	var width := size.x - 6
	var filled := roundf(width * health_bar.ratio)
	if _trail > health_bar.ratio:
		_detail.draw_rect(Rect2(3 + filled, 16, roundf(width * _trail) - filled, 15), Pixel.GOLD)
	_detail.draw_rect(Rect2(3, 16, filled, 2), Color("ffb668"))
	_detail.draw_rect(Rect2(3, 29, filled, 2), Color("db415b"))
	for mark in threshold_markers:
		_detail.draw_rect(Rect2(mark.position.x - 2, 16, 7, 15), Pixel.PLUM)
		_detail.draw_rect(Rect2(mark.position.x - 3, 16, 9, 3), mark.color)
	if portrait != null and is_instance_valid(_combat) and _combat.state == _combat.State.ENTRANCE:
		# The introduction lasts only while the entire health rail is full.
		_detail.draw_rect(Rect2(2, 2, 34, 30), Pixel.PLUM)
		_detail.draw_texture_rect(portrait, Rect2(3, 1, 32, 32), false)

func _build() -> void:
	health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_bar.offset_left = 3.0
	health_bar.offset_top = 16.0
	health_bar.offset_right = -3.0
	health_bar.offset_bottom = -3.0
	health_bar.show_percentage = false
	health_bar.step = 0.0
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.add_theme_stylebox_override("background", _make_bar_background_style())
	health_bar.add_theme_stylebox_override("fill", _make_fill_style())
	add_child(health_bar)
	_detail = Control.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.draw.connect(_draw_detail)
	add_child(_detail)
	_detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for threshold in thresholds:
		var marker := ColorRect.new()
		marker.color = MARKER_COLOR
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.tooltip_text = "%d%% phase threshold" % int(threshold * 100.0)
		add_child(marker)
		threshold_markers.append(marker)

	name_label = _make_label("深渊监工 / OVERSEER", HORIZONTAL_ALIGNMENT_LEFT)
	name_label.name = "NameLabel"
	name_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_label.offset_left = 10.0
	name_label.clip_text = true
	name_label.offset_top = 0.0
	name_label.offset_right = -150.0
	name_label.offset_bottom = 16.0
	add_child(name_label)

	phase_label = _make_label("PHASE I", HORIZONTAL_ALIGNMENT_RIGHT)
	phase_label.name = "PhaseLabel"
	phase_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	phase_label.offset_left = -69.0
	phase_label.offset_top = 0.0
	phase_label.offset_right = -8.0
	phase_label.offset_bottom = 16.0
	add_child(phase_label)

	cue_label = _make_label("", HORIZONTAL_ALIGNMENT_RIGHT)
	cue_label.name = "AttackCue"
	cue_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cue_label.offset_top = 0
	cue_label.offset_bottom = 16
	cue_label.hide()
	add_child(cue_label)

	health_value_label = _make_label("0 / 0", HORIZONTAL_ALIGNMENT_CENTER)
	health_value_label.name = "HealthValueLabel"
	health_value_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_value_label.offset_left = 8.0
	health_value_label.offset_top = 15.0
	health_value_label.offset_right = -8.0
	health_value_label.offset_bottom = -2.0
	# The slightly deeper shade keeps numerals >=4.5:1 on both coral fill and lilac track.
	health_value_label.add_theme_color_override("font_color", Color("130426"))
	health_value_label.add_theme_font_size_override("font_size", 11)
	add_child(health_value_label)

func _make_label(text: String, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", BORDER_COLOR)
	return label

func _make_bar_background_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("c8a2ed")
	return style

func _make_fill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = FILL_COLOR
	return style

func get_preferred_width(viewport_size: Vector2) -> float:
	# Pure sizing query for container owners; never changes local position/size.
	var target_width := BASE_WIDTH * viewport_size.y / 720.0
	var minimum_width := viewport_size.x * MIN_WIDTH_RATIO
	var maximum_width := viewport_size.x * MAX_WIDTH_RATIO
	return clampf(target_width, minimum_width, maximum_width)

func apply_viewport_size(viewport_size: Vector2) -> void:
	size = Vector2(get_preferred_width(viewport_size), BAR_HEIGHT)
	# Use an explicit screen-space left edge. This remains exactly centered even
	# when the parent Control has a custom stretch mode or non-default anchors.
	position = Vector2((viewport_size.x - size.x) * 0.5, TOP_SAFE_OFFSET)
	_update_threshold_markers()

func _update_threshold_markers() -> void:
	for marker_index in threshold_markers.size():
		var marker := threshold_markers[marker_index]
		marker.position = Vector2(3.0 + (size.x - 6.0) * thresholds[marker_index] - 1.5, 16.0)
		marker.size = Vector2(3.0, BAR_HEIGHT - 19.0)
	_layout_title()
	_detail.queue_redraw()
	queue_redraw()

func _layout_title() -> void:
	# Fit the same 34 px shared row with and without the combo panel.
	var compact := size.x < 422
	var margin := 120 if compact else 210
	cue_label.offset_right = -margin
	cue_label.offset_left = -margin - 104
	name_label.offset_right = cue_label.offset_left - 6 if cue_label.visible else -114.0
	name_label.text = _display_name.get_slice(" · ", 0) if size.x < 608 else _display_name

func show_boss(display_name: String, maximum_health: float) -> void:
	_reset_binding()
	_display_name = display_name
	_layout_title()
	health_bar.max_value = maxf(maximum_health, 1.0)
	health_bar.value = health_bar.max_value
	_set_health_text(health_bar.value, health_bar.max_value)
	_set_phase(1)
	visible = true
	set_process(true)

func bind_actor(actor: Node) -> void:
	_reset_binding()
	if not is_instance_valid(actor) or not actor.has_method("get_visual_node") or not actor.has_method("get_attack_director"):
		return
	var view: Node = actor.get_visual_node()
	if not is_instance_valid(view):
		return
	var skin := view.get_node_or_null("Facing/Skin/B1BossSkin")
	if skin == null:
		return
	_combat = actor.get_attack_director()
	if not is_instance_valid(_combat):
		return
	_chapter = skin.chapter
	portrait = BossSkin.portrait(_chapter)
	_accent = CHAPTER_COLORS[_chapter - 1]
	name_label.add_theme_color_override("font_color", _accent)
	_sync_cue()

func _reset_binding() -> void:
	_combat = null
	_chapter = 0
	portrait = null
	_accent = BORDER_COLOR
	_trail = 1
	name_label.add_theme_color_override("font_color", _accent)
	_set_cue("", 0, Pixel.GOLD)
	_detail.queue_redraw()
	queue_redraw()

func _process(delta: float) -> void:
	if portrait != null:
		if not is_instance_valid(_combat) or not _combat.is_inside_tree() or _combat.is_queued_for_deletion() or _combat.state == _combat.State.DEATH:
			hide_boss()
			return
		_sync_cue()
	if _trail > health_bar.ratio and not get_tree().paused:
		_trail = move_toward(_trail, health_bar.ratio, delta * maxf(0.36, (_trail - health_bar.ratio) * 6.0))
		_detail.queue_redraw()

func _sync_cue() -> void:
	var form := BossSkin.displayed_phase(_combat)
	if form != _phase:
		_set_phase(form)
	if _combat.state == _combat.State.ENTRANCE:
		_set_cue("首领入场", _combat.state_elapsed / _combat.ENTRANCE_SECONDS, _accent)
	elif _combat.state in [_combat.State.TRANSITION_1, _combat.State.TRANSITION_2]:
		var change: String = CHANGES[_chapter - 1][_combat.current_phase - 1]
		_set_cue(change, _combat.state_elapsed / _combat.TRANSITION_SECONDS, _accent)
	elif not _combat.target_hidden and _combat.action_stage == _combat.Stage.WARNING:
		var move: String = MOVES.get(_combat.action, "攻击")
		_set_cue("蓄力 · " + move, _combat.action_elapsed / _combat.DURATIONS[_combat.action][0], Pixel.GOLD)
	elif not _combat.target_hidden and _combat.action_stage == _combat.Stage.ACTIVE:
		_set_cue(MOVES.get(_combat.action, "攻击") + "！", 1, Color("ff8264"))
	else:
		_set_cue("", 0, Pixel.GOLD)

func _set_cue(text: String, progress: float, color: Color) -> void:
	var steps := clampi(floori(progress * 8.0), 0, 8)
	if cue_label.text == text and _segments == steps and _cue_color == color:
		return
	_segments = steps
	_cue_color = color
	if cue_label.text != text:
		cue_label.text = text
		cue_label.visible = not text.is_empty()
		cue_label.add_theme_color_override("font_color", color)
		name_label.offset_left = 42 if is_instance_valid(_combat) and _combat.state == _combat.State.ENTRANCE else 10
		_layout_title()
		_detail.queue_redraw()
	queue_redraw()

func set_boss_health(current: float, maximum: float, phase: int) -> void:
	health_bar.max_value = maxf(maximum, 1.0)
	health_bar.value = clampf(current, 0.0, health_bar.max_value)
	_trail = maxf(_trail, health_bar.ratio)
	_detail.queue_redraw()
	_set_health_text(health_bar.value, health_bar.max_value)
	_set_phase(BossSkin.displayed_phase(_combat) if is_instance_valid(_combat) else phase)

func hide_boss() -> void:
	visible = false
	set_process(false)
	_reset_binding()

func _set_phase(phase: int) -> void:
	_phase = clampi(phase, 1, 3)
	phase_label.text = "PHASE %s" % ["I", "II", "III"][_phase - 1]
	for i in threshold_markers.size():
		threshold_markers[i].color = Pixel.GOLD if i < _phase - 1 else MARKER_COLOR
	queue_redraw()

func _set_health_text(current: float, maximum: float) -> void:
	var displayed_current := int(ceil(maxf(current, 0.0)))
	var displayed_maximum := int(ceil(maxf(maximum, 1.0)))
	health_value_label.text = "%d / %d" % [displayed_current, displayed_maximum]
