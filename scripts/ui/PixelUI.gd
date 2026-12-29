extends RefCounted

# Arcade skin shared by the live HUD, menus, and combat notices. Icons are
# authored one cell per pixel, at integer scale, without a system icon font.
const INK := Color("180829")
const DARK := Color("0d061b")
const PLUM := Color("39204f")
const TRACK := Color("603779")
const CREAM := Color("fff2cd")
const LILAC := Color("dec4df")
const CYAN := Color("13f1ed")
const PINK := Color("ed70fd")
const GOLD := Color("ffd140")
const RED := Color("ff324b")
const ORANGE := Color("ff9342")
const LIME := Color("a6ef22")

const GLYPHS := {
	"heart": [".###.###.", "#++######", "#+#######", "#########", ".#######.", "..#####..", "...###...", "....#...."],
	"shield": ["....#....", ".#######.", "##++#####", "##+######", ".#######.", ".#######.", "..#####..", "...###...", "....#...."],
	"coin": ["..#####..", ".#######.", "###+++###", "##+++++##", "##+++++##", "##+++++##", "###+++###", ".#######.", "..#####.."],
	"bolt": ["...####.", "..####..", "..###...", ".######.", "######..", "...##...", "..##....", ".##.....", ".#......"],
	"pause": ["###..###", "###..###", "###..###", "###..###", "###..###", "###..###", "###..###"],
	"play": ["##....", "####..", "######", "######", "####..", "##...."],
	"music": ["....####.", "..######.", "..##..##.", "..##..##.", "..##..##.", "..##.###.", ".###.###.", "####.....", ".##......"],
	"mute": ["..#......", ".##..#..#", "###...##.", "###...##.", ".##..#..#", "..#......"],
	"ballistics": ["......###", ".....####", "....##+##", "...##+##.", "..#####..", ".#####...", "#.###....", "##.#.....", ".##......"],
	"mobility": ["##..##..", ".##..##.", "..##..##", "..##..##", ".##..##.", "##..##.."],
	"automation": ["...###...", ".#######.", ".##...##.", "##..#..##", "##.###.##", "##..#..##", ".##...##.", ".#######.", "...###..."],
	"skull": ["..#####..", ".#######.", "#########", "#..###..#", "#..###..#", "####.####", ".#######.", "..#.#.#..", "..#.#.#.."],
	"trophy": ["...#####...", "###########", "#..#####..#", "#..#####..#", ".#########.", "....###....", ".....#.....", "....###....", "...#####..."],
	"seed": ["##.....##", "####.####", "####.####", "..#####..", "....#....", "...###...", "..#++##..", "..####...", "...##...."],
}

static func glyph(key: String, tint: Color, scale: int = 3) -> Texture2D:
	var rows: Array = GLYPHS[key]
	var img := Image.create(rows[0].length() * scale, rows.size() * scale, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				img.fill_rect(Rect2i(x * scale, y * scale, scale, scale), CREAM if row[x] == "+" else tint)
	return ImageTexture.create_from_image(img)

static func icon(key: String, tint: Color, scale: int = 3) -> TextureRect:
	var node := TextureRect.new()
	node.texture = glyph(key, tint, scale)
	node.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

# Five-bit rows for the small arcade inscription on the blast door.
static func inscription() -> TextureRect:
	const LETTERS := {
		"W": [17, 17, 17, 21, 21, 27, 17], "A": [14, 17, 17, 31, 17, 17, 17],
		"S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4],
		"E": [31, 16, 16, 30, 16, 16, 31], "L": [16, 16, 16, 16, 16, 16, 31],
		"N": [17, 25, 25, 21, 19, 19, 17], "D": [30, 17, 17, 17, 17, 17, 30],
		"P": [30, 17, 17, 30, 16, 16, 16], "R": [30, 17, 17, 30, 20, 18, 17],
		"O": [14, 17, 17, 17, 17, 17, 14], "C": [15, 16, 16, 16, 16, 16, 15],
	}
	const TITLE := "WASTELAND PROTOCOL"
	var img := Image.create((TITLE.length() * 6 - 1) * 3, 24, false, Image.FORMAT_RGBA8)
	for i in TITLE.length():
		if TITLE[i] == " ":
			continue
		for y in 7:
			for x in 5:
				if LETTERS[TITLE[i]][y] & (16 >> x):
					img.fill_rect(Rect2i(i * 18 + x * 3, y * 3, 3, 6), INK)
					img.fill_rect(Rect2i(i * 18 + x * 3, y * 3, 3, 3), CYAN)
	var node := TextureRect.new()
	node.texture = ImageTexture.create_from_image(img)
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

# Shape the four stepped corners once and stretch only the flat center runs.
static func frame(border: Color = LILAC, fill: Color = INK, margin: int = 12) -> StyleBoxTexture:
	var img := Image.create(27, 27, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var dx := mini(x, 8 - x)
			var dy := mini(y, 8 - y)
			var color := fill
			if dx + dy < 2:
				continue
			elif mini(dx, dy) == 0 or dx + dy == 2:
				color = DARK
			elif mini(dx, dy) == 1 or dx + dy == 3:
				color = border.darkened(0.24) if y >= 6 else border
			img.fill_rect(Rect2i(x * 3, y * 3, 3, 3), color)
	var skin := StyleBoxTexture.new()
	skin.texture = ImageTexture.create_from_image(img)
	skin.set_texture_margin_all(12)
	skin.set_content_margin_all(margin)
	return skin

static func flat(color: Color) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = color
	skin.anti_aliasing = false
	return skin

static func apply(theme: Theme) -> void:
	theme.set_stylebox("panel", "PanelContainer", frame(LILAC, INK, 18))
	theme.set_stylebox("panel", "TooltipPanel", frame())
	theme.set_color("font_color", "TooltipLabel", CREAM)
	theme.set_stylebox("normal", "Button", frame(Color("9474be"), PLUM, 10))
	theme.set_stylebox("hover", "Button", frame(CYAN, Color("4c2a74"), 10))
	theme.set_stylebox("pressed", "Button", frame(GOLD, Color("541951"), 10))
	theme.set_stylebox("disabled", "Button", frame(Color("574173"), Color("271739"), 10))
	var focus := frame(GOLD, Color.TRANSPARENT, 0)
	focus.draw_center = false
	theme.set_stylebox("focus", "Button", focus)
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		var rail := flat(TRACK if part == "slider" else CYAN)
		rail.content_margin_top = 3
		rail.content_margin_bottom = 3
		theme.set_stylebox(part, "HSlider", rail)
	theme.set_stylebox("focus", "HSlider", focus)
	for element in ["grabber", "grabber_highlight"]:
		var img := Image.create(12, 18, false, Image.FORMAT_RGBA8)
		img.fill(CREAM if element == "grabber" else GOLD)
		theme.set_icon(element, "HSlider", ImageTexture.create_from_image(img))

static func heading(label: Label, font_size: int, color: Color = CREAM) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("703c93"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_color_override("font_outline_color", color)
	label.add_theme_constant_override("outline_size", 2)
