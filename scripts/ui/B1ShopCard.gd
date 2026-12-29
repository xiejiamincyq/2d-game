extends Button
## The button owns input, focus and an accessible description. Its three
## visual rows are passive so a click anywhere selects the same offer.
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const Icons = preload("res://scripts/ui/B1ShopIcons.gd")
const KIND_LABELS := {"core": "核心", "support": "辅助", "specialization": "专精", "evolution": "进化"}

var body := VBoxContainer.new()
var item := TextureRect.new()
var title := Label.new()
var grade := Label.new()
var details := Label.new()
var number := Label.new()
var action := Label.new()
var price := Label.new()
var difference := Label.new()
var _accent: Color
var _receipt: StyleBoxTexture
var _inactive: StyleBoxTexture
var _empty: StyleBoxTexture
var _slot: int
var _rank: int
var _cap: int
var _sold: bool
var _vacant: bool

func setup(slot: int, accent: Color) -> void:
	_slot = slot
	_accent = accent
	focus_mode = FOCUS_ALL
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.x = 256
	# Native Button paints a single run. Use its text for accessibility,
	# search and the tooltip, and render the same fields as aligned labels.
	clip_text = true
	add_theme_constant_override("outline_size", 0)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	var tint := Pixel.INK.lerp(accent, 0.13)
	add_theme_stylebox_override("normal", Pixel.frame(accent.darkened(0.28), tint, 6))
	add_theme_stylebox_override("hover", Pixel.frame(accent, tint.lightened(0.11), 6))
	add_theme_stylebox_override("pressed", Pixel.frame(Pixel.GOLD, Pixel.PLUM, 6))
	var cursor := Pixel.frame(Pixel.CREAM, Color.TRANSPARENT, 0)
	cursor.draw_center = false
	add_theme_stylebox_override("focus", cursor)
	_receipt = Pixel.frame(Pixel.LIME, Color("193539"), 6)
	_inactive = Pixel.frame(Color("6f568a"), Color("291b3a"), 6)
	_empty = Pixel.frame(Color("4a355f"), Color("21132f"), 6)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var heading := _row()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.size_flags_vertical = SIZE_SHRINK_CENTER
	item.texture_filter = TEXTURE_FILTER_NEAREST
	item.mouse_filter = MOUSE_FILTER_IGNORE
	heading.add_child(item)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_constant_override("outline_size", 1)
	heading.add_child(title)
	heading.add_child(grade)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.size_flags_vertical = SIZE_EXPAND_FILL
	details.add_theme_constant_override("line_spacing", 0)
	body.add_child(details)
	details.resized.connect(queue_redraw)
	var footer := _row()
	number.text = str(slot + 1)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_color", Pixel.DARK)
	footer.add_child(number)
	action.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(action)
	footer.add_child(price)
	footer.add_child(difference)
	for label in [title, grade, details, number, action, price, difference]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
	for event in [focus_entered, focus_exited]:
		event.connect(_highlight)

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	return row

func set_compact(compact: bool) -> void:
	body.offset_left = 11 if compact else 15
	body.offset_right = -body.offset_left
	body.offset_top = 11 if compact else 15
	body.offset_bottom = -body.offset_top
	body.add_theme_constant_override("separation", 1 if compact else 4)
	item.custom_minimum_size = Vector2.ONE * (32 if compact else 48)
	number.custom_minimum_size.x = 21 if compact else 25
	title.add_theme_font_size_override("font_size", 17 if compact else 21)
	details.add_theme_font_size_override("font_size", 15 if compact else 17)
	for label in [grade, number, action, price, difference]:
		label.add_theme_font_size_override("font_size", 15 if compact else 17)

func required_height() -> float:
	return body.get_combined_minimum_size().y + body.offset_top * 2

