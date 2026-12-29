extends Control

const Pixel = preload("res://scripts/ui/PixelUI.gd")

var _portrait: Texture2D
var _label: Label
var direction := Vector2.UP

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size = Vector2(96, 36)
	texture_filter = TEXTURE_FILTER_NEAREST
	_label = Label.new()
	_label.text = "BOSS"
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", Pixel.CREAM)
	add_child(_label)
	set_portrait(null)
	hide()

func set_portrait(texture: Texture2D) -> void:
	_portrait = texture
	_label.position = Vector2(28, 1)
	_label.size = Vector2(36 if texture != null else 62, 34)
	_label.add_theme_font_size_override("font_size", 13 if texture != null else 16)
	queue_redraw()

## All geometry is viewport pixels. Optional actor reserve preserves two-arg use.
func show_direction(safe_rect: Rect2, target: Vector2, actor_rect: Rect2 = Rect2()) -> void:
	var available := safe_rect.grow_individual(-size.x * 0.5, -size.y * 0.5, -size.x * 0.5, -size.y * 0.5)
	if available.size.x <= 0.0 or available.size.y <= 0.0:
		hide()
		return
	direction = (target - safe_rect.get_center()).normalized()
	if direction.is_zero_approx():
		direction = Vector2.UP
	var half := available.size * 0.5
	var distance := minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
	var preferred := available.get_center()+direction*distance
	var center := _clear_edge_center(available,preferred,actor_rect)
	if not center.is_finite():
		hide() # No edge slot: do not cover an already visible, screen-filling body.
		return
	position = center-size*0.5
	direction = (target-center).normalized()
	if direction.is_zero_approx(): direction = Vector2.UP
	show()
	queue_redraw()

func _clear_edge_center(available: Rect2, preferred: Vector2, actor_rect: Rect2) -> Vector2:
	# A partly visible Boss can fail full framing. Keep the cue on the safe
	# screen edge, but never paint the 96px plate over its visible bones.
	if actor_rect.size==Vector2.ZERO: return preferred
	var reserve := actor_rect.grow(8)
	var candidates: Array[Vector2] = [preferred]
	for x in [preferred.x,available.position.x,available.end.x,reserve.position.x-size.x*0.5,reserve.end.x+size.x*0.5]:
		for y in [available.position.y,available.end.y]: candidates.append(Vector2(clampf(x,available.position.x,available.end.x),y))
	for y in [preferred.y,available.position.y,available.end.y,reserve.position.y-size.y*0.5,reserve.end.y+size.y*0.5]:
		for x in [available.position.x,available.end.x]: candidates.append(Vector2(x,clampf(y,available.position.y,available.end.y)))
	var best := Vector2(INF,INF); var best_score := INF
	for candidate in candidates: # Fixed 21 candidates, no search over the world.
		if Rect2(candidate-size*0.5,size).intersects(reserve): continue
		var score := candidate.distance_squared_to(preferred)
		if score<best_score: best = candidate; best_score = score
	return best

func _draw() -> void:
	# Stay within the existing edge slot. Rasterise the actual direction
	# after camera/actor exclusion, including diagonal and corner slots.
	draw_rect(Rect2(0, 2, 96, 32), Pixel.DARK)
	draw_rect(Rect2(2, 0, 92, 36), Pixel.DARK)
	draw_rect(Rect2(3, 3, 90, 30), Pixel.PLUM)
	draw_rect(Rect2(3, 3, 90, 2), Pixel.RED)
	draw_rect(Rect2(3, 31, 90, 2), Pixel.TRACK)
	if _portrait:
		draw_texture_rect(_portrait, Rect2(62, 2, 32, 32), false)
	for y in range(-6, 7):
		for x in range(-6, 7):
			var cell := Vector2(x, y)
			var advance := cell.dot(direction)
			var side := absf(cell.cross(direction))
			var head := advance >= -1 and advance + side <= 5.6
			var shaft := advance >= -4.8 and advance < 0 and side <= 1.6
			if head or shaft:
				draw_rect(Rect2(Vector2(15, 17) + cell * 2, Vector2(2, 2)), Pixel.CREAM if advance > 2 else Pixel.GOLD)
