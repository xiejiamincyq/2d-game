extends RefCounted

const Pixel = preload("res://scripts/ui/PixelUI.gd")
const TEXT := Color("fff2cd")
const INK := TEXT # Older controls use the shared foreground token.
const PANEL := Color("180829")

static func box(fill: Color, border: Color, width := 3, padding := 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_content_margin_all(padding)
	style.set_corner_radius_all(0)
	style.anti_aliasing = false
	return style

static func create() -> Theme:
	var result := Theme.new()
	Pixel.apply(result)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	result.default_font = font
	result.default_font_size = 18
	result.set_stylebox("panel", "PanelContainer", box(PANEL, Color("b996da")))
	result.set_color("font_color", "Label", TEXT)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill: Color = {"normal": Color("39204f"), "hover": Color("604281"), "pressed": Color("51226a"), "disabled": Color("2a193b")}[state]
		result.set_stylebox(state, "Button", box(fill, Color("9266b6"), 2, 9))
		result.set_color("font_color" if state == "normal" else "font_%s_color" % state, "Button", TEXT)
	var focus := box(Color.TRANSPARENT, Color("ffd140"), 3, 0)
	focus.draw_center = false
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	result.set_stylebox("focus", "Button", focus)
	result.set_color("font_focus_color", "Button", TEXT)
	result.set_color("font_color", "CheckButton", TEXT)
	result.set_color("font_disabled_color", "Button", Color("cbbbd9"))
	result.set_color("font_color", "OptionButton", TEXT)
	result.set_stylebox("normal", "OptionButton", box(Color("39204f"), Color("b996da"), 2, 9))
	return result
