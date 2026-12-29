extends Control
## The route nodes are the actual focusable buttons. The narrow trail reuses
## their stops on the briefing, pause, defeat and inheritance screens.
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const Paper = preload("res://scripts/ui/CampaignMenuTheme.gd")
const Region = preload("res://scripts/ui/CampaignRegionIcon.gd")
const Boss = preload("res://scripts/effects/B1BossSkin.gd")
const ROUTE_COLORS := [Color("70f8c5"), Pixel.CYAN, Color("ff8b94")]
const FAMILY_COLORS := [Pixel.GOLD, Pixel.CYAN, Pixel.PINK]
const DIM := Color("6e528b")
const BOSS := Color("ff7dae")
const PANEL := Color("211037")
const ROUTE_HEIGHT := 244
const TRAIL_HEIGHT := 86

signal inspected(index: int)
var nodes: Array[Button] = []
var family_nodes: Array[Button] = []
var expanded := false
var _show_result := false
var calibrating := false
var highlighted := 0
var _chapter := 1
var _names := ["第一场", "第二场"]
var _boss := "区域首领"
var _risk := ""
var _step := 0
var _branch: StringName = &""
var _unit_icons: Array[Texture2D] = []
var _badges: Dictionary = {}

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	for spec in [["automation", Pixel.PINK], ["trophy", Pixel.GOLD], ["seed", Color("70f8c5")],
		["skull", BOSS], ["shield", Pixel.CYAN], ["heart", Color("ff6579")], ["bolt", Pixel.GOLD]]:
		_badges[spec[0]] = Pixel.glyph(spec[0], spec[1], 3)
	for i in 3:
		var action := _node(ROUTE_COLORS[i], _badges[["heart", "shield", "skull"][i]], i)
		nodes.append(action)
		family_nodes.append(_node(FAMILY_COLORS[i], Pixel.glyph(["ballistics", "mobility", "automation"][i], FAMILY_COLORS[i]), i))
	resized.connect(_arrange)
	set_stage(false)

func _node(tint: Color, icon: Texture2D, index: int) -> Button:
	var button := Button.new()
	button.icon = icon
	button.add_theme_constant_override("h_separation", 14)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed"]:
		var fill := PANEL.lerp(tint, 0.08 if state == "normal" else 0.20)
		var style := Paper.box(fill, tint.darkened(0.26) if state == "normal" else tint, 2, 5)
		style.content_margin_left = 16
		button.add_theme_stylebox_override(state, style)
	button.focus_entered.connect(_inspect.bind(index))
	button.mouse_entered.connect(_inspect.bind(index))
	button.mouse_exited.connect(_restore_focus)
	add_child(button)
	return button

func _restore_focus() -> void:
	var buttons := family_nodes if calibrating else nodes
	for index in buttons.size():
		if buttons[index].has_focus():
			_inspect(index)
			break

func _inspect(index: int) -> void:
	highlighted = index
	inspected.emit(index)
	queue_redraw()

func configure(chapter: int, encounters: Array, boss_name: String, risk: String, step: int, branch: StringName) -> void:
	_chapter = clampi(chapter, 1, 6)
	_boss = boss_name
	_risk = risk
	_branch = branch
	_step = step
	if encounters.size() >= 2:
		_names = [String(encounters[0].name), String(encounters[1].name)]
	_unit_icons.clear()
	for i in 2:
		_unit_icons.append(Region.actor_art(_chapter, i))
	queue_redraw()

func set_stage(is_fork: bool, workshop := false) -> void:
	_show_result = false
	expanded = is_fork
	calibrating = workshop
	highlighted = 0
	custom_minimum_size.y = ROUTE_HEIGHT if expanded else TRAIL_HEIGHT
	for button in nodes:
		button.visible = expanded and not calibrating
	for button in family_nodes:
		button.visible = expanded and calibrating
	_arrange()

func _arrange() -> void:
	if expanded:
		var start := roundf(size.x * 0.27)
		var end := roundf(size.x * 0.75)
		for group in [nodes, family_nodes]:
			for i in group.size():
				group[i].position = Vector2(start, 16 + 74 * i)
				group[i].size = Vector2(end - start, 64)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Pixel.DARK)
	for x in range(8, int(size.x), 20):
		for y in range(8, int(size.y), 20):
			draw_rect(Rect2(x, y, 2, 2), Color("36214c"))
	if _show_result:
		_draw_result()
	elif expanded:
		_draw_fork()
	else:
		_draw_trail()

func show_result(chapter: int) -> void:
	set_stage(false)
	_chapter = clampi(chapter, 1, 6)
	_show_result = true
	show()

