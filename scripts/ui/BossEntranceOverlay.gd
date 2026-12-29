extends Control
class_name BossEntranceOverlay

const Pixel = preload("res://scripts/ui/PixelUI.gd")
const OVERSEER := preload("res://assets/art/actors/b1/overseer.png")

var title_label: Label
var elapsed := 0.0
var duration := 1.4
var layout_viewport_size := Vector2(1280.0, 720.0)

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_build()
	apply_viewport_size(get_viewport().get_visible_rect().size)
	visible = false

func _build() -> void:
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", Pixel.CREAM)
	title_label.add_theme_color_override("font_outline_color", Pixel.INK)
	title_label.add_theme_constant_override("outline_size", 5)
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(title_label)

func show_intro(display_name: String, intro_duration: float = 1.4) -> void:
	title_label.text = display_name + "    接管战场"
	duration = maxf(intro_duration, 0.01)
	elapsed = 0.0
	visible = true
	queue_redraw()

func hide_intro() -> void:
	visible = false

func apply_viewport_size(viewport_size: Vector2) -> void:
	layout_viewport_size = viewport_size
	position = Vector2.ZERO
	size = viewport_size
	var center := get_intro_center()
	var label_width := minf(520.0, viewport_size.x - 40.0)
	title_label.position = center + Vector2(-label_width * 0.5, 94.0)
	title_label.size = Vector2(label_width, 54.0)
	queue_redraw()

func get_intro_center() -> Vector2:
	return layout_viewport_size * 0.5

func _process(delta: float) -> void:
	if not visible:
		return
	elapsed = minf(duration, elapsed + maxf(delta, 0.0))
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var center := get_intro_center().round()
	var progress := clampf(elapsed / duration, 0.0, 1.0)
	var reveal := smoothstep(0.0, 0.45, progress)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pixel.DARK, 0.64 * sin(progress * PI)))
	var width := roundf(size.x * reveal * 0.5)
	draw_rect(Rect2(center.x - width, center.y - 90, width * 2, 180), Pixel.INK)
	for side in [-1, 1]:
		var y: float = center.y + 84 * side
		for x in range(-int(width), int(width) - 12, 24):
			for j in 3:
				draw_rect(Rect2(center.x + x + j * 4, y + j * 4 - 6, 12, 4), Pixel.GOLD)
		for step in 3:
			var u: float = side * (120 + 36 * step + 6 * floorf(sin(progress * TAU * 3)))
			for j in range(-3, 4):
				draw_rect(Rect2(center.x + u + side * absi(j) * 6 - 8, center.y + j * 8 - 4, 16, 8), Pixel.RED)
	var extent := OVERSEER.get_size() * maxf(1.0, roundf(142.0 * reveal / OVERSEER.get_height()))
	draw_texture_rect(OVERSEER, Rect2((center - extent * 0.5).round(), extent), false)