func present(offer: Dictionary, coins: int, claimed: bool, closed: bool, empty_reason: String) -> void:
	_vacant = offer.is_empty()
	var kind := String(offer.get("kind", ""))
	var temporary := kind in ["specialization", "evolution"]
	_sold = bool(offer.get("sold", false))
	var capped := bool(offer.get("capped", false))
	var cost := int(offer.get("cost", 0))
	var funded := bool(offer.get("affordable", false))
	disabled = _vacant or closed or _sold or capped or (claimed and not funded)
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	add_theme_stylebox_override("disabled", _receipt if _sold else (_empty if _vacant else _inactive))
	item.texture = Icons.icon(String(offer.get("id", "")))
	item.modulate = Color("a596b8") if disabled and not _sold else Color.WHITE
	title.text = String(offer.get("label", "暂无更多卡牌"))
	var title_color := Pixel.LILAC if _vacant else Pixel.CREAM
	title.add_theme_color_override("font_color", title_color)
	title.add_theme_color_override("font_outline_color", title_color)
	details.text = String(offer.get("description", empty_reason))
	details.add_theme_color_override("font_color", Pixel.LILAC if disabled and not _sold else Color("f5e8fa"))
	var tag := String(KIND_LABELS.get(kind, "模块"))
	_rank = int(offer.get("rank", 0))
	_cap = 0 if temporary or _vacant else int(offer.get("max_rank", 1))
	grade.text = tag + (" · 仅本关" if temporary else " %d/%d级" % [_rank, _cap])
	grade.visible = not _vacant
	grade.add_theme_color_override("font_color", Pixel.GOLD if temporary else _accent)
	price.text = ("" if claimed else "另购 ") + "%d 金币" % cost if cost > 0 else ""
	price.add_theme_color_override("font_color", Pixel.GOLD if not disabled else Pixel.LILAC)
	difference.text = ""
	action.text = "购买" if claimed else "免费领取"
	if _vacant:
		action.text = "空位"
	elif _sold:
		action.text = "已获得"
		price.text = "已支付 %d 金币" % cost if offer.get("purchased", false) else "免费领取"
	elif capped:
		action.text = "已达上限"
	elif kind == "specialization":
		action.text = "仅限免费领取" if claimed else "免费领取"
	elif cost > coins:
		if claimed:
			action.text = "金币不足"
		difference.text = "还差 %d" % (cost - coins)
		difference.add_theme_color_override("font_color", Color("ffab98"))
	elif claimed and funded:
		difference.text = ("余 %d" if coins >= 1000000 else "购后余 %d") % (coins - cost)
		difference.add_theme_color_override("font_color", Pixel.LILAC)
	price.visible = not price.text.is_empty()
	difference.visible = not difference.text.is_empty()
	action.add_theme_color_override("font_color", Pixel.LIME if _sold else (Pixel.LILAC if disabled else _accent))
	text = "%d. %s   %s\n%s\n%s  %s  %s" % [
		_slot + 1, title.text, grade.text if grade.visible else "", details.text, action.text, price.text, difference.text
	]
	text = text.strip_edges()
	tooltip_text = text
	_highlight()

func _make_custom_tooltip(for_text: String) -> Object:
	# The longest evolution description exceeds 960 px as a single line.
	var tip := Label.new()
	tip.custom_minimum_size.x = 360
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 16)
	tip.add_theme_color_override("font_color", Pixel.CREAM)
	tip.text = for_text
	return tip

func _highlight() -> void:
	var active := not disabled and has_focus()
	var tint := Pixel.CREAM if active else (_accent if not disabled else Color("bda8cf"))
	number.add_theme_stylebox_override("normal", Pixel.flat(tint))
	queue_redraw()

func _draw() -> void:
	# Recess the item and transaction strips within the six-pixel bevel.
	var middle := details.position.y + body.position.y
	var end := middle + details.size.y
	var ink := Color(Pixel.DARK, 0.38)
	var accent := Pixel.LIME if _sold else (_accent if not disabled else Pixel.LILAC)
	if middle <= 9 or end >= size.y - 8:
		return
	draw_rect(Rect2(6, 9, size.x - 12, middle - 9), ink)
	draw_rect(Rect2(6, end, size.x - 12, size.y - end - 9), ink)
	# Individual ticks are the current permanent/temporary combined rank.
	var tick := 12 if item.size.x > 32 else 10
	for i in _cap:
		var x := size.x - body.offset_left - (_cap - i) * tick
		draw_rect(Rect2(x, middle - 5, tick - 2, 3), accent if i < _rank else Color(accent, 0.28))
	if _vacant:
		for i in range(9, int(size.x) - 20, 12):
			for step in 3:
				draw_rect(Rect2(i + step * 3, middle + 7 - step * 3, 6, 3), Color(accent, 0.14))
	elif _sold:
		# A distinct acquired stamp even when the green edge is hard to see.
		var x := body.offset_left + number.size.x + action.get_minimum_size().x + 14
		var y := end + (size.y - end - 8) / 2
		for point in [Vector2(-2, -1), Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(2, -1), Vector2(3, -2)]:
			draw_rect(Rect2(Vector2(x, floorf(y)) + point * 2, Vector2(3, 3)), accent)
	elif not disabled and has_focus():
		for x in [0, size.x - 3]:
			for y in [9, size.y - 28]:
				draw_rect(Rect2(x, y, 3, 19), Pixel.CREAM)
		for x in [9, size.x - 28]:
			for y in [0, size.y - 3]:
				draw_rect(Rect2(x, y, 19, 3), Pixel.CREAM)