func _draw_result() -> void:
	# Where this clear sits in the loop. Later regions are the path ahead,
	# not a claim about what the saved profile has already unlocked.
	var stride := floorf(size.x / 6)
	var start := roundf((size.x - 5 * stride) / 2)
	var height := 31.0
	for i in 5:
		_wire(start + stride * i, height, start + stride * (i + 1), height, ROUTE_COLORS[0] if i + 1 < _chapter else DIM)
	for i in 6:
		var x := start + stride * i
		var tint: Color = Pixel.GOLD if i + 1 == _chapter else (ROUTE_COLORS[0] if i + 1 < _chapter else DIM)
		var rect := Rect2(x - 28, height - 28, 56, 56)
		draw_rect(rect, Region.COLORS[i].lerp(Pixel.DARK, 0.85))
		draw_rect(rect, tint, false, 2)
		draw_texture_rect(Boss.portrait(i + 1), rect, false, Color.WHITE if i < _chapter else Color("9282ac"))
		var text := "通关" if i + 1 == _chapter else "%02d" % (i + 1)
		_text(x, 78, "%s  %s" % [text, Region.Catalog.get_chapter(i + 1).name], tint if tint != DIM else Pixel.LILAC, 14)

func _draw_fork() -> void:
	var middle := 122.0
	var first := roundf(size.x * 0.055)
	var second := roundf(size.x * 0.17)
	var end := roundf(size.x * 0.945)
	var prep := roundf(size.x * 0.834)
	var colors: Array = FAMILY_COLORS if calibrating else ROUTE_COLORS
	_wire(first, middle, second, middle, ROUTE_COLORS[0])
	for i in [0, 1, 2, highlighted]:
		var color: Color = colors[i] if i == highlighted else DIM
		var slot := family_nodes[i] if calibrating else nodes[i]
		var y := slot.position.y + 32
		_wire(second, middle, slot.position.x, y, color)
		_wire(slot.position.x + slot.size.x, y, prep, middle, color)
	_wire(prep, middle, end, middle, Pixel.GOLD)
	_pin(first, middle, 0, true)
	_pin(second, middle, 1, true)
	_pin(prep, middle, 3, false)
	_pin(end, middle, 4, false)
	_text((first + second) * 0.5, 43, "来路", ROUTE_COLORS[0])
	_text((prep + end) * 0.5, 43, "本关目标", BOSS)
	_text((first + second) * 0.5, 220, "两场遭遇已清除", Pixel.LILAC, 14)
	_text((prep + end) * 0.5, 220, "最后一次免费选择", Pixel.LILAC, 14)

func _draw_trail() -> void:
	var spacing := floorf((size.x - 134) / 4)
	var x := roundf((size.x - 4 * spacing) * 0.5)
	for i in 4:
		_wire(x + i * spacing, 31, x + (i + 1) * spacing, 31, ROUTE_COLORS[0] if _step > i else DIM)
	for i in 5:
		_pin(x + i * spacing, 31, i, _step > i)

func _wire(x: float, y: float, x2: float, y2: float, tint: Color) -> void:
	var elbow := roundf((x + x2) / 2)
	draw_rect(Rect2(x, y - 2, elbow - x, 4), tint)
	draw_rect(Rect2(elbow - 2, minf(y, y2) - 2, 4, absf(y2 - y) + 4), tint)
	draw_rect(Rect2(elbow, y2 - 2, x2 - elbow, 4), tint)
	if x2 - x > 82:
		for i in 4:
			draw_rect(Rect2(elbow - 4 + 2 * i, y - 8 + 2 * i, 3, 4), tint)
			draw_rect(Rect2(elbow - 4 + 2 * i, y + 4 - 2 * i, 3, 4), tint)

func _pin(x: float, y: float, index: int, done: bool) -> void:
	var route_name := String({&"risk": _risk, &"supply": "补给站", &"workshop": "校准工坊"}.get(_branch, "三选一"))
	var name_text: String = [_names[0], _names[1], route_name, "首领整备", _boss][index]
	var tint := ROUTE_COLORS[0] if done else (BOSS if index == 4 else DIM)
	if not expanded and _step == index:
		tint = Pixel.GOLD
		draw_rect(Rect2(x - 25, y - 25, 50, 50), tint, false, 2)
	var side := 56 if expanded else 42
	var radius := side * 0.5
	draw_rect(Rect2(x - radius, y - radius, side, side), PANEL)
	draw_rect(Rect2(x - radius, y - radius, side, side), tint, false, 2)
	var art: Texture2D
	if index < _unit_icons.size():
		art = _unit_icons[index]
	elif index == 4:
		art = Boss.portrait(_chapter)
	elif index == 2:
		art = _badges[{&"risk": "skull", &"workshop": "shield", &"supply": "heart"}.get(_branch, "seed")]
	else:
		art = _badges["trophy"]
	var length := side if index == 4 else (side - 10 if index <= 1 else art.get_width())
	draw_texture_rect(art, Rect2(x - length / 2.0, y - length / 2.0, length, length), false)
	if done:
		var start := Vector2(x + radius - 10, y - radius - 3)
		draw_rect(Rect2(start, Vector2(14, 14)), ROUTE_COLORS[0])
		for i in 3:
			draw_rect(Rect2(start + Vector2(2 + 2 * i, 5 + 2 * i), Vector2(2, 3)), Pixel.DARK)
		for i in 4:
			draw_rect(Rect2(start + Vector2(6 + 2 * i, 9 - 2 * i), Vector2(2, 3)), Pixel.DARK)
	_text(x, y + radius + 22, name_text, tint if tint != DIM else Pixel.CREAM, 15)

func _text(x: float, baseline: float, value: String, tint: Color, font_size := 16) -> void:
	draw_string(get_theme_default_font(), Vector2(x - 76, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, 152, font_size, tint)
